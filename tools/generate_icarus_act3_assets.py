"""
Generates CR2W assets for Act III ("Las Alturas Prohibidas" — Scenes 3.1 & 3.2) of Project Icarus
(100% Base Game 2.x, 0 ep1 references):

  wolvenkit_src/archive/project_icarus/
    characters/icarus_vera.app.json                      (Locked "default" dark executive NetWatch appearance)
    characters/icarus_vera.ent.json                      (Entity wired to icarus_vera.app)
    workspots/icarus_vera_loop.workspot.json             (Calm female observation workspot, 1:1 loadingHandles)
    entities/icarus_ws_vera.ent.json                     (Invisible workspot anchor)
    entities/icarus_telemetry_tower_rig.ent.json         (Scene 3.1 2022 rooftop telemetry console + black box + Valkyrie case)
    entities/icarus_vera_projector_rig.ent.json          (Scene 3.2B spectral projector + luminous Blackwall spire)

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
import generate_icarus_archive_entities as arch_ent  # noqa: E402
import generate_icarus_ines_assets as ines_gen  # noqa: E402
import generate_icarus_salgado_studio as salgado_gen  # noqa: E402

WOLVENKIT_CLI = salgado_gen.WOLVENKIT_CLI
GAMEDATA_ARC = salgado_gen.GAMEDATA_ARC
APP_ARC = salgado_gen.APP_ARC
ANIM_ARC = salgado_gen.ANIM_ARC
MEM_RES_ARC = salgado_gen.MEM_RES_ARC
DONOR_CASE_ENT = salgado_gen.DONOR_CASE_ENT

ARCH_ROOT = MOD_ROOT / "wolvenkit_src" / "archive" / "project_icarus"
OUT_CHAR_DIR = ARCH_ROOT / "characters"
OUT_ENT_DIR = ARCH_ROOT / "entities"
OUT_WS_DIR = ARCH_ROOT / "workspots"

VERA_APP_DEPOT = "project_icarus\\characters\\icarus_vera.app"
VERA_ENT_DEPOT = "project_icarus\\characters\\icarus_vera.ent"
VERA_WS_DEPOT = "project_icarus\\workspots\\icarus_vera_loop.workspot"
VERA_WS_ANCHOR_DEPOT = "project_icarus\\entities\\icarus_ws_vera.ent"
TOWER_RIG_DEPOT = "project_icarus\\entities\\icarus_telemetry_tower_rig.ent"
PROJECTOR_RIG_DEPOT = "project_icarus\\entities\\icarus_vera_projector_rig.ent"

WOMAN_BASE_RIG = ines_gen.WOMAN_BASE_RIG
FEMALE_2H_ON_SIDES_A = ines_gen.FEMALE_2H_ON_SIDES_A
FEMALE_2H_ON_SIDES_B = ines_gen.FEMALE_2H_ON_SIDES_B

VERA_IDLE_CLIPS: list[tuple[int, str, float]] = [
    (4, "stand__2h_on_sides__01", 0.36),
    (5, "stand__2h_on_sides__01__shuffle__01", 0.18),
    (6, "stand__2h_on_sides__01__shuffle__02", 0.16),
    (7, "stand__2h_on_sides__01__deep_breath__01", 0.16),
    (8, "stand__2h_on_sides__01__rub_hands__01", 0.14),
]

VERA_GESTURE_CLIPS: list[tuple[int, str]] = [
    (21, "stand__2h_on_sides__01__talk__neutral__07"),
    (22, "stand__2h_on_sides__01__describe_down__01"),
    (23, "stand__2h_on_sides__01__no__head__01"),
    (24, "stand__2h_on_sides__01__yes__head__01"),
]

# Verified Base Game 2.x Meshes (0 ep1)
MESH_TABLE_B = "base\\environment\\decoration\\furniture\\outdoor\\poor_utility_table\\poor_utility_table_b.mesh"
MESH_CYBERDECK_BASE = "base\\environment\\decoration\\unique\\quest\\q108\\q108_cyberdeck\\q108_cyberdeck_a_base_a.mesh"
MESH_CYBERDECK_SCR = "base\\environment\\decoration\\unique\\quest\\q108\\q108_cyberdeck\\q108_cyberdeck_a_screen_a.mesh"
MESH_DATA_TERM_NEO = "base\\environment\\decoration\\electronics\\devices\\device_data_terminal\\device_data_terminal_c_neomilitary.mesh"
MESH_CTRL_PANEL = "base\\environment\\decoration\\electronics\\devices\\circuit_device\\hardware_control_panel_a.mesh"
MESH_ELEC_H = "base\\environment\\decoration\\public_utility\\generator\\electrical_box\\electrical_box_h.mesh"
MESH_SRV_ENTROPY = "base\\environment\\decoration\\electronics\\hardware\\server_entropy\\server_entropy_a.mesh"
MESH_SRV_MIL = "base\\environment\\decoration\\electronics\\hardware\\server_neomilitarism\\server_militarism_a.mesh"
MESH_LAMP_F = "base\\environment\\decoration\\lighting\\residential\\poor_desk_lamp\\poor_desk_lamp_f.mesh"
MESH_CS_SOUP2 = "base\\fx\\meshes\\cyberparticles\\cyberparticles_triangle_soup2.mesh"
MESH_CS_SPIRE = "base\\fx\\meshes\\cyberparticles\\mikoshi_structures_altair.mesh"


def _add_cyberspace_mesh_layer_flag(doc: dict[str, Any], name_prefix: str) -> None:
    """Marks tall VFX beacon meshes with Default, Cyberspace render layer mask for Base Game visibility."""
    for comp in doc["Data"]["RootChunk"].get("components", []):
        if isinstance(comp, dict) and str((comp.get("name") or {}).get("$value", "")).startswith(name_prefix):
            comp["renderSceneLayerMask"] = "Default, Cyberspace"


def generate_all() -> None:
    if not WOLVENKIT_CLI.is_file():
        raise FileNotFoundError(f"WolvenKit.CLI.exe not found at {WOLVENKIT_CLI}")
    if not GAMEDATA_ARC.is_file() or not APP_ARC.is_file():
        raise FileNotFoundError("Cyberpunk 2077 basegame archives not found.")
    if not DONOR_CASE_ENT.is_file():
        raise FileNotFoundError(f"Donor case entity not found at {DONOR_CASE_ENT}")

    for d in (OUT_CHAR_DIR, OUT_ENT_DIR, OUT_WS_DIR):
        d.mkdir(parents=True, exist_ok=True)

    with tempfile.TemporaryDirectory(prefix="icarus_act3_") as tmp:
        tmp_path = Path(tmp)
        raw_dir = tmp_path / "raw"
        flat_dir = tmp_path / "flat"
        json_dir = tmp_path / "json"
        rt_dir = tmp_path / "rt"
        rt_re = tmp_path / "rt_re"
        for d in (raw_dir, flat_dir, json_dir, rt_dir, rt_re):
            d.mkdir(parents=True, exist_ok=True)

        print("[1/3] Unbundling Vera Lindqvist corporate donor (.app/.ent) & female workspot...")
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

        # Pick sleek dark executive appearance (_mq026__woman_in_black -> distinct from Ines)
        vera_app_doc = salgado_gen._build_sermo_npc_app(
            load_json("citizen__corporat_wa.app"),
            "_mq026__woman_in_black",
            VERA_APP_DEPOT,
            ines_gen.INES_AG_DEPOT,
            ines_gen.INES_LIP_DEPOT,
            mesh_app_overrides={},
        )
        vera_ent_doc = salgado_gen._build_sermo_npc_ent(
            load_json("citizen__corporat_wa.ent"),
            VERA_ENT_DEPOT,
            VERA_APP_DEPOT,
        )
        vera_ws_doc = salgado_gen._build_conversational_workspot(
            load_json("generic__stand_ground__stand_around__08.workspot"),
            archive_depot_path=VERA_WS_DEPOT,
            rig_depot=WOMAN_BASE_RIG,
            animset_depots=[FEMALE_2H_ON_SIDES_A, FEMALE_2H_ON_SIDES_B],
            idle_anim_name="stand__2h_on_sides__01",
            idle_clips_spec=VERA_IDLE_CLIPS,
            gesture_clips_spec=VERA_GESTURE_CLIPS,
            valid_clip_names=female_clips,
        )
        vera_anchor_doc = salgado_gen._build_workspot_anchor_ent(
            load_json("q001_ripperdoc_chair.ent"),
            load_json("workspots_shutters.ent"),
            VERA_WS_ANCHOR_DEPOT,
            VERA_WS_DEPOT,
            "981000000000000501",
        )

        print("[2/3] Assembling Scene 3.1 Telemetry Console + Scene 3.2 NetWatch Spectral Projector...")
        case_tmpl = json.loads(DONOR_CASE_ENT.read_text(encoding="utf-8"))
        base_mesh_tmpl = copy.deepcopy(case_tmpl["Data"]["RootChunk"]["components"][0])
        base_light_tmpl = copy.deepcopy(case_tmpl["Data"]["RootChunk"]["components"][2])

        # Donor Valkyrie-9 weapon case body mesh
        case_mesh_depot = base_mesh_tmpl["mesh"]["DepotPath"]["$value"]

        # Scene 3.1: 2022 Telemetry Tower Station (Table Z=0.800m + Black Box + Valkyrie-9 Case + Beacon lights)
        tower_cols = [
            ("icarus_a3_s1_col", "986000000000000101", "101", "201", (0.95, 0.55, 0.45), (0.00, 0.00, 0.45)),
        ]
        tower_lights = [
            ("icarus_a3_s1_lt_cyan", "986000000000000111", (70, 225, 255), 165, 7.0, (-0.35, -0.35, 1.55), 90.0),
            ("icarus_a3_s1_lt_amber", "986000000000000112", (255, 185, 95), 130, 5.5, (0.55, -0.35, 1.45), 90.0),
        ]
        tower_meshes = [
            {"name": "icarus_a3_s1_tbl_l", "mesh": MESH_TABLE_B, "pos": (-0.38, 0.00, 0.00), "yaw": 0.0},
            {"name": "icarus_a3_s1_tbl_r", "mesh": MESH_TABLE_B, "pos": (0.38, 0.00, 0.00), "yaw": 180.0},
            {"name": "icarus_a3_s1_term", "mesh": MESH_DATA_TERM_NEO, "pos": (-0.18, 0.14, 0.800), "yaw": 180.0},
            {"name": "icarus_a3_s1_bbox_b", "mesh": MESH_CYBERDECK_BASE, "pos": (-0.52, -0.05, 0.800), "yaw": 172.0},
            {"name": "icarus_a3_s1_bbox_s", "mesh": MESH_CYBERDECK_SCR, "pos": (-0.52, -0.05, 0.802), "yaw": 172.0},
            {"name": "icarus_a3_s1_case", "mesh": case_mesh_depot, "pos": (0.42, -0.02, 0.800), "yaw": -8.0},
            {"name": "icarus_a3_s1_ctrl", "mesh": MESH_CTRL_PANEL, "pos": (0.08, -0.14, 0.800), "yaw": 180.0},
            {"name": "icarus_a3_s1_lamp", "mesh": MESH_LAMP_F, "pos": (-0.70, 0.14, 0.800), "yaw": 145.0},
            {"name": "icarus_a3_s1_srv", "mesh": MESH_SRV_MIL, "pos": (0.98, 0.35, 0.00), "yaw": -160.0},
            {"name": "icarus_a3_s1_elec", "mesh": MESH_ELEC_H, "pos": (-1.02, 0.35, 0.00), "yaw": 160.0},
        ]
        tower_rig_path = OUT_ENT_DIR / "icarus_telemetry_tower_rig.ent.json"
        tower_rig_doc = arch_ent._assemble_entity(
            case_tmpl,
            base_mesh_tmpl,
            base_light_tmpl,
            TOWER_RIG_DEPOT,
            tower_cols,
            tower_lights,
            tower_meshes,
            986000000000001000,
            tower_rig_path,
        )

        # Scene 3.2B: Vera Lindqvist's Spectral Projector + Tall Luminous Signal Spire (visible at 124 m)
        proj_cols = [
            ("icarus_a3_s2_col", "986000000000000201", "101", "201", (0.75, 0.45, 0.45), (0.00, 0.00, 0.45)),
        ]
        proj_lights = [
            ("icarus_a3_s2_lt_cyan", "986000000000000211", (70, 235, 255), 260, 9.0, (0.00, 0.00, 1.85), 90.0),
            ("icarus_a3_s2_lt_crimson", "986000000000000212", (255, 38, 68), 220, 8.5, (0.00, 0.00, 4.50), 90.0),
        ]
        proj_meshes = [
            {"name": "icarus_a3_s2_tbl", "mesh": MESH_TABLE_B, "pos": (0.00, 0.00, 0.00), "yaw": 0.0},
            {"name": "icarus_a3_s2_term", "mesh": MESH_DATA_TERM_NEO, "pos": (0.00, 0.08, 0.800), "yaw": 180.0},
            {"name": "icarus_a3_s2_deck_b", "mesh": MESH_CYBERDECK_BASE, "pos": (-0.36, -0.06, 0.800), "yaw": 175.0},
            {"name": "icarus_a3_s2_deck_s", "mesh": MESH_CYBERDECK_SCR, "pos": (-0.36, -0.06, 0.802), "yaw": 175.0},
            {"name": "icarus_a3_s2_srv_l", "mesh": MESH_SRV_ENTROPY, "pos": (-0.95, 0.25, 0.00), "yaw": 25.0},
            {"name": "icarus_a3_s2_srv_r", "mesh": MESH_SRV_MIL, "pos": (0.95, 0.25, 0.00), "yaw": -25.0},
            # Luminous signal thread rising above projector (visible at 124 m via Eagle-4 scope)
            {"name": "icarus_a3_s2_thread_1", "mesh": MESH_CS_SOUP2, "pos": (0.00, 0.00, 2.20), "yaw": 0.0, "scale": (0.12, 0.12, 1.40)},
            {"name": "icarus_a3_s2_thread_2", "mesh": MESH_CS_SOUP2, "pos": (0.00, 0.00, 9.00), "yaw": 45.0, "scale": (0.14, 0.14, 1.80)},
            {"name": "icarus_a3_s2_thread_3", "mesh": MESH_CS_SPIRE, "pos": (0.00, 0.00, 1.40), "yaw": 0.0, "scale": (0.18, 0.18, 0.85)},
        ]
        proj_rig_path = OUT_ENT_DIR / "icarus_vera_projector_rig.ent.json"
        proj_rig_doc = arch_ent._assemble_entity(
            case_tmpl,
            base_mesh_tmpl,
            base_light_tmpl,
            PROJECTOR_RIG_DEPOT,
            proj_cols,
            proj_lights,
            proj_meshes,
            986000000000002000,
            proj_rig_path,
        )
        _add_cyberspace_mesh_layer_flag(proj_rig_doc, "icarus_a3_s2_thread_")

        written: list[tuple[Path, dict[str, Any], bool]] = [
            (OUT_CHAR_DIR / "icarus_vera.app.json", vera_app_doc, True),
            (OUT_CHAR_DIR / "icarus_vera.ent.json", vera_ent_doc, False),
            (OUT_WS_DIR / "icarus_vera_loop.workspot.json", vera_ws_doc, False),
            (OUT_ENT_DIR / "icarus_ws_vera.ent.json", vera_anchor_doc, False),
            (tower_rig_path, tower_rig_doc, False),
            (proj_rig_path, proj_rig_doc, False),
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
        print("[DONE] Act III assets (Vera Lindqvist + Telemetry Rig + Spectral Projector) verified (0 ep1).")
    except Exception as exc:
        print(f"[ERROR] {exc}", file=sys.stderr)
        sys.exit(1)
