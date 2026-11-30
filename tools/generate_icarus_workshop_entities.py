"""
Generates CR2W static entity shells for Act I Scene 1.2 (Dr. Salgado's Hidden Workshop):
  wolvenkit_src/archive/project_icarus/entities/
    - icarus_workshop_hatch.ent.json          (Low-profile armored floor hatch in Arroyo)
    - icarus_salgado_workshop_shell.ent.json  (Warm 9m x 8m subterranean Faraday hideout & workshop
                                               with industrial workbench, brandless Project Icarus
                                               chassis, offline cyberdeck, data shards, living corner,
                                               monitors, shelves & south hatch ladder)

100% Base Game 2.x (0 ep1), <= 120 components per entity, full WolvenKit CR2W roundtrip verified.
"""

from __future__ import annotations

import copy
import json
import math
import re
import subprocess
import sys
import tempfile
from pathlib import Path
from typing import Any

MOD_ROOT = Path(__file__).resolve().parent.parent
WORKSPACE_ROOT = MOD_ROOT.parent.parent
HEIGUI_ENT_DIR = WORKSPACE_ROOT / "mods" / "hei_gui_stealth" / "wolvenkit_src" / "archive" / "hei_gui_stealth" / "entities"
OUT_ENT_DIR = MOD_ROOT / "wolvenkit_src" / "archive" / "project_icarus" / "entities"
WOLVENKIT_CLI = WORKSPACE_ROOT / "tools" / "sdk" / "wolvenkit_cli" / "WolvenKit.CLI.exe"

FIXED_POINT_SCALE = 131072.0

# Verified Base-Game Meshes (0 ep1) — Shell, Floor Hatch & Ladder
MESH_FLOOR_CAPSULE = "base\\environment\\architecture\\common\\soundproof_capsule_a\\soundproof_capsule_a_floor_w200_l200_aa.mesh"
MESH_ROOF_CAPSULE = "base\\environment\\architecture\\common\\soundproof_capsule_a\\soundproof_capsule_a_roof__w200_l200_aa.mesh"
MESH_IND_WALL_C = "base\\environment\\architecture\\common\\concrete_wall_a\\industrial_wall_a_h300_l300_c.mesh"

MESH_HATCH_BASE = "base\\environment\\decoration\\electronics\\devices\\hatch_neomilitary\\hatch_neomilitary_a.mesh"
MESH_HATCH_LID = "base\\environment\\decoration\\electronics\\devices\\hatch_neomilitary\\hatch_neomilitary_b_hatch.mesh"
MESH_HATCH_GRATE = "base\\environment\\decoration\\electronics\\devices\\hatch_neomilitary\\hatch_neomilitary_c_hatch_grate.mesh"
MESH_LADDER_360 = "base\\environment\\architecture\\common\\generic_ladder\\generic_ladder_a_h360.mesh"
MESH_CONTROL_PANEL = "base\\environment\\decoration\\electronics\\devices\\circuit_device\\hardware_control_panel_a.mesh"

# Workbench & Brandless Prototype Chassis (0 Kiroshi logo)
MESH_IND_TABLE_E = "base\\environment\\decoration\\furniture\\industrial\\industrial_table\\industrial_table_e.mesh"
MESH_IND_TABLE_G = "base\\environment\\decoration\\furniture\\industrial\\industrial_table\\industrial_table_g.mesh"
MESH_ICARUS_CHASSIS = "base\\items\\interactive\\electronics\\int_electronics_002__diagnostic_device_a\\int_electronics_002__diagnostic_device_a.mesh"
MESH_CYBERDECK_BASE = "base\\environment\\decoration\\unique\\quest\\q108\\q108_cyberdeck\\q108_cyberdeck_a_base_a.mesh"
MESH_CYBERDECK_SCREEN = "base\\environment\\decoration\\unique\\quest\\q108\\q108_cyberdeck\\q108_cyberdeck_a_screen_a.mesh"
MESH_SHARD = "base\\environment\\decoration\\electronics\\hardware\\shard\\shard_a.mesh"

# Warm Hideout Living & Workshop Props (0 ep1)
MESH_CARPET_A = "base\\environment\\decoration\\textiles\\carpet\\floor_carpet\\floor_carpet_a.mesh"
MESH_CARPET_E = "base\\environment\\decoration\\textiles\\carpet\\floor_carpet\\floor_carpet_e.mesh"
MESH_BED_POOR = "base\\environment\\decoration\\furniture\\bedroom\\poor_furniture\\poor_furniture_bed_double_b.mesh"
MESH_SOFA_POOR = "base\\environment\\decoration\\furniture\\living_room\\poor_sofa\\poor_sofa_d.mesh"
MESH_OFFICE_CHAIR = "base\\environment\\decoration\\furniture\\office\\poor_office_chair\\poor_office_chair_c.mesh"
MESH_SHELF_C = "base\\environment\\decoration\\furniture\\industrial\\industrial_shelf\\industrial_shelf_c.mesh"
MESH_DESK_LAMP_F = "base\\environment\\decoration\\lighting\\residential\\poor_desk_lamp\\poor_desk_lamp_f.mesh"
MESH_DESK_LAMP_A = "base\\environment\\decoration\\lighting\\residential\\poor_desk_lamp\\poor_desk_lamp_a.mesh"
MESH_WALL_LAMP_A = "base\\environment\\decoration\\lighting\\residential\\wall_lamps\\wall_lamp_a.mesh"
MESH_TOOLBOX_B = "base\\environment\\decoration\\containers\\cases\\toolbox\\toolbox_b.mesh"
MESH_TOOLBOX_D = "base\\environment\\decoration\\containers\\cases\\toolbox\\toolbox_d.mesh"
MESH_MIL_CASE_A = "base\\environment\\decoration\\containers\\cases\\military_case\\military_case_a.mesh"
MESH_MUG_A = "base\\environment\\decoration\\dining_accessories\\tableware\\tableware_entropy\\tableware_entropy_a_mug_a.mesh"
MESH_MONITOR_D = "base\\environment\\decoration\\electronics\\devices\\monitor_device\\monitor_device_d.mesh"
MESH_MONITOR_D_SCR = "base\\environment\\decoration\\electronics\\devices\\monitor_device\\monitor_device_d_screen_a.mesh"
MESH_KEYBOARD_B = "base\\items\\interactive\\misc\\int_misc_002__keyboard_b\\int_misc_002__keyboard_b.mesh"
MESH_SERVICE_COMPUTER = "base\\environment\\decoration\\electronics\\service\\service_computer\\service_computer_b.mesh"
MESH_HARDWARE_TERMINAL = "base\\environment\\decoration\\electronics\\hardware\\hardware_terminal\\hardware_terminal_a.mesh"
MESH_ELEC_BOX_H = "base\\environment\\decoration\\public_utility\\generator\\electrical_box\\electrical_box_h.mesh"
MESH_ELEC_BOX_D = "base\\environment\\decoration\\public_utility\\generator\\electrical_box\\electrical_box_d.mesh"


def _meters_to_bits(meters: float) -> int:
    return int(round(meters * FIXED_POINT_SCALE))


def _yaw_deg_to_quat(yaw_deg: float) -> dict[str, Any]:
    rad = math.radians(yaw_deg) * 0.5
    return {
        "$type": "Quaternion",
        "i": 0.0,
        "j": 0.0,
        "k": round(math.sin(rad), 6),
        "r": round(math.cos(rad), 6),
    }


def _set_pos_meters(comp: dict[str, Any], x: float, y: float, z: float, yaw_deg: float = 0.0) -> None:
    lt = comp["localTransform"]
    lt["Orientation"] = _yaw_deg_to_quat(yaw_deg)
    lt["Position"]["x"]["Bits"] = _meters_to_bits(x)
    lt["Position"]["y"]["Bits"] = _meters_to_bits(y)
    lt["Position"]["z"]["Bits"] = _meters_to_bits(z)


def _make_mesh_comp(
    tmpl: dict[str, Any],
    cid: str,
    name: str,
    mesh_path: str,
    appearance: str = "default",
    pos: tuple[float, float, float] = (0.0, 0.0, 0.0),
    scale: tuple[float, float, float] = (1.0, 1.0, 1.0),
    yaw_deg: float = 0.0,
) -> dict[str, Any]:
    comp = copy.deepcopy(tmpl)
    comp["id"] = cid
    comp["name"]["$value"] = name
    comp["mesh"]["DepotPath"]["$value"] = mesh_path
    comp["meshAppearance"]["$value"] = appearance
    comp["visualScale"]["X"] = scale[0]
    comp["visualScale"]["Y"] = scale[1]
    comp["visualScale"]["Z"] = scale[2]
    _set_pos_meters(comp, pos[0], pos[1], pos[2], yaw_deg=yaw_deg)
    return comp


def _make_light_comp(
    tmpl: dict[str, Any],
    cid: str,
    name: str,
    rgb: tuple[int, int, int],
    intensity: int,
    radius: float,
    pos: tuple[float, float, float],
    auto_hide: float = 120.0,
) -> dict[str, Any]:
    comp = copy.deepcopy(tmpl)
    comp["id"] = cid
    comp["name"]["$value"] = name
    comp["isEnabled"] = 1
    comp["color"]["Red"] = rgb[0]
    comp["color"]["Green"] = rgb[1]
    comp["color"]["Blue"] = rgb[2]
    comp["color"]["Alpha"] = 255
    comp["intensity"] = intensity
    comp["radius"] = radius
    comp["autoHideDistance"] = auto_hide
    _set_pos_meters(comp, pos[0], pos[1], pos[2], yaw_deg=0.0)
    return comp


def _make_world_static_collider(
    name: str,
    cid: str,
    box_handle_id: str,
    filter_handle_id: str,
    half_extents: tuple[float, float, float],
    pos: tuple[float, float, float],
) -> tuple[dict[str, Any], dict[str, Any]]:
    chunk_col: dict[str, Any] = {
        "$type": "entColliderComponent",
        "colliders": [
            {
                "HandleId": box_handle_id,
                "Data": {
                    "$type": "physicsColliderBox",
                    "filterData": None,
                    "halfExtents": {
                        "$type": "Vector3",
                        "X": float(half_extents[0]),
                        "Y": float(half_extents[1]),
                        "Z": float(half_extents[2]),
                    },
                    "isImported": 0,
                    "isObstacle": 0,
                    "isQueryShapeOnly": 0,
                    "localToBody": {
                        "$type": "Transform",
                        "orientation": {"$type": "Quaternion", "i": 0, "j": 0, "k": 0, "r": 1},
                        "position": {"$type": "Vector4", "W": 0, "X": 0, "Y": 0, "Z": 0},
                    },
                    "material": {"$type": "CName", "$storage": "string", "$value": "None"},
                    "materialApperanceOverrides": [],
                    "tag": {"$type": "CName", "$storage": "string", "$value": "None"},
                    "volumeModifier": 1,
                },
            }
        ],
        "comOffset": {
            "$type": "Transform",
            "orientation": {"$type": "Quaternion", "i": 0, "j": 0, "k": 0, "r": 1},
            "position": {"$type": "Vector4", "W": 0, "X": 0, "Y": 0, "Z": 0},
        },
        "dynamicTrafficSetting": {"$type": "TrafficGenDynamicTrafficSetting", "impact": "Ignored"},
        "filterData": {
            "HandleId": filter_handle_id,
            "Data": {
                "$type": "physicsFilterData",
                "customFilterData": None,
                "preset": {"$type": "CName", "$storage": "string", "$value": "World Static"},
                "queryFilter": {"$type": "physicsQueryFilter", "mask1": "0", "mask2": "143769604"},
                "simulationFilter": {"$type": "physicsSimulationFilter", "mask1": "376836", "mask2": "5070"},
            },
        },
        "id": cid,
        "inertia": {"$type": "Vector3", "X": 1, "Y": 1, "Z": 1},
        "isEnabled": 1,
        "isReplicable": 0,
        "localTransform": {
            "$type": "WorldTransform",
            "Orientation": {"$type": "Quaternion", "i": 0, "j": 0, "k": 0, "r": 1},
            "Position": {
                "$type": "WorldPosition",
                "x": {"$type": "FixedPoint", "Bits": _meters_to_bits(pos[0])},
                "y": {"$type": "FixedPoint", "Bits": _meters_to_bits(pos[1])},
                "z": {"$type": "FixedPoint", "Bits": _meters_to_bits(pos[2])},
            },
        },
        "mass": 16000,
        "massOverride": -1,
        "name": {"$type": "CName", "$storage": "string", "$value": name},
        "parentTransform": None,
        "simulationType": "Kinematic",
        "startInactive": 0,
        "useCCD": 0,
        "volume": 0,
    }
    comp_col = copy.deepcopy(chunk_col)
    comp_col["colliders"] = [{"HandleRefId": box_handle_id}]
    comp_col["filterData"] = {"HandleRefId": filter_handle_id}
    return chunk_col, comp_col


def _assemble_entity(
    base_tmpl: dict[str, Any],
    base_mesh_tmpl: dict[str, Any],
    base_light_tmpl: dict[str, Any],
    archive_file_name: str,
    col_specs: list[tuple[str, str, str, str, tuple[float, float, float], tuple[float, float, float]]],
    light_specs: list[tuple[str, str, tuple[int, int, int], int, float, tuple[float, float, float], float]],
    mesh_items: list[dict[str, Any]],
    cid_base: int,
    out_path: Path,
) -> dict[str, Any]:
    chunks: list[dict[str, Any]] = []
    roots: list[dict[str, Any]] = []
    for cname, cid, bh, fh, he, pos in col_specs:
        ch, rc = _make_world_static_collider(cname, cid, bh, fh, he, pos)
        chunks.append(ch)
        roots.append(rc)
    for lname, lid, rgb, inten, rad, lpos, ahide in light_specs:
        lt = _make_light_comp(base_light_tmpl, lid, lname, rgb, inten, rad, lpos, auto_hide=ahide)
        chunks.append(lt)
        roots.append(copy.deepcopy(lt))

    meshes: list[str] = []
    for idx, item in enumerate(mesh_items, start=1):
        mc = _make_mesh_comp(
            base_mesh_tmpl,
            str(cid_base + idx),
            item["name"],
            item["mesh"],
            item.get("appearance", "default"),
            item["pos"],
            item.get("scale", (1.0, 1.0, 1.0)),
            yaw_deg=item.get("yaw", 0.0),
        )
        chunks.append(mc)
        roots.append(copy.deepcopy(mc))
        meshes.append(item["mesh"])

    if len(roots) > 120:
        raise ValueError(f"{archive_file_name} has {len(roots)} components (> 120 limit)")

    doc = copy.deepcopy(base_tmpl)
    doc["Header"]["ArchiveFileName"] = archive_file_name
    root = doc["Data"]["RootChunk"]
    game_obj = copy.deepcopy(root["compiledData"]["Data"]["Chunks"][0])
    root["entity"]["HandleId"] = "999"

    cruid_dict: dict[str, str] = {"0": "0"}
    all_chunks: list[dict[str, Any]] = [game_obj]
    for idx, comp in enumerate(chunks, start=1):
        cruid_dict[str(idx)] = str(comp["id"])
        all_chunks.append(copy.deepcopy(comp))

    pkg = root["compiledData"]["Data"]
    pkg["CruidDict"] = cruid_dict
    pkg["Chunks"] = all_chunks
    root["components"] = copy.deepcopy(roots)
    root["resolvedDependencies"] = [
        {"DepotPath": {"$type": "ResourcePath", "$storage": "string", "$value": m}, "Flags": "Soft"}
        for m in sorted(set(meshes))
    ]

    txt = json.dumps(doc, indent=2, ensure_ascii=False)
    if re.search(r'(?:^|["\\/])ep1[\\/]', txt, re.I):
        raise RuntimeError(f"Forbidden ep1 reference detected in {out_path.name}")
    out_path.write_text(txt, encoding="utf-8")
    print(f"  [ENT] {out_path.name}: {len(roots)} components (deps={len(set(meshes))})")
    return doc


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
        raise RuntimeError(f"WolvenKit failed: {' '.join(args)}\n{out}")
    return out


def generate_all() -> None:
    if not WOLVENKIT_CLI.is_file():
        raise FileNotFoundError(f"WolvenKit.CLI not found at {WOLVENKIT_CLI}")
    donor_path = HEIGUI_ENT_DIR / "heigui_dead_drop_case.ent.json"
    if not donor_path.is_file():
        raise FileNotFoundError(f"Donor entity template not found at {donor_path}")

    case_tmpl = json.loads(donor_path.read_text(encoding="utf-8"))
    base_mesh_tmpl = case_tmpl["Data"]["RootChunk"]["components"][0]
    base_light_tmpl = case_tmpl["Data"]["RootChunk"]["components"][2]

    OUT_ENT_DIR.mkdir(parents=True, exist_ok=True)

    # 1. Exterior low-profile armored floor hatch in Arroyo (sunken collar + heavy lid + side lock)
    hatch_cols = [
        ("icarus_hatch_floor_col", "9820000000000000101", "101", "201", (1.02, 1.02, 0.22), (0.00, 0.00, 0.22)),
    ]
    hatch_lights = [
        ("icarus_hatch_led_cyan", "9820000000000000111", (55, 220, 255), 55, 2.6, (0.00, 0.72, 0.68), 95.0),
        ("icarus_hatch_warm_glow", "9820000000000000112", (255, 190, 115), 65, 3.6, (0.00, 0.00, 1.25), 95.0),
    ]
    hatch_meshes = [
        {"name": "icarus_hatch_collar", "mesh": MESH_HATCH_BASE, "pos": (0.00, 0.00, -0.05), "scale": (0.95, 0.95, 0.88), "yaw": 0.0},
        {"name": "icarus_hatch_lid", "mesh": MESH_HATCH_LID, "pos": (0.00, 0.00, 0.40), "scale": (0.95, 0.95, 1.00), "yaw": 0.0},
        {"name": "icarus_hatch_keypad", "mesh": MESH_CONTROL_PANEL, "pos": (0.96, 0.52, 0.36), "scale": (0.45, 0.45, 0.45), "yaw": 0.0},
    ]
    hatch_path = OUT_ENT_DIR / "icarus_workshop_hatch.ent.json"
    _assemble_entity(
        case_tmpl, base_mesh_tmpl, base_light_tmpl,
        "project_icarus\\entities\\icarus_workshop_hatch.ent",
        hatch_cols, hatch_lights, hatch_meshes,
        9820000000000001000, hatch_path,
    )

    # 2. Closed 9m x 8m warm subterranean Faraday workshop & hideout (Z = -180m)
    ws_cols = [
        ("icarus_ws_floor_col", "9820000000000000201", "301", "401", (4.80, 4.30, 0.50), (0.00, 0.00, -0.50)),
        ("icarus_ws_ceil_col", "9820000000000000202", "302", "402", (4.80, 4.30, 0.30), (0.00, 0.00, 3.85)),
        ("icarus_ws_wall_s_col", "9820000000000000203", "303", "403", (4.80, 0.35, 1.90), (0.00, -4.15, 1.85)),
        ("icarus_ws_wall_n_col", "9820000000000000204", "304", "404", (4.80, 0.35, 1.90), (0.00, 4.15, 1.85)),
        ("icarus_ws_wall_w_col", "9820000000000000205", "305", "405", (0.35, 4.30, 1.90), (-4.65, 0.00, 1.85)),
        ("icarus_ws_wall_e_col", "9820000000000000206", "306", "406", (0.35, 4.30, 1.90), (4.65, 0.00, 1.85)),
        ("icarus_ws_bench_col", "9820000000000000207", "307", "407", (1.05, 0.46, 0.40), (0.00, 0.90, 0.40)),
    ]
    ws_lights = [
        ("icarus_ws_lt_bench_warm", "9820000000000000221", (255, 198, 130), 240, 7.2, (0.00, 1.15, 2.75), 140.0),
        ("icarus_ws_lt_lamp_pool", "9820000000000000222", (255, 180, 95), 145, 3.8, (0.72, 1.08, 1.35), 140.0),
        ("icarus_ws_lt_chassis_cyan", "9820000000000000223", (55, 220, 255), 80, 2.0, (0.00, 0.90, 1.24), 140.0),
        ("icarus_ws_lt_living_warm", "9820000000000000224", (255, 175, 105), 185, 6.8, (-2.70, -1.10, 2.55), 140.0),
        ("icarus_ws_lt_lab_warm", "9820000000000000225", (255, 195, 125), 165, 6.8, (2.75, 0.65, 2.65), 140.0),
        ("icarus_ws_lt_ladder_hatch", "9820000000000000226", (225, 200, 160), 120, 4.5, (0.00, -3.15, 3.15), 140.0),
    ]
    ws_meshes = [
        # Airtight concrete/capsule shell (6)
        {"name": "icarus_ws_floor", "mesh": MESH_FLOOR_CAPSULE, "pos": (4.50, 4.00, -0.05), "scale": (4.50, 4.00, 1.00)},
        {"name": "icarus_ws_roof", "mesh": MESH_ROOF_CAPSULE, "pos": (4.50, 4.00, 3.65), "scale": (4.50, 4.00, 1.00)},
        {"name": "icarus_ws_wall_s", "mesh": MESH_IND_WALL_C, "pos": (-4.50, -4.00, 0.00), "scale": (1.0, 3.00, 1.25), "yaw": -90.0},
        {"name": "icarus_ws_wall_n", "mesh": MESH_IND_WALL_C, "pos": (-4.50, 4.00, 0.00), "scale": (1.0, 3.00, 1.25), "yaw": -90.0},
        {"name": "icarus_ws_wall_w", "mesh": MESH_IND_WALL_C, "pos": (-4.50, -4.00, 0.00), "scale": (1.0, 2.67, 1.25), "yaw": 0.0},
        {"name": "icarus_ws_wall_e", "mesh": MESH_IND_WALL_C, "pos": (4.50, -4.00, 0.00), "scale": (1.0, 2.67, 1.25), "yaw": 0.0},
        # South exit ladder up to ceiling floor hatch (3)
        {"name": "icarus_ws_exit_ladder", "mesh": MESH_LADDER_360, "appearance": "bare_metal", "pos": (0.00, -3.86, 0.00), "yaw": 0.0},
        {"name": "icarus_ws_exit_hatch_grate", "mesh": MESH_HATCH_GRATE, "pos": (0.00, -3.50, 3.60), "scale": (0.90, 0.90, 1.00), "yaw": 0.0},
        {"name": "icarus_ws_exit_panel", "mesh": MESH_CONTROL_PANEL, "pos": (-0.72, -3.88, 1.35), "scale": (0.55, 0.55, 0.55), "yaw": 90.0},
        # Warm floor rugs (2)
        {"name": "icarus_ws_rug_center", "mesh": MESH_CARPET_A, "pos": (0.00, 0.45, 0.00), "scale": (2.20, 1.80, 0.25), "yaw": 90.0},
        {"name": "icarus_ws_rug_living", "mesh": MESH_CARPET_E, "pos": (-2.55, -1.55, 0.00), "scale": (1.60, 1.40, 0.25), "yaw": 0.0},
        # Central industrial workbench (2.02m x 0.86m) + brandless Project Icarus chassis + tools cleanly seated on Z=0.800 (8)
        {"name": "icarus_ws_workbench", "mesh": MESH_IND_TABLE_E, "pos": (0.00, 0.90, 0.00), "scale": (1.00, 1.00, 1.00), "yaw": 90.0},
        {"name": "icarus_ws_chassis_core", "mesh": MESH_ICARUS_CHASSIS, "pos": (0.00, 0.90, 0.800), "scale": (1.15, 1.15, 1.15), "yaw": 180.0},
        {"name": "icarus_ws_deck_base", "mesh": MESH_CYBERDECK_BASE, "pos": (-0.56, 0.88, 0.800), "scale": (1.00, 1.00, 1.00), "yaw": 155.0},
        {"name": "icarus_ws_deck_screen", "mesh": MESH_CYBERDECK_SCREEN, "pos": (-0.56, 0.88, 0.815), "scale": (1.00, 1.00, 1.00), "yaw": 155.0},
        {"name": "icarus_ws_shard_1", "mesh": MESH_SHARD, "pos": (0.40, 0.80, 0.802), "scale": (1.60, 1.60, 1.60), "yaw": 28.0},
        {"name": "icarus_ws_shard_2", "mesh": MESH_SHARD, "pos": (0.52, 0.90, 0.802), "scale": (1.60, 1.60, 1.60), "yaw": -20.0},
        {"name": "icarus_ws_desk_lamp", "mesh": MESH_DESK_LAMP_F, "appearance": "on", "pos": (0.76, 1.12, 0.800), "scale": (1.00, 1.00, 1.00), "yaw": 215.0},
        {"name": "icarus_ws_bench_mug", "mesh": MESH_MUG_A, "appearance": "brown", "pos": (-0.82, 1.12, 0.800), "scale": (1.00, 1.00, 1.00), "yaw": 40.0},
        # North wall behind Salgado & Dante (shelves, toolboxes, telemetry monitors & wall sconces) (10)
        {"name": "icarus_ws_shelf_nw", "mesh": MESH_SHELF_C, "pos": (-2.75, 3.55, 0.00), "yaw": 90.0},
        {"name": "icarus_ws_shelf_ne", "mesh": MESH_SHELF_C, "pos": (2.75, 3.55, 0.00), "yaw": 90.0},
        {"name": "icarus_ws_toolbox_nw", "mesh": MESH_TOOLBOX_B, "pos": (-2.75, 3.55, 1.04), "scale": (0.85, 0.85, 0.85), "yaw": 90.0},
        {"name": "icarus_ws_toolbox_ne", "mesh": MESH_TOOLBOX_D, "appearance": "red", "pos": (2.75, 3.55, 1.04), "scale": (0.85, 0.85, 0.85), "yaw": 90.0},
        {"name": "icarus_ws_mon_n_l", "mesh": MESH_MONITOR_D, "pos": (-0.65, 3.88, 2.08), "yaw": 90.0},
        {"name": "icarus_ws_mon_n_l_scr", "mesh": MESH_MONITOR_D_SCR, "appearance": "screen_static", "pos": (-0.65, 3.88, 2.08), "yaw": 90.0},
        {"name": "icarus_ws_mon_n_r", "mesh": MESH_MONITOR_D, "pos": (0.65, 3.88, 2.08), "yaw": 90.0},
        {"name": "icarus_ws_mon_n_r_scr", "mesh": MESH_MONITOR_D_SCR, "appearance": "default", "pos": (0.65, 3.88, 2.08), "yaw": 90.0},
        {"name": "icarus_ws_wall_lamp_nw", "mesh": MESH_WALL_LAMP_A, "appearance": "on", "pos": (-2.50, 3.92, 2.75), "yaw": 180.0},
        {"name": "icarus_ws_wall_lamp_ne", "mesh": MESH_WALL_LAMP_A, "appearance": "on", "pos": (2.50, 3.92, 2.75), "yaw": 180.0},
        # West lived-in hideout corner (cot, sofa, side table, warm desk lamp & mug) (5)
        {"name": "icarus_ws_bed_nw", "mesh": MESH_BED_POOR, "pos": (-3.20, 1.90, 0.00), "scale": (0.82, 0.75, 0.85), "yaw": 90.0},
        {"name": "icarus_ws_sofa_sw", "mesh": MESH_SOFA_POOR, "pos": (-3.75, -1.25, 0.00), "scale": (0.95, 0.95, 0.95), "yaw": -90.0},
        {"name": "icarus_ws_side_table_sw", "mesh": MESH_IND_TABLE_G, "pos": (-3.85, -3.20, 0.00), "scale": (0.90, 0.85, 1.00), "yaw": 0.0},
        {"name": "icarus_ws_side_lamp_sw", "mesh": MESH_DESK_LAMP_A, "appearance": "bright", "pos": (-3.80, -3.15, 0.800), "yaw": -60.0},
        {"name": "icarus_ws_side_mug_sw", "mesh": MESH_MUG_A, "appearance": "red", "pos": (-3.75, -2.85, 0.800), "yaw": 15.0},
        # East offline electronics bench & Faraday rig (desk, chair, keyboard, terminals, electrical banks & muted grey case) (8)
        {"name": "icarus_ws_lab_desk_e", "mesh": MESH_IND_TABLE_E, "pos": (3.95, 0.35, 0.00), "scale": (1.00, 1.00, 1.00), "yaw": 0.0},
        {"name": "icarus_ws_lab_chair_e", "mesh": MESH_OFFICE_CHAIR, "pos": (2.90, 0.30, 0.00), "yaw": -110.0},
        {"name": "icarus_ws_lab_kbd_e", "mesh": MESH_KEYBOARD_B, "appearance": "black", "pos": (3.88, 0.35, 0.800), "scale": (0.60, 0.60, 0.60), "yaw": 90.0},
        {"name": "icarus_ws_lab_comp_e", "mesh": MESH_SERVICE_COMPUTER, "pos": (3.95, 1.10, 0.800), "scale": (0.75, 0.75, 0.75), "yaw": 90.0},
        {"name": "icarus_ws_hw_term_ne", "mesh": MESH_HARDWARE_TERMINAL, "pos": (3.85, 2.35, 0.00), "yaw": 90.0},
        {"name": "icarus_ws_elec_se1", "mesh": MESH_ELEC_BOX_H, "appearance": "black", "pos": (3.90, -1.90, 0.00), "scale": (1.05, 1.05, 1.25), "yaw": 90.0},
        {"name": "icarus_ws_elec_se2", "mesh": MESH_ELEC_BOX_D, "pos": (3.90, -2.90, 0.00), "yaw": 90.0},
        {"name": "icarus_ws_mil_case_ne", "mesh": MESH_MIL_CASE_A, "appearance": "grey", "pos": (2.85, 3.05, 0.00), "yaw": -25.0},
    ]
    shell_path = OUT_ENT_DIR / "icarus_salgado_workshop_shell.ent.json"
    _assemble_entity(
        case_tmpl, base_mesh_tmpl, base_light_tmpl,
        "project_icarus\\entities\\icarus_salgado_workshop_shell.ent",
        ws_cols, ws_lights, ws_meshes,
        9820000000000002000, shell_path,
    )

    with tempfile.TemporaryDirectory(prefix="icarus_ws_rt_") as tmp:
        rt_dir = Path(tmp) / "rt"
        rt_re = Path(tmp) / "rt_re"
        rt_dir.mkdir(parents=True, exist_ok=True)
        rt_re.mkdir(parents=True, exist_ok=True)
        for src_p in (hatch_path, shell_path):
            bin_name = src_p.name[:-5]
            _run_wkit(["convert", "deserialize", str(src_p), "-o", str(rt_dir)])
            bin_p = rt_dir / bin_name
            if not bin_p.is_file() or bin_p.stat().st_size < 32:
                raise RuntimeError(f"Deserialized binary empty/missing for {src_p.name}")
            _run_wkit(["convert", "serialize", str(bin_p), "-o", str(rt_re)])
            rt_json = rt_re / src_p.name
            if not rt_json.is_file():
                raise RuntimeError(f"Roundtrip serialize failed for {src_p.name}")
            print(f"  [OK] {src_p.name} -> {bin_p.name} ({bin_p.stat().st_size} B)")


if __name__ == "__main__":
    try:
        generate_all()
        print("[DONE] Floor hatch & warm underground hideout CR2W entities verified (0 ep1).")
    except Exception as exc:
        print(f"[ERROR] {exc}", file=sys.stderr)
        sys.exit(1)
