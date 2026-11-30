# -*- coding: utf-8 -*-
"""
export_novela_docs.py
=====================
Converts mods/project_icarus/docs/NOVELA_NARRADA_PROYECTO_ICARO.md into:
  1. NOVELA_NARRADA_PROYECTO_ICARO.pdf (editorial Typst A4 reader edition)
  2. NOVELA_NARRADA_PROYECTO_ICARO.txt (clean UTF-8 plain text reader edition)
Also writes intermediate .typ and 2 PNG sample pages to scratch/ for visual QA.
"""

from __future__ import annotations

import pathlib
import re
import textwrap
from dataclasses import dataclass
from typing import Any

import typst

MOD_ROOT = pathlib.Path(__file__).resolve().parent.parent
DOCS_DIR = MOD_ROOT / "docs"
MD_PATH = DOCS_DIR / "NOVELA_NARRADA_PROYECTO_ICARO.md"
PDF_PATH = DOCS_DIR / "NOVELA_NARRADA_PROYECTO_ICARO.pdf"
TXT_PATH = DOCS_DIR / "NOVELA_NARRADA_PROYECTO_ICARO.txt"

QA_DIR = pathlib.Path(
    r"C:\Users\educa\.gemini\antigravity\brain\003b1f1f-8077-4587-a482-66a044328373\scratch\novela_icaro_qa"
)
TYP_PATH = QA_DIR / "NOVELA_NARRADA_PROYECTO_ICARO.typ"


@dataclass
class Block:
    kind: str  # h1, h2, h3, h4, h5, hr, table, quote, bullet, ordered, choice, stage, para
    data: Any


def parse_inline(text: str) -> list[tuple[str, str]]:
    """Parses **bold** (allowing nested *italic* or `code`), *italic*, and `code` cleanly."""
    tokens: list[tuple[str, str]] = []
    i = 0
    n = len(text)
    buf: list[str] = []

    def flush() -> None:
        if buf:
            tokens.append(("text", "".join(buf)))
            buf.clear()

    while i < n:
        if text.startswith("**", i):
            close = text.find("**", i + 2)
            if close != -1 and close + 2 < n and text[close + 2] == "*":
                close += 1
            if close != -1:
                flush()
                inner = text[i + 2 : close]
                sub_pat = re.compile(r"(\*[^*]+\*|`[^`]+`)")
                pos = 0
                for m in sub_pat.finditer(inner):
                    if m.start() > pos:
                        tokens.append(("bold", inner[pos : m.start()]))
                    tok = m.group(0)
                    if tok.startswith("*"):
                        tokens.append(("bold_italic", tok[1:-1]))
                    else:
                        tokens.append(("bold_code", tok[1:-1]))
                    pos = m.end()
                if pos < len(inner):
                    tokens.append(("bold", inner[pos:]))
                i = close + 2
                continue
        if text[i] == "*":
            close = text.find("*", i + 1)
            if close != -1 and "\n" not in text[i:close]:
                flush()
                tokens.append(("italic", text[i + 1 : close]))
                i = close + 1
                continue
        if text[i] == "`":
            close = text.find("`", i + 1)
            if close != -1 and "\n" not in text[i:close]:
                flush()
                tokens.append(("code", text[i + 1 : close]))
                i = close + 1
                continue
        buf.append(text[i])
        i += 1
    flush()
    return tokens


def strip_md(text: str) -> str:
    """Strips Markdown emphasis/code delimiters cleanly for plain-text output."""
    return "".join(val for _kind, val in parse_inline(text))


def parse_markdown(md_text: str) -> list[Block]:
    lines = md_text.splitlines()
    blocks: list[Block] = []
    i = 0
    n = len(lines)

    while i < n:
        line = lines[i]
        stripped = line.strip()

        if not stripped:
            i += 1
            continue

        if stripped == "---":
            blocks.append(Block("hr", None))
            i += 1
            continue

        hm = re.match(r"^(#{1,5})\s+(.*)$", stripped)
        if hm:
            lvl = len(hm.group(1))
            blocks.append(Block(f"h{lvl}", hm.group(2).strip()))
            i += 1
            continue

        if (
            stripped.startswith("|")
            and i + 1 < n
            and lines[i + 1].strip().startswith("|")
            and "---" in lines[i + 1]
        ):
            tlines = []
            while i < n and lines[i].strip().startswith("|"):
                tlines.append(lines[i].strip())
                i += 1
            rows = []
            for r_idx, tl in enumerate(tlines):
                if r_idx == 1:
                    continue
                cells = [c.strip() for c in tl.strip("|").split("|")]
                rows.append(cells)
            if rows:
                blocks.append(Block("table", rows))
            continue

        if stripped.startswith(">"):
            qlines = []
            while i < n and lines[i].strip().startswith(">"):
                q = re.sub(r"^>\s?", "", lines[i].strip())
                if q:
                    qlines.append(q)
                i += 1
            blocks.append(Block("quote", qlines))
            continue

        cm = re.match(r"^-\s+\*\*\[(AZUL|AMARILLA)([^\]]*)\]\*\*(.*)$", stripped)
        if cm:
            color_tag = cm.group(1)
            title = f"[{color_tag}{cm.group(2)}]{cm.group(3)}"
            sub_lines = []
            i += 1
            while i < n:
                nxt = lines[i]
                nst = nxt.strip()
                if not nst:
                    i += 1
                    break
                if nst.startswith("- **[") or nst == "---" or nst.startswith("#"):
                    break
                if nst.startswith(">"):
                    sub_lines.append(("quote", re.sub(r"^>\s?", "", nst)))
                elif nst.startswith("*[") and nst.endswith("]*"):
                    sub_lines.append(("stage", nst[2:-2]))
                else:
                    sub_lines.append(("text", nst))
                i += 1
            blocks.append(Block("choice", {"color": color_tag, "title": title, "body": sub_lines}))
            continue

        if re.match(r"^-\s+", stripped):
            items = []
            while i < n and re.match(r"^-\s+", lines[i].strip()):
                items.append(re.sub(r"^-\s+", "", lines[i].strip()))
                i += 1
            blocks.append(Block("bullet", items))
            continue

        if re.match(r"^\d+\.\s+", stripped):
            items = []
            while i < n and re.match(r"^\d+\.\s+", lines[i].strip()):
                items.append(re.sub(r"^\d+\.\s+", "", lines[i].strip()))
                i += 1
            blocks.append(Block("ordered", items))
            continue

        if (stripped.startswith("*[") and stripped.endswith("]*")) or (
            stripped.startswith("*(") and stripped.endswith(")*")
        ):
            blocks.append(Block("stage", stripped[1:-1]))
            i += 1
            continue

        plines = [stripped]
        i += 1
        while i < n:
            nxt = lines[i].strip()
            if (
                not nxt
                or nxt == "---"
                or nxt.startswith("#")
                or nxt.startswith(">")
                or nxt.startswith("|")
                or re.match(r"^-\s+", nxt)
                or re.match(r"^\d+\.\s+", nxt)
                or (nxt.startswith("*[") and nxt.endswith("]*"))
            ):
                break
            plines.append(nxt)
            i += 1
        blocks.append(Block("para", " ".join(plines)))

    return blocks


# ===========================================================================
# 1. TYPST PDF BUILDER (EDITORIAL A4 EDITION)
# ===========================================================================


def esc_typst(s: str) -> str:
    """Escapes characters special to Typst markup and neutralizes '/' & '()' chaining."""
    s = s.replace("\\", "\\\\")
    for ch in ("#", "$", "[", "]", "<", ">", "@", "*", "_", "/", "(", ")"):
        s = s.replace(ch, "\\" + ch)
    return s


def inline_to_typst(text: str) -> str:
    parts: list[str] = []
    for kind, val in parse_inline(text):
        ev = esc_typst(val)
        if kind == "bold":
            if "[NARRADOR" in val:
                parts.append(f'#text(weight: "bold", fill: rgb("#9a3412"))[{ev}]')
            elif "[ECO DE LA FRONTERA" in val or "[ALT" in val:
                parts.append(f'#text(weight: "bold", fill: rgb("#0e7490"))[{ev}]')
            else:
                parts.append(f'#text(weight: "bold", fill: rgb("#111827"))[{ev}]')
        elif kind == "bold_italic":
            parts.append(f'#text(weight: "bold", style: "italic", fill: rgb("#111827"))[{ev}]')
        elif kind == "bold_code":
            parts.append(
                f'#text(font: "Consolas", weight: "bold", size: 9pt, fill: rgb("#0369a1"))[{ev}]'
            )
        elif kind == "italic":
            parts.append(f"#emph[{ev}]")
        elif kind == "code":
            parts.append(f'#text(font: "Consolas", size: 9pt, fill: rgb("#0369a1"))[{ev}]')
        else:
            parts.append(ev)
    return "".join(parts)


def build_pdf(blocks: list[Block]) -> None:
    lines: list[str] = [
        '#set page(paper: "a4", margin: (x: 20mm, y: 20mm), numbering: "1 / 1",',
        '  header: align(right, text(size: 8.5pt, fill: rgb("#64748b"), "PROYECTO ÍCARO — NOVELA NARRADA v1.0.0")),',
        ")",
        '#set text(font: ("Georgia", "Segoe UI"), size: 10pt, fill: rgb("#1f242d"), lang: "es")',
        "#set par(leading: 0.68em, spacing: 0.75em)",
        '#show heading.where(level: 1): it => { v(0.2em); text(size: 19pt, weight: "bold", fill: rgb("#0f172a"), font: "Segoe UI", it.body); v(0.3em) }',
        '#show heading.where(level: 2): it => { v(0.8em); text(size: 14pt, weight: "bold", fill: rgb("#1e293b"), font: "Segoe UI", it.body); line(length: 100%, stroke: 0.6pt + rgb("#cbd5e1")); v(0.25em) }',
        '#show heading.where(level: 3): it => { v(0.55em); text(size: 11.5pt, weight: "bold", fill: rgb("#0369a1"), font: "Segoe UI", it.body); v(0.15em) }',
        '#show heading.where(level: 4): it => { v(0.4em); text(size: 10.5pt, weight: "bold", fill: rgb("#334155"), font: "Segoe UI", it.body); v(0.1em) }',
        "",
    ]

    inserted_toc = False
    for blk in blocks:
        if blk.kind == "hr":
            if not inserted_toc:
                lines.append(
                    '#block(fill: rgb("#f8fafc"), stroke: 0.6pt + rgb("#cbd5e1"), inset: 10pt, width: 100%, radius: 3pt)['
                )
                lines.append(
                    '  #text(weight: "bold", size: 11pt, font: "Segoe UI", fill: rgb("#1e293b"))[Índice de la Novela]'
                )
                lines.append("  #outline(title: none, depth: 3, indent: 1.1em)")
                lines.append("]")
                inserted_toc = True
            lines.append("#v(0.3em)")

        elif blk.kind in ("h1", "h2", "h3", "h4", "h5"):
            lvl = min(4, int(blk.kind[1:]))
            eqs = "=" * lvl
            clean_h = esc_typst(strip_md(blk.data).strip())
            lines.append(f"{eqs} {clean_h}")

        elif blk.kind == "table":
            rows = blk.data
            ncols = max(len(r) for r in rows)
            if ncols == 5:
                cols_spec = "0.9fr, 1.1fr, 1.25fr, 1.6fr, 1.45fr"
            elif ncols == 4:
                cols_spec = "1.05fr, 1.25fr, 1.35fr, 1.45fr"
            else:
                cols_spec = ", ".join(["1fr"] * ncols)
            lines.append(
                f'#table(columns: ({cols_spec}), stroke: 0.45pt + rgb("#cbd5e1"), inset: 6pt,'
            )
            lines.append(
                '  fill: (col, row) => if row == 0 { rgb("#1e293b") } else if calc.odd(row) { rgb("#f8fafc") } else { white },'
            )
            for r_i, row in enumerate(rows):
                for c_i in range(ncols):
                    cell_txt = row[c_i] if c_i < len(row) else ""
                    if r_i == 0:
                        lines.append(
                            f'  [#text(weight: "bold", fill: white, font: "Segoe UI", size: 9pt)[{esc_typst(strip_md(cell_txt))}]],'
                        )
                    else:
                        lines.append(f"  [#text(size: 8.8pt)[{inline_to_typst(cell_txt)}]],")
            lines.append(")")

        elif blk.kind == "quote":
            qlines: list[str] = blk.data
            joined = " ".join(qlines)
            is_narr = "[NARRADOR" in joined
            is_wall = ("[ECO DE LA FRONTERA" in joined) or ("[ALT" in joined)
            if is_narr:
                fill = 'rgb("#fef3c7")'
                bcol = 'rgb("#b45309")'
            elif is_wall:
                fill = 'rgb("#ecfeff")'
                bcol = 'rgb("#0e7490")'
            else:
                fill = 'rgb("#f1f5f9")'
                bcol = 'rgb("#64748b")'
            lines.append(
                f"#block(fill: {fill}, stroke: (left: 2.5pt + {bcol}), inset: (left: 10pt, right: 8pt, top: 6pt, bottom: 6pt), width: 100%, radius: 2pt)["
            )
            for idx_q, ql in enumerate(qlines):
                if idx_q > 0:
                    lines.append("#v(0.2em)")
                lines.append(inline_to_typst(ql))
            lines.append("]")

        elif blk.kind == "choice":
            ch = blk.data
            is_blue = ch["color"] == "AZUL"
            fill = 'rgb("#eff6ff")' if is_blue else 'rgb("#fffbeb")'
            bcol = 'rgb("#1d4ed8")' if is_blue else 'rgb("#d97706")'
            tcol = 'rgb("#1d4ed8")' if is_blue else 'rgb("#b45309")'
            lines.append(
                f"#block(fill: {fill}, stroke: (left: 2.8pt + {bcol}), inset: (left: 10pt, right: 8pt, top: 6pt, bottom: 6pt), width: 100%, radius: 2pt)["
            )
            lines.append(
                f'  #text(weight: "bold", font: "Segoe UI", size: 9.8pt, fill: {tcol})[{esc_typst(ch["title"])}]'
            )
            for _sk, stxt in ch["body"]:
                lines.append("  \\ " + inline_to_typst(stxt))
            lines.append("]")

        elif blk.kind in ("bullet", "ordered"):
            marker = "-" if blk.kind == "bullet" else "+"
            for item in blk.data:
                lines.append(f"{marker} {inline_to_typst(item)}")

        elif blk.kind == "stage":
            lines.append(
                f'#text(style: "italic", fill: rgb("#475569"), size: 9.5pt)[{esc_typst(blk.data)}]'
            )

        elif blk.kind == "para":
            lines.append(inline_to_typst(blk.data))

    QA_DIR.mkdir(parents=True, exist_ok=True)
    TYP_PATH.write_text("\n".join(lines) + "\n", encoding="utf-8")

    pdf_bytes = typst.compile(str(TYP_PATH))
    PDF_PATH.write_bytes(pdf_bytes)
    print(f"[PDF OK] {PDF_PATH} ({len(pdf_bytes):,} bytes)")

    png_pages = typst.compile(str(TYP_PATH), format="png", ppi=150.0)
    print(f"[PDF PAGES] {len(png_pages)} rendered pages")
    sample_pages = (1, min(len(png_pages), 5))
    for pnum in sample_pages:
        out_png = QA_DIR / f"novela_icaro_page_{pnum:02d}.png"
        out_png.write_bytes(png_pages[pnum - 1])
        print(f"  [QA PNG] {out_png}")


# ===========================================================================
# 2. CLEAN PLAIN-TEXT READER BUILDER (UTF-8 .TXT)
# ===========================================================================


def wrap_line(text: str, width: int = 92, indent: str = "", subsequent: str | None = None) -> str:
    if subsequent is None:
        subsequent = indent
    return textwrap.fill(
        text,
        width=width,
        initial_indent=indent,
        subsequent_indent=subsequent,
        break_long_words=False,
        break_on_hyphens=False,
    )


def build_txt(blocks: list[Block]) -> None:
    out: list[str] = []

    for blk in blocks:
        if blk.kind == "hr":
            out.append("=" * 88)
            out.append("")

        elif blk.kind == "h1":
            title = strip_md(blk.data).upper()
            out.append("=" * 88)
            out.append(title)
            out.append("=" * 88)
            out.append("")

        elif blk.kind == "h2":
            title = strip_md(blk.data)
            out.append("")
            out.append(title)
            out.append("-" * len(title))
            out.append("")

        elif blk.kind == "h3":
            title = strip_md(blk.data)
            out.append("")
            out.append(f">>> {title}")
            out.append("")

        elif blk.kind in ("h4", "h5"):
            title = strip_md(blk.data)
            out.append(f"-- {title} --")
            out.append("")

        elif blk.kind == "table":
            rows = blk.data
            headers = [strip_md(h) for h in rows[0]]
            for r in rows[1:]:
                first_col = strip_md(r[0]) if r else ""
                out.append(f"* {first_col}")
                for idx_c in range(1, len(r)):
                    label = headers[idx_c] if idx_c < len(headers) else f"Col {idx_c + 1}"
                    val = strip_md(r[idx_c])
                    out.append(wrap_line(f"{label}: {val}", indent="    ", subsequent="      "))
                out.append("")

        elif blk.kind == "quote":
            for qline in blk.data:
                out.append(wrap_line(strip_md(qline), indent="  | ", subsequent="  | "))
            out.append("")

        elif blk.kind == "choice":
            ch = blk.data
            out.append(f"  * {ch['title']}")
            for _sk, stxt in ch["body"]:
                out.append(wrap_line(strip_md(stxt), indent="      ", subsequent="      "))
            out.append("")

        elif blk.kind in ("bullet", "ordered"):
            for idx, item in enumerate(blk.data, 1):
                prefix = "  - " if blk.kind == "bullet" else f"  {idx}. "
                pad = " " * len(prefix)
                out.append(wrap_line(prefix + strip_md(item), indent="", subsequent=pad))
            out.append("")

        elif blk.kind == "stage":
            out.append(wrap_line(blk.data, indent="  "))
            out.append("")

        elif blk.kind == "para":
            out.append(wrap_line(strip_md(blk.data)))
            out.append("")

    txt_content = "\n".join(out).rstrip() + "\n"
    TXT_PATH.write_text(txt_content, encoding="utf-8")
    print(f"[TXT OK] {TXT_PATH} ({TXT_PATH.stat().st_size:,} bytes)")


def main() -> None:
    md_text = MD_PATH.read_text(encoding="utf-8")
    blocks = parse_markdown(md_text)
    print(f"Parsed {len(blocks)} Markdown blocks from {MD_PATH.name}")
    build_pdf(blocks)
    build_txt(blocks)


if __name__ == "__main__":
    main()
