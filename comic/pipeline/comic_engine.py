"""Comic layout, SVG balloon, Playwright PDF & CBZ compiler for Project Icarus.

Supports 14 non-repetitive page layouts, multilingual ES/EN storyboards,
diagonal clipped action panels, custom speaker balloon styles (speech,
holo, blackwall, whisper, sfx, caption), chapter headers, cover/dossier/back-cover
chrome, strict pre-render validation (--check-only), and 10-page QA contact sheets.
"""

from __future__ import annotations

import argparse
import base64
import html
import json
import math
import subprocess
import sys
import tempfile
import zipfile
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

PAGE_W_PX = 794
PAGE_H_PX = 1191
COMIC_DIR = Path(__file__).resolve().parent

CHROME_CANDIDATES = [
    Path(r"C:\Program Files\Google\Chrome\Application\chrome.exe"),
    Path(r"C:\Program Files (x86)\Google\Chrome\Application\chrome.exe"),
    Path(r"C:\Program Files\Microsoft\Edge\Application\msedge.exe"),
    Path(r"C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe"),
]

FONTS = {
    "Bangers": r"C:\Windows\Fonts\Bangers-Regular.ttf",
    "BebasNeue": r"C:\Windows\Fonts\BebasNeue-Regular.ttf",
    "Bahnschrift": r"C:\Windows\Fonts\bahnschrift.ttf",
    "AgencyBold": r"C:\Windows\Fonts\AGENCYB.TTF",
    "ConsolasBold": r"C:\Windows\Fonts\consolab.ttf",
}

# Each slot: {"x": int, "y": int, "w": int, "h": int, optional "poly": [(px, py), ...] in page px}
LAYOUTS: dict[str, list[dict]] = {
    "cover_full_bleed": [
        {"x": 0, "y": 0, "w": 794, "h": 1191, "bleed": True},
    ],
    "dossier_cast": [
        {"x": 28, "y": 146, "w": 362, "h": 395},
        {"x": 404, "y": 146, "w": 362, "h": 395},
        {"x": 28, "y": 555, "w": 362, "h": 395},
        {"x": 404, "y": 555, "w": 362, "h": 395},
        {"x": 28, "y": 964, "w": 738, "h": 199},
    ],
    "chapter_opener_3": [
        {"x": 28, "y": 28, "w": 738, "h": 595},
        {"x": 28, "y": 635, "w": 363, "h": 528},
        {"x": 403, "y": 635, "w": 363, "h": 528},
    ],
    "splash_full": [
        {"x": 0, "y": 0, "w": 794, "h": 1191, "bleed": True},
    ],
    "cinema_widescreen_3": [
        {"x": 28, "y": 28, "w": 738, "h": 370},
        {"x": 28, "y": 410, "w": 738, "h": 371},
        {"x": 28, "y": 793, "w": 738, "h": 370},
    ],
    "asymmetric_4_hero_left": [
        {"x": 28, "y": 28, "w": 440, "h": 735},
        {"x": 480, "y": 28, "w": 286, "h": 361},
        {"x": 480, "y": 401, "w": 286, "h": 362},
        {"x": 28, "y": 775, "w": 738, "h": 388},
    ],
    "asymmetric_4_hero_right": [
        {"x": 28, "y": 28, "w": 738, "h": 375},
        {"x": 28, "y": 415, "w": 290, "h": 368},
        {"x": 28, "y": 795, "w": 290, "h": 368},
        {"x": 330, "y": 415, "w": 436, "h": 748},
    ],
    "grid_4_classic": [
        {"x": 28, "y": 28, "w": 390, "h": 580},
        {"x": 430, "y": 28, "w": 336, "h": 580},
        {"x": 28, "y": 620, "w": 336, "h": 543},
        {"x": 376, "y": 620, "w": 390, "h": 543},
    ],
    "action_diagonal_4": [
        {
            "x": 28, "y": 28, "w": 738, "h": 355,
            "poly": [(28, 28), (766, 28), (766, 348), (28, 383)],
        },
        {
            "x": 28, "y": 376, "w": 397, "h": 404,
            "poly": [(28, 395), (425, 376), (345, 765), (28, 780)],
        },
        {
            "x": 359, "y": 360, "w": 407, "h": 404,
            "poly": [(439, 375), (766, 360), (766, 745), (359, 764)],
        },
        {
            "x": 28, "y": 757, "w": 738, "h": 406,
            "poly": [(28, 792), (766, 757), (766, 1163), (28, 1163)],
        },
    ],
    "dialogue_5_top_wide": [
        {"x": 28, "y": 28, "w": 738, "h": 370},
        {"x": 28, "y": 410, "w": 410, "h": 371},
        {"x": 450, "y": 410, "w": 316, "h": 371},
        {"x": 28, "y": 793, "w": 316, "h": 370},
        {"x": 356, "y": 793, "w": 410, "h": 370},
    ],
    "dialogue_5_mid_wide": [
        {"x": 28, "y": 28, "w": 363, "h": 370},
        {"x": 403, "y": 28, "w": 363, "h": 370},
        {"x": 28, "y": 410, "w": 738, "h": 371},
        {"x": 28, "y": 793, "w": 420, "h": 370},
        {"x": 460, "y": 793, "w": 306, "h": 370},
    ],
    "dialogue_5_bot_wide": [
        {"x": 28, "y": 28, "w": 420, "h": 360},
        {"x": 460, "y": 28, "w": 306, "h": 360},
        {"x": 28, "y": 400, "w": 330, "h": 360},
        {"x": 370, "y": 400, "w": 396, "h": 360},
        {"x": 28, "y": 772, "w": 738, "h": 391},
    ],
    "rapid_6_grid": [
        {"x": 28, "y": 28, "w": 390, "h": 370},
        {"x": 430, "y": 28, "w": 336, "h": 370},
        {"x": 28, "y": 410, "w": 316, "h": 371},
        {"x": 356, "y": 410, "w": 410, "h": 371},
        {"x": 28, "y": 793, "w": 363, "h": 370},
        {"x": 403, "y": 793, "w": 363, "h": 370},
    ],
    "back_cover": [
        {"x": 0, "y": 0, "w": 794, "h": 1191, "bleed": True},
    ],
}

SPEAKER_BADGE_COLORS = {
    "V": ("#fcee0a", "#0d0f14"),
    "SALGADO": ("#ff8b2c", "#0d0f14"),
    "INES": ("#ff4fd8", "#ffffff"),
    "INÉS": ("#ff4fd8", "#ffffff"),
    "DANTE": ("#4ce8ff", "#0d0f14"),
    "VERA": ("#ff3b5c", "#ffffff"),
    "ALT": ("#e61938", "#ffffff"),
    "MORALES": ("#ff5b3b", "#ffffff"),
    "RADIO": ("#63f5b5", "#0d0f14"),
    "SYS": ("#9eb3c9", "#0d0f14"),
}


def validate_storyboard(storyboard: dict) -> list[str]:
    errors: list[str] = []
    pages = storyboard.get("pages", [])
    if not pages:
        errors.append("Storyboard has no 'pages'.")
        return errors

    prev_layout = None
    seen_page_ids: set[str] = set()
    used_layouts: set[str] = set()
    total_panels = 0

    for idx, p in enumerate(pages, start=1):
        pid = p.get("id", f"<idx {idx}>")
        if pid in seen_page_ids:
            errors.append(f"Duplicate page id: {pid}")
        seen_page_ids.add(pid)

        layout = p.get("layout")
        if layout not in LAYOUTS:
            errors.append(f"{pid}: unknown layout '{layout}'")
            continue
        used_layouts.add(layout)

        if layout == prev_layout:
            errors.append(f"{pid}: repeats consecutive layout '{layout}'")
        prev_layout = layout

        slots = LAYOUTS[layout]
        panels = p.get("panels", [])
        if len(panels) != len(slots):
            errors.append(f"{pid}: layout '{layout}' expects {len(slots)} panels, got {len(panels)}")
            continue

        for j, panel in enumerate(panels):
            total_panels += 1
            for req_key in ("frame_id", "ts", "crop", "prompt_b"):
                if req_key not in panel:
                    errors.append(f"{pid} panel {j}: missing '{req_key}'")
            crop = panel.get("crop", [])
            if not (isinstance(crop, list) and len(crop) == 4):
                errors.append(f"{pid} panel {j}: invalid crop {crop}")
            elif not (0.0 <= crop[0] < crop[2] <= 1.0 and 0.0 <= crop[1] < crop[3] <= 1.0):
                errors.append(f"{pid} panel {j}: out-of-range crop {crop}")

            for k, b in enumerate(panel.get("balloons", [])):
                btype = b.get("type", "speech")
                if btype not in ("speech", "holo", "blackwall", "caption", "narration", "sfx", "whisper"):
                    errors.append(f"{pid} p{j} b{k}: unknown balloon type '{btype}'")
                for lang in ("es", "en"):
                    if not b.get("text", {}).get(lang):
                        errors.append(f"{pid} p{j} b{k}: missing '{lang}' text")
                pos = b.get("pos", [])
                if not (isinstance(pos, list) and len(pos) == 2):
                    errors.append(f"{pid} p{j} b{k}: invalid pos {pos}")
                else:
                    bx, by = float(pos[0]), float(pos[1])
                    if bx < 0.0 or bx > 0.96 or by < 0.0 or by > 0.96:
                        errors.append(f"{pid} p{j} b{k}: pos out of safe 0..0.96 bounds: {pos}")

    print(
        f"[validate] pages={len(pages)}, panels={total_panels}, "
        f"unique_layouts={len(used_layouts)}/{len(LAYOUTS)}, errors={len(errors)}"
    )
    return errors


def _font_css() -> str:
    rules = []
    for fam, fpath in FONTS.items():
        if Path(fpath).exists():
            uri = Path(fpath).as_uri()
            rules.append(f"@font-face {{ font-family: '{fam}'; src: url('{uri}'); }}")
    return "\n".join(rules)


def _img_src(path: Path, embed_b64: bool) -> str:
    if not embed_b64:
        return path.resolve().as_uri()
    raw = path.read_bytes()
    ext = path.suffix.lower().lstrip(".")
    mime = "jpeg" if ext in ("jpg", "jpeg") else "png"
    b64 = base64.b64encode(raw).decode("ascii")
    return f"data:image/{mime};base64,{b64}"


def _tail_svg(btype: str, tail: list[float] | None, bx_px: float, by_px: float, bw_px: float, bh_px: float) -> str:
    if not tail or btype in ("caption", "narration", "sfx"):
        return ""
    # tail = [anchor_x_frac_of_balloon, anchor_y_frac_of_balloon, tip_dx_px, tip_dy_px]
    # or [dx_tip_frac, dy_tip_frac] in panel space? Let's support [tx, ty] as panel-norm target point!
    # Wait: passing tip as [panel_tx_norm, panel_ty_norm] is intuitive! Wait—even simpler:
    # tail can be [tip_px_x, tip_px_y] in panel-normalized coordinates [0..1, 0..1]!
    # Let's require tail = [tip_norm_x, tip_norm_y] in panel space; we compute SVG inside panel!
    return ""


def _render_balloon_and_tail_html(
    b: dict,
    lang: str,
    pw: int,
    ph: int,
    slot_x: int,
    slot_y: int,
) -> str:
    btype = b.get("type", "speech")
    text = html.escape(b["text"][lang]).replace("\n", "<br>")
    speaker = b.get("speaker", "").strip()
    bx_n, by_n = float(b["pos"][0]), float(b["pos"][1])
    max_w_n = float(b.get("max_w", 0.56))
    font_px = int(b.get("font_px", 12))

    left_px = round(slot_x + bx_n * pw, 1)
    top_px = round(slot_y + by_n * ph, 1)
    max_w_px = round(max_w_n * pw, 1)
    est_w = min(max_w_px, max(110.0, len(b["text"][lang]) * 6.5))
    est_h = 46.0

    svg_tail_html = ""
    tail = b.get("tail")
    if tail and len(tail) == 2 and btype in ("speech", "holo", "blackwall", "whisper"):
        tx_px = round(slot_x + float(tail[0]) * pw, 1)
        ty_px = round(slot_y + float(tail[1]) * ph, 1)
        # Start tail near center-x / bottom or top of balloon box
        cx = left_px + est_w * 0.45
        cy = top_px + (22.0 if ty_px >= top_px else 6.0)
        dx, dy = tx_px - cx, ty_px - cy
        dist = max(1.0, math.hypot(dx, dy))
        ux, uy = -dy / dist, dx / dist
        base_half = 8.0
        p1x, p1y = round(cx + ux * base_half, 1), round(cy + uy * base_half, 1)
        p2x, p2y = round(cx - ux * base_half, 1), round(cy - uy * base_half, 1)
        if btype == "holo":
            fill, stroke = "#0c1d2b", "#28e3ff"
        elif btype == "blackwall":
            fill, stroke = "#1a0509", "#ff2244"
        elif btype == "whisper":
            fill, stroke = "#eff3f8", "#506078"
        else:
            fill, stroke = "#fffdf6", "#0b0c10"
        svg_tail_html = (
            f'<svg class="tail-svg" width="{PAGE_W_PX}" height="{PAGE_H_PX}" '
            f'viewBox="0 0 {PAGE_W_PX} {PAGE_H_PX}">'
            f'<polygon points="{p1x},{p1y} {tx_px},{ty_px} {p2x},{p2y}" '
            f'fill="{fill}" stroke="{stroke}" stroke-width="2.2" stroke-linejoin="round"/>'
            f'<line x1="{p1x}" y1="{p1y}" x2="{p2x}" y2="{p2y}" stroke="{fill}" stroke-width="3.2"/>'
            f'</svg>'
        )

    speaker_html = ""
    if speaker:
        bg, fg = SPEAKER_BADGE_COLORS.get(speaker.upper(), ("#fcee0a", "#0d0f14"))
        speaker_html = (
            f'<span class="spk-tag" style="background:{bg};color:{fg};">'
            f'{html.escape(speaker)}</span>'
        )

    cls = f"balloon b-{btype}"
    rot = b.get("rot", 0)
    rot_css = f"transform:rotate({rot}deg);" if rot else ""
    align_css = "text-align:center;" if btype in ("speech", "holo", "blackwall", "whisper", "sfx") else ""

    return (
        f'{svg_tail_html}'
        f'<div class="{cls}" style="left:{left_px}px;top:{top_px}px;max-width:{max_w_px}px;'
        f'font-size:{font_px}px;{rot_css}{align_css}">'
        f'{speaker_html}{text}</div>'
    )


def _render_cover_chrome(page: dict, lang: str) -> str:
    chrome = page.get("chrome", {})
    if not chrome:
        return ""
    kind = chrome.get("kind", "")
    if kind == "front_cover":
        series = html.escape(chrome["series"][lang])
        title = html.escape(chrome["title"][lang])
        subtitle = html.escape(chrome["subtitle"][lang])
        issue = html.escape(chrome["issue"][lang])
        tagline = html.escape(chrome["tagline"][lang])
        return f"""
        <div class="cover-top-grad"></div>
        <div class="cover-header">
          <div class="cover-issue">{issue}</div>
          <div class="cover-series">{series}</div>
          <div class="cover-title">{title}</div>
          <div class="cover-subtitle">{subtitle}</div>
        </div>
        <div class="cover-bottom-grad"></div>
        <div class="cover-footer">
          <div class="cover-tagline">{tagline}</div>
          <div class="cover-badge">CP2077 ARCHIVE EDITION &bull; 2077 NIGHT CITY</div>
        </div>
        """
    if kind == "dossier_header":
        heading = html.escape(chrome["heading"][lang])
        sub = html.escape(chrome["subheading"][lang])
        labels = chrome.get("card_labels", [])
        cards_html = ""
        slots = LAYOUTS["dossier_cast"]
        for i, lbl in enumerate(labels[:4]):
            s = slots[i]
            name = html.escape(lbl["name"])
            role = html.escape(lbl["role"][lang])
            cards_html += (
                f'<div class="dossier-label" style="left:{s["x"]+8}px;top:{s["y"]+s["h"]-46}px;width:{s["w"]-16}px;">'
                f'<div class="dl-name">{name}</div>'
                f'<div class="dl-role">{role}</div></div>'
            )
        return f"""
        <div class="dossier-banner">
          <div class="db-kicker">NIGHT CITY DATA-FILE // ICARUS-2022</div>
          <div class="db-title">{heading}</div>
          <div class="db-sub">{sub}</div>
        </div>
        {cards_html}
        """
    if kind == "act_opener":
        act_num = html.escape(chrome["act"][lang])
        act_title = html.escape(chrome["title"][lang])
        act_loc = html.escape(chrome["location"][lang])
        return f"""
        <div class="act-banner">
          <div class="act-kicker">{act_num} &bull; {act_loc}</div>
          <div class="act-title">{act_title}</div>
        </div>
        """
    if kind == "back_cover":
        title = html.escape(chrome["title"][lang])
        blurb = html.escape(chrome["blurb"][lang]).replace("\n", "<br>")
        credits = html.escape(chrome["credits"][lang]).replace("\n", "<br>")
        return f"""
        <div class="back-scrim"></div>
        <div class="back-card">
          <div class="back-kicker">PROJECT ICARUS &bull; NIGHT CITY CHRONICLES</div>
          <div class="back-title">{title}</div>
          <div class="back-blurb">{blurb}</div>
          <div class="back-credits">{credits}</div>
          <div class="back-barcode">
            <span>OPEN MODDING ARCHIVE</span>
            <span>ISSUE #01 &bull; 38 PAGES</span>
          </div>
        </div>
        """
    return ""


def render_page_html(page: dict, lang: str, panels_dir: Path, embed_b64: bool) -> str:
    layout_name = page["layout"]
    slots = LAYOUTS[layout_name]
    is_bleed_page = any(s.get("bleed") for s in slots)
    bg_class = "page-dark" if (is_bleed_page or page.get("dark_paper")) else "page-paper"

    layers = []
    for idx, (slot, panel) in enumerate(zip(slots, page["panels"])):
        img_path = panels_dir / f"{page['id']}_p{idx}.jpg"
        if not img_path.exists():
            raise FileNotFoundError(f"Missing rendered panel: {img_path}")
        src = _img_src(img_path, embed_b64)
        sx, sy, sw, sh = slot["x"], slot["y"], slot["w"], slot["h"]

        if "poly" in slot:
            pts_pct = ", ".join(
                f"{((px - sx) / sw) * 100:.2f}% {((py - sy) / sh) * 100:.2f}%"
                for px, py in slot["poly"]
            )
            pts_svg = " ".join(f"{px - sx},{py - sy}" for px, py in slot["poly"])
            layers.append(
                f'<div class="panel-poly-wrap" style="left:{sx}px;top:{sy}px;width:{sw}px;height:{sh}px;">'
                f'<img src="{src}" style="clip-path:polygon({pts_pct});width:100%;height:100%;object-fit:cover;display:block;"/>'
                f'<svg class="poly-border" width="{sw}" height="{sh}" viewBox="0 0 {sw} {sh}">'
                f'<polygon points="{pts_svg}" fill="none" stroke="#090a0f" stroke-width="3.5" stroke-linejoin="miter"/></svg>'
                f'</div>'
            )
        else:
            border_cls = "panel-bleed" if slot.get("bleed") else "panel-frame"
            layers.append(
                f'<div class="{border_cls}" style="left:{sx}px;top:{sy}px;width:{sw}px;height:{sh}px;">'
                f'<img src="{src}" style="width:100%;height:100%;object-fit:cover;display:block;"/>'
                f'</div>'
            )

        for b in panel.get("balloons", []):
            layers.append(_render_balloon_and_tail_html(b, lang, sw, sh, sx, sy))

    chrome_html = _render_cover_chrome(page, lang)
    pnum = page.get("page_num")
    footer_html = ""
    if pnum and not page.get("hide_page_num"):
        chapter_tag = html.escape(page.get("running_head", {}).get(lang, "PROJECT ICARUS"))
        footer_html = (
            f'<div class="page-footer">'
            f'<span>{chapter_tag}</span>'
            f'<span class="pf-num">{pnum:02d}</span>'
            f'</div>'
        )

    return f'<section class="comic-page {bg_class}">\n{"".join(layers)}\n{chrome_html}\n{footer_html}\n</section>'


def full_css() -> str:
    return f"""
{_font_css()}
@page {{
  size: {PAGE_W_PX}px {PAGE_H_PX}px;
  margin: 0;
}}
* {{ box-sizing: border-box; margin: 0; padding: 0; }}
body {{
  background: #0d0e12;
  font-family: 'Bahnschrift', 'Segoe UI', sans-serif;
  -webkit-print-color-adjust: exact;
  print-color-adjust: exact;
}}
.comic-page {{
  position: relative;
  width: {PAGE_W_PX}px;
  height: {PAGE_H_PX}px;
  overflow: hidden;
  page-break-after: always;
  break-after: page;
}}
.comic-page:last-child {{ page-break-after: auto; break-after: auto; }}
.page-paper {{ background: #f6f4ec; }}
.page-dark {{ background: #0c0e14; }}
.panel-frame {{
  position: absolute;
  border: 3px solid #090a0f;
  background: #101218;
  overflow: hidden;
  box-shadow: 2px 2px 0 rgba(0,0,0,0.22);
}}
.panel-bleed {{
  position: absolute;
  border: none;
  background: #090a0f;
  overflow: hidden;
}}
.panel-poly-wrap {{
  position: absolute;
  overflow: visible;
}}
.poly-border {{
  position: absolute;
  left: 0; top: 0;
  pointer-events: none;
  z-index: 4;
}}
.tail-svg {{
  position: absolute;
  left: 0; top: 0;
  pointer-events: none;
  z-index: 15;
}}
.balloon {{
  position: absolute;
  z-index: 16;
  line-height: 1.24;
  letter-spacing: 0.1px;
  word-wrap: break-word;
}}
.b-speech {{
  background: #fffdf6;
  color: #0b0c10;
  border: 2.2px solid #0b0c10;
  border-radius: 16px;
  padding: 6px 10px 7px;
  font-weight: 700;
  box-shadow: 2px 2px 0 rgba(9,10,15,0.85);
}}
.b-whisper {{
  background: #eef3fa;
  color: #192434;
  border: 2px dashed #506078;
  border-radius: 16px;
  padding: 6px 10px 7px;
  font-style: italic;
  font-weight: 600;
}}
.b-holo {{
  background: rgba(10, 27, 42, 0.94);
  color: #cbf7ff;
  border: 2px solid #28e3ff;
  border-radius: 7px;
  padding: 6px 9px 7px;
  font-family: 'ConsolasBold', 'Bahnschrift', monospace;
  font-weight: 700;
  box-shadow: 0 0 8px rgba(40,227,255,0.45), 2px 2px 0 #04101a;
}}
.b-blackwall {{
  background: rgba(24, 5, 10, 0.95);
  color: #ffd9df;
  border: 2px solid #ff2244;
  border-radius: 4px;
  padding: 6px 9px 7px;
  font-family: 'ConsolasBold', 'Bahnschrift', monospace;
  font-weight: 700;
  box-shadow: 0 0 10px rgba(255,34,68,0.55), 2px 2px 0 #090103;
}}
.b-caption, .b-narration {{
  background: #fced58;
  color: #0d0e12;
  border: 2px solid #0b0c10;
  border-radius: 2px;
  padding: 5px 8px 6px;
  font-family: 'Bahnschrift', sans-serif;
  font-weight: 700;
  box-shadow: 3px 3px 0 #0b0c10;
}}
.b-sfx {{
  background: transparent;
  color: #ffea3b;
  font-family: 'Bangers', 'BebasNeue', sans-serif;
  font-weight: 900;
  letter-spacing: 1.5px;
  text-shadow: -2px -2px 0 #090a0f, 2px -2px 0 #090a0f, -2px 2px 0 #090a0f, 2px 2px 0 #090a0f, 4px 4px 0 #e61938;
  padding: 0;
  border: none;
}}
.spk-tag {{
  display: inline-block;
  font-family: 'AgencyBold', 'BebasNeue', sans-serif;
  font-size: 9.5px;
  font-weight: 800;
  letter-spacing: 0.8px;
  padding: 1px 5px;
  border-radius: 3px;
  margin-right: 5px;
  vertical-align: middle;
  border: 1px solid rgba(0,0,0,0.45);
}}
.page-footer {{
  position: absolute;
  left: 28px; right: 28px; bottom: 5px;
  display: flex;
  justify-content: space-between;
  align-items: center;
  font-family: 'AgencyBold', 'Bahnschrift', sans-serif;
  font-size: 10px;
  letter-spacing: 1.2px;
  color: #3a404f;
  z-index: 20;
}}
.page-dark .page-footer {{ color: #9ea8bd; }}
.pf-num {{
  background: #0d0f14;
  color: #fcee0a;
  padding: 1px 7px;
  font-weight: 800;
  border-radius: 2px;
}}
/* Cover Chrome */
.cover-top-grad {{
  position: absolute; left: 0; top: 0; width: 100%; height: 340px;
  background: linear-gradient(180deg, rgba(6,8,14,0.90) 0%, rgba(6,8,14,0.62) 55%, rgba(6,8,14,0) 100%);
  z-index: 12;
}}
.cover-bottom-grad {{
  position: absolute; left: 0; bottom: 0; width: 100%; height: 220px;
  background: linear-gradient(0deg, rgba(6,8,14,0.92) 0%, rgba(6,8,14,0.58) 55%, rgba(6,8,14,0) 100%);
  z-index: 12;
}}
.cover-header {{
  position: absolute; left: 32px; right: 32px; top: 28px; z-index: 18;
}}
.cover-issue {{
  display: inline-block;
  background: #fcee0a; color: #090a0f;
  font-family: 'AgencyBold', sans-serif;
  font-size: 13px; font-weight: 900; letter-spacing: 1.5px;
  padding: 3px 10px; border: 2px solid #090a0f;
  margin-bottom: 10px;
}}
.cover-series {{
  font-family: 'AgencyBold', sans-serif;
  font-size: 18px; letter-spacing: 4px;
  color: #28e3ff; text-shadow: 0 2px 6px rgba(0,0,0,0.9);
}}
.cover-title {{
  font-family: 'Bangers', 'BebasNeue', sans-serif;
  font-size: 74px; line-height: 0.94; letter-spacing: 2px;
  color: #fcee0a;
  text-shadow: 4px 4px 0 #090a0f, -2px -2px 0 #090a0f, 0 0 22px rgba(252,238,10,0.35);
  margin-top: 2px;
}}
.cover-subtitle {{
  font-family: 'BebasNeue', 'AgencyBold', sans-serif;
  font-size: 26px; letter-spacing: 2.5px;
  color: #ffffff;
  text-shadow: 2px 2px 0 #090a0f;
  margin-top: 4px;
}}
.cover-footer {{
  position: absolute; left: 32px; right: 32px; bottom: 26px; z-index: 18;
}}
.cover-tagline {{
  font-family: 'Bahnschrift', sans-serif;
  font-size: 16px; font-weight: 700;
  color: #f4f6fc;
  background: rgba(9,11,17,0.82);
  border-left: 5px solid #e61938;
  padding: 8px 14px;
  margin-bottom: 10px;
}}
.cover-badge {{
  font-family: 'ConsolasBold', monospace;
  font-size: 11px; letter-spacing: 1.6px;
  color: #a9b4c9;
}}
/* Dossier Chrome */
.dossier-banner {{
  position: absolute; left: 28px; top: 28px; width: 738px; height: 106px;
  background: #0d1017; color: #f6f4ec;
  border: 3px solid #090a0f;
  border-left: 10px solid #fcee0a;
  padding: 12px 18px;
  z-index: 18;
}}
.db-kicker {{
  font-family: 'ConsolasBold', monospace; font-size: 11px;
  color: #28e3ff; letter-spacing: 1.8px;
}}
.db-title {{
  font-family: 'Bangers', 'BebasNeue', sans-serif;
  font-size: 40px; letter-spacing: 1.5px; color: #fcee0a; line-height: 1.05;
}}
.db-sub {{ font-size: 13px; color: #d6deec; font-weight: 600; }}
.dossier-label {{
  position: absolute; z-index: 18;
  background: rgba(11, 13, 19, 0.90);
  border: 1.5px solid #28e3ff;
  padding: 5px 8px;
  color: #f4f7fc;
}}
.dl-name {{
  font-family: 'BebasNeue', sans-serif;
  font-size: 17px; letter-spacing: 1px; color: #fcee0a; line-height: 1.0;
}}
.dl-role {{ font-size: 10.5px; color: #cde8ff; font-weight: 600; }}
/* Act Opener Banner */
.act-banner {{
  position: absolute; left: 42px; top: 42px; z-index: 18;
  background: rgba(10, 12, 18, 0.92);
  border: 2.5px solid #fcee0a;
  border-left: 9px solid #e61938;
  padding: 9px 16px;
  box-shadow: 4px 4px 0 #090a0f;
}}
.act-kicker {{
  font-family: 'ConsolasBold', monospace; font-size: 10.5px;
  color: #28e3ff; letter-spacing: 1.5px;
}}
.act-title {{
  font-family: 'Bangers', 'BebasNeue', sans-serif;
  font-size: 34px; letter-spacing: 1.2px; color: #fcee0a; line-height: 1.05;
}}
/* Back Cover Chrome */
.back-scrim {{
  position: absolute; inset: 0;
  background: linear-gradient(180deg, rgba(8,10,16,0.72) 0%, rgba(8,10,16,0.88) 55%, rgba(8,10,16,0.95) 100%);
  z-index: 12;
}}
.back-card {{
  position: absolute; left: 58px; right: 58px; top: 180px; bottom: 84px;
  z-index: 18;
  display: flex; flex-direction: column; justify-content: space-between;
  background: rgba(13, 16, 24, 0.86);
  border: 3px solid #fcee0a;
  padding: 36px 34px;
  box-shadow: 8px 8px 0 rgba(0,0,0,0.7);
}}
.back-kicker {{
  font-family: 'ConsolasBold', monospace; font-size: 12px;
  color: #28e3ff; letter-spacing: 2px; margin-bottom: 8px;
}}
.back-title {{
  font-family: 'Bangers', 'BebasNeue', sans-serif;
  font-size: 46px; color: #fcee0a; line-height: 1.05; margin-bottom: 18px;
}}
.back-blurb {{
  font-size: 15.5px; line-height: 1.52; color: #eef2fa;
  border-left: 4px solid #e61938; padding-left: 16px;
}}
.back-credits {{
  font-family: 'ConsolasBold', monospace;
  font-size: 11.5px; line-height: 1.5; color: #b7c3d8;
  border-top: 1px solid #303a50; padding-top: 16px;
}}
.back-barcode {{
  display: flex; justify-content: space-between;
  background: #fcee0a; color: #090a0f;
  font-family: 'AgencyBold', sans-serif; font-size: 12px; font-weight: 800;
  letter-spacing: 1.5px; padding: 6px 12px;
}}
"""


def find_browser_exe() -> str:
    for p in CHROME_CANDIDATES:
        if p.exists():
            return str(p)
    raise RuntimeError("No Chrome or Edge executable found for Playwright rendering.")


def _compile_language(storyboard: dict, lang: str, panels_dir: Path, out_dir: Path, prefix: str) -> None:
    from playwright.sync_api import sync_playwright
    import fitz

    out_dir.mkdir(parents=True, exist_ok=True)
    pages_dir = out_dir / f"pages_{lang}"
    pages_dir.mkdir(parents=True, exist_ok=True)
    pages = storyboard["pages"]

    exe = find_browser_exe()
    css = full_css()

    pdf_name = f"{prefix}_{lang.upper()}.pdf"
    cbz_name = f"{prefix}_{lang.upper()}.cbz"
    pdf_path = out_dir / pdf_name
    cbz_path = out_dir / cbz_name

    # Render standalone HTML preview file too (linked by URI so small & fast to inspect)
    all_sections = [render_page_html(p, lang, panels_dir, embed_b64=False) for p in pages]
    html_full = f"<!DOCTYPE html><html><head><meta charset='utf-8'><style>{css}</style></head><body>{''.join(all_sections)}</body></html>"
    (out_dir / f"{prefix}_{lang.upper()}.html").write_text(html_full, encoding="utf-8")

    # Use per-page Playwright rendering + PyMuPDF merge so memory stays tiny and reliable across 38 pages
    merged = fitz.open()
    page_pngs: list[Path] = []
    with tempfile.TemporaryDirectory() as tmp:
        tmp_dir = Path(tmp)
        with sync_playwright() as pw:
            browser = pw.chromium.launch(executable_path=exe, headless=True)
            context = browser.new_context(
                viewport={"width": PAGE_W_PX, "height": PAGE_H_PX},
                device_scale_factor=2.0,
            )
            tab = context.new_page()
            for idx, page_obj in enumerate(pages, start=1):
                sec_html = render_page_html(page_obj, lang, panels_dir, embed_b64=True)
                doc_html = (
                    f"<!DOCTYPE html><html><head><meta charset='utf-8'>"
                    f"<style>{css}</style></head><body>{sec_html}</body></html>"
                )
                tab.set_content(doc_html, wait_until="load")
                tab.evaluate("document.fonts.ready")
                png_out = pages_dir / f"{lang}_p{idx:02d}_{page_obj['id']}.png"
                tab.screenshot(path=str(png_out), type="png")
                page_pngs.append(png_out)

                single_pdf = tmp_dir / f"p{idx:02d}.pdf"
                tab.pdf(
                    path=str(single_pdf),
                    width=f"{PAGE_W_PX}px",
                    height=f"{PAGE_H_PX}px",
                    margin={"top": "0px", "right": "0px", "bottom": "0px", "left": "0px"},
                    print_background=True,
                )
                with fitz.open(single_pdf) as spdf:
                    merged.insert_pdf(spdf)
            browser.close()

    merged.save(str(pdf_path), deflate=True, garbage=3)
    merged.close()

    with zipfile.ZipFile(cbz_path, "w", compression=zipfile.ZIP_DEFLATED) as zf:
        for png in page_pngs:
            zf.write(png, arcname=png.name)

    # Build QA contact sheets (10 pages per sheet, 5 cols x 2 rows)
    build_qa_sheets(page_pngs, out_dir, lang)
    mb = pdf_path.stat().st_size / (1024 * 1024)
    print(f"[compile:{lang}] PDF={pdf_path.name} ({mb:.1f} MB), CBZ={cbz_path.name}, pages={len(page_pngs)}")


def build_qa_sheets(page_pngs: list[Path], out_dir: Path, lang: str, per_sheet: int = 10, cols: int = 5) -> None:
    thumb_w, thumb_h = 360, 540
    pad = 12
    hdr = 24
    try:
        font = ImageFont.truetype(r"C:\Windows\Fonts\consolab.ttf", 15)
    except Exception:
        font = ImageFont.load_default()

    total_sheets = math.ceil(len(page_pngs) / per_sheet)
    for s_idx in range(total_sheets):
        chunk = page_pngs[s_idx * per_sheet : (s_idx + 1) * per_sheet]
        rows = math.ceil(len(chunk) / cols)
        sw = pad + cols * (thumb_w + pad)
        sh = pad + rows * (thumb_h + hdr + pad)
        canvas = Image.new("RGB", (sw, sh), (18, 20, 26))
        draw = ImageDraw.Draw(canvas)
        for i, png in enumerate(chunk):
            r, c = divmod(i, cols)
            x = pad + c * (thumb_w + pad)
            y = pad + r * (thumb_h + hdr + pad)
            with Image.open(png) as im:
                thumb = im.convert("RGB").resize((thumb_w, thumb_h), Image.Resampling.LANCZOS)
                canvas.paste(thumb, (x, y + hdr))
            draw.rectangle([x, y, x + thumb_w, y + hdr], fill=(32, 36, 48))
            draw.text((x + 6, y + 4), png.stem, fill=(252, 238, 10), font=font)
        qa_path = out_dir / f"qa_{lang}_{s_idx+1:02d}.jpg"
        canvas.save(qa_path, quality=88)
        print(f"[qa:{lang}] wrote {qa_path.name}")


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--storyboard", type=Path, required=True)
    ap.add_argument("--panels-dir", type=Path, default=COMIC_DIR / "panels")
    ap.add_argument("--out-dir", type=Path, default=COMIC_DIR / "output")
    ap.add_argument("--lang", choices=["es", "en", "all"], default="all")
    ap.add_argument("--check-only", action="store_true")
    args = ap.parse_args()

    storyboard = json.loads(args.storyboard.read_text(encoding="utf-8"))
    errors = validate_storyboard(storyboard)
    if errors:
        for e in errors:
            print("ERROR:", e, file=sys.stderr)
        sys.exit(2)
    if args.check_only:
        print("[check-only] Storyboard validation PASSED.")
        return

    langs = ["es", "en"] if args.lang == "all" else [args.lang]
    prefixes = {"es": "Proyecto_Icaro_Comic_Completo", "en": "Project_Icarus_Full_Comic"}
    for lang in langs:
        _compile_language(storyboard, lang, args.panels_dir, args.out_dir, prefixes[lang])


if __name__ == "__main__":
    main()
