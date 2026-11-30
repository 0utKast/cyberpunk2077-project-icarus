"""
Generates CR2W assets for Ines "Bruma" Navarro & her Wellsprings Retro CRT Listening Corner
(Project Icarus — Act II Scene 2.1, 100% Base Game 2.x, 0 ep1):

  wolvenkit_src/archive/project_icarus/
    animgraphs/icarus_ines_sermo.animgraph.json      (Female JALI 30 FPS + AnimFeature_IcarusLipSync)
    animations/icarus_ines_lipsync.anims.json        (5 Spanish Scene 2.1 speech lines aligned to .ogg)
    animations/icarus_ines_lipsync_db.csv.json       (Bank 1 lookup CSV)
    characters/icarus_ines.app.json                  (Locked single "default" mature ex-NetWatch appearance)
    characters/icarus_ines.ent.json                  (Entity wired to icarus_ines.app)
    workspots/icarus_ines_loop.workspot.json         (8 idles + 18 calm female gestures, loadingHandles 1:1)
    entities/icarus_ws_ines.ent.json                 (Invisible workspot anchor)
    entities/icarus_ines_crt_corner.ent.json         (Retro CRT desks, terminals, lamp & cyberdeck corner)

Every CR2W asset is roundtrip-verified via WolvenKit.CLI convert deserialize + serialize
and audited for 0 ep1 references.
"""

from __future__ import annotations

import copy
import json
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path
from typing import Any

MOD_ROOT = Path(__file__).resolve().parent.parent
WORKSPACE_ROOT = MOD_ROOT.parent.parent
sys.path.insert(0, str(WORKSPACE_ROOT / "scripts"))
sys.path.insert(0, str(MOD_ROOT / "tools"))

import cp2077_jali_lipsync as jali  # noqa: E402
import generate_icarus_archive_entities as arch_ent  # noqa: E402
import generate_icarus_audio as gia  # noqa: E402
import generate_icarus_salgado_studio as salgado_gen  # noqa: E402

WOLVENKIT_CLI = salgado_gen.WOLVENKIT_CLI
GAMEDATA_ARC = salgado_gen.GAMEDATA_ARC
APP_ARC = salgado_gen.APP_ARC
ANIM_ARC = salgado_gen.ANIM_ARC
MEM_RES_ARC = salgado_gen.MEM_RES_ARC
DONOR_CASE_ENT = salgado_gen.DONOR_CASE_ENT

AUDIO_ES_DIR = MOD_ROOT / "files" / "r6" / "audioware" / "ProjectIcarus" / "audio" / "es"
ARCH_ROOT = MOD_ROOT / "wolvenkit_src" / "archive" / "project_icarus"
OUT_AG_DIR = ARCH_ROOT / "animgraphs"
OUT_ANIM_DIR = ARCH_ROOT / "animations"
OUT_CHAR_DIR = ARCH_ROOT / "characters"
OUT_ENT_DIR = ARCH_ROOT / "entities"
OUT_WS_DIR = ARCH_ROOT / "workspots"

INES_AG_DEPOT = "project_icarus\\animgraphs\\icarus_ines_sermo.animgraph"
INES_LIP_DEPOT = "project_icarus\\animations\\icarus_ines_lipsync.anims"
INES_CSV_DEPOT = "project_icarus\\animations\\icarus_ines_lipsync_db.csv"
INES_APP_DEPOT = "project_icarus\\characters\\icarus_ines.app"
INES_ENT_DEPOT = "project_icarus\\characters\\icarus_ines.ent"
INES_WS_DEPOT = "project_icarus\\workspots\\icarus_ines_loop.workspot"
INES_WS_ANCHOR_DEPOT = "project_icarus\\entities\\icarus_ws_ines.ent"
CRT_CORNER_DEPOT = "project_icarus\\entities\\icarus_ines_crt_corner.ent"

INES_RIG_DEPOT = "base\\characters\\head\\wa\\h0_029_wa_a__older\\h0_029_wa_a__older_skeleton.rig"
WOMAN_BASE_RIG = "base\\characters\\base_entities\\woman_base\\woman_base.rig"
FEMALE_2H_ON_SIDES_A = "base\\animations\\npc\\generic_characters\\female_average\\interactive_scene\\generic_average_female_stand__2h_on_sides.anims"
FEMALE_2H_ON_SIDES_B = "base\\animations\\npc\\generic_characters\\female_average\\interactive_scene\\generic_average_female_stand_2h_on_sides.anims"

# Proven grounded female idle & serene gesture clips (dZ <= 0.011 m)
INES_IDLE_CLIPS: list[tuple[int, str, float]] = [
    (4, "stand__2h_on_sides__01", 0.24),
    (5, "stand__2h_on_sides__01__shuffle__01", 0.14),
    (6, "stand__2h_on_sides__01__shuffle__02", 0.14),
    (7, "stand__2h_on_sides__01__shuffle__03", 0.12),
    (8, "stand__2h_on_sides__01__shuffle__04", 0.12),
    (9, "stand__2h_on_sides__01__rub_hands__01", 0.09),
    (10, "stand__2h_on_sides__01__deep_breath__01", 0.08),
    (11, "stand__2h_on_sides__01__scratch_neck__03", 0.07),
]

INES_GESTURE_CLIPS: list[tuple[int, str]] = [
    (21, "stand__2h_on_sides__01__talk__neutral__07"),
    (22, "stand__2h_on_sides__01__talk__neutral__08"),
    (23, "stand__2h_on_sides__01__2h_flick__03"),
    (24, "stand__2h_on_sides__01__2h_flick__01"),
    (25, "stand__2h_on_sides__01__rh_flick__01"),
    (26, "stand__2h_on_sides__01__rh_flick__02"),
    (27, "stand__2h_on_sides__01__rh_flick__03"),
    (28, "stand__2h_on_sides__01__describe_down__01"),
    (29, "stand__2h_on_sides__01__describe_right__01"),
    (30, "stand__2h_on_sides__01__this_or_that__01"),
    (31, "stand__2h_on_sides__01__yes__head__01"),
    (32, "stand__2h_on_sides__01__yes__sad__01"),
    (33, "stand__2h_on_sides__01__yes__sad__02"),
    (34, "stand__2h_on_sides__01__no__head__01"),
    (35, "stand__2h_on_sides__01__no__02"),
    (36, "stand__2h_on_sides__01__shrug__narrow__02"),
    (37, "stand__2h_on_sides__01__what__sad__02"),
    (38, "stand__2h_on_sides__01__me__01"),
]

INES_SPEECH_SPECS: list[tuple[int, str, str]] = [
    (1, "icarus_a2_s1_ines_intro", "serious"),
    (2, "icarus_a2_s1_ines_ans_2044_1", "serious"),
    (3, "icarus_a2_s1_ines_ans_2044_2", "serious"),
    (4, "icarus_a2_s1_ines_ans_ice", "analytical"),
    (5, "icarus_a2_s1_ines_accept", "concerned"),
    (6, "icarus_a2_s2_ines_open", "serious"),
    (7, "icarus_a2_s2_ines_wake", "concerned"),
    (8, "icarus_a2_s3_ines_alarm", "concerned"),
    (9, "icarus_a5_s1_ines_warning", "concerned"),
    (10, "icarus_a5_s1_ines_metadata", "serious"),
]

MESH_TABLE_B = "base\\environment\\decoration\\furniture\\outdoor\\poor_utility_table\\poor_utility_table_b.mesh"
MESH_CRT_4X3 = "base\\environment\\decoration\\electronics\\devices\\screen_device\\screen_device_c_4x3.mesh"
MESH_MON_D = "base\\environment\\decoration\\electronics\\devices\\monitor_device\\monitor_device_d.mesh"
MESH_MON_D_SCR = "base\\environment\\decoration\\electronics\\devices\\monitor_device\\monitor_device_d_screen_a.mesh"
MESH_SVC_COMP = "base\\environment\\decoration\\electronics\\service\\service_computer\\service_computer_b.mesh"
MESH_TERM_ENTROPY = "base\\environment\\decoration\\electronics\\devices\\device_data_terminal\\device_data_terminal_a_entropy.mesh"
MESH_CYBERDECK = "base\\environment\\decoration\\unique\\quest\\q108\\q108_cyberdeck\\q108_cyberdeck_a_screen_a.mesh"
MESH_LAMP_F = "base\\environment\\decoration\\lighting\\residential\\poor_desk_lamp\\poor_desk_lamp_f.mesh"
MESH_MUG = "base\\environment\\decoration\\dining_accessories\\tableware\\tableware_entropy\\tableware_entropy_a_mug_a.mesh"


def _ogg_to_wav16k(ffmpeg_bin: str, src_ogg: Path, dst_wav: Path) -> None:
    if not src_ogg.is_file():
        raise FileNotFoundError(f"Missing Ines speech OGG for JALI alignment: {src_ogg}")
    subprocess.run(
        [
            ffmpeg_bin,
            "-y",
            "-loglevel",
            "error",
            "-i",
            str(src_ogg),
            "-ar",
            "16000",
            "-ac",
            "1",
            "-c:a",
            "pcm_s16le",
            str(dst_wav),
        ],
        check=True,
    )


def generate_all() -> None:
    if not WOLVENKIT_CLI.is_file():
        raise FileNotFoundError(f"WolvenKit.CLI.exe not found at {WOLVENKIT_CLI}")
    if not GAMEDATA_ARC.is_file() or not APP_ARC.is_file():
        raise FileNotFoundError("Cyberpunk 2077 basegame archives not found.")
    if not DONOR_CASE_ENT.is_file():
        raise FileNotFoundError(f"Donor case entity not found at {DONOR_CASE_ENT}")

    ffmpeg_bin = gia._find_ffmpeg()
    es_text_by_id = {line["id"]: line["es_sub"] for line in gia.ACT2_S1_LINES + gia.ACT2_S2_LINES + gia.ACT2_S3_LINES + gia.ACT5_S1_LINES}

    for d in (OUT_AG_DIR, OUT_ANIM_DIR, OUT_CHAR_DIR, OUT_ENT_DIR, OUT_WS_DIR):
        d.mkdir(parents=True, exist_ok=True)

    with tempfile.TemporaryDirectory(prefix="icarus_ines_") as tmp:
        tmp_path = Path(tmp)
        wav_dir = tmp_path / "wavs"
        raw_dir = tmp_path / "raw"
        flat_dir = tmp_path / "flat"
        json_dir = tmp_path / "json"
        rt_dir = tmp_path / "rt"
        rt_re = tmp_path / "rt_re"
        for d in (wav_dir, raw_dir, flat_dir, json_dir, rt_dir, rt_re):
            d.mkdir(parents=True, exist_ok=True)

        print("[1/4] Generating JALI 30 FPS lip-sync from Ines ElevenLabs v4 .ogg lines + Woman Sermo AnimGraph...")
        woman_donors = jali.unbundle_and_serialize_donors(
            wk_cli=WOLVENKIT_CLI,
            gender="woman",
            rig_regex=r"h0_0(?:29_wa_a__older|01_wa_c__misty)_skeleton\.rig",
        )
        rig_key = "h0_029_wa_a__older_skeleton.rig" if "h0_029_wa_a__older_skeleton.rig" in woman_donors else "h0_001_wa_c__misty_skeleton.rig"
        rig_depot = INES_RIG_DEPOT if rig_key == "h0_029_wa_a__older_skeleton.rig" else "base\\characters\\head\\wa\\h0_001_wa_c__misty\\h0_001_wa_c__misty_skeleton.rig"
        rig_doc = woman_donors[rig_key]
        track_names = [t["$value"] for t in rig_doc["Data"]["RootChunk"]["trackNames"]]
        num_joints = len(rig_doc["Data"]["RootChunk"]["boneNames"])

        clip_specs: list[dict[str, Any]] = []
        csv_rows: list[tuple[int, int, str]] = []
        for clip_id, line_id, emotion in INES_SPEECH_SPECS:
            ogg_p = AUDIO_ES_DIR / f"{line_id}.ogg"
            wav_p = wav_dir / f"{line_id}.wav"
            _ogg_to_wav16k(ffmpeg_bin, ogg_p, wav_p)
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
            rig_depot_path=rig_depot,
            rig_track_names=track_names,
            num_joints=num_joints,
            archive_depot_path=INES_LIP_DEPOT,
            clips=clip_specs,
        )
        for st in stats:
            print(f"    {st['name']:32s} dur={st['duration']:5.2f}s frames={st['frames']:3d} phonemes={st['phonemes']:3d}")

        csv_json = jali.build_lipsync_csv_json(woman_donors["facial_reactions_male.csv"], INES_CSV_DEPOT, csv_rows)
        ag_json = jali.build_live_sermo_animgraph_json(
            woman_donors["woman_average_sermo.animgraph"],
            INES_AG_DEPOT,
            INES_CSV_DEPOT,
            feature_name="IcarusLipSync",
            feature_class="AnimFeature_IcarusLipSync",
        )

        print("[2/4] Unbundling Ines mature donor (.app/.ent), female workspot & animsets...")
        salgado_gen._run_wkit([
            "unbundle",
            str(APP_ARC),
            "-o",
            str(raw_dir),
            "-r",
            r"(appearances\\citizen\\citizen__corporat_wa\.app|entities\\citizen\\citizen__corporat_wa\.ent)$",
        ])
        salgado_gen._run_wkit([
            "unbundle",
            str(GAMEDATA_ARC),
            "-o",
            str(raw_dir),
            "-r",
            r"(q001_ripperdoc_chair\.ent|workspots_shutters\.ent)$",
        ])
        salgado_gen._run_wkit([
            "unbundle",
            str(MEM_RES_ARC),
            "-o",
            str(raw_dir),
            "-r",
            r"generic__stand_ground__stand_around__08\.workspot$",
        ])
        salgado_gen._run_wkit([
            "unbundle",
            str(ANIM_ARC),
            "-o",
            str(raw_dir),
            "-r",
            r"generic_average_female_stand_{1,2}2h_on_sides\.anims$",
        ])

        for rf in sorted(p for p in raw_dir.rglob("*") if p.is_file()):
            short_f = flat_dir / rf.name
            shutil.copy2(rf, short_f)
            salgado_gen._run_wkit(["convert", "serialize", str(short_f), "-o", str(json_dir)])

        def load_json(name: str) -> dict[str, Any]:
            hits = list(json_dir.glob(f"{name}.json"))
            if not hits:
                raise FileNotFoundError(f"Missing serialized JSON for {name}")
            return json.loads(hits[0].read_text(encoding="utf-8"))

        female_clips: set[str] = set()
        for anim_name in (
            "generic_average_female_stand__2h_on_sides.anims",
            "generic_average_female_stand_2h_on_sides.anims",
        ):
            aj = load_json(anim_name)
            for ent in aj["Data"]["RootChunk"]["animations"]:
                female_clips.add(ent["Data"]["animation"]["Data"]["name"]["$value"])

        ines_app_doc = salgado_gen._build_sermo_npc_app(
            load_json("citizen__corporat_wa.app"),
            "corporat_wa_14",
            INES_APP_DEPOT,
            INES_AG_DEPOT,
            INES_LIP_DEPOT,
            mesh_app_overrides={},
        )
        ines_ent_doc = salgado_gen._build_sermo_npc_ent(
            load_json("citizen__corporat_wa.ent"),
            INES_ENT_DEPOT,
            INES_APP_DEPOT,
        )
        ines_ws_doc = salgado_gen._build_conversational_workspot(
            load_json("generic__stand_ground__stand_around__08.workspot"),
            archive_depot_path=INES_WS_DEPOT,
            rig_depot=WOMAN_BASE_RIG,
            animset_depots=[FEMALE_2H_ON_SIDES_A, FEMALE_2H_ON_SIDES_B],
            idle_anim_name="stand__2h_on_sides__01",
            idle_clips_spec=INES_IDLE_CLIPS,
            gesture_clips_spec=INES_GESTURE_CLIPS,
            valid_clip_names=female_clips,
        )
        ines_anchor_doc = salgado_gen._build_workspot_anchor_ent(
            load_json("q001_ripperdoc_chair.ent"),
            load_json("workspots_shutters.ent"),
            INES_WS_ANCHOR_DEPOT,
            INES_WS_DEPOT,
            "981000000000000301",
        )

        # Build Ines's Retro CRT Listening Corner (table top verified at Z=0.800m)
        case_tmpl = json.loads(DONOR_CASE_ENT.read_text(encoding="utf-8"))
        base_mesh_tmpl = case_tmpl["Data"]["RootChunk"]["components"][0]
        base_light_tmpl = case_tmpl["Data"]["RootChunk"]["components"][2]
        crt_cols = [
            ("icarus_ines_crt_col", "984000000000000101", "101", "201", (0.72, 0.36, 0.40), (0.00, 0.00, 0.40)),
        ]
        crt_lights = [
            ("icarus_ines_lt_amber", "984000000000000111", (255, 196, 128), 110, 4.5, (-0.55, -0.35, 1.35), 90.0),
            ("icarus_ines_lt_crt", "984000000000000112", (75, 220, 240), 75, 3.8, (0.35, -0.25, 1.35), 90.0),
        ]
        crt_meshes = [
            {"name": "icarus_ines_table_l", "mesh": MESH_TABLE_B, "pos": (-0.36, 0.00, 0.00), "yaw": 0.0},
            {"name": "icarus_ines_table_r", "mesh": MESH_TABLE_B, "pos": (0.36, 0.00, 0.00), "yaw": 180.0},
            {"name": "icarus_ines_crt_1", "mesh": MESH_CRT_4X3, "pos": (-0.42, 0.14, 0.800), "yaw": -162.0},
            {"name": "icarus_ines_crt_2", "mesh": MESH_MON_D, "pos": (0.42, 0.12, 0.800), "yaw": 162.0},
            {"name": "icarus_ines_crt_2scr", "mesh": MESH_MON_D_SCR, "pos": (0.42, 0.12, 0.800), "yaw": 162.0},
            {"name": "icarus_ines_deck", "mesh": MESH_CYBERDECK, "pos": (0.00, -0.05, 0.802), "yaw": 175.0},
            {"name": "icarus_ines_lamp", "mesh": MESH_LAMP_F, "pos": (-0.58, -0.16, 0.800), "yaw": 145.0},
            {"name": "icarus_ines_mug", "mesh": MESH_MUG, "pos": (0.18, -0.18, 0.800), "yaw": -35.0},
            {"name": "icarus_ines_tower_l", "mesh": MESH_SVC_COMP, "pos": (-0.98, 0.08, 0.00), "yaw": 15.0},
            {"name": "icarus_ines_term_r", "mesh": MESH_TERM_ENTROPY, "pos": (1.02, 0.06, 0.00), "yaw": -165.0},
        ]
        crt_corner_path = OUT_ENT_DIR / "icarus_ines_crt_corner.ent.json"
        crt_corner_doc = arch_ent._assemble_entity(
            case_tmpl,
            base_mesh_tmpl,
            base_light_tmpl,
            CRT_CORNER_DEPOT,
            crt_cols,
            crt_lights,
            crt_meshes,
            984000000000001000,
            crt_corner_path,
        )

        print("[3/4] Writing 8 CR2W JSON artifacts and auditing 0 ep1 references...")
        written: list[tuple[Path, dict[str, Any], bool]] = [
            (OUT_AG_DIR / "icarus_ines_sermo.animgraph.json", ag_json, False),
            (OUT_ANIM_DIR / "icarus_ines_lipsync.anims.json", anims_json, True),
            (OUT_ANIM_DIR / "icarus_ines_lipsync_db.csv.json", csv_json, False),
            (OUT_CHAR_DIR / "icarus_ines.app.json", ines_app_doc, True),
            (OUT_CHAR_DIR / "icarus_ines.ent.json", ines_ent_doc, False),
            (OUT_WS_DIR / "icarus_ines_loop.workspot.json", ines_ws_doc, False),
            (OUT_ENT_DIR / "icarus_ws_ines.ent.json", ines_anchor_doc, False),
            (crt_corner_path, crt_corner_doc, False),
        ]
        for out_p, data, compact in written:
            txt = json.dumps(data, ensure_ascii=False) if compact else json.dumps(data, indent=2, ensure_ascii=False)
            if re.search(r'(?:^|["\\/])ep1[\\/]', txt, re.I):
                raise RuntimeError(f"Forbidden ep1\\ reference found in {out_p.name}")
            out_p.write_text(txt, encoding="utf-8")

        print(f"[4/4] Verifying CR2W roundtrip deserialize+serialize on {len(written)} files...")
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
            rt_data = json.loads(rt_json.read_text(encoding="utf-8"))
            if src_p.name.endswith(".workspot.json"):
                rt_wt = rt_data["Data"]["RootChunk"]["workspotTree"]["Data"]
                assert rt_wt["rootEntry"]["Data"].get("loopInfinitely") == 1, "workspot loopInfinitely != 1"
                assert rt_wt.get("useTimeLimitForSequences") == 0, "useTimeLimitForSequences != 0"
                for fa in rt_wt.get("finalAnimsets", []):
                    anim_entries = fa.get("animations", {}).get("cinematics", []) + fa.get("animations", {}).get("gameplay", [])
                    anim_paths = [e.get("animSet", {}).get("DepotPath", {}).get("$value") for e in anim_entries]
                    lh_entries = fa.get("loadingHandles", [])
                    lh_paths = [h.get("DepotPath", {}).get("$value") for h in lh_entries]
                    assert set(anim_paths) == set(lh_paths) and len(anim_paths) == len(lh_paths), "loadingHandles mismatch"
                    assert all(h.get("Flags") == "Default" for h in lh_entries), "loadingHandles Flags != Default"
            print(f"  [OK] {src_p.name} -> {bin_p.name} ({bin_p.stat().st_size} B)")


if __name__ == "__main__":
    try:
        generate_all()
        print("[DONE] Ines Navarro + JALI + female workspot + CRT corner verified (0 ep1).")
    except Exception as exc:
        print(f"[ERROR] {exc}", file=sys.stderr)
        sys.exit(1)
