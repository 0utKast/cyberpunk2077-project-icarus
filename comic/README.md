# Companion Graphic Novel — *Project Icarus: The 2022 Ghost* (38 Pages · 140 Panels)

This directory contains the complete **38-page full-color companion Graphic Novel** (*Novela Gráfica*) adapting all 5 Acts of **Project Icarus** across **14 distinct page layouts** and **140 inked Level-B panels**, available in **both languages (English & Spanish)** and **both formats (`PDF` & `CBZ`)**.

## All Editions & Formats (`v1.0.0`)

| Language / Idioma | Format | Size | Access / Download |
| :--- | :---: | :---: | :--- |
| **English** | **PDF** | `40.4 MB` | [View / Download in Repo (`Project_Icarus_Full_Comic_EN.pdf`)](Project_Icarus_Full_Comic_EN.pdf) · [Direct Release Download](https://github.com/0utKast/cyberpunk2077-project-icarus/releases/download/v1.0.0/Project_Icarus_Full_Comic_EN.pdf) |
| **English** | **CBZ** | `119.5 MB` | [Direct Release Download (`Project_Icarus_Full_Comic_EN.cbz`)](https://github.com/0utKast/cyberpunk2077-project-icarus/releases/download/v1.0.0/Project_Icarus_Full_Comic_EN.cbz) *(hosted in Release `v1.0.0` due to GitHub's 100 MB per-file Git limit)* |
| **Español** | **PDF** | `40.5 MB` | [Ver / Descargar en Repo (`Proyecto_Icaro_Comic_Completo_ES.pdf`)](Proyecto_Icaro_Comic_Completo_ES.pdf) · [Descarga Directa Release](https://github.com/0utKast/cyberpunk2077-project-icarus/releases/download/v1.0.0/Proyecto_Icaro_Comic_Completo_ES.pdf) |
| **Español** | **CBZ** | `119.1 MB` | [Descarga Directa Release (`Proyecto_Icaro_Comic_Completo_ES.cbz`)](https://github.com/0utKast/cyberpunk2077-project-icarus/releases/download/v1.0.0/Proyecto_Icaro_Comic_Completo_ES.cbz) *(alojado en Release `v1.0.0` por el límite de 100 MB por archivo en Git)* |

> **Looking for the prose narrative edition?** Check [`docs/NOVELA_NARRADA_PROYECTO_ICARO.pdf`](../docs/NOVELA_NARRADA_PROYECTO_ICARO.pdf) (plus `.md` and `.txt` versions in [`docs/`](../docs/)).

## Sample Pages (`previews/`)

| English Sample | Español Muestra |
| :---: | :---: |
| ![EN Preview 1](previews/qa_en_01.jpg) | ![ES Preview 1](previews/qa_es_01.jpg) |
| ![EN Preview 2](previews/qa_en_03.jpg) | ![ES Preview 2](previews/qa_es_03.jpg) |

## Reproducible Pipeline (`pipeline/`)

All scripts and storyboard definitions used to extract raw 4K/1080p in-game captures, apply local Level-B comic ink/cel stylization (`SDXL 1.0 + ControlNet Canny`), render responsive page layouts via `Playwright`, and export both `PDF` and `CBZ` archives are included under [`pipeline/`](pipeline/):
- `pipeline/comic_storyboard.json` — Full bilingual (`ES` & `EN`) panel, speech balloon, caption, and layout script
- `pipeline/extract_full_frames.py` — Timestamped frame extraction from gameplay recordings
- `pipeline/stylize_level_b.py` — Local Level-B comic stylization pass
- `pipeline/comic_engine.py` & `pipeline/generate_storyboard.py` — Layout engine & bilingual `PDF` / `CBZ` builder
