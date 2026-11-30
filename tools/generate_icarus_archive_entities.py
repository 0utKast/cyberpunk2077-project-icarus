"""
Generates CR2W static entity shell for Act I Scene 1.3 (2022 Optical Archive Console):
  wolvenkit_src/archive/project_icarus/entities/
    - icarus_archive_console.ent.json  (Compact 2022 aerospace archive station placed
                                        inside the real Northside Industrial Warehouse)

Removes obsolete homemade room shells (icarus_archive_entrance / icarus_archive_interior).
100% Base Game 2.x (0 ep1), <= 120 components, full WolvenKit CR2W roundtrip verified.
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

MESH_MIL_CASE_K = "base\\environment\\decoration\\containers\\cases\\military_case\\military_case_k.mesh"
MESH_MIL_CASE_H = "base\\environment\\decoration\\containers\\cases\\military_case\\military_case_h.mesh"
MESH_OPTICAL_CARTRIDGE = "base\\environment\\decoration\\unique\\quest\\collectible_reading\\collectible_reading_c_neomilitary_case.mesh"
MESH_SHARD = "base\\environment\\decoration\\electronics\\hardware\\shard\\shard_a.mesh"
MESH_SERVER_ENTROPY = "base\\environment\\decoration\\electronics\\hardware\\server_entropy\\server_entropy_a.mesh"
MESH_SERVER_MIL = "base\\environment\\decoration\\electronics\\hardware\\server_neomilitarism\\server_militarism_a.mesh"
MESH_SAFE_ENTROPY = "base\\environment\\gameplay\\lootable_containers\\lootable_safe\\lootable_safe_medium_entropy_a.mesh"
MESH_DATA_TERM_NEO = "base\\environment\\decoration\\electronics\\devices\\device_data_terminal\\device_data_terminal_c_neomilitary.mesh"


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
    for stale_name in ("icarus_archive_vault.ent.json", "icarus_archive_entrance.ent.json", "icarus_archive_interior.ent.json"):
        stale_p = OUT_ENT_DIR / stale_name
        if stale_p.exists():
            stale_p.unlink()
            print(f"  [CLEANUP] Removed obsolete {stale_name}")

    # Compact glowing 2022 Armored Optical Vault & Retro Mainframe Station (placed at Northside clean bay)
    # Note: military_case_k.mesh is an open military trunk whose tray floor is Z=0.220m and open vertical lid is Z=0.888m (Y<0 at yaw=0).
    # Rotate trunk yaw=180 so the open lid frames the back (+Y) and seat the cartridge/shard flush inside the open tray (Z=0.220m).
    con_cols = [
        ("icarus_arch_console_col", "9830000000000000101", "101", "201", (0.60, 0.45, 0.25), (0.00, 0.00, 0.25)),
    ]
    con_lights = [
        ("icarus_arch_lt_cyan", "9830000000000000111", (45, 225, 255), 150, 5.0, (0.00, -0.15, 1.80), 120.0),
        ("icarus_arch_lt_warm", "9830000000000000112", (255, 185, 105), 125, 5.5, (0.00, -0.55, 2.40), 120.0),
    ]
    con_meshes = [
        {"name": "icarus_arch_vault_trunk",   "mesh": MESH_MIL_CASE_K,        "pos": (0.00, 0.00, 0.00),    "yaw": 180.0},
        {"name": "icarus_arch_vault_subcase", "mesh": MESH_MIL_CASE_H,        "pos": (-0.95, -0.35, 0.00),  "yaw": 22.0},
        {"name": "icarus_arch_vault_disc",    "mesh": MESH_OPTICAL_CARTRIDGE, "pos": (-0.14, -0.10, 0.220), "scale": (1.75, 1.75, 1.75), "yaw": -18.0},
        {"name": "icarus_arch_vault_shard",   "mesh": MESH_SHARD,             "pos": (0.28, -0.12, 0.222),  "scale": (1.80, 1.80, 1.80), "yaw": 28.0},
        {"name": "icarus_arch_srv_entropy",   "mesh": MESH_SERVER_ENTROPY,    "pos": (-1.22, 0.30, 0.00),   "yaw": 15.0},
        {"name": "icarus_arch_srv_mil",       "mesh": MESH_SERVER_MIL,        "pos": (1.18, 0.28, 0.00),    "yaw": -15.0},
        {"name": "icarus_arch_safe_top",      "mesh": MESH_SAFE_ENTROPY,      "pos": (1.18, 0.28, 1.000),   "yaw": -15.0},
        {"name": "icarus_arch_term_neo",      "mesh": MESH_DATA_TERM_NEO,     "pos": (0.00, 0.85, 0.00),    "yaw": 0.0},
    ]
    console_path = OUT_ENT_DIR / "icarus_archive_console.ent.json"
    _assemble_entity(
        case_tmpl, base_mesh_tmpl, base_light_tmpl,
        "project_icarus\\entities\\icarus_archive_console.ent",
        con_cols, con_lights, con_meshes,
        9830000000000001000, console_path,
    )

    with tempfile.TemporaryDirectory(prefix="icarus_arch_rt_") as tmp:
        rt_dir = Path(tmp) / "rt"
        rt_re = Path(tmp) / "rt_re"
        rt_dir.mkdir(parents=True, exist_ok=True)
        rt_re.mkdir(parents=True, exist_ok=True)
        bin_name = console_path.name[:-5]
        _run_wkit(["convert", "deserialize", str(console_path), "-o", str(rt_dir)])
        bin_p = rt_dir / bin_name
        if not bin_p.is_file() or bin_p.stat().st_size < 32:
            raise RuntimeError(f"Deserialized binary empty/missing for {console_path.name}")
        _run_wkit(["convert", "serialize", str(bin_p), "-o", str(rt_re)])
        rt_json = rt_re / console_path.name
        if not rt_json.is_file():
            raise RuntimeError(f"Roundtrip serialize failed for {console_path.name}")
        print(f"  [OK] {console_path.name} -> {bin_p.name} ({bin_p.stat().st_size} B)")


if __name__ == "__main__":
    try:
        generate_all()
        print("[DONE] Scene 1.3 optical archive console CR2W entity verified (0 ep1).")
    except Exception as exc:
        print(f"[ERROR] {exc}", file=sys.stderr)
        sys.exit(1)
