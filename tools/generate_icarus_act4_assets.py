"""
Generates CR2W assets for Act IV ("El Arsenal en las Nubes y el Ojo del Muro" — Scenes 4.1 & 4.2) of Project Icarus
(100% Base Game 2.x, 0 ep1 references):

  wolvenkit_src/archive/project_icarus/
    animations/icarus_vera_lipsync.anims.json            (6 Spanish Scene 4.2 Vera lines aligned at 30 FPS)
    animations/icarus_vera_lipsync.csv.json              (Bank 1 lookup CSV)
    animations/icarus_vera_lipsync.animgraph.json        (Female JALI Sermo + AnimFeature_IcarusLipSync)
    characters/icarus_vera.app.json                      (Rewired to VERA_AG_DEPOT + VERA_LIP_DEPOT)
    entities/icarus_typhoon_pod_rig.ent.json             (Scene 4.1 Typhoon-5 armored rooftop weapon pod)

Every CR2W artifact is roundtrip-verified via WolvenKit.CLI convert deserialize + serialize
and audited for 0 ep1 references.
"""

from __future__ import annotations

import copy
import json
import re
import shutil
import sys
import tempfile
from pathlib import Path
from typing import Any

MOD_ROOT = Path(__file__).resolve().parent.parent
WORKSPACE_ROOT = MOD_ROOT.parent.parent
sys.path.insert(0, str(WORKSPACE_ROOT / "scripts"))
sys.path.insert(0, str(MOD_ROOT / "tools"))

import cp2077_jali_lipsync as jali  # noqa: E402
import generate_icarus_act3_assets as act3_gen  # noqa: E402
import generate_icarus_archive_entities as arch_ent  # noqa: E402
import generate_icarus_audio as gia  # noqa: E402
import generate_icarus_ines_assets as ines_gen  # noqa: E402
import generate_icarus_salgado_studio as salgado_gen  # noqa: E402

WOLVENKIT_CLI = salgado_gen.WOLVENKIT_CLI
GAMEDATA_ARC = salgado_gen.GAMEDATA_ARC
APP_ARC = salgado_gen.APP_ARC
DONOR_CASE_ENT = salgado_gen.DONOR_CASE_ENT

AUDIO_ES_DIR = MOD_ROOT / "files" / "r6" / "audioware" / "ProjectIcarus" / "audio" / "es"
ARCH_ROOT = MOD_ROOT / "wolvenkit_src" / "archive" / "project_icarus"
OUT_ANIM_DIR = ARCH_ROOT / "animations"
OUT_CHAR_DIR = ARCH_ROOT / "characters"
OUT_ENT_DIR = ARCH_ROOT / "entities"

VERA_AG_DEPOT = "project_icarus\\animations\\icarus_vera_lipsync.animgraph"
VERA_LIP_DEPOT = "project_icarus\\animations\\icarus_vera_lipsync.anims"
VERA_CSV_DEPOT = "project_icarus\\animations\\icarus_vera_lipsync.csv"
VERA_APP_DEPOT = act3_gen.VERA_APP_DEPOT
POD_RIG_DEPOT = "project_icarus\\entities\\icarus_typhoon_pod_rig.ent"

VERA_RIG_DEPOT = "base\\characters\\head\\wa\\h0_001_wa_c__misty\\h0_001_wa_c__misty_skeleton.rig"

VERA_SPEECH_SPECS: list[tuple[int, str, str]] = [
    (1, "icarus_a4_s2_vera_open", "serious"),
    (2, "icarus_a4_s2_vera_blink_1", "serious"),
    (3, "icarus_a4_s2_vera_blink_2", "analytical"),
    (4, "icarus_a4_s2_vera_control", "concerned"),
    (5, "icarus_a4_s2_vera_why_hunt", "serious"),
    (6, "icarus_a4_s2_vera_leave", "calm"),
]


def generate_all() -> None:
    if not WOLVENKIT_CLI.is_file():
        raise FileNotFoundError(f"WolvenKit.CLI.exe not found at {WOLVENKIT_CLI}")
    if not GAMEDATA_ARC.is_file() or not APP_ARC.is_file():
        raise FileNotFoundError("Cyberpunk 2077 basegame archives not found.")
    if not DONOR_CASE_ENT.is_file():
        raise FileNotFoundError(f"Donor case entity not found at {DONOR_CASE_ENT}")

    ffmpeg_bin = gia._find_ffmpeg()
    es_text_by_id = {line["id"]: line["es_sub"] for line in gia.ACT4_S2_LINES}

    for d in (OUT_ANIM_DIR, OUT_CHAR_DIR, OUT_ENT_DIR):
        d.mkdir(parents=True, exist_ok=True)

    with tempfile.TemporaryDirectory(prefix="icarus_act4_") as tmp:
        tmp_path = Path(tmp)
        wav_dir = tmp_path / "wavs"
        raw_dir = tmp_path / "raw"
        flat_dir = tmp_path / "flat"
        json_dir = tmp_path / "json"
        rt_dir = tmp_path / "rt"
        rt_re = tmp_path / "rt_re"
        for d in (wav_dir, raw_dir, flat_dir, json_dir, rt_dir, rt_re):
            d.mkdir(parents=True, exist_ok=True)

        print("[1/3] Building Vera Lindqvist 30 FPS JALI lip-sync (.anims/.csv/.animgraph) from Act IV .ogg files...")
        woman_donors = jali.unbundle_and_serialize_donors(
            wk_cli=WOLVENKIT_CLI,
            gender="woman",
            rig_regex=r"h0_001_wa_c__misty_skeleton\.rig",
        )
        rig_doc = woman_donors["h0_001_wa_c__misty_skeleton.rig"]
        track_names = [t["$value"] for t in rig_doc["Data"]["RootChunk"]["trackNames"]]
        num_joints = len(rig_doc["Data"]["RootChunk"]["boneNames"])

        clip_specs: list[dict[str, Any]] = []
        csv_rows: list[tuple[int, int, str]] = []
        for clip_id, line_id, emotion in VERA_SPEECH_SPECS:
            ogg_p = AUDIO_ES_DIR / f"{line_id}.ogg"
            wav_p = wav_dir / f"{line_id}.wav"
            ines_gen._ogg_to_wav16k(ffmpeg_bin, ogg_p, wav_p)
            clip_specs.append(
                {
                    "name": line_id,
                    "audio_path": wav_p,
                    "text": es_text_by_id[line_id],
                    "lang": "es",
                    "emotion": emotion,
                }
            )
            csv_rows.append((1, clip_id, line_id))

        anims_json, stats = jali.build_lipsync_anims_json(
            template_anims_json=woman_donors["generic_facial_additives.anims"],
            rig_depot_path=VERA_RIG_DEPOT,
            rig_track_names=track_names,
            num_joints=num_joints,
            archive_depot_path=VERA_LIP_DEPOT,
            clips=clip_specs,
        )
        for st in stats:
            print(f"    {st['name']:32s} dur={st['duration']:5.2f}s frames={st['frames']:3d} phonemes={st['phonemes']:3d}")

        csv_json = jali.build_lipsync_csv_json(woman_donors["facial_reactions_male.csv"], VERA_CSV_DEPOT, csv_rows)
        ag_json = jali.build_live_sermo_animgraph_json(
            woman_donors["woman_average_sermo.animgraph"],
            VERA_AG_DEPOT,
            VERA_CSV_DEPOT,
            feature_name="IcarusLipSync",
            feature_class="AnimFeature_IcarusLipSync",
        )

        print("[2/3] Rewiring Vera .app to her own JALI rig + assembling Scene 4.1 Typhoon-5 rooftop pod...")
        salgado_gen._run_wkit([
            "unbundle",
            str(APP_ARC),
            "-o",
            str(raw_dir),
            "-r",
            r"appearances\\citizen\\citizen__corporat_wa\.app$",
        ])
        for rf in sorted(p for p in raw_dir.rglob("*") if p.is_file()):
            short_f = flat_dir / rf.name
            shutil.copy2(rf, short_f)
            salgado_gen._run_wkit(["convert", "serialize", str(short_f), "-o", str(json_dir)])

        vera_donor_app = json.loads((json_dir / "citizen__corporat_wa.app.json").read_text(encoding="utf-8"))
        vera_app_doc = salgado_gen._build_sermo_npc_app(
            vera_donor_app,
            "_mq026__woman_in_black",
            VERA_APP_DEPOT,
            VERA_AG_DEPOT,
            VERA_LIP_DEPOT,
            mesh_app_overrides={},
        )

        case_tmpl = json.loads(DONOR_CASE_ENT.read_text(encoding="utf-8"))
        base_mesh_tmpl = copy.deepcopy(case_tmpl["Data"]["RootChunk"]["components"][0])
        base_light_tmpl = copy.deepcopy(case_tmpl["Data"]["RootChunk"]["components"][2])
        case_mesh_depot = base_mesh_tmpl["mesh"]["DepotPath"]["$value"]

        pod_cols = [
            ("icarus_a4_s1_col", "987000000000000101", "101", "201", (1.10, 0.65, 0.50), (0.00, 0.00, 0.50)),
        ]
        pod_lights = [
            ("icarus_a4_s1_lt_cyan", "987000000000000111", (70, 230, 255), 210, 8.0, (0.00, -0.30, 1.65), 90.0),
            ("icarus_a4_s1_lt_amber", "987000000000000112", (255, 175, 70), 175, 6.5, (0.65, 0.25, 1.50), 90.0),
        ]
        pod_meshes = [
            {"name": "icarus_a4_s1_tbl_l", "mesh": act3_gen.MESH_TABLE_B, "pos": (-0.42, 0.00, 0.00), "yaw": 0.0},
            {"name": "icarus_a4_s1_tbl_r", "mesh": act3_gen.MESH_TABLE_B, "pos": (0.42, 0.00, 0.00), "yaw": 180.0},
            {"name": "icarus_a4_s1_case", "mesh": case_mesh_depot, "pos": (0.00, -0.02, 0.800), "yaw": 0.0},
            {"name": "icarus_a4_s1_term", "mesh": act3_gen.MESH_DATA_TERM_NEO, "pos": (-0.56, 0.14, 0.800), "yaw": 165.0},
            {"name": "icarus_a4_s1_deck_b", "mesh": act3_gen.MESH_CYBERDECK_BASE, "pos": (0.52, -0.06, 0.800), "yaw": -165.0},
            {"name": "icarus_a4_s1_deck_s", "mesh": act3_gen.MESH_CYBERDECK_SCR, "pos": (0.52, -0.06, 0.802), "yaw": -165.0},
            {"name": "icarus_a4_s1_ctrl", "mesh": act3_gen.MESH_CTRL_PANEL, "pos": (0.00, -0.24, 0.800), "yaw": 180.0},
            {"name": "icarus_a4_s1_srv_l", "mesh": act3_gen.MESH_SRV_MIL, "pos": (-1.10, 0.35, 0.00), "yaw": -160.0},
            {"name": "icarus_a4_s1_srv_r", "mesh": act3_gen.MESH_SRV_ENTROPY, "pos": (1.10, 0.35, 0.00), "yaw": 160.0},
            {"name": "icarus_a4_s1_elec", "mesh": act3_gen.MESH_ELEC_H, "pos": (0.00, 0.55, 0.00), "yaw": 180.0},
        ]
        pod_rig_path = OUT_ENT_DIR / "icarus_typhoon_pod_rig.ent.json"
        pod_rig_doc = arch_ent._assemble_entity(
            case_tmpl,
            base_mesh_tmpl,
            base_light_tmpl,
            POD_RIG_DEPOT,
            pod_cols,
            pod_lights,
            pod_meshes,
            987000000000001000,
            pod_rig_path,
        )

        written: list[tuple[Path, dict[str, Any], bool]] = [
            (OUT_ANIM_DIR / "icarus_vera_lipsync.anims.json", anims_json, False),
            (OUT_ANIM_DIR / "icarus_vera_lipsync.csv.json", csv_json, False),
            (OUT_ANIM_DIR / "icarus_vera_lipsync.animgraph.json", ag_json, False),
            (OUT_CHAR_DIR / "icarus_vera.app.json", vera_app_doc, True),
            (pod_rig_path, pod_rig_doc, False),
        ]
        for out_p, data, compact in written:
            txt = json.dumps(data, ensure_ascii=False) if compact else json.dumps(data, indent=2, ensure_ascii=False)
            if re.search(r'(?:^|["\\/])ep1[\\/]', txt, re.I):
                raise RuntimeError(f"Forbidden ep1\\ reference found in {out_p.name}")
            out_p.write_text(txt, encoding="utf-8")

        print(f"[3/3] Verifying CR2W roundtrip deserialize+serialize on {len(written)} files...")
        for src_p, _, _ in written:
            bin_name = src_p.name[:-5]
            salgado_gen._run_wkit(["convert", "deserialize", str(src_p), "-o", str(rt_dir)])
            bin_p = rt_dir / bin_name
            if not bin_p.is_file() or bin_p.stat().st_size < 32:
                raise RuntimeError(f"Deserialized binary empty/missing for {src_p.name}")
            salgado_gen._run_wkit(["convert", "serialize", str(bin_p), "-o", str(rt_re)])
            rt_json = rt_re / src_p.name
            if not rt_json.is_file():
                raise RuntimeError(f"Roundtrip serialize failed for {src_p.name}")
            print(f"  [OK] {bin_name} ({bin_p.stat().st_size} B, CR2W roundtrip OK, 0 ep1)")


if __name__ == "__main__":
    generate_all()
