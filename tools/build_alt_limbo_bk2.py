"""
4K -> 1080p Seamless Cyberspace Alt Cunningham Loop Builder (.bk2) for Project Icarus Scene 2.2B.

Encodes a fullscreen, HUD-free, cyclic seamless looping 1920x1080 @ 30fps Bink 2 video
from the user's Bandicam capture of vanilla Cyberspace Alt (q110_14_alt.scene),
then patches header byte #3 to 0x6A for REDengine 4 playback behind Act02_AltLimbo UI.
"""

from __future__ import annotations

import subprocess
import sys
import tempfile
from pathlib import Path

import cv2
import numpy as np
from PIL import Image, ImageDraw

MOD_ROOT = Path(__file__).resolve().parent.parent
WORKSPACE_ROOT = MOD_ROOT.parent.parent
sys.path.insert(0, str(WORKSPACE_ROOT / "scripts"))
import build_cp2077_holocall_bk2 as bk2_pipe  # noqa: E402

SRC_VIDEO = Path(r"C:\Users\educa\Documents\Bandicam\Cyberpunk2077 2026-11-29 10-27-59-938.mp4")
MOVIES_DIR = MOD_ROOT / "wolvenkit_src" / "archive" / "project_icarus" / "movies"
OUT_BK2 = MOVIES_DIR / "icarus_alt_limbo.bk2"
QA_SHEET = Path(
    r"C:\Users\educa\.gemini\antigravity\brain\76afb989-961c-4dbc-99f2-445a2173e84a\scratch\alt_limbo_bk2_qa.jpg"
)

# Pre-verified clean HUD-free, Johnny-free continuous window (POS_MSEC in Bandicam 3840x2160)
# Features Alt's full arm-spread speaking gesture at ~3203-3206s flanked by calm particle hovering
# with zero camera movement (3199.80s .. 3215.80s).
CLEAN_RANGE = (3199.80, 3215.80)
TARGET_FPS = 30.0
CROSSFADE_FRAMES = 42          # 1.4s @ 30fps cosine blend tail->head for 100% invisible loop seam

OUT_W = 1920
OUT_H = 1080
MAX_UI_PX = 100
MAX_JOHNNY_PX = 300
MAX_DRIFT_PX_1080P = 2.5


def _extract_and_verify_window(
    cap: cv2.VideoCapture,
    t_start: float,
    t_end: float,
    label: str,
) -> list[np.ndarray]:
    # Seek slightly before t_start using millisecond position so VFR files land accurately
    cap.set(cv2.CAP_PROP_POS_MSEC, max(0.0, (t_start - 0.5) * 1000.0))

    raw_samples: list[tuple[float, np.ndarray]] = []
    worst_ui = 0
    worst_johnny = 0
    while True:
        t_s = cap.get(cv2.CAP_PROP_POS_MSEC) / 1000.0
        ok, bgr_4k = cap.read()
        if not ok or t_s > t_end + 0.05:
            break
        if t_s < t_start - 0.02:
            continue

        # Check lower-half UI box region (4K coords: y=1100..2100, x=600..3200)
        ui_roi = bgr_4k[1100:2100, 600:3200]
        b_ch, g_ch, r_ch = ui_roi[:, :, 0], ui_roi[:, :, 1], ui_roi[:, :, 2]
        ui_px = int(np.count_nonzero((r_ch > 170) & (g_ch > 100) & (b_ch < 90)))
        worst_ui = max(worst_ui, ui_px)
        if ui_px > MAX_UI_PX:
            raise RuntimeError(f"[{label}] UI contamination at t={t_s:.2f}s: ui_px={ui_px} > {MAX_UI_PX}")

        # Check bottom-left Johnny red silhouette region (4K coords: y=1450..2160, x=0..850)
        j_roi = bgr_4k[1450:2160, 0:850]
        jr, jg = j_roi[:, :, 2], j_roi[:, :, 1]
        j_px = int(np.count_nonzero((jr > 110) & (jg < 60)))
        worst_johnny = max(worst_johnny, j_px)
        if j_px > MAX_JOHNNY_PX:
            raise RuntimeError(f"[{label}] Johnny silhouette at t={t_s:.2f}s: johnny_px={j_px} > {MAX_JOHNNY_PX}")

        resized = cv2.resize(bgr_4k, (OUT_W, OUT_H), interpolation=cv2.INTER_AREA)
        raw_samples.append((t_s, resized))

    if len(raw_samples) < 30:
        raise RuntimeError(f"[{label}] Too few frames extracted ({len(raw_samples)})")

    # Resample VFR samples onto exact 30.0 fps CFR grid for natural real-time playback speed
    n_cfr = int(round((t_end - t_start) * TARGET_FPS))
    frames_1080: list[np.ndarray] = []
    idx = 0
    for k in range(n_cfr):
        target_t = t_start + k / TARGET_FPS
        while idx + 1 < len(raw_samples) and abs(raw_samples[idx + 1][0] - target_t) <= abs(raw_samples[idx][0] - target_t):
            idx += 1
        frames_1080.append(raw_samples[idx][1])

    print(
        f"[{label}] raw={len(raw_samples)} -> cfr30={len(frames_1080)} ({t_start:.2f}s..{t_end:.2f}s) | "
        f"max_ui_px={worst_ui} (limit {MAX_UI_PX}) | max_johnny_px={worst_johnny} (limit {MAX_JOHNNY_PX})"
    )
    return frames_1080


def _stabilize_and_verify_drift(frames: list[np.ndarray]) -> list[np.ndarray]:
    """Counter tiny organic handheld sway (~8px) so loop tail->head matches to <= 1px."""
    g0 = cv2.cvtColor(frames[0], cv2.COLOR_BGR2GRAY)
    tmpl = g0[740:900, 620:1300]
    dxs: list[float] = []
    dys: list[float] = []
    min_corr = 1.0
    for fr in frames:
        g = cv2.cvtColor(fr, cv2.COLOR_BGR2GRAY)
        res = cv2.matchTemplate(g[700:940, 580:1340], tmpl, cv2.TM_CCOEFF_NORMED)
        _, max_val, _, max_loc = cv2.minMaxLoc(res)
        dxs.append(float((580 + max_loc[0]) - 620))
        dys.append(float((700 + max_loc[1]) - 740))
        min_corr = min(min_corr, float(max_val))

    # Smooth trajectory slightly with box filter so 1px quantization never jitters
    dx_arr = np.convolve(np.pad(np.array(dxs), 3, mode="edge"), np.ones(7) / 7.0, mode="valid")
    dy_arr = np.convolve(np.pad(np.array(dys), 3, mode="edge"), np.ones(7) / 7.0, mode="valid")
    raw_max_dx = float(np.max(np.abs(dx_arr)))
    raw_max_dy = float(np.max(np.abs(dy_arr)))
    if raw_max_dx > 24.0 or raw_max_dy > 16.0:
        raise RuntimeError(f"Unexpected large camera motion: dx={raw_max_dx:.1f}, dy={raw_max_dy:.1f}")

    # Subtle 1.015x center zoom hides outer <= 12px shift cleanly with zero black edge seam
    zoom = 1.016
    cx, cy = OUT_W * 0.5, OUT_H * 0.5
    stabilized: list[np.ndarray] = []
    for fr, dx, dy in zip(frames, dx_arr, dy_arr):
        # Shift image by (-dx, -dy) then zoom slightly around center
        m = np.array([
            [zoom, 0.0, cx * (1.0 - zoom) - dx * zoom],
            [0.0, zoom, cy * (1.0 - zoom) - dy * zoom],
        ], dtype=np.float32)
        warped = cv2.warpAffine(fr, m, (OUT_W, OUT_H), flags=cv2.INTER_LINEAR, borderMode=cv2.BORDER_CONSTANT, borderValue=(0, 0, 0))
        stabilized.append(warped)

    # Verify residual drift after stabilization
    g_ref = cv2.cvtColor(stabilized[0], cv2.COLOR_BGR2GRAY)
    t_ref = g_ref[740:900, 620:1300]
    res_max_dx = 0
    res_max_dy = 0
    for idx in range(0, len(stabilized), 30):
        g = cv2.cvtColor(stabilized[idx], cv2.COLOR_BGR2GRAY)
        res = cv2.matchTemplate(g[700:940, 580:1340], t_ref, cv2.TM_CCOEFF_NORMED)
        _, _, _, ml = cv2.minMaxLoc(res)
        res_max_dx = max(res_max_dx, abs((580 + ml[0]) - 620))
        res_max_dy = max(res_max_dy, abs((700 + ml[1]) - 740))

    print(
        f"[STABILIZE] raw_max=({raw_max_dx:.1f}px, {raw_max_dy:.1f}px, corr={min_corr:.3f}) -> "
        f"residual_max=({res_max_dx}px, {res_max_dy}px)"
    )
    if res_max_dx > MAX_DRIFT_PX_1080P or res_max_dy > MAX_DRIFT_PX_1080P:
        raise RuntimeError(f"Residual drift too large after stabilization: ({res_max_dx}, {res_max_dy})")
    return stabilized


def _build_cyclic_loop(frames: list[np.ndarray], k: int) -> list[np.ndarray]:
    if len(frames) <= 2 * k:
        raise ValueError("Window shorter than 2 * crossfade frames")
    alphas = [float(0.5 - 0.5 * np.cos(np.pi * (i + 1) / (k + 1))) for i in range(k)]

    out: list[np.ndarray] = []
    # Main continuous body [k .. N-k) with full arm gesture untouched
    out.extend(frames[k:-k])
    # Smooth cosine tail->head overlap blending frames[-k:] into frames[:k]
    for i, a in enumerate(alphas):
        blended = cv2.addWeighted(frames[-k + i], 1.0 - a, frames[i], a, 0.0)
        out.append(blended)

    print(f"[LOOP] Total seamless frames={len(out)} ({len(out)/TARGET_FPS:.2f}s @ {TARGET_FPS:.0f}fps)")
    return out


def _write_graded_mp4(ffmpeg_bin: str, frames: list[np.ndarray], out_mp4: Path, fps: float) -> None:
    with tempfile.TemporaryDirectory(prefix="icarus_alt_raw_") as tmp:
        raw_mp4 = Path(tmp) / "raw_1080p.mp4"
        fourcc = cv2.VideoWriter_fourcc(*"mp4v")
        vw = cv2.VideoWriter(str(raw_mp4), fourcc, fps, (OUT_W, OUT_H))
        if not vw.isOpened():
            raise RuntimeError("Failed to open OpenCV VideoWriter")
        for fr in frames:
            vw.write(fr)
        vw.release()

        # Crisp vanilla Cyberspace contrast & clean black border preservation, no audio
        vf = ",".join([
            f"fps={int(round(fps))}",
            "eq=contrast=1.06:brightness=-0.01:saturation=1.04",
            "vignette=PI/6.0:mode=forward",
            "format=yuv420p",
        ])
        cmd = [
            ffmpeg_bin,
            "-y",
            "-loglevel",
            "error",
            "-i",
            str(raw_mp4),
            "-vf",
            vf,
            "-an",
            "-c:v",
            "libx264",
            "-preset",
            "slow",
            "-crf",
            "12",
            "-movflags",
            "+faststart",
            str(out_mp4),
        ]
        subprocess.run(cmd, check=True)


def _encode_bk2_1080p(radvideo_bin: Path, prepared_mp4: Path, output_bk2: Path, max_mb: float = 40.0) -> str:
    if output_bk2.exists():
        output_bk2.unlink()
    cmd = [
        str(radvideo_bin),
        "binkc",
        str(prepared_mp4),
        str(output_bk2),
        "/D1600000",  # Cap ~1.6 MB/s -> ~23 MB for 14.6s crisp 1080p Cyberspace video
        "/O",
        "/#",
    ]
    res = subprocess.run(cmd, capture_output=True, text=True, timeout=300, check=False)
    if res.returncode != 0 or not output_bk2.is_file() or output_bk2.stat().st_size < 64:
        raise RuntimeError(
            f"RAD Video Tools encode failed (rc={res.returncode}). Output exists={output_bk2.is_file()}.\n"
            f"stdout={res.stdout}\nstderr={res.stderr}"
        )
    hdr = bk2_pipe.patch_redengine_bk2(output_bk2)
    size_mb = output_bk2.stat().st_size / (1024.0 * 1024.0)
    if hdr != "4b42326a":
        raise RuntimeError(f"Unexpected BK2 patched magic header: {hdr} (expected 4b42326a)")
    if size_mb > max_mb:
        raise RuntimeError(f"BK2 size {size_mb:.2f} MB exceeded cap {max_mb:.2f} MB")
    return hdr


def _export_qa_sheet(mp4_path: Path, qa_path: Path) -> None:
    cap = cv2.VideoCapture(str(mp4_path))
    n = int(cap.get(cv2.CAP_PROP_FRAME_COUNT))
    pcts = [0.00, 0.20, 0.40, 0.60, 0.80, 0.99]
    tw, th = 640, 360
    sheet = Image.new("RGB", (3 * tw, 2 * th), (0, 0, 0))
    for idx, pct in enumerate(pcts):
        fi = min(n - 1, max(0, int(round(pct * (n - 1)))))
        cap.set(cv2.CAP_PROP_POS_FRAMES, fi)
        ok, bgr = cap.read()
        if not ok:
            continue
        rgb = cv2.cvtColor(cv2.resize(bgr, (tw, th), interpolation=cv2.INTER_AREA), cv2.COLOR_BGR2RGB)
        im = Image.fromarray(rgb)
        d = ImageDraw.Draw(im)
        d.rectangle([0, 0, 210, 26], fill=(0, 0, 0))
        d.text((8, 6), f"{int(round(pct*100)):02d}% f={fi}/{n} ({fi/30.0:.2f}s)", fill=(255, 80, 120))
        sheet.paste(im, ((idx % 3) * tw, (idx // 3) * th))
    cap.release()
    qa_path.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(qa_path, quality=90)
    print(f"[QA] Saved 6-frame contact sheet -> {qa_path}")


def main() -> None:
    if not SRC_VIDEO.is_file():
        raise FileNotFoundError(f"Source 4K Bandicam capture not found: {SRC_VIDEO}")
    ffmpeg_bin = bk2_pipe.find_ffmpeg()
    radvideo_bin = bk2_pipe.find_radvideo(None)
    if radvideo_bin is None:
        raise FileNotFoundError("radvideo64.exe not found")

    cap = cv2.VideoCapture(str(SRC_VIDEO))
    fps = cap.get(cv2.CAP_PROP_FPS)
    src_w = int(cap.get(cv2.CAP_PROP_FRAME_WIDTH))
    src_h = int(cap.get(cv2.CAP_PROP_FRAME_HEIGHT))
    print(f"[SRC] {SRC_VIDEO.name}: {src_w}x{src_h} @ {fps:.2f}fps")

    frames = _extract_and_verify_window(cap, CLEAN_RANGE[0], CLEAN_RANGE[1], "ALT_MAIN")
    cap.release()

    frames = _stabilize_and_verify_drift(frames)
    loop_frames = _build_cyclic_loop(frames, CROSSFADE_FRAMES)

    MOVIES_DIR.mkdir(parents=True, exist_ok=True)
    QA_SHEET.parent.mkdir(parents=True, exist_ok=True)
    prepared_mp4 = QA_SHEET.parent / "icarus_alt_limbo_prepared.mp4"

    _write_graded_mp4(ffmpeg_bin, loop_frames, prepared_mp4, TARGET_FPS)
    _export_qa_sheet(prepared_mp4, QA_SHEET)

    hdr = _encode_bk2_1080p(radvideo_bin, prepared_mp4, OUT_BK2)
    size_mb = OUT_BK2.stat().st_size / (1024.0 * 1024.0)
    print(f"[BK2 DONE] {OUT_BK2} ({OUT_BK2.stat().st_size} B = {size_mb:.2f} MB, magic={hdr})")


if __name__ == "__main__":
    main()
