"""
Generates CR2W assets for Dr. Tomas Salgado & the Holocall Studio Recording Setup
(Project Icarus — Preamble Phase A, 100% Base Game 2.x, 0 ep1):

  wolvenkit_src/archive/project_icarus/
    animgraphs/icarus_salgado_sermo.animgraph.json      (JALI 30 FPS + AnimFeature_IcarusLipSync)
    animations/icarus_salgado_lipsync.anims.json        (2 natural Spanish studio monologues)
    animations/icarus_salgado_lipsync_db.csv.json       (Bank 1/2 lookup CSV)
    characters/icarus_salgado.app.json                  (Locked single `"default"` appearance)
    characters/icarus_salgado.ent.json                  (Entity wired to icarus_salgado.app)
    workspots/icarus_salgado_loop.workspot.json         (8 idles + 14 grounded male gestures)
    entities/icarus_ws_salgado.ent.json                 (Invisible workspot anchor)
    entities/icarus_holo_record_lights.ent.json         (Studio portrait key + cyan rim lights)

Every generated CR2W file is roundtrip-verified via WolvenKit.CLI convert deserialize + serialize
and audited for 0 ep1 references.
"""

from __future__ import annotations

import copy
import json
import math
import re
import shutil
import subprocess
import sys
import tempfile
import wave
from pathlib import Path
from typing import Any

import numpy as np

MOD_ROOT = Path(__file__).resolve().parent.parent
WORKSPACE_ROOT = MOD_ROOT.parent.parent
sys.path.insert(0, str(WORKSPACE_ROOT / "scripts"))
sys.path.insert(0, str(MOD_ROOT / "tools"))
import cp2077_jali_lipsync as jali  # noqa: E402
import generate_icarus_audio as gia  # noqa: E402

WOLVENKIT_CLI = WORKSPACE_ROOT / "tools" / "sdk" / "wolvenkit_cli" / "WolvenKit.CLI.exe"
CP77_CONTENT_DIR = Path(r"C:\Program Files (x86)\Steam\steamapps\common\Cyberpunk 2077\archive\pc\content")
GAMEDATA_ARC = CP77_CONTENT_DIR / "basegame_4_gamedata.archive"
APP_ARC = CP77_CONTENT_DIR / "basegame_4_appearance.archive"
ANIM_ARC = CP77_CONTENT_DIR / "basegame_4_animation.archive"
MEM_RES_ARC = CP77_CONTENT_DIR / "memoryresident_1_general.archive"
DONOR_CASE_ENT = WORKSPACE_ROOT / "mods" / "hei_gui_stealth" / "wolvenkit_src" / "archive" / "hei_gui_stealth" / "entities" / "heigui_dead_drop_case.ent.json"

AUDIO_ES_DIR = MOD_ROOT / "files" / "r6" / "audioware" / "ProjectIcarus" / "audio" / "es"
ARCH_ROOT = MOD_ROOT / "wolvenkit_src" / "archive" / "project_icarus"
OUT_AG_DIR = ARCH_ROOT / "animgraphs"
OUT_ANIM_DIR = ARCH_ROOT / "animations"
OUT_CHAR_DIR = ARCH_ROOT / "characters"
OUT_ENT_DIR = ARCH_ROOT / "entities"
OUT_WS_DIR = ARCH_ROOT / "workspots"

SALGADO_AG_DEPOT = "project_icarus\\animgraphs\\icarus_salgado_sermo.animgraph"
SALGADO_LIP_DEPOT = "project_icarus\\animations\\icarus_salgado_lipsync.anims"
SALGADO_CSV_DEPOT = "project_icarus\\animations\\icarus_salgado_lipsync_db.csv"
SALGADO_APP_DEPOT = "project_icarus\\characters\\icarus_salgado.app"
SALGADO_ENT_DEPOT = "project_icarus\\characters\\icarus_salgado.ent"
SALGADO_WS_DEPOT = "project_icarus\\workspots\\icarus_salgado_loop.workspot"
SALGADO_WS_ANCHOR_DEPOT = "project_icarus\\entities\\icarus_ws_salgado.ent"
SALGADO_LIGHTS_DEPOT = "project_icarus\\entities\\icarus_holo_record_lights.ent"

SALGADO_RIG_DEPOT = "base\\characters\\head\\ma\\h0_022_ma_c__older\\h0_022_ma_c__older_skeleton.rig"
MAN_BASE_RIG = "base\\characters\\base_entities\\man_base\\man_base.rig"
MALE_2H_FRONT_ANIMS = "base\\animations\\npc\\generic_characters\\male_average\\interactive_scene\\generic_male_average__stand__2h_front__01.anims"

SALGADO_MESH_APP_OVERRIDES: dict[str, str] = {
    "h0_022_ma_c__older.mesh": "01_ca_pale",
    "t0_000_ma_base__full.mesh": "01_ca_pale",
    "t1_092_ma_shirt__crowd_ripperdoc.mesh": "default",
    "t2_068_ma_jacket__formal_suit_elegant.mesh": "black",
    "s1_010_ma_shoe__elegant.mesh": "default",
}

FIXED_POINT_SCALE = 131072.0

# 8 organic standing idles (IDs 4..11)
SALGADO_IDLE_CLIPS: list[tuple[int, str, float]] = [
    (4, "stand__2h_front__01", 0.24),
    (5, "stand__2h_front__01__shuffle__01", 0.14),
    (6, "stand__2h_front__01__shuffle__02", 0.14),
    (7, "stand__2h_front__01__shuffle__03", 0.12),
    (8, "stand__2h_front__01__shuffle__04", 0.12),
    (9, "stand__2h_front__01__look_around__01", 0.08),
    (10, "stand__2h_front__01__scratch_neck__01", 0.08),
    (11, "stand__2h_front__01__rub_nose__01", 0.08),
]

# 14 calm male conversational gestures verified dZ == 0.000 m (IDs 21..34)
SALGADO_GESTURE_CLIPS: list[tuple[int, str]] = [
    (21, "stand__2h_front__01__be_quiet__01"),
    (22, "stand__2h_front__01__talk__02"),
    (23, "stand__2h_front__01__describe_front__01"),
    (24, "stand__2h_front__01__describe_left__01"),
    (25, "stand__2h_front__01__describe_right__01"),
    (26, "stand__2h_front__01__describe_back__01"),
    (27, "stand__2h_front__01__nod__respectful__01"),
    (28, "stand__2h_front__01__nod__respectful__02"),
    (29, "stand__2h_front__01__yes__neutral__01"),
    (30, "stand__2h_front__01__no__neutral__01"),
    (31, "stand__2h_front__01__shrug__01"),
    (32, "stand__2h_front__01__shrug__02"),
    (33, "stand__2h_front__01__stop__neutral__01"),
    (34, "stand__2h_front__01__come_closer__neutral__01"),
]

STUDIO_MONOLOGUES = [
    (
        1,
        "icarus_studio_salgado_talk_01",
        "concerned",
        "¿Me escuchas bien por esta línea limpia? Necesito un mercenario discreto que no venda preguntas en el Afterlife. Hace cincuenta y cinco años construimos unas alas sin turbinas antes del DataKrash... y hoy ha vuelto a despertar su baliza.",
    ),
    (
        2,
        "icarus_studio_salgado_talk_02",
        "analytical",
        "No puedo salir del sótano sin que NetWatch o los carroñeros detecten el rastro. Mi enlace Dante Morales te espera en la plazoleta con las frecuencias de dos mil veintiuno. Si quieres entender qué pasó con la Vieja Red, ven a verme.",
    ),
]

SALGADO_SPEECH_SPECS: list[tuple[int, str, str]] = [
    (3, "icarus_a1_s2_salgado_intro", "warm"),
    (4, "icarus_a1_s2_salgado_explains", "analytical"),
    (5, "icarus_a1_s2_salgado_ans_reprogram", "serious"),
    (6, "icarus_a1_s2_salgado_ans_bartmoss_1", "serious"),
    (7, "icarus_a1_s2_salgado_ans_bartmoss_2", "serious"),
    (8, "icarus_a1_s2_salgado_ans_lead", "analytical"),
    (9, "icarus_a1_s2_salgado_accept", "warm"),
    (10, "icarus_a2_s1_salgado_intro", "concerned"),
    (11, "icarus_a2_s3_salgado_compile", "warm"),
    (12, "icarus_a5_s1_salgado_consolidate", "warm"),
    (13, "icarus_a5_s1_salgado_orbit", "concerned"),
]


def _run_wkit(args: list[str]) -> str:
    res = subprocess.run(
        [str(WOLVENKIT_CLI), *args],
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
        check=False,
    )
    out = f"{res.stdout}\n{res.stderr}"
    if res.returncode != 0 or "[ 0: Error" in out or "Exception:" in out:
        raise RuntimeError(f"WolvenKit command failed: {' '.join(args)}\n{out}")
    return out


def _cname(val: str) -> dict[str, Any]:
    return {"$type": "CName", "$storage": "string", "$value": val}


def _str_resref(path: str, flags: str = "Soft") -> dict[str, Any]:
    return {
        "DepotPath": {"$type": "ResourcePath", "$storage": "string", "$value": path},
        "Flags": flags,
    }


def _meters_to_bits(meters: float) -> int:
    return int(round(meters * FIXED_POINT_SCALE))


def _set_pos_meters(comp: dict[str, Any], x: float, y: float, z: float) -> None:
    lt = comp["localTransform"]
    lt["Orientation"] = {"$type": "Quaternion", "i": 0, "j": 0, "k": 0, "r": 1}
    lt["Position"]["x"]["Bits"] = _meters_to_bits(x)
    lt["Position"]["y"]["Bits"] = _meters_to_bits(y)
    lt["Position"]["z"]["Bits"] = _meters_to_bits(z)


def _synth_studio_wav(text: str, out_wav: Path, speed_wpm: int = 138) -> None:
    """Renders Spanish guide speech via espeak-ng (or syllabic fallback WAV) for JALI envelope alignment."""
    espeak = jali.find_espeak_ng()
    if espeak:
        res = subprocess.run(
            [espeak, "-v", "es", "-s", str(speed_wpm), "-p", "32", "-w", str(out_wav), text],
            capture_output=True,
            text=True,
            check=False,
        )
        if res.returncode == 0 and out_wav.is_file() and out_wav.stat().st_size > 1000:
            return

    # Deterministic syllabic speech-envelope fallback if espeak-ng is absent
    sr = 22050
    words = max(12, len(text.split()))
    dur = max(10.0, words * 0.36)
    t = np.linspace(0.0, dur, int(sr * dur), endpoint=False)
    syllable_env = np.abs(np.sin(2.0 * math.pi * 4.2 * t)) ** 0.7
    phrase_gate = (np.sin(2.0 * math.pi * 0.35 * t) > -0.78).astype(np.float32)
    carrier = 0.6 * np.sin(2.0 * math.pi * 115.0 * t) + 0.4 * np.sin(2.0 * math.pi * 230.0 * t)
    sig = (carrier * syllable_env * phrase_gate * 16000.0).astype(np.int16)
    with wave.open(str(out_wav), "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(sr)
        wf.writeframes(sig.tobytes())


def _extract_handle_defs(obj: Any, defs: dict[str, Any]) -> None:
    if isinstance(obj, dict):
        if "HandleId" in obj and "Data" in obj:
            defs[str(obj["HandleId"])] = copy.deepcopy(obj["Data"])
        for v in obj.values():
            _extract_handle_defs(v, defs)
    elif isinstance(obj, list):
        for v in obj:
            _extract_handle_defs(v, defs)


def _inline_handles(obj: Any, defs: dict[str, Any]) -> Any:
    if isinstance(obj, dict):
        if "HandleRefId" in obj:
            hid = str(obj["HandleRefId"])
            if hid not in defs:
                raise KeyError(f"Missing HandleRefId {hid}")
            return {"HandleId": hid, "Data": _inline_handles(copy.deepcopy(defs[hid]), defs)}
        if "HandleId" in obj and "Data" in obj:
            return {"HandleId": str(obj["HandleId"]), "Data": _inline_handles(copy.deepcopy(obj["Data"]), defs)}
        return {k: _inline_handles(v, defs) for k, v in obj.items()}
    if isinstance(obj, list):
        return [_inline_handles(v, defs) for v in obj]
    return copy.deepcopy(obj)


def _split_chunk_and_comp_handles(obj: Any, seen_ids: list[int]) -> tuple[Any, Any]:
    if isinstance(obj, dict):
        if "HandleId" in obj and "Data" in obj:
            next_id = str(seen_ids[0])
            seen_ids[0] += 1
            ch_data, cp_data = _split_chunk_and_comp_handles(obj["Data"], seen_ids)
            return {"HandleId": next_id, "Data": ch_data}, {"HandleRefId": next_id}
        ch_out: dict[str, Any] = {}
        cp_out: dict[str, Any] = {}
        for k, v in obj.items():
            ch_v, cp_v = _split_chunk_and_comp_handles(v, seen_ids)
            ch_out[k] = ch_v
            cp_out[k] = cp_v
        return ch_out, cp_out
    if isinstance(obj, list):
        ch_list: list[Any] = []
        cp_list: list[Any] = []
        for item in obj:
            ch_v, cp_v = _split_chunk_and_comp_handles(item, seen_ids)
            ch_list.append(ch_v)
            cp_list.append(cp_v)
        return ch_list, cp_list
    return copy.deepcopy(obj), copy.deepcopy(obj)


def _get_resolved_chunk_list(ad: dict[str, Any]) -> list[dict[str, Any]]:
    defs: dict[str, Any] = {}
    chunks = ad["compiledData"]["Data"]["Chunks"]
    _extract_handle_defs(chunks, defs)
    _extract_handle_defs(ad.get("components", []), defs)
    return [_inline_handles(c, defs) for c in chunks]


def _build_sermo_npc_app(
    source_app_doc: dict[str, Any],
    source_app_name: str,
    out_app_depot: str,
    sermo_depot: str,
    lip_depot: str,
    mesh_app_overrides: dict[str, str] | None = None,
) -> dict[str, Any]:
    overrides = SALGADO_MESH_APP_OVERRIDES if mesh_app_overrides is None else mesh_app_overrides
    doc = copy.deepcopy(source_app_doc)
    doc["Header"]["ArchiveFileName"] = out_app_depot
    rc = doc["Data"]["RootChunk"]
    picked_app = None
    for app_entry in rc.get("appearances", []):
        if app_entry.get("Data", {}).get("name", {}).get("$value") == source_app_name:
            picked_app = app_entry
            break
    if picked_app is None:
        raise RuntimeError(f"Appearance '{source_app_name}' not found in {out_app_depot} donor")
    rc["appearances"] = [picked_app]

    ad = picked_app["Data"]
    ad["name"] = _cname("default")

    def _patch_comp_list(comp_list: list[dict[str, Any]], label: str) -> tuple[bool, bool]:
        got_face = False
        got_bank = False
        for c in comp_list:
            if not isinstance(c, dict):
                continue
            m_depot = c.get("mesh", {}).get("DepotPath", {}).get("$value", "")
            if m_depot:
                m_name = Path(m_depot.replace("\\", "/")).name
                if m_name in overrides:
                    c["meshAppearance"] = _cname(overrides[m_name])
            for dep in c.get("appearanceDependency", []):
                if not isinstance(dep, dict):
                    continue
                d_depot = dep.get("mesh", {}).get("DepotPath", {}).get("$value", "")
                if d_depot:
                    d_name = Path(d_depot.replace("\\", "/")).name
                    if d_name in overrides:
                        dep["appearanceName"] = _cname(overrides[d_name])
            cname = c.get("name", {}).get("$value", "")
            if cname == "face_rig":
                c["graph"] = _str_resref(sermo_depot, flags="Obligatory")
                got_face = True
            elif cname == "man_face_base_animations":
                anims = c.get("animations", {})
                gp = anims.setdefault("gameplay", [])
                gp = [e for e in gp if e.get("animSet", {}).get("DepotPath", {}).get("$value") != lip_depot]
                gp.append(
                    {
                        "$type": "animAnimSetupEntry",
                        "animSet": _str_resref(lip_depot, flags="Default"),
                        "priority": 200,
                        "variableNames": [],
                    }
                )
                anims["gameplay"] = gp
                all_paths = [
                    e.get("animSet", {}).get("DepotPath", {}).get("$value", "")
                    for e in gp + anims.get("cinematics", [])
                ]
                anims["hash"] = jali.fnv1a_64_str(all_paths)
                got_bank = True
        if not got_face or not got_bank:
            raise RuntimeError(f"Missing face_rig ({got_face}) or man_face_base_animations ({got_bank}) in {label}")
        return got_face, got_bank

    _patch_comp_list(ad.get("components", []), f"{source_app_name}.components")
    _patch_comp_list(ad.get("compiledData", {}).get("Data", {}).get("Chunks", []), f"{source_app_name}.Chunks")

    rdeps = ad.setdefault("resolvedDependencies", [])
    existing_paths = {d.get("DepotPath", {}).get("$value") for d in rdeps if isinstance(d, dict)}
    for dep_path, dep_flag in (
        (sermo_depot, "Obligatory"),
        (lip_depot, "Soft"),
    ):
        if dep_path not in existing_paths:
            rdeps.append(_str_resref(dep_path, flags=dep_flag))
    return doc


def _build_sermo_npc_ent(
    source_ent_doc: dict[str, Any],
    out_ent_depot: str,
    app_depot: str,
) -> dict[str, Any]:
    doc = copy.deepcopy(source_ent_doc)
    doc["Header"]["ArchiveFileName"] = out_ent_depot
    rc = doc["Data"]["RootChunk"]
    rc["defaultAppearance"] = _cname("default")
    rc["appearances"] = [
        {
            "$type": "entTemplateAppearance",
            "appearanceName": _cname("default"),
            "appearanceResource": _str_resref(app_depot, flags="Soft"),
            "name": _cname("default"),
        }
    ]
    return doc


def _build_workspot_anchor_ent(
    chair_ent_doc: dict[str, Any],
    shutters_ent_doc: dict[str, Any],
    anchor_depot_path: str,
    workspot_depot_path: str,
    comp_id: str,
) -> dict[str, Any]:
    doc = copy.deepcopy(chair_ent_doc)
    rc = doc["Data"]["RootChunk"]

    mapper_tmpl = None
    for c in _get_resolved_chunk_list({"compiledData": rc["compiledData"], "components": rc["components"]}):
        if c.get("$type") == "WorkspotMapperComponent":
            mapper_tmpl = c
            break
    if mapper_tmpl is None:
        raise RuntimeError("WorkspotMapperComponent not found in q001_ripperdoc_chair.ent")

    ws_comp_tmpl = None
    for c in shutters_ent_doc["Data"]["RootChunk"]["components"]:
        if c.get("$type") == "workWorkspotResourceComponent":
            ws_comp_tmpl = copy.deepcopy(c)
            break
    if ws_comp_tmpl is None:
        raise RuntimeError("workWorkspotResourceComponent not found in workspots_shutters.ent")

    ws_comp_tmpl["id"] = comp_id
    ws_comp_tmpl["name"] = _cname("workspot")
    ws_comp_tmpl["isReplicable"] = 0
    ws_comp_tmpl["shouldCrouch"] = 0
    ws_comp_tmpl["syncSlotName"] = _cname("None")
    ws_comp_tmpl["parentTransform"] = None
    ws_comp_tmpl["localTransform"] = {
        "$type": "WorldTransform",
        "Orientation": {"$type": "Quaternion", "i": 0, "j": 0, "k": 0, "r": 1},
        "Position": {
            "$type": "WorldPosition",
            "x": {"$type": "FixedPoint", "Bits": 0},
            "y": {"$type": "FixedPoint", "Bits": 0},
            "z": {"$type": "FixedPoint", "Bits": 0},
        },
    }
    ws_comp_tmpl["workspotResource"] = _str_resref(workspot_depot_path, flags="Default")

    mapper_comp = copy.deepcopy(mapper_tmpl)
    mapper_id = str(int(comp_id) + 1)
    mapper_comp["id"] = mapper_id

    root_game_obj = copy.deepcopy(rc["entity"]["Data"])
    root_game_obj["tags"] = {"$type": "redTagList", "tags": []}

    handle_counter = [0]
    ch_ws, cp_ws = _split_chunk_and_comp_handles(ws_comp_tmpl, handle_counter)
    ch_mp, cp_mp = _split_chunk_and_comp_handles(mapper_comp, handle_counter)
    ch_go, cp_go = _split_chunk_and_comp_handles(root_game_obj, handle_counter)

    doc["Header"]["ArchiveFileName"] = anchor_depot_path
    rc["entity"] = {"HandleId": str(handle_counter[0]), "Data": cp_go}
    rc["components"] = [cp_ws, cp_mp]
    rc["compiledData"] = {
        "BufferId": "0",
        "Flags": 7471104,
        "Type": "WolvenKit.RED4.Archive.Buffer.RedPackage, WolvenKit.RED4, Version=9.1.1.0, Culture=neutral, PublicKeyToken=null",
        "Data": {
            "Version": 4,
            "Sections": 6,
            "CruidIndex": 0,
            "CruidDict": {
                "0": "0",
                "1": comp_id,
                "2": mapper_id,
            },
            "Chunks": [ch_go, ch_ws, ch_mp],
        },
    }
    rc["appearances"] = []
    rc["resolvedDependencies"] = [_str_resref(workspot_depot_path, flags="Default")]
    return doc


def _build_conversational_workspot(
    base_ws_doc: dict[str, Any],
    *,
    archive_depot_path: str,
    rig_depot: str,
    animset_depots: list[str],
    idle_anim_name: str,
    idle_clips_spec: list[tuple[int, str, float]],
    gesture_clips_spec: list[tuple[int, str]],
    valid_clip_names: set[str],
) -> dict[str, Any]:
    doc = copy.deepcopy(base_ws_doc)
    doc["Header"]["ArchiveFileName"] = archive_depot_path
    wt = doc["Data"]["RootChunk"]["workspotTree"]["Data"]

    for _, cname, _ in idle_clips_spec:
        if cname not in valid_clip_names:
            raise KeyError(f"Idle clip '{cname}' not found in verified animsets")
    for _, cname in gesture_clips_spec:
        if cname not in valid_clip_names:
            raise KeyError(f"Gesture clip '{cname}' not found in verified animsets")

    patched_entry = None
    for fa in wt.get("finalAnimsets", []):
        if fa.get("rig", {}).get("DepotPath", {}).get("$value") == rig_depot:
            fa["animations"] = {
                "$type": "animAnimSetup",
                "cinematics": [
                    {
                        "$type": "animAnimSetupEntry",
                        "animSet": _str_resref(ap, flags="Default"),
                        "priority": 200,
                        "variableNames": [],
                    }
                    for ap in animset_depots
                ],
                "gameplay": [],
                "hash": jali.fnv1a_64_str(animset_depots),
            }
            fa["loadingHandles"] = [_str_resref(ap, flags="Default") for ap in animset_depots]
            patched_entry = fa
            break
    if patched_entry is None:
        raise RuntimeError(f"Rig '{rig_depot}' entry not found in finalAnimsets")
    wt["finalAnimsets"] = [patched_entry]
    wt["customTransitionAnims"] = []

    hid_seq = 5

    def next_hid() -> str:
        nonlocal hid_seq
        val = str(hid_seq)
        hid_seq += 1
        return val

    def make_anim_clip(entry_id: int, anim_name: str, blend_out: float = 0.5) -> dict[str, Any]:
        return {
            "HandleId": next_hid(),
            "Data": {
                "$type": "workAnimClip",
                "animName": _cname(anim_name),
                "blendOutTime": blend_out,
                "flags": 2,
                "id": {"$type": "workWorkEntryId", "id": entry_id},
            },
        }

    idle_clips = [make_anim_clip(eid, nm, 0.5) for eid, nm, _ in idle_clips_spec]
    idle_weights = [w for _, _, w in idle_clips_spec]
    gesture_clips = [make_anim_clip(eid, nm, 0.5) for eid, nm in gesture_clips_spec]
    uniform_w = 1.0 / float(len(gesture_clips))
    gesture_weights = [uniform_w] * len(gesture_clips)

    root_hid = next_hid()
    idle_seq_hid = next_hid()
    idle_rand_hid = next_hid()
    gest_rand_hid = next_hid()

    root_list = [
        {
            "HandleId": idle_seq_hid,
            "Data": {
                "$type": "workSequence",
                "category": "Any",
                "disableAutoTransition": 0,
                "flags": 0,
                "id": {"$type": "workWorkEntryId", "id": 2},
                "idleAnim": _cname(idle_anim_name),
                "list": [
                    {
                        "HandleId": idle_rand_hid,
                        "Data": {
                            "$type": "workRandomList",
                            "disableAutoTransition": 0,
                            "dontRepeatLastAnims": 1,
                            "flags": 0,
                            "id": {"$type": "workWorkEntryId", "id": 3},
                            "idleAnim": _cname("None"),
                            "list": idle_clips,
                            "maxClips": 2,
                            "minClips": 1,
                            "pauseBetweenLength": 1.2,
                            "pauseBlendOutTime": 0.5,
                            "pauseLengthDeviation": 0.6,
                            "weights": idle_weights,
                        },
                    }
                ],
                "loopInfinitely": 1,
                "previousLoopInfinitely": 1,
            },
        },
        {
            "HandleId": gest_rand_hid,
            "Data": {
                "$type": "workRandomList",
                "disableAutoTransition": 0,
                "dontRepeatLastAnims": 1,
                "flags": 0,
                "id": {"$type": "workWorkEntryId", "id": 20},
                "idleAnim": _cname(idle_anim_name),
                "list": gesture_clips,
                "maxClips": 1,
                "minClips": 1,
                "pauseBetweenLength": 0.0,
                "pauseBlendOutTime": 0.5,
                "pauseLengthDeviation": 0.0,
                "weights": gesture_weights,
            },
        },
    ]

    wt["rootEntry"] = {
        "HandleId": root_hid,
        "Data": {
            "$type": "workSequence",
            "category": "Any",
            "disableAutoTransition": 0,
            "flags": 0,
            "id": {"$type": "workWorkEntryId", "id": 1},
            "idleAnim": _cname("None"),
            "list": root_list,
            "loopInfinitely": 1,
            "previousLoopInfinitely": 1,
        },
    }
    max_entry_id = max([e[0] for e in idle_clips_spec] + [e[0] for e in gesture_clips_spec])
    wt["useTimeLimitForSequences"] = 0
    wt["idCounter"] = max_entry_id
    wt["inertializationDurationEnter"] = 0.5
    wt["inertializationDurationExitNatural"] = 0.5
    wt["autoTransitionBlendTime"] = 0.5
    return doc


def _build_holo_record_lights_ent() -> dict[str, Any]:
    if not DONOR_CASE_ENT.is_file():
        raise FileNotFoundError(f"Donor entity template not found at {DONOR_CASE_ENT}")
    case_tmpl = json.loads(DONOR_CASE_ENT.read_text(encoding="utf-8"))
    base_light_tmpl = case_tmpl["Data"]["RootChunk"]["components"][2]

    def make_light(cid: str, name: str, rgb: tuple[int, int, int], intensity: int, radius: float, pos: tuple[float, float, float]) -> dict[str, Any]:
        comp = copy.deepcopy(base_light_tmpl)
        comp["id"] = cid
        comp["name"]["$value"] = name
        comp["isEnabled"] = 1
        comp["color"]["Red"] = rgb[0]
        comp["color"]["Green"] = rgb[1]
        comp["color"]["Blue"] = rgb[2]
        comp["color"]["Alpha"] = 255
        comp["intensity"] = intensity
        comp["radius"] = radius
        comp["autoHideDistance"] = 95.0
        _set_pos_meters(comp, pos[0], pos[1], pos[2])
        return comp

    lights = [
        make_light("981000000000000701", "icarus_rec_key_light", (255, 224, 196), 125, 3.8, (0.42, 0.92, 1.78)),
        make_light("981000000000000702", "icarus_rec_rim_light", (85, 195, 255), 90, 3.5, (-0.62, -0.35, 1.72)),
    ]

    doc = copy.deepcopy(case_tmpl)
    doc["Header"]["ArchiveFileName"] = SALGADO_LIGHTS_DEPOT
    root = doc["Data"]["RootChunk"]
    game_obj = copy.deepcopy(root["compiledData"]["Data"]["Chunks"][0])
    root["entity"]["HandleId"] = "999"

    cruid_dict: dict[str, str] = {"0": "0"}
    chunks: list[dict[str, Any]] = [game_obj]
    for idx, comp in enumerate(lights, start=1):
        cruid_dict[str(idx)] = str(comp["id"])
        chunks.append(copy.deepcopy(comp))

    pkg = root["compiledData"]["Data"]
    pkg["CruidDict"] = cruid_dict
    pkg["Chunks"] = chunks
    root["components"] = copy.deepcopy(lights)
    root["resolvedDependencies"] = []
    return doc


def generate_all() -> None:
    if not WOLVENKIT_CLI.is_file():
        raise FileNotFoundError(f"WolvenKit.CLI.exe not found at {WOLVENKIT_CLI}")
    if not GAMEDATA_ARC.is_file() or not APP_ARC.is_file():
        raise FileNotFoundError("Cyberpunk 2077 basegame archives not found.")

    for d in (OUT_AG_DIR, OUT_ANIM_DIR, OUT_CHAR_DIR, OUT_ENT_DIR, OUT_WS_DIR):
        d.mkdir(parents=True, exist_ok=True)

    with tempfile.TemporaryDirectory(prefix="icarus_salgado_studio_") as tmp:
        tmp_path = Path(tmp)
        wav_dir = tmp_path / "wavs"
        raw_dir = tmp_path / "raw"
        flat_dir = tmp_path / "flat"
        json_dir = tmp_path / "json"
        rt_dir = tmp_path / "rt"
        rt_re = tmp_path / "rt_re"
        for d in (wav_dir, raw_dir, flat_dir, json_dir, rt_dir, rt_re):
            d.mkdir(parents=True, exist_ok=True)

        print("[1/4] Generating JALI 30 FPS lip-sync + IcarusSalgado Sermo AnimGraph...")
        man_donors = jali.unbundle_and_serialize_donors(
            wk_cli=WOLVENKIT_CLI,
            gender="man",
            rig_regex=r"h0_022_ma_c__older_skeleton\.rig",
        )
        rig_doc = man_donors["h0_022_ma_c__older_skeleton.rig"]
        track_names = [t["$value"] for t in rig_doc["Data"]["RootChunk"]["trackNames"]]
        num_joints = len(rig_doc["Data"]["RootChunk"]["boneNames"])

        ffmpeg_bin = gia._find_ffmpeg()
        es_text_by_id = {line["id"]: line["es_sub"] for line in gia.ACT1_S2_LINES + gia.ACT2_S1_LINES + gia.ACT2_S3_LINES + gia.ACT5_S1_LINES}

        clip_specs: list[dict[str, Any]] = []
        csv_rows: list[tuple[int, int, str]] = []
        for clip_id, clip_name, emotion, text_es in STUDIO_MONOLOGUES:
            wav_p = wav_dir / f"{clip_name}.wav"
            _synth_studio_wav(text_es, wav_p)
            clip_specs.append(
                {
                    "name": clip_name,
                    "audio_path": wav_p,
                    "text": text_es,
                    "lang": "es",
                    "emotion": emotion,
                }
            )
            csv_rows.append((1, clip_id, clip_name))
            csv_rows.append((2, clip_id, clip_name))

        for clip_id, line_id, emotion in SALGADO_SPEECH_SPECS:
            ogg_p = AUDIO_ES_DIR / f"{line_id}.ogg"
            if not ogg_p.is_file():
                raise FileNotFoundError(f"Missing Salgado speech OGG for JALI alignment: {ogg_p}")
            wav_p = wav_dir / f"{line_id}.wav"
            subprocess.run(
                [ffmpeg_bin, "-y", "-loglevel", "error", "-i", str(ogg_p), "-ar", "16000", "-ac", "1", str(wav_p)],
                check=True,
            )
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
            csv_rows.append((2, clip_id, line_id))

        anims_json, stats = jali.build_lipsync_anims_json(
            template_anims_json=man_donors["generic_facial_additives.anims"],
            rig_depot_path=SALGADO_RIG_DEPOT,
            rig_track_names=track_names,
            num_joints=num_joints,
            archive_depot_path=SALGADO_LIP_DEPOT,
            clips=clip_specs,
        )
        for st in stats:
            print(f"    {st['name']:32s} dur={st['duration']:5.2f}s frames={st['frames']:3d} phonemes={st['phonemes']:3d}")

        csv_json = jali.build_lipsync_csv_json(man_donors["facial_reactions_male.csv"], SALGADO_CSV_DEPOT, csv_rows)
        ag_json = jali.build_live_sermo_animgraph_json(
            man_donors["man_average_sermo.animgraph"],
            SALGADO_AG_DEPOT,
            SALGADO_CSV_DEPOT,
            feature_name="IcarusLipSync",
            feature_class="AnimFeature_IcarusLipSync",
        )

        print("[2/4] Unbundling Dr. Salgado donor (.app/.ent), male workspot & animset...")
        _run_wkit([
            "unbundle",
            str(APP_ARC),
            "-o",
            str(raw_dir),
            "-r",
            r"(appearances\\citizen\\citizen__corporat_ma\.app|entities\\citizen\\citizen__corporat_ma\.ent)$",
        ])
        _run_wkit([
            "unbundle",
            str(GAMEDATA_ARC),
            "-o",
            str(raw_dir),
            "-r",
            r"(q001_ripperdoc_chair\.ent|workspots_shutters\.ent)$",
        ])
        _run_wkit([
            "unbundle",
            str(MEM_RES_ARC),
            "-o",
            str(raw_dir),
            "-r",
            r"generic__stand_ground__stand_around__08\.workspot$",
        ])
        _run_wkit([
            "unbundle",
            str(ANIM_ARC),
            "-o",
            str(raw_dir),
            "-r",
            r"generic_male_average__stand__2h_front__01\.anims$",
        ])

        raw_files = sorted(p for p in raw_dir.rglob("*") if p.is_file())
        for rf in raw_files:
            short_f = flat_dir / rf.name
            shutil.copy2(rf, short_f)
            _run_wkit(["convert", "serialize", str(short_f), "-o", str(json_dir)])

        def load_json(name: str) -> dict[str, Any]:
            hits = list(json_dir.glob(f"{name}.json"))
            if not hits:
                raise FileNotFoundError(f"Missing serialized JSON for {name}")
            return json.loads(hits[0].read_text(encoding="utf-8"))

        male_clips: set[str] = set()
        maj = load_json("generic_male_average__stand__2h_front__01.anims")
        for ent in maj["Data"]["RootChunk"]["animations"]:
            male_clips.add(ent["Data"]["animation"]["Data"]["name"]["$value"])

        salgado_app_doc = _build_sermo_npc_app(
            load_json("citizen__corporat_ma.app"),
            "_sts_std_arr_06_target",
            SALGADO_APP_DEPOT,
            SALGADO_AG_DEPOT,
            SALGADO_LIP_DEPOT,
        )
        salgado_ent_doc = _build_sermo_npc_ent(
            load_json("citizen__corporat_ma.ent"),
            SALGADO_ENT_DEPOT,
            SALGADO_APP_DEPOT,
        )
        salgado_ws_doc = _build_conversational_workspot(
            load_json("generic__stand_ground__stand_around__08.workspot"),
            archive_depot_path=SALGADO_WS_DEPOT,
            rig_depot=MAN_BASE_RIG,
            animset_depots=[MALE_2H_FRONT_ANIMS],
            idle_anim_name="stand__2h_front__01",
            idle_clips_spec=SALGADO_IDLE_CLIPS,
            gesture_clips_spec=SALGADO_GESTURE_CLIPS,
            valid_clip_names=male_clips,
        )
        salgado_anchor_doc = _build_workspot_anchor_ent(
            load_json("q001_ripperdoc_chair.ent"),
            load_json("workspots_shutters.ent"),
            SALGADO_WS_ANCHOR_DEPOT,
            SALGADO_WS_DEPOT,
            "981000000000000101",
        )
        salgado_lights_doc = _build_holo_record_lights_ent()

        print("[3/4] Writing 8 CR2W JSON artifacts and auditing 0 ep1 references...")
        written: list[tuple[Path, dict[str, Any], bool]] = [
            (OUT_AG_DIR / "icarus_salgado_sermo.animgraph.json", ag_json, False),
            (OUT_ANIM_DIR / "icarus_salgado_lipsync.anims.json", anims_json, True),
            (OUT_ANIM_DIR / "icarus_salgado_lipsync_db.csv.json", csv_json, False),
            (OUT_CHAR_DIR / "icarus_salgado.app.json", salgado_app_doc, True),
            (OUT_CHAR_DIR / "icarus_salgado.ent.json", salgado_ent_doc, False),
            (OUT_WS_DIR / "icarus_salgado_loop.workspot.json", salgado_ws_doc, False),
            (OUT_ENT_DIR / "icarus_ws_salgado.ent.json", salgado_anchor_doc, False),
            (OUT_ENT_DIR / "icarus_holo_record_lights.ent.json", salgado_lights_doc, False),
        ]
        for out_p, data, compact in written:
            txt = json.dumps(data, ensure_ascii=False) if compact else json.dumps(data, indent=2, ensure_ascii=False)
            if re.search(r'(?:^|["\\/])ep1[\\/]', txt, re.I):
                raise RuntimeError(f"Forbidden ep1\\ reference found in {out_p.name}")
            out_p.write_text(txt, encoding="utf-8")

        print(f"[4/4] Verifying CR2W roundtrip deserialize+serialize on {len(written)} files...")
        for src_p, _, _ in written:
            bin_name = src_p.name[:-5]
            _run_wkit(["convert", "deserialize", str(src_p), "-o", str(rt_dir)])
            bin_p = rt_dir / bin_name
            if not bin_p.is_file() or bin_p.stat().st_size < 32:
                raise RuntimeError(f"Deserialized binary empty/missing for {src_p.name}")
            _run_wkit(["convert", "serialize", str(bin_p), "-o", str(rt_re)])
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
        print("[DONE] Dr. Tomas Salgado + JALI + workspot + studio lights verified (0 ep1).")
    except Exception as exc:
        print(f"[ERROR] {exc}", file=sys.stderr)
        sys.exit(1)
