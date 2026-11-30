"""
Generates CR2W assets for Act II Scene 2.2 & 2.2B (Border Quarantine Substation +
Four Seconds in the Blackwall Limbo with Alt Cunningham — 100% Base Game 2.x, 0 ep1):

  wolvenkit_src/archive/project_icarus/
    animgraphs/icarus_alt_sermo.animgraph.json         (Woman Sermo + AnimFeature_IcarusLipSync)
    animations/icarus_alt_lipsync.anims.json           (7 JALI 30 FPS Spanish lines for Alt)
    animations/icarus_alt_lipsync_db.csv.json          (Bank 1 lookup CSV)
    characters/icarus_alt.app.json                     (Alt cyberspace_visible_shader -> default)
    characters/icarus_alt.ent.json                     (Entity wired to icarus_alt.app)
    workspots/icarus_alt_loop.workspot.json            (Serene female idles + gestures, 1:1 loadingHandles)
    entities/icarus_ws_alt.ent.json                    (Invisible workspot anchor)
    entities/icarus_substation_rig.ent.json            (2044 physical isolation bridge & breakers)
    entities/icarus_blackwall_limbo.ent.json           (Enclosed crimson/cyan Limbo walkway Z=0.0)

Every CR2W artifact is roundtrip-verified via WolvenKit.CLI convert deserialize + serialize
and audited for 0 ep1 references.
"""

from __future__ import annotations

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
import generate_icarus_workshop_entities as ws_ent  # noqa: E402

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

ALT_AG_DEPOT = "project_icarus\\animgraphs\\icarus_alt_sermo.animgraph"
ALT_LIP_DEPOT = "project_icarus\\animations\\icarus_alt_lipsync.anims"
ALT_CSV_DEPOT = "project_icarus\\animations\\icarus_alt_lipsync_db.csv"
ALT_APP_DEPOT = "project_icarus\\characters\\icarus_alt.app"
ALT_ENT_DEPOT = "project_icarus\\characters\\icarus_alt.ent"
ALT_WS_DEPOT = "project_icarus\\workspots\\icarus_alt_loop.workspot"
ALT_WS_ANCHOR_DEPOT = "project_icarus\\entities\\icarus_ws_alt.ent"
SUBSTATION_RIG_DEPOT = "project_icarus\\entities\\icarus_substation_rig.ent"
BLACKWALL_LIMBO_DEPOT = "project_icarus\\entities\\icarus_blackwall_limbo.ent"

ALT_RIG_DEPOT = "base\\characters\\head\\wa\\h0_001_wa_c__alt\\h0_001_wa_c__alt_skeleton.rig"
WOMAN_BASE_RIG = "base\\characters\\base_entities\\woman_base\\woman_base.rig"
ALT_FLY_ANIMS = "base\\animations\\npc\\main_characters\\alt\\interacive_scene\\alt__stand__2h_on_sides__01.anims"

ALT_IDLE_CLIPS: list[tuple[int, str, float]] = [
    (4, "alt__flies__2h_on_sides__01", 1.00),
]

# Kept anchored strictly on alt__flies__2h_on_sides__01 so Alt hovers smoothly with zero Z-snap;
# live JALI 30 FPS lip-sync on face_rig + LookAt drive full facial/head performance.
ALT_GESTURE_CLIPS: list[tuple[int, str]] = [
    (21, "alt__flies__2h_on_sides__01"),
]

ALT_SPEECH_SPECS: list[tuple[int, str, str]] = [
    (1, "icarus_a2_s2_alt_intro", "serious"),
    (2, "icarus_a2_s2_alt_ans_who", "analytical"),
    (3, "icarus_a2_s2_alt_ans_beyond_1", "analytical"),
    (4, "icarus_a2_s2_alt_ans_beyond_2", "concerned"),
    (5, "icarus_a2_s2_alt_ans_why_1", "serious"),
    (6, "icarus_a2_s2_alt_ans_why_2", "serious"),
    (7, "icarus_a2_s2_alt_ans_accept", "concerned"),
]

# Verified Base-Game Meshes (0 ep1)
MESH_TABLE_B = "base\\environment\\decoration\\furniture\\outdoor\\poor_utility_table\\poor_utility_table_b.mesh"
MESH_CYBERDECK_BASE = "base\\environment\\decoration\\unique\\quest\\q108\\q108_cyberdeck\\q108_cyberdeck_a_base_a.mesh"
MESH_CYBERDECK_SCR = "base\\environment\\decoration\\unique\\quest\\q108\\q108_cyberdeck\\q108_cyberdeck_a_screen_a.mesh"
MESH_DATA_TERM_NEO = "base\\environment\\decoration\\electronics\\devices\\device_data_terminal\\device_data_terminal_c_neomilitary.mesh"
MESH_CTRL_PANEL = "base\\environment\\decoration\\electronics\\devices\\circuit_device\\hardware_control_panel_a.mesh"
MESH_ELEC_H = "base\\environment\\decoration\\public_utility\\generator\\electrical_box\\electrical_box_h.mesh"
MESH_ELEC_D = "base\\environment\\decoration\\public_utility\\generator\\electrical_box\\electrical_box_d.mesh"
MESH_SRV_ENTROPY = "base\\environment\\decoration\\electronics\\hardware\\server_entropy\\server_entropy_a.mesh"
MESH_SRV_MIL = "base\\environment\\decoration\\electronics\\hardware\\server_neomilitarism\\server_militarism_a.mesh"
MESH_LAMP_F = "base\\environment\\decoration\\lighting\\residential\\poor_desk_lamp\\poor_desk_lamp_f.mesh"

# Authentic Base-Game Cyberspace & Blackwall Meshes (0 ep1)
MESH_BLACK_BOX = "base\\items\\quest\\q110__misc\\q110_black_box.mesh"
MESH_CS_BRIDGE = "base\\environment\\quests\\q116_mikoshi_cyberspace\\mikoshi_cs_bridge_l500_mid_a.mesh"
MESH_CS_SOUP2 = "base\\fx\\meshes\\cyberparticles\\cyberparticles_triangle_soup2.mesh"
MESH_CS_SPIRE = "base\\fx\\meshes\\cyberparticles\\mikoshi_structures_altair.mesh"


def _ogg_to_wav16k(ffmpeg_bin: str, src_ogg: Path, dst_wav: Path) -> None:
    if not src_ogg.is_file():
        raise FileNotFoundError(f"Missing Alt speech OGG for JALI alignment: {src_ogg}")
    subprocess.run(
        [ffmpeg_bin, "-y", "-loglevel", "error", "-i", str(src_ogg), "-ar", "16000", "-ac", "1", "-c:a", "pcm_s16le", str(dst_wav)],
        check=True,
    )


def _patch_alt_cyberspace_ent(source_ent_doc: dict[str, Any], out_ent_depot: str, app_depot: str) -> dict[str, Any]:
    """Builds icarus_alt.ent from base alt_cyberspace.ent, preserving PointCloudCamera00 + PointCloudView_Main + FX_alt."""
    doc = salgado_gen._build_sermo_npc_ent(source_ent_doc, out_ent_depot, app_depot)
    rc = doc["Data"]["RootChunk"]

    for dep in rc.get("resolvedDependencies", []):
        dp = dep.get("DepotPath", {})
        if isinstance(dp, dict) and dp.get("$value") == "base\\characters\\appearances\\main_npc\\alt.app":
            dp["$value"] = app_depot

    def _enable_alt_fade_autospawn(obj: Any) -> int:
        patched = 0
        if isinstance(obj, dict):
            if obj.get("$type") == "entEffectDesc":
                en = (obj.get("effectName") or {}).get("$value")
                if en in ("alt_default", "alt_fade_in"):
                    obj["isAutoSpawn"] = 1
                    patched += 1
            for v in obj.values():
                patched += _enable_alt_fade_autospawn(v)
        elif isinstance(obj, list):
            for v in obj:
                patched += _enable_alt_fade_autospawn(v)
        return patched

    hits = _enable_alt_fade_autospawn(rc.get("components", [])) + _enable_alt_fade_autospawn(
        (rc.get("compiledData") or {}).get("Data", {}).get("Chunks", [])
    )
    if hits < 2:
        raise RuntimeError(f"Expected FX_alt autospawn effectDescs in alt_cyberspace.ent, patched={hits}")
    return doc


def _build_blackwall_limbo_shell(case_tmpl: dict[str, Any], out_path: Path) -> dict[str, Any]:
    """Grand hermetically sealed Vantablack + Crimson Blackwall cyberspace chamber centered around (0,0,0), Z=0.0 walk surface."""
    base_mesh_tmpl = case_tmpl["Data"]["RootChunk"]["components"][0]
    base_light_tmpl = case_tmpl["Data"]["RootChunk"]["components"][2]

    meshes: list[dict[str, Any]] = [
        # 1. Hermetic 44m x 52m x 24m Vantablack chamber (Min=(-1,-1,0), Max=(0,0,1)) -> blocks all Night City sky leaks
        {"name": "icarus_limbo_vb_floor", "mesh": MESH_BLACK_BOX, "appearance": "vantablack", "pos": (22.0, 26.0, -0.55), "scale": (44.0, 52.0, 0.50), "yaw": 0.0},
        {"name": "icarus_limbo_vb_ceil", "mesh": MESH_BLACK_BOX, "appearance": "vantablack", "pos": (22.0, 26.0, 22.00), "scale": (44.0, 52.0, 1.00), "yaw": 0.0},
        {"name": "icarus_limbo_vb_wall_n", "mesh": MESH_BLACK_BOX, "appearance": "vantablack", "pos": (22.0, 26.5, -1.00), "scale": (44.0, 1.0, 24.0), "yaw": 0.0},
        {"name": "icarus_limbo_vb_wall_s", "mesh": MESH_BLACK_BOX, "appearance": "vantablack", "pos": (22.0, -25.5, -1.00), "scale": (44.0, 1.0, 24.0), "yaw": 0.0},
        {"name": "icarus_limbo_vb_wall_w", "mesh": MESH_BLACK_BOX, "appearance": "vantablack", "pos": (-21.5, 26.0, -1.00), "scale": (1.0, 52.0, 24.0), "yaw": 0.0},
        {"name": "icarus_limbo_vb_wall_e", "mesh": MESH_BLACK_BOX, "appearance": "vantablack", "pos": (22.5, 26.0, -1.00), "scale": (1.0, 52.0, 24.0), "yaw": 0.0},
        # 2. Central Mikoshi cyberspace bridge walkway leading directly toward floating Alt (top Z = 0.00)
        {"name": "icarus_limbo_bridge", "mesh": MESH_CS_BRIDGE, "appearance": "default", "pos": (0.0, 14.0, 0.00), "scale": (1.0, 1.0, 1.0), "yaw": 0.0},
        # 3. Towering Crimson Blackwall layers & floor grid from q110_blackwall.ent
        {"name": "icarus_limbo_bw_floor", "mesh": MESH_CS_SOUP2, "appearance": "blackwall_floor", "pos": (0.0, 6.0, -0.04), "scale": (1.0, 1.0, 1.0), "yaw": 0.0},
        {"name": "icarus_limbo_bw_01", "mesh": MESH_CS_SOUP2, "appearance": "blackwall", "pos": (0.0, 15.0, -0.50), "scale": (1.0, 1.0, 1.0), "yaw": 0.0},
        {"name": "icarus_limbo_bw_02", "mesh": MESH_CS_SOUP2, "appearance": "blackwall_2nd", "pos": (0.0, 16.2, -0.50), "scale": (1.0, 1.0, 1.0), "yaw": 0.0},
        {"name": "icarus_limbo_bw_03", "mesh": MESH_CS_SOUP2, "appearance": "blackwall_3rd", "pos": (0.0, 17.5, -0.50), "scale": (1.0, 1.0, 1.0), "yaw": 0.0},
        # 4. Grand Cyberspace Platforms & Pillars (q110_platforms.ent) centered under/around Alt
        {"name": "icarus_limbo_plat_top", "mesh": MESH_CS_SOUP2, "appearance": "cyberplatform_top", "pos": (0.0, 4.2, -0.35), "scale": (1.2, 1.2, 1.2), "yaw": 0.0},
        {"name": "icarus_limbo_plat_bot", "mesh": MESH_CS_SOUP2, "appearance": "cyberplatform_bottom", "pos": (0.0, 4.2, -4.00), "scale": (1.2, 1.2, 1.2), "yaw": 0.0},
        {"name": "icarus_limbo_plat_pil_w", "mesh": MESH_CS_SOUP2, "appearance": "cyberplatform_pillars", "pos": (-12.0, 4.2, -4.00), "scale": (1.0, 1.0, 1.0), "yaw": 0.0},
        {"name": "icarus_limbo_plat_pil_e", "mesh": MESH_CS_SOUP2, "appearance": "cyberplatform_pillars", "pos": (12.0, 4.2, -4.00), "scale": (1.0, 1.0, 1.0), "yaw": 0.0},
        # 5. Four flanking Mikoshi cyberspace spires (well outside central sightline)
        {"name": "icarus_limbo_spire_nw", "mesh": MESH_CS_SPIRE, "appearance": "default", "pos": (-9.5, 9.5, -0.50), "scale": (1.0, 1.0, 1.0), "yaw": 20.0},
        {"name": "icarus_limbo_spire_ne", "mesh": MESH_CS_SPIRE, "appearance": "default", "pos": (9.5, 9.5, -0.50), "scale": (1.0, 1.0, 1.0), "yaw": -20.0},
        {"name": "icarus_limbo_spire_sw", "mesh": MESH_CS_SPIRE, "appearance": "default", "pos": (-9.5, -4.5, -0.50), "scale": (1.0, 1.0, 1.0), "yaw": -15.0},
        {"name": "icarus_limbo_spire_se", "mesh": MESH_CS_SPIRE, "appearance": "default", "pos": (9.5, -4.5, -0.50), "scale": (1.0, 1.0, 1.0), "yaw": 15.0},
    ]

    limbo_lights = [
        ("icarus_limbo_lt_bw_nw", "985000000000003101", (255, 24, 52), 450, 14.0, (-6.00, 10.50, 4.20), 140.0),
        ("icarus_limbo_lt_bw_ne", "985000000000003102", (255, 24, 52), 450, 14.0, (6.00, 10.50, 4.20), 140.0),
        ("icarus_limbo_lt_bw_sw", "985000000000003103", (255, 20, 46), 340, 12.0, (-5.50, -3.50, 3.50), 140.0),
        ("icarus_limbo_lt_bw_se", "985000000000003104", (255, 20, 46), 340, 12.0, (5.50, -3.50, 3.50), 140.0),
        ("icarus_limbo_lt_alt_key", "985000000000003105", (255, 205, 130), 280, 9.0, (0.00, 2.20, 2.95), 140.0),
        ("icarus_limbo_lt_alt_halo", "985000000000003106", (80, 225, 255), 240, 8.5, (0.00, 5.20, 2.65), 140.0),
    ]
    limbo_cols = [
        ("icarus_limbo_col_floor", "985000000000003201", "1101", "1201", (16.00, 20.00, 0.25), (0.00, 0.00, -0.25)),
        ("icarus_limbo_col_wall_n", "985000000000003202", "1102", "1202", (16.00, 0.30, 4.00), (0.00, 10.00, 3.50)),
        ("icarus_limbo_col_wall_s", "985000000000003203", "1103", "1203", (16.00, 0.30, 4.00), (0.00, -9.00, 3.50)),
        ("icarus_limbo_col_wall_w", "985000000000003204", "1104", "1204", (0.30, 20.00, 4.00), (-8.50, 0.00, 3.50)),
        ("icarus_limbo_col_wall_e", "985000000000003205", "1105", "1205", (0.30, 20.00, 4.00), (8.50, 0.00, 3.50)),
    ]
    doc = arch_ent._assemble_entity(
        case_tmpl,
        base_mesh_tmpl,
        base_light_tmpl,
        BLACKWALL_LIMBO_DEPOT,
        limbo_cols,
        limbo_lights,
        meshes,
        985000000000004000,
        out_path,
    )

    def _set_cyberspace_render_mask(comp_list: list[dict[str, Any]]) -> None:
        for c in comp_list:
            if isinstance(c, dict) and c.get("$type") == "entMeshComponent":
                c["renderSceneLayerMask"] = "Default, Cyberspace"
                c["castShadows"] = "Never"
                c["castLocalShadows"] = "Never"
                c["castRayTracedGlobalShadows"] = "Never"

    rc = doc["Data"]["RootChunk"]
    _set_cyberspace_render_mask(rc.get("components", []))
    _set_cyberspace_render_mask((rc.get("compiledData") or {}).get("Data", {}).get("Chunks", []))
    out_path.write_text(json.dumps(doc, indent=2, ensure_ascii=False), encoding="utf-8")
    return doc


def generate_all() -> None:
    if not WOLVENKIT_CLI.is_file():
        raise FileNotFoundError(f"WolvenKit.CLI.exe not found at {WOLVENKIT_CLI}")
    if not GAMEDATA_ARC.is_file() or not APP_ARC.is_file():
        raise FileNotFoundError("Cyberpunk 2077 basegame archives not found.")
    if not DONOR_CASE_ENT.is_file():
        raise FileNotFoundError(f"Donor case entity not found at {DONOR_CASE_ENT}")

    ffmpeg_bin = gia._find_ffmpeg()
    es_text_by_id = {line["id"]: line["es_sub"] for line in gia.ACT2_S2_LINES}

    for d in (OUT_AG_DIR, OUT_ANIM_DIR, OUT_CHAR_DIR, OUT_ENT_DIR, OUT_WS_DIR):
        d.mkdir(parents=True, exist_ok=True)

    with tempfile.TemporaryDirectory(prefix="icarus_alt_") as tmp:
        tmp_path = Path(tmp)
        wav_dir = tmp_path / "wavs"
        raw_dir = tmp_path / "raw"
        flat_dir = tmp_path / "flat"
        json_dir = tmp_path / "json"
        rt_dir = tmp_path / "rt"
        rt_re = tmp_path / "rt_re"
        for d in (wav_dir, raw_dir, flat_dir, json_dir, rt_dir, rt_re):
            d.mkdir(parents=True, exist_ok=True)

        print("[1/4] Generating JALI 30 FPS lip-sync for Alt Cunningham (7 lines) + Woman Sermo AnimGraph...")
        woman_donors = jali.unbundle_and_serialize_donors(
            wk_cli=WOLVENKIT_CLI,
            gender="woman",
            rig_regex=r"h0_001_wa_c__(?:alt|misty)_skeleton\.rig",
        )
        rig_key = "h0_001_wa_c__alt_skeleton.rig" if "h0_001_wa_c__alt_skeleton.rig" in woman_donors else "h0_001_wa_c__misty_skeleton.rig"
        rig_depot = ALT_RIG_DEPOT if rig_key == "h0_001_wa_c__alt_skeleton.rig" else "base\\characters\\head\\wa\\h0_001_wa_c__misty\\h0_001_wa_c__misty_skeleton.rig"
        rig_doc = woman_donors[rig_key]
        track_names = [t["$value"] for t in rig_doc["Data"]["RootChunk"]["trackNames"]]
        num_joints = len(rig_doc["Data"]["RootChunk"]["boneNames"])

        clip_specs: list[dict[str, Any]] = []
        csv_rows: list[tuple[int, int, str]] = []
        for clip_id, line_id, emotion in ALT_SPEECH_SPECS:
            ogg_p = AUDIO_ES_DIR / f"{line_id}.ogg"
            wav_p = wav_dir / f"{line_id}.wav"
            _ogg_to_wav16k(ffmpeg_bin, ogg_p, wav_p)
            clip_specs.append({
                "name": line_id,
                "audio_path": wav_p,
                "text": es_text_by_id[line_id],
                "lang": "es",
                "emotion": emotion,
            })
            csv_rows.append((1, clip_id, line_id))

        anims_json, stats = jali.build_lipsync_anims_json(
            template_anims_json=woman_donors["generic_facial_additives.anims"],
            rig_depot_path=rig_depot,
            rig_track_names=track_names,
            num_joints=num_joints,
            archive_depot_path=ALT_LIP_DEPOT,
            clips=clip_specs,
        )
        for st in stats:
            print(f"    {st['name']:32s} dur={st['duration']:5.2f}s frames={st['frames']:3d} phonemes={st['phonemes']:3d}")

        csv_json = jali.build_lipsync_csv_json(woman_donors["facial_reactions_male.csv"], ALT_CSV_DEPOT, csv_rows)
        ag_json = jali.build_live_sermo_animgraph_json(
            woman_donors["woman_average_sermo.animgraph"],
            ALT_AG_DEPOT,
            ALT_CSV_DEPOT,
            feature_name="IcarusLipSync",
            feature_class="AnimFeature_IcarusLipSync",
        )

        print("[2/4] Unbundling authentic Alt cyberspace donor (.app + .ent), workspot & floating anims...")
        salgado_gen._run_wkit([
            "unbundle",
            str(APP_ARC),
            "-o",
            str(raw_dir),
            "-r",
            r"(appearances\\main_npc\\alt\.app|entities\\main_npc\\alt_cyberspace\.ent)$",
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
            r"alt__stand__2h_on_sides__01\.anims$",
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

        alt_anim_doc = load_json("alt__stand__2h_on_sides__01.anims")
        alt_clips: set[str] = {
            ent["Data"]["animation"]["Data"]["name"]["$value"]
            for ent in alt_anim_doc["Data"]["RootChunk"]["animations"]
        }

        alt_app_doc = salgado_gen._build_sermo_npc_app(
            load_json("alt.app"),
            "cyberspace",
            ALT_APP_DEPOT,
            ALT_AG_DEPOT,
            ALT_LIP_DEPOT,
            mesh_app_overrides={},
        )
        alt_ent_doc = _patch_alt_cyberspace_ent(
            load_json("alt_cyberspace.ent"),
            ALT_ENT_DEPOT,
            ALT_APP_DEPOT,
        )
        alt_ws_doc = salgado_gen._build_conversational_workspot(
            load_json("generic__stand_ground__stand_around__08.workspot"),
            archive_depot_path=ALT_WS_DEPOT,
            rig_depot=WOMAN_BASE_RIG,
            animset_depots=[ALT_FLY_ANIMS],
            idle_anim_name="alt__flies__2h_on_sides__01",
            idle_clips_spec=ALT_IDLE_CLIPS,
            gesture_clips_spec=ALT_GESTURE_CLIPS,
            valid_clip_names=alt_clips,
        )
        alt_anchor_doc = salgado_gen._build_workspot_anchor_ent(
            load_json("q001_ripperdoc_chair.ent"),
            load_json("workspots_shutters.ent"),
            ALT_WS_ANCHOR_DEPOT,
            ALT_WS_DEPOT,
            "981000000000000401",
        )

        # Substation Isolation Bridge (tables Z=0.800 m)
        case_tmpl = json.loads(DONOR_CASE_ENT.read_text(encoding="utf-8"))
        base_mesh_tmpl = case_tmpl["Data"]["RootChunk"]["components"][0]
        base_light_tmpl = case_tmpl["Data"]["RootChunk"]["components"][2]
        sub_cols = [
            ("icarus_sub_rig_col", "985000000000000101", "101", "201", (0.95, 0.55, 0.45), (0.00, 0.00, 0.45)),
        ]
        sub_lights = [
            ("icarus_sub_lt_amber", (255, 175, 95), 115, 4.8, (-0.75, -0.45, 1.45), 90.0),
            ("icarus_sub_lt_cyan", (65, 210, 255), 120, 4.8, (0.45, -0.35, 1.45), 90.0),
        ]
        sub_lights_formatted = [
            (nm, f"98500000000000011{i+1}", rgb, inten, rad, pos, hd)
            for i, (nm, rgb, inten, rad, pos, hd) in enumerate(sub_lights)
        ]
        sub_meshes = [
            {"name": "icarus_sub_table_l", "mesh": MESH_TABLE_B, "pos": (-0.38, 0.00, 0.00), "yaw": 0.0},
            {"name": "icarus_sub_table_r", "mesh": MESH_TABLE_B, "pos": (0.38, 0.00, 0.00), "yaw": 180.0},
            {"name": "icarus_sub_term", "mesh": MESH_DATA_TERM_NEO, "pos": (0.00, 0.16, 0.800), "yaw": 180.0},
            {"name": "icarus_sub_deck_b", "mesh": MESH_CYBERDECK_BASE, "pos": (-0.42, -0.05, 0.800), "yaw": 175.0},
            {"name": "icarus_sub_deck_s", "mesh": MESH_CYBERDECK_SCR, "pos": (-0.42, -0.05, 0.802), "yaw": 175.0},
            {"name": "icarus_sub_ctrl", "mesh": MESH_CTRL_PANEL, "pos": (0.46, -0.04, 0.800), "yaw": 180.0},
            {"name": "icarus_sub_lamp", "mesh": MESH_LAMP_F, "pos": (-0.64, 0.14, 0.800), "yaw": 150.0},
            {"name": "icarus_sub_elec_l", "mesh": MESH_ELEC_H, "pos": (-1.15, 0.15, 0.00), "yaw": 20.0},
            {"name": "icarus_sub_elec_r", "mesh": MESH_ELEC_D, "pos": (1.15, 0.15, 0.00), "yaw": -20.0},
            {"name": "icarus_sub_srv_l", "mesh": MESH_SRV_ENTROPY, "pos": (-0.70, 0.65, 0.00), "yaw": 180.0},
            {"name": "icarus_sub_srv_r", "mesh": MESH_SRV_MIL, "pos": (0.70, 0.65, 0.00), "yaw": 180.0},
        ]
        sub_rig_path = OUT_ENT_DIR / "icarus_substation_rig.ent.json"
        sub_rig_doc = arch_ent._assemble_entity(
            case_tmpl,
            base_mesh_tmpl,
            base_light_tmpl,
            SUBSTATION_RIG_DEPOT,
            sub_cols,
            sub_lights_formatted,
            sub_meshes,
            985000000000002000,
            sub_rig_path,
        )

        # Blackwall Limbo arena centered at Z=0.0
        limbo_path = OUT_ENT_DIR / "icarus_blackwall_limbo.ent.json"
        limbo_doc = _build_blackwall_limbo_shell(case_tmpl, limbo_path)
        print(f"  [ENT] icarus_blackwall_limbo.ent.json: {len(limbo_doc['Data']['RootChunk']['components'])} components (0 ep1)")

        print("[3/4] Writing 9 CR2W JSON artifacts and auditing 0 ep1 references...")
        written: list[tuple[Path, dict[str, Any], bool]] = [
            (OUT_AG_DIR / "icarus_alt_sermo.animgraph.json", ag_json, False),
            (OUT_ANIM_DIR / "icarus_alt_lipsync.anims.json", anims_json, True),
            (OUT_ANIM_DIR / "icarus_alt_lipsync_db.csv.json", csv_json, False),
            (OUT_CHAR_DIR / "icarus_alt.app.json", alt_app_doc, True),
            (OUT_CHAR_DIR / "icarus_alt.ent.json", alt_ent_doc, False),
            (OUT_WS_DIR / "icarus_alt_loop.workspot.json", alt_ws_doc, False),
            (OUT_ENT_DIR / "icarus_ws_alt.ent.json", alt_anchor_doc, False),
            (sub_rig_path, sub_rig_doc, False),
            (limbo_path, limbo_doc, False),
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
        print("[DONE] Alt Cunningham + JALI + Limbo arena + Substation rig verified (0 ep1).")
    except Exception as exc:
        print(f"[ERROR] {exc}", file=sys.stderr)
        sys.exit(1)
