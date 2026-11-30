"""
Generates CR2W assets for Dante "Rastro" Morales & the 2021 Field Beacon Prop
(Project Icarus — Act I Scene 1.1, 100% Base Game 2.x, 0 ep1):

  wolvenkit_src/archive/project_icarus/
    animgraphs/icarus_dante_sermo.animgraph.json      (JALI 30 FPS + AnimFeature_IcarusLipSync)
    animations/icarus_dante_lipsync.anims.json        (4 Spanish Scene 1.1 speech lines aligned to real .ogg)
    animations/icarus_dante_lipsync_db.csv.json       (Bank 1 lookup CSV)
    characters/icarus_dante.app.json                  (Locked single "default" netrunner appearance)
    characters/icarus_dante.ent.json                  (Entity wired to icarus_dante.app)
    workspots/icarus_dante_loop.workspot.json         (8 idles + 14 grounded male gestures)
    entities/icarus_ws_dante.ent.json                 (Invisible workspot anchor)
    entities/icarus_prop_beacon_2021.ent.json         (Rugged 2021 radio transceiver case + cyan LED)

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

DANTE_AG_DEPOT = "project_icarus\\animgraphs\\icarus_dante_sermo.animgraph"
DANTE_LIP_DEPOT = "project_icarus\\animations\\icarus_dante_lipsync.anims"
DANTE_CSV_DEPOT = "project_icarus\\animations\\icarus_dante_lipsync_db.csv"
DANTE_APP_DEPOT = "project_icarus\\characters\\icarus_dante.app"
DANTE_ENT_DEPOT = "project_icarus\\characters\\icarus_dante.ent"
DANTE_WS_DEPOT = "project_icarus\\workspots\\icarus_dante_loop.workspot"
DANTE_WS_ANCHOR_DEPOT = "project_icarus\\entities\\icarus_ws_dante.ent"
BEACON_PROP_DEPOT = "project_icarus\\entities\\icarus_prop_beacon_2021.ent"

DANTE_RIG_DEPOT = "base\\characters\\head\\ma\\h0_062_ma_b__young\\h0_062_ma_b__young_skeleton.rig"

# Strip faction white/red Arasaka decals so Dante wears clean urban black netrunner gear
DANTE_MESH_APP_OVERRIDES: dict[str, str] = {
    "t2_068_ma_jacket__formal_suit_elegant.mesh": "black",
    "l1_022_ma_pants__suit_belt.mesh": "default",
    "s1_010_ma_shoe__elegant.mesh": "default",
    "g1_001_ma_gloves__coroner.mesh": "default",
}

DANTE_SPEECH_SPECS: list[tuple[int, str, str]] = [
    (1, "icarus_a1_s1_dante_intro", "friendly"),
    (2, "icarus_a1_s1_dante_ans_merc", "serious"),
    (3, "icarus_a1_s1_dante_ans_krash", "analytical"),
    (4, "icarus_a1_s1_dante_go_workshop", "friendly"),
    (5, "icarus_a1_s2_dante_ask_bartmoss", "serious"),
    (6, "icarus_a1_s3_dante_bingo", "analytical"),
    (7, "icarus_a1_s3_dante_ines_lead", "concerned"),
    (8, "icarus_a1_s3_dante_brief_01", "serious"),
    (9, "icarus_a1_s3_dante_brief_02", "friendly"),
    (10, "icarus_a2_s1_dante_ask_2044", "serious"),
    (11, "icarus_a2_s1_dante_ans_2044", "concerned"),
    (12, "icarus_a2_s2_dante_spike", "urgent"),
    (13, "icarus_a2_s2_dante_wake", "urgent"),
    (14, "icarus_a5_s1_dante_orbit", "analytical"),
]


def _ogg_to_wav16k(ffmpeg_bin: str, src_ogg: Path, dst_wav: Path) -> None:
    if not src_ogg.is_file():
        raise FileNotFoundError(f"Missing Dante speech OGG for JALI alignment: {src_ogg}")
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


def _build_beacon_prop_ent() -> dict[str, Any]:
    if not DONOR_CASE_ENT.is_file():
        raise FileNotFoundError(f"Donor case entity not found at {DONOR_CASE_ENT}")
    doc = json.loads(DONOR_CASE_ENT.read_text(encoding="utf-8"))
    doc["Header"]["ArchiveFileName"] = BEACON_PROP_DEPOT
    rc = doc["Data"]["RootChunk"]
    chunks = rc["compiledData"]["Data"]["Chunks"]
    comps = rc["components"]
    for arr in (comps, chunks):
        for c in arr:
            if not isinstance(c, dict):
                continue
            if c.get("$type") == "gameLightComponent":
                c["isEnabled"] = 1
                c["color"] = {"$type": "Color", "Alpha": 255, "Blue": 255, "Green": 220, "Red": 55}
                c["intensity"] = 55
                c["radius"] = 1.8
                c["autoHideDistance"] = 60.0
    return doc


def generate_all() -> None:
    if not WOLVENKIT_CLI.is_file():
        raise FileNotFoundError(f"WolvenKit.CLI.exe not found at {WOLVENKIT_CLI}")
    if not GAMEDATA_ARC.is_file() or not APP_ARC.is_file():
        raise FileNotFoundError("Cyberpunk 2077 basegame archives not found.")
    ffmpeg_bin = gia._find_ffmpeg()
    es_text_by_id = {line["id"]: line["es_sub"] for line in gia.ACT1_S1_LINES + gia.ACT1_S2_LINES + gia.ACT1_S3_LINES + gia.ACT2_S1_LINES + gia.ACT2_S2_LINES + gia.ACT5_S1_LINES}

    for d in (OUT_AG_DIR, OUT_ANIM_DIR, OUT_CHAR_DIR, OUT_ENT_DIR, OUT_WS_DIR):
        d.mkdir(parents=True, exist_ok=True)

    with tempfile.TemporaryDirectory(prefix="icarus_dante_") as tmp:
        tmp_path = Path(tmp)
        wav_dir = tmp_path / "wavs"
        raw_dir = tmp_path / "raw"
        flat_dir = tmp_path / "flat"
        json_dir = tmp_path / "json"
        rt_dir = tmp_path / "rt"
        rt_re = tmp_path / "rt_re"
        for d in (wav_dir, raw_dir, flat_dir, json_dir, rt_dir, rt_re):
            d.mkdir(parents=True, exist_ok=True)

        print("[1/4] Generating JALI 30 FPS lip-sync from real ElevenLabs v4 .ogg lines + Dante Sermo AnimGraph...")
        man_donors = jali.unbundle_and_serialize_donors(
            wk_cli=WOLVENKIT_CLI,
            gender="man",
            rig_regex=r"h0_062_ma_b__young_skeleton\.rig",
        )
        rig_doc = man_donors["h0_062_ma_b__young_skeleton.rig"]
        track_names = [t["$value"] for t in rig_doc["Data"]["RootChunk"]["trackNames"]]
        num_joints = len(rig_doc["Data"]["RootChunk"]["boneNames"])

        clip_specs: list[dict[str, Any]] = []
        csv_rows: list[tuple[int, int, str]] = []
        for clip_id, line_id, emotion in DANTE_SPEECH_SPECS:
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
            template_anims_json=man_donors["generic_facial_additives.anims"],
            rig_depot_path=DANTE_RIG_DEPOT,
            rig_track_names=track_names,
            num_joints=num_joints,
            archive_depot_path=DANTE_LIP_DEPOT,
            clips=clip_specs,
        )
        for st in stats:
            print(f"    {st['name']:32s} dur={st['duration']:5.2f}s frames={st['frames']:3d} phonemes={st['phonemes']:3d}")

        csv_json = jali.build_lipsync_csv_json(man_donors["facial_reactions_male.csv"], DANTE_CSV_DEPOT, csv_rows)
        ag_json = jali.build_live_sermo_animgraph_json(
            man_donors["man_average_sermo.animgraph"],
            DANTE_AG_DEPOT,
            DANTE_CSV_DEPOT,
            feature_name="IcarusLipSync",
            feature_class="AnimFeature_IcarusLipSync",
        )

        print("[2/4] Unbundling Dante donor (.app/.ent), male workspot & animset...")
        salgado_gen._run_wkit([
            "unbundle",
            str(APP_ARC),
            "-o",
            str(raw_dir),
            "-r",
            r"(appearances\\citizen\\citizen__arasaka_corpo_ma\.app|entities\\citizen\\citizen__arasaka_corpo_ma\.ent)$",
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
            r"generic_male_average__stand__2h_front__01\.anims$",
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

        male_clips: set[str] = set()
        maj = load_json("generic_male_average__stand__2h_front__01.anims")
        for ent in maj["Data"]["RootChunk"]["animations"]:
            male_clips.add(ent["Data"]["animation"]["Data"]["name"]["$value"])

        dante_app_doc = salgado_gen._build_sermo_npc_app(
            load_json("citizen__arasaka_corpo_ma.app"),
            "faction_kiji_01",
            DANTE_APP_DEPOT,
            DANTE_AG_DEPOT,
            DANTE_LIP_DEPOT,
            mesh_app_overrides=DANTE_MESH_APP_OVERRIDES,
        )
        dante_ent_doc = salgado_gen._build_sermo_npc_ent(
            load_json("citizen__arasaka_corpo_ma.ent"),
            DANTE_ENT_DEPOT,
            DANTE_APP_DEPOT,
        )
        dante_ws_doc = salgado_gen._build_conversational_workspot(
            load_json("generic__stand_ground__stand_around__08.workspot"),
            archive_depot_path=DANTE_WS_DEPOT,
            rig_depot=salgado_gen.MAN_BASE_RIG,
            animset_depots=[salgado_gen.MALE_2H_FRONT_ANIMS],
            idle_anim_name="stand__2h_front__01",
            idle_clips_spec=salgado_gen.SALGADO_IDLE_CLIPS,
            gesture_clips_spec=salgado_gen.SALGADO_GESTURE_CLIPS,
            valid_clip_names=male_clips,
        )
        dante_anchor_doc = salgado_gen._build_workspot_anchor_ent(
            load_json("q001_ripperdoc_chair.ent"),
            load_json("workspots_shutters.ent"),
            DANTE_WS_ANCHOR_DEPOT,
            DANTE_WS_DEPOT,
            "981000000000000201",
        )
        beacon_prop_doc = _build_beacon_prop_ent()

        print("[3/4] Writing 8 CR2W JSON artifacts and auditing 0 ep1 references...")
        written: list[tuple[Path, dict[str, Any], bool]] = [
            (OUT_AG_DIR / "icarus_dante_sermo.animgraph.json", ag_json, False),
            (OUT_ANIM_DIR / "icarus_dante_lipsync.anims.json", anims_json, True),
            (OUT_ANIM_DIR / "icarus_dante_lipsync_db.csv.json", csv_json, False),
            (OUT_CHAR_DIR / "icarus_dante.app.json", dante_app_doc, True),
            (OUT_CHAR_DIR / "icarus_dante.ent.json", dante_ent_doc, False),
            (OUT_WS_DIR / "icarus_dante_loop.workspot.json", dante_ws_doc, False),
            (OUT_ENT_DIR / "icarus_ws_dante.ent.json", dante_anchor_doc, False),
            (OUT_ENT_DIR / "icarus_prop_beacon_2021.ent.json", beacon_prop_doc, False),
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
        print("[DONE] Dante Morales + JALI 30 FPS + workspot + 2021 beacon prop verified (0 ep1).")
    except Exception as exc:
        print(f"[ERROR] {exc}", file=sys.stderr)
        sys.exit(1)
