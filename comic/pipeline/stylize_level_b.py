"""GPU Level B comic ink stylizer for Project Icarus full comic.

Reads comic_storyboard.json + comic_engine.LAYOUTS, crops 4K raw frames
with anchor preservation, inpaints out optional HUD erase_boxes prior to
Canny edge extraction, renders SDXL + ControlNet Canny + Graphic Novel LoRA
at 2.5x CSS panel resolution, and saves crisp JPEG Q=93 panels.
"""

from __future__ import annotations

import argparse
import gc
import json
import os
import sys
import time
from pathlib import Path

os.environ.setdefault("HF_HUB_DISABLE_SYMLINKS_WARNING", "1")

import cv2
import numpy as np
from PIL import Image
import torch
from diffusers import ControlNetModel, StableDiffusionXLControlNetImg2ImgPipeline, AutoencoderKL

COMIC_DIR = Path(__file__).resolve().parent
sys.path.insert(0, str(COMIC_DIR))
from comic_engine import LAYOUTS  # noqa: E402

BASE_MODEL_ID = "stabilityai/stable-diffusion-xl-base-1.0"
VAE_MODEL_ID = "madebyollin/sdxl-vae-fp16-fix"
CONTROLNET_ID = "diffusers/controlnet-canny-sdxl-1.0"
LORA_REPO_ID = "blink7630/graphic-novel-illustration"
LORA_WEIGHT_NAME = "Graphic_Novel_Illustration-000007.safetensors"

# Preset profiles (calibrated from pilot QA feedback: preserves scopes/signs, avoids sunglasses bleed)
PRESETS = {
    "night_ink": {
        "style": "cyberpunk graphic novel comic book panel, bold black ink lineart, dramatic noir shadows, crosshatching, gritty cel shading, vibrant neon magenta and cyan highlights, Moebius and Sean Murphy ink style",
        "neg": "photorealistic photo, 3d render, Unreal Engine, blurry, muddy, deformed hands, extra eyes, watermark, HUD, text box",
        "strength": 0.45,
        "control": 0.72,
        "steps": 24,
        "guidance": 6.5,
        "canny": (85, 195),
        "lora": 0.85,
    },
    "dialogue_clean": {
        "style": "cyberpunk graphic novel comic panel, sharp black ink outlines, expressive character faces, subtle ink hatching, crisp comic colors, high-contrast storytelling art",
        "neg": "photorealistic photo, glossy 3d CGI, blurry face, extra sunglasses, distorted eyes, deformed mouth, HUD overlay",
        "strength": 0.41,
        "control": 0.75,
        "steps": 24,
        "guidance": 6.2,
        "canny": (90, 200),
        "lora": 0.82,
    },
    "action_high": {
        "style": "dynamic cyberpunk comic book action panel, thick kinetic ink lines, high-impact cel shading, explosive neon sparks, gritty graphic novel illustration",
        "neg": "photorealistic screenshot, blurry motion smeared mess, 3d videogame HUD, distorted anatomy, text overlay",
        "strength": 0.46,
        "control": 0.70,
        "steps": 24,
        "guidance": 6.8,
        "canny": (80, 190),
        "lora": 0.88,
    },
    "flight_vista": {
        "style": "breathtaking cyberpunk graphic novel wide panel, crisp ink skyline silhouettes, glowing atmospheric haze, clean linework, rich comic book color palette",
        "neg": "photorealistic video game screenshot, blurry horizon, muddled lines, HUD compass, text overlay",
        "strength": 0.44,
        "control": 0.74,
        "steps": 24,
        "guidance": 6.4,
        "canny": (85, 195),
        "lora": 0.82,
    },
    "scope_precision": {
        "style": "crisp cyberpunk comic book panel, fine black ink outlines, clean technical precision, graphic novel coloring",
        "neg": "photorealistic, distorted reticle, erased tiny target, blurry text, smudged lines",
        "strength": 0.36,
        "control": 0.78,
        "steps": 24,
        "guidance": 6.0,
        "canny": (75, 180),
        "lora": 0.76,
    },
    "blackwall_red": {
        "style": "nightmare cyberpunk graphic novel comic panel, jagged crimson red and pitch black ink lines, digital glitch hatching, intense horror comic art",
        "neg": "photorealistic screenshot, cute pastel, clean bright daylight, HUD markers, watermark",
        "strength": 0.48,
        "control": 0.70,
        "steps": 26,
        "guidance": 7.0,
        "canny": (80, 185),
        "lora": 0.90,
    },
    "cover_heroic": {
        "style": "iconic cyberpunk comic book cover illustration, bold hero ink linework, dramatic rim lighting, painted graphic novel cover art, crisp contrast",
        "neg": "photorealistic screenshot, UI text, blurry composition, distorted figure, flat lighting",
        "strength": 0.44,
        "control": 0.74,
        "steps": 28,
        "guidance": 6.8,
        "canny": (85, 195),
        "lora": 0.88,
    },
}


def crop_and_resize_bgr(
    src_bgr: np.ndarray,
    crop_norm: list[float],
    target_w: int,
    target_h: int,
    anchor: tuple[float, float] = (0.5, 0.40),
) -> np.ndarray:
    h, w = src_bgr.shape[:2]
    x0 = max(0, min(w - 2, int(round(crop_norm[0] * w))))
    y0 = max(0, min(h - 2, int(round(crop_norm[1] * h))))
    x1 = max(x0 + 2, min(w, int(round(crop_norm[2] * w))))
    y1 = max(y0 + 2, min(h, int(round(crop_norm[3] * h))))
    roi = src_bgr[y0:y1, x0:x1]

    rw, rh = roi.shape[1], roi.shape[0]
    src_ar = rw / rh
    dst_ar = target_w / target_h
    ax, ay = anchor
    if src_ar > dst_ar:
        new_w = max(2, int(round(rh * dst_ar)))
        sx0 = max(0, min(rw - new_w, int(round((rw - new_w) * ax))))
        roi = roi[:, sx0 : sx0 + new_w]
    elif src_ar < dst_ar:
        new_h = max(2, int(round(rw / dst_ar)))
        sy0 = max(0, min(rh - new_h, int(round((rh - new_h) * ay))))
        roi = roi[sy0 : sy0 + new_h, :]

    interp = cv2.INTER_AREA if (roi.shape[1] > target_w or roi.shape[0] > target_h) else cv2.INTER_LANCZOS4
    return cv2.resize(roi, (target_w, target_h), interpolation=interp)


def apply_erase_boxes(bgr: np.ndarray, erase_boxes: list[list[float]] | None) -> np.ndarray:
    if not erase_boxes:
        return bgr
    h, w = bgr.shape[:2]
    mask = np.zeros((h, w), dtype=np.uint8)
    for box in erase_boxes:
        bx0 = max(0, min(w - 1, int(round(box[0] * w))))
        by0 = max(0, min(h - 1, int(round(box[1] * h))))
        bx1 = max(bx0 + 1, min(w, int(round(box[2] * w))))
        by1 = max(by0 + 1, min(h, int(round(box[3] * h))))
        mask[by0:by1, bx0:bx1] = 255
    return cv2.inpaint(bgr, mask, inpaintRadius=7, flags=cv2.INPAINT_TELEA)


def compute_sdxl_dims(w: int, h: int, max_side: int = 1216) -> tuple[int, int]:
    scale = min(max_side / max(w, h), 1.0)
    sw = max(512, int(round((w * scale) / 8.0)) * 8)
    sh = max(512, int(round((h * scale) / 8.0)) * 8)
    # Cap total pixels near ~1.1M for fast consistent SDXL quality
    while sw * sh > 1_180_000:
        sw = max(512, int(round((sw * 0.94) / 8.0)) * 8)
        sh = max(512, int(round((sh * 0.94) / 8.0)) * 8)
    return sw, sh


def make_canny_pil(rgb_pil: Image.Image, low: int, high: int) -> Image.Image:
    gray = cv2.cvtColor(np.array(rgb_pil), cv2.COLOR_RGB2GRAY)
    blur = cv2.GaussianBlur(gray, (3, 3), 0)
    edges = cv2.Canny(blur, low, high)
    edges_rgb = np.stack([edges, edges, edges], axis=-1)
    return Image.fromarray(edges_rgb)


def subtle_print_halftone(rgb: np.ndarray) -> np.ndarray:
    h, w = rgb.shape[:2]
    yy, xx = np.mgrid[0:h, 0:w]
    dots = np.sin(xx * 0.85 + yy * 0.45) * np.sin(yy * 0.85 - xx * 0.45)
    luma = (0.299 * rgb[:, :, 0] + 0.587 * rgb[:, :, 1] + 0.114 * rgb[:, :, 2]) / 255.0
    shadow_weight = np.clip((0.55 - luma) * 1.4, 0.0, 0.55)
    mod = 1.0 + dots * 0.025 * shadow_weight
    out = np.clip(rgb.astype(np.float32) * mod[:, :, None], 0, 255).astype(np.uint8)
    return out


def load_pipeline():
    t0 = time.time()
    vae = AutoencoderKL.from_pretrained(VAE_MODEL_ID, torch_dtype=torch.float16)
    controlnet = ControlNetModel.from_pretrained(CONTROLNET_ID, torch_dtype=torch.float16)
    pipe = StableDiffusionXLControlNetImg2ImgPipeline.from_pretrained(
        BASE_MODEL_ID,
        vae=vae,
        controlnet=controlnet,
        torch_dtype=torch.float16,
        variant="fp16",
    )
    pipe.load_lora_weights(LORA_REPO_ID, weight_name=LORA_WEIGHT_NAME)
    pipe.to("cuda")
    pipe.vae.enable_tiling()
    pipe.set_progress_bar_config(disable=True)
    print(f"[gpu] Pipeline ready in {time.time() - t0:.1f}s")
    return pipe


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--storyboard", type=Path, required=True)
    ap.add_argument("--raw-dir", type=Path, default=COMIC_DIR / "raw_frames")
    ap.add_argument("--panels-dir", type=Path, default=COMIC_DIR / "panels")
    ap.add_argument("--panel", type=str, default=None, help="Render only specific panel id, e.g. p05_p2")
    ap.add_argument("--force", action="store_true")
    ap.add_argument("--scale", type=float, default=2.5)
    args = ap.parse_args()

    sb = json.loads(args.storyboard.read_text(encoding="utf-8"))
    args.panels_dir.mkdir(parents=True, exist_ok=True)

    jobs: list[dict] = []
    for p_idx, page in enumerate(sb["pages"]):
        slots = LAYOUTS[page["layout"]]
        for s_idx, (slot, panel) in enumerate(zip(slots, page["panels"])):
            panel_key = f"{page['id']}_p{s_idx}"
            if args.panel and panel_key != args.panel:
                continue
            out_jpg = args.panels_dir / f"{panel_key}.jpg"
            if out_jpg.exists() and out_jpg.stat().st_size > 15_000 and not args.force:
                continue
            jobs.append(
                {
                    "key": panel_key,
                    "seed": int(panel.get("seed", 202200 + p_idx * 17 + s_idx * 3)),
                    "raw": args.raw_dir / f"{panel['frame_id']}.png",
                    "out": out_jpg,
                    "slot": slot,
                    "panel": panel,
                }
            )

    if not jobs:
        print("[gpu] Nothing to render (all panels cached).")
        return

    print(f"[gpu] Rendering {len(jobs)} Level B panels at {args.scale}x scale...")
    pipe = load_pipeline()
    frame_cache: dict[Path, np.ndarray] = {}
    t_start = time.time()

    for idx, job in enumerate(jobs, start=1):
        panel = job["panel"]
        slot = job["slot"]
        raw_path: Path = job["raw"]
        if not raw_path.exists():
            raise FileNotFoundError(f"Missing 4K raw frame: {raw_path}")
        if raw_path not in frame_cache:
            if len(frame_cache) > 4:
                frame_cache.clear()
            img_bgr = cv2.imread(str(raw_path), cv2.IMREAD_COLOR)
            if img_bgr is None:
                raise RuntimeError(f"Failed reading image {raw_path}")
            frame_cache[raw_path] = img_bgr

        tw = int(round(slot["w"] * args.scale))
        th = int(round(slot["h"] * args.scale))
        anchor = tuple(panel.get("anchor", [0.5, 0.40]))
        cropped = crop_and_resize_bgr(frame_cache[raw_path], panel["crop"], tw, th, anchor=anchor)
        cleaned = apply_erase_boxes(cropped, panel.get("erase_boxes"))

        preset_name = panel.get("preset", "night_ink")
        preset = PRESETS.get(preset_name, PRESETS["night_ink"])
        strength = float(panel.get("strength_b", preset["strength"]))
        control = float(panel.get("control_b", preset["control"]))
        steps = int(panel.get("steps_b", preset["steps"]))
        guidance = float(panel.get("guidance_b", preset["guidance"]))
        lora_scale = float(panel.get("lora_b", preset["lora"]))

        sd_w, sd_h = compute_sdxl_dims(tw, th)
        init_rgb = cv2.cvtColor(cleaned, cv2.COLOR_BGR2RGB)
        init_pil = Image.fromarray(init_rgb).resize((sd_w, sd_h), Image.Resampling.LANCZOS)
        canny_pil = make_canny_pil(init_pil, *preset["canny"])

        prompt = f"{panel['prompt_b']}, {preset['style']}"
        neg = f"{preset['neg']}, {panel.get('neg_b', '')}".strip(", ")
        gen = torch.Generator(device="cuda").manual_seed(job["seed"])

        t0 = time.time()
        out_pil = pipe(
            prompt=prompt,
            negative_prompt=neg,
            image=init_pil,
            control_image=canny_pil,
            strength=strength,
            controlnet_conditioning_scale=control,
            num_inference_steps=steps,
            guidance_scale=guidance,
            cross_attention_kwargs={"scale": lora_scale},
            generator=gen,
        ).images[0]

        if panel.get("preserve_dark_frame"):
            # Subtle comic ink vignette / contrast boost on dark frames
            arr = np.array(out_pil).astype(np.float32)
            arr = np.clip(arr * 0.96, 0, 255).astype(np.uint8)
            out_pil = Image.fromarray(arr)

        final_pil = out_pil.resize((tw, th), Image.Resampling.LANCZOS)
        final_rgb = subtle_print_halftone(np.array(final_pil))
        Image.fromarray(final_rgb).save(job["out"], format="JPEG", quality=93, subsampling=0)

        elapsed = time.time() - t0
        if idx % 10 == 0:
            torch.cuda.empty_cache()
            gc.collect()
        print(f"[{idx:03d}/{len(jobs):03d}] {job['key']} ({preset_name}, s={strength:.2f}, c={control:.2f}) -> {tw}x{th} in {elapsed:.1f}s")

    print(f"[gpu] Completed {len(jobs)} panels in {time.time() - t_start:.1f}s total.")


if __name__ == "__main__":
    main()
