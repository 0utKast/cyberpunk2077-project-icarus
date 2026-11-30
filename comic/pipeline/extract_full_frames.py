"""Fine-grained scene scanner and 4K PNG extractor for Project Icarus full comic.

Uses ffmpeg / PyAV-free subprocess calls directly against the 4K Bandicam
capture to generate fine 4-second contact sheets for dense action segments
and batch-extract raw 4K PNG frames on demand from a JSON storyboard or list.
"""

from __future__ import annotations

import argparse
import json
import math
import subprocess
import tempfile
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

DEFAULT_VIDEO = r"C:\Users\educa\Documents\Bandicam\Cyberpunk2077 2026-11-29 16-43-29-015.mp4"
OUT_DIR = Path(__file__).resolve().parent


def _fmt_ts(sec: float) -> str:
    m, s = divmod(int(round(sec)), 60)
    h, m = divmod(m, 60)
    if h:
        return f"{h:02d}:{m:02d}:{s:02d}"
    return f"{m:02d}:{s:02d}"


def extract_frame_4k(video: str, sec: float, out_png: Path) -> None:
    out_png.parent.mkdir(parents=True, exist_ok=True)
    cmd = [
        "ffmpeg", "-y", "-hide_banner", "-loglevel", "error",
        "-ss", f"{sec:.3f}", "-i", video,
        "-frames:v", "1", "-q:v", "1",
        str(out_png),
    ]
    subprocess.run(cmd, check=True)


def build_fine_sheet(
    video: str,
    ranges: list[tuple[float, float, str]],
    step_s: float,
    out_jpg: Path,
    cols: int = 5,
    thumb_w: int = 440,
) -> None:
    thumb_h = int(round(thumb_w * 9 / 16))
    items: list[tuple[float, str, Path]] = []
    with tempfile.TemporaryDirectory() as tmp:
        tmp_dir = Path(tmp)
        idx = 0
        for start_s, end_s, label in ranges:
            t = start_s
            while t <= end_s + 0.01:
                idx += 1
                p = tmp_dir / f"f_{idx:04d}.jpg"
                cmd = [
                    "ffmpeg", "-y", "-hide_banner", "-loglevel", "error",
                    "-ss", f"{t:.2f}", "-i", video,
                    "-frames:v", "1", "-vf", f"scale={thumb_w}:{thumb_h}",
                    "-q:v", "4", str(p),
                ]
                subprocess.run(cmd, check=True)
                items.append((t, label, p))
                t += step_s

        rows = math.ceil(len(items) / cols)
        pad = 10
        header_h = 26
        sheet_w = pad + cols * (thumb_w + pad)
        sheet_h = pad + rows * (thumb_h + header_h + pad)
        canvas = Image.new("RGB", (sheet_w, sheet_h), (18, 20, 26))
        draw = ImageDraw.Draw(canvas)
        try:
            font = ImageFont.truetype(r"C:\Windows\Fonts\consolab.ttf", 18)
        except Exception:
            font = ImageFont.load_default()

        for i, (sec, label, p) in enumerate(items):
            r, c = divmod(i, cols)
            x = pad + c * (thumb_w + pad)
            y = pad + r * (thumb_h + header_h + pad)
            with Image.open(p) as im:
                canvas.paste(im.convert("RGB"), (x, y + header_h))
            tag = f"[{sec:6.1f}s | {_fmt_ts(sec)}] {label}"
            draw.rectangle([x, y, x + thumb_w, y + header_h], fill=(28, 32, 42))
            draw.text((x + 6, y + 4), tag, fill=(240, 232, 160), font=font)

        out_jpg.parent.mkdir(parents=True, exist_ok=True)
        canvas.save(out_jpg, quality=90)
        print(f"[fine-sheet] {out_jpg.name}: {len(items)} thumbs ({sheet_w}x{sheet_h})")


def extract_from_storyboard(video: str, storyboard_path: Path, raw_dir: Path) -> None:
    data = json.loads(storyboard_path.read_text(encoding="utf-8"))
    raw_dir.mkdir(parents=True, exist_ok=True)
    frames_seen: dict[str, float] = {}
    for page in data.get("pages", []):
        for panel in page.get("panels", []):
            fid = panel["frame_id"]
            ts = float(panel["ts"])
            if fid in frames_seen and abs(frames_seen[fid] - ts) > 0.05:
                raise ValueError(f"Frame ID '{fid}' has conflicting timestamps: {frames_seen[fid]} vs {ts}")
            frames_seen[fid] = ts
    # Optional extra frames listed in data["extra_frames"]
    for ef in data.get("extra_frames", []):
        fid = ef["frame_id"]
        ts = float(ef["ts"])
        frames_seen[fid] = ts

    extracted = 0
    skipped = 0
    for fid, ts in sorted(frames_seen.items()):
        out_png = raw_dir / f"{fid}.png"
        if out_png.exists() and out_png.stat().st_size > 100_000:
            skipped += 1
            continue
        extract_frame_4k(video, ts, out_png)
        extracted += 1
        if extracted % 15 == 0:
            print(f"[extract] extracted {extracted} new 4K PNGs...")
    print(f"[extract] Done. total={len(frames_seen)}, extracted={extracted}, skipped={skipped} -> {raw_dir}")


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--video", default=DEFAULT_VIDEO)
    ap.add_argument("--mode", choices=["fine-scan", "storyboard"], required=True)
    ap.add_argument("--storyboard", type=Path, default=OUT_DIR / "comic_storyboard.json")
    ap.add_argument("--raw-dir", type=Path, default=OUT_DIR / "raw_frames")
    ap.add_argument("--step", type=float, default=4.0)
    args = ap.parse_args()

    if args.mode == "fine-scan":
        build_fine_sheet(
            args.video,
            ranges=[
                (915.0, 1065.0, "Archive"),
                (1980.0, 2145.0, "Tower"),
            ],
            step_s=args.step,
            out_jpg=OUT_DIR / "fine_sheet_combat_archive.jpg",
        )
        build_fine_sheet(
            args.video,
            ranges=[
                (2475.0, 2615.0, "Marquess"),
                (2775.0, 2990.0, "DuskFlight"),
            ],
            step_s=args.step,
            out_jpg=OUT_DIR / "fine_sheet_flights_marquess.jpg",
        )
    else:
        extract_from_storyboard(args.video, args.storyboard, args.raw_dir)


if __name__ == "__main__":
    main()
