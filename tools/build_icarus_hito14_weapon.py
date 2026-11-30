"""
Project Icarus (Proyecto Ícaro) — Milestone 1.4 Custom Weapon Generator.

Synthesizes custom 100% Base-Game (0 ep1, 100% Open Permissions) CR2W assets for:
  - Icarus "Valkyrie-9" Aerial Carbine (`Items.IcarusAerialCarbine`, compact Kyubi DMR chassis)
  - Icarus "Eagle-4" Telescopic Optic (`Items.IcarusAerialScope`, custom sniper scope)
  - Icarus "Aether" Aerospace Suppressor (`Items.IcarusAerialSilencer`, custom suppressor)

Finish: Matte-Black Carbon Fiber (`carbon_fiber_01_30.mltemplate`) + Dark Titanium Gunmetal
(`metal_generic_hq_01_30.mltemplate`) + Electric Cyan Prototype Accents & Emissive LEDs.
"""

from __future__ import annotations

import copy
import glob
import json
import os
import subprocess
from pathlib import Path
from typing import Any

MOD_ROOT = Path(__file__).resolve().parents[1]
WORKSPACE_ROOT = MOD_ROOT.parents[1]
WK_CLI = WORKSPACE_ROOT / "tools" / "sdk" / "wolvenkit_cli" / "WolvenKit.CLI.exe"
CP_CONTENT_DIR = Path(r"C:\Program Files (x86)\Steam\steamapps\common\Cyberpunk 2077\archive\pc\content")
SCRATCH_DIR = Path(r"C:\Users\educa\.gemini\antigravity\brain\76afb989-961c-4dbc-99f2-445a2173e84a\scratch")
CACHE_DIR = SCRATCH_DIR / "wk_hito14_cache"

OUT_PREFIX = "project_icarus\\weapons\\icarus_valkyrie9"
CARBON_TEMPLATE = "base\\surfaces\\materials\\fabric\\carbon_fiber\\carbon_fiber_01_30.mltemplate"
METAL_TEMPLATE = "base\\surfaces\\materials\\metal\\metal_generic_hq\\metal_generic_hq_01_30.mltemplate"
PLASTIC_TEMPLATE = "base\\surfaces\\materials\\plastic\\plastic_hq\\plastic_tech_hq_01_30.mltemplate"


def cname(val: str) -> dict[str, Any]:
    return {"$type": "CName", "$storage": "string", "$value": val}


def resref(path: str, flags: str = "Default") -> dict[str, Any]:
    return {
        "DepotPath": {"$type": "ResourcePath", "$storage": "string", "$value": path},
        "Flags": flags,
    }


def _find_unbundled(raw_dir: Path, rel_path: str) -> Path | None:
    p = raw_dir / rel_path
    return p if p.is_file() else None


def _unbundle_many(rel_paths: list[str], raw_dir: Path) -> None:
    missing = [r for r in rel_paths if _find_unbundled(raw_dir, r) is None]
    if not missing:
        return
    base_archives = sorted(
        a for a in CP_CONTENT_DIR.glob("basegame_*.archive")
        if a.is_file()
    )
    pattern_parts = [r.replace("\\", r"[\\/]") for r in missing]
    regex = "^(" + "|".join(pattern_parts) + ")$"
    for arch in base_archives:
        subprocess.run(
            [str(WK_CLI), "unbundle", str(arch), "-o", str(raw_dir), "-r", regex, "-v", "Minimal"],
            check=True,
            capture_output=True,
            text=True,
        )
        missing = [r for r in missing if _find_unbundled(raw_dir, r) is None]
        if not missing:
            break
    if missing:
        raise FileNotFoundError(f"Missing base-game assets in basegame_*.archive: {missing}")


def _serialize_list(paths: list[Path], out_dir: Path) -> None:
    to_conv = [p for p in paths if not (out_dir / f"{p.name}.json").is_file()]
    if to_conv:
        subprocess.run(
            [str(WK_CLI), "convert", "serialize", *[str(p) for p in to_conv], "-o", str(out_dir)],
            check=True,
            capture_output=True,
            text=True,
        )


def ensure_vanilla_weapon_templates() -> dict[str, Path]:
    CACHE_DIR.mkdir(parents=True, exist_ok=True)
    raw_dir = CACHE_DIR / "_raw"
    raw_dir.mkdir(parents=True, exist_ok=True)

    static_rels = {
        # Root & part .app templates
        "kyubi_app": r"base\weapons\firearms\rifle_assault\tsunami_kyubi\w_rifle_assault__tsunami_kyubi.app",
        "kyubi_base_app": r"base\weapons\firearms\rifle_assault\tsunami_kyubi\appearances\w_rifle_assault__tsunami_kyubi__base1_01.app",
        "kyubi_mag_app": r"base\weapons\firearms\rifle_assault\tsunami_kyubi\appearances\w_rifle_assault__tsunami_kyubi__mag_std_01.app",
        "kyubi_mage_app": r"base\weapons\firearms\rifle_assault\tsunami_kyubi\appearances\w_rifle_assault__tsunami_kyubi__mag_stdr_01.app",
        "scope_app": r"base\weapons\firearms\attachments\scope\w_att__scope_sniper_01\w_att__scope_sniper_01.app",
        "silencer_app": r"base\weapons\firearms\attachments\power\w_att__power_04\w_att__power_04.app",
        # Meshes
        "kyubi_base_mesh": r"base\weapons\firearms\rifle_assault\tsunami_kyubi\entities\meshes\w_rifle_assault__tsunami_kyubi__base1_01.mesh",
        "kyubi_leds_mesh": r"base\weapons\firearms\rifle_assault\tsunami_kyubi\entities\meshes\w_rifle_assault__tsunami_kyubi__base1_01_leds.mesh",
        "kyubi_mag_mesh": r"base\weapons\firearms\rifle_assault\tsunami_kyubi\entities\meshes\w_rifle_assault__tsunami_kyubi__mag_std_01.mesh",
        "kyubi_mage_mesh": r"base\weapons\firearms\rifle_assault\tsunami_kyubi\entities\meshes\w_rifle_assault__tsunami_kyubi__mag_stdr_01.mesh",
        "scope_mesh": r"base\weapons\firearms\attachments\scope\w_att__scope_sniper_01\entities\meshes\w_att__scope_sniper_01_01.mesh",
        "scope_cap_mesh": r"base\weapons\firearms\attachments\scope\w_att__scope_sniper_01\entities\meshes\w_att__scope_sniper_01_01_cap.mesh",
        "silencer_mesh": r"base\weapons\firearms\attachments\power\w_att__power_04\entities\meshes\w_att__power_04_01.mesh",
        # MLTemplates
        "tpl_carbon": CARBON_TEMPLATE,
        "tpl_metal": METAL_TEMPLATE,
        "tpl_plastic": PLASTIC_TEMPLATE,
        # Base MLSetups (100% base-game, 0 ep1)
        "kyubi_base_ml": r"base\weapons\firearms\rifle_assault\tsunami_kyubi\entities\meshes\textures\ml_w_rifle_assault__tsunami_kyubi__base1_01_military1.mlsetup",
        "kyubi_mag_ml": r"base\weapons\firearms\rifle_assault\tsunami_kyubi\entities\meshes\textures\ml_w_rifle_assault__tsunami_kyubi__mag_std_01_military1.mlsetup",
        "scope_ml": r"base\weapons\firearms\attachments\scope\w_att__scope_sniper_01\entities\meshes\textures\ml_w_att__scope_sniper_01_01_default.mlsetup",
        "silencer_ml": r"base\weapons\firearms\attachments\power\w_att__power_04\entities\meshes\textures\ml_w_att__power_04_01_default.mlsetup",
    }

    _unbundle_many(list(static_rels.values()), raw_dir)
    _serialize_list([raw_dir / r for r in static_rels.values()], CACHE_DIR)

    return {k: CACHE_DIR / f"{Path(v).name}.json" for k, v in static_rels.items()}


def pick_palette_from_mltemplate(mlt_json: Path) -> dict[str, tuple[str, tuple[float, float, float]]]:
    doc = json.loads(mlt_json.read_text(encoding="utf-8"))
    cols = doc["Data"]["RootChunk"].get("overrides", {}).get("colorScale", [])
    darks: list[tuple[float, str, tuple[float, float, float]]] = []
    gunmetals: list[tuple[float, str, tuple[float, float, float]]] = []
    cyans: list[tuple[float, str, tuple[float, float, float]]] = []

    for c in cols:
        nm = c["n"]["$value"]
        if nm.startswith("null_"):
            continue
        r, g, b = [float(x) for x in c["v"]["Elements"]]
        lum = 0.2126 * r + 0.7152 * g + 0.0722 * b
        mx, mn = max(r, g, b), min(r, g, b)
        sat = (mx - mn) / max(mx, 1e-6)
        if 0.015 <= lum <= 0.06 and sat < 0.35:
            darks.append((lum, nm, (round(r, 3), round(g, 3), round(b, 3))))
        if 0.065 <= lum <= 0.14 and sat < 0.25:
            gunmetals.append((lum, nm, (round(r, 3), round(g, 3), round(b, 3))))
        cyan_score = (g + b) * 0.5 - r * 1.4
        if b > 0.45 and g > 0.35 and cyan_score > 0.25:
            cyans.append((cyan_score, nm, (round(r, 3), round(g, 3), round(b, 3))))

    darks.sort()
    gunmetals.sort()
    cyans.sort(reverse=True)
    if not darks or not cyans:
        raise RuntimeError(f"Palette selection failed on {mlt_json}")
    gm = gunmetals[0] if gunmetals else darks[-1]
    return {
        "black": (darks[0][1], darks[0][2]),
        "gunmetal": (gm[1], gm[2]),
        "cyan": (cyans[0][1], cyans[0][2]),
    }


def _set_layer(
    layer: dict[str, Any],
    *,
    template_path: str | None = None,
    color_key: str | None = None,
    mat_tile: float | None = None,
    opacity: float | None = None,
    reset_levels: bool = False,
) -> None:
    if template_path is not None:
        layer["material"] = resref(template_path)
    if color_key is not None:
        layer["colorScale"] = cname(color_key)
    if mat_tile is not None:
        layer["matTile"] = mat_tile
    if opacity is not None:
        layer["opacity"] = opacity
    if reset_levels:
        layer["metalLevelsIn"] = cname("null")
        layer["metalLevelsOut"] = cname("null")
        layer["roughLevelsIn"] = cname("null")
        layer["roughLevelsOut"] = cname("null")
        layer["normalStrength"] = cname("null")


def build_mlsetup(
    src_json: Path,
    archive_rel: str,
    layer_rules: dict[int, dict[str, Any]],
) -> dict[str, Any]:
    doc = json.loads(src_json.read_text(encoding="utf-8"))
    doc["Header"]["ArchiveFileName"] = archive_rel
    layers = doc["Data"]["RootChunk"].get("layers", [])
    for idx, ly in enumerate(layers):
        rule = layer_rules.get(idx)
        if rule is None:
            continue
        _set_layer(ly, **rule)
    return doc


def _patch_material_dict(mat: dict[str, Any], new_mlsetup_path: str | None, lens_tint: tuple[int, int, int] | None = None) -> None:
    md = mat.get("RootChunk") or mat.get("Data") or mat
    for v in md.get("values", []):
        if not isinstance(v, dict):
            continue
        if new_mlsetup_path and "MultilayerSetup" in v:
            v["MultilayerSetup"] = resref(new_mlsetup_path)
        for val in v.values():
            if isinstance(val, dict) and "DepotPath" in val:
                dp = val["DepotPath"].get("$value", "")
                if isinstance(dp, str) and dp.lower().startswith("ep1\\"):
                    dp_fixed = "base\\" + dp[4:]
                    for tag in ("_krausser_armory", "_reed", "_discipline", "_amazon"):
                        dp_fixed = dp_fixed.replace(f"{tag}_", "_default_").replace(f"{tag}.", "_default.")
                    val["DepotPath"]["$value"] = dp_fixed
        if lens_tint and "GlassTintMultiplier" in v:
            c = v["GlassTintMultiplier"]
            c["Red"], c["Green"], c["Blue"], c["Alpha"] = lens_tint[0], lens_tint[1], lens_tint[2], 255


def _iter_mesh_materials(rc: dict[str, Any]):
    lmb = rc.get("localMaterialBuffer") or {}
    for mat in lmb.get("materials") or []:
        yield mat
    raw_files = (lmb.get("rawData") or {}).get("Data", {}).get("Files") or []
    for mat in raw_files:
        yield mat
    for mat in rc.get("preloadLocalMaterialInstances") or []:
        yield mat


def build_patched_mesh(
    src_mesh_json: Path,
    archive_rel: str,
    new_mlsetup_path: str | None = None,
    *,
    emissive_rgb: tuple[int, int, int] | None = None,
    emissive_ev: float | None = None,
    lens_tint: tuple[int, int, int] | None = None,
) -> dict[str, Any]:
    doc = json.loads(src_mesh_json.read_text(encoding="utf-8"))
    doc["Header"]["ArchiveFileName"] = archive_rel
    rc = doc["Data"]["RootChunk"]

    for mat in _iter_mesh_materials(rc):
        _patch_material_dict(mat, new_mlsetup_path, lens_tint=lens_tint)

    if emissive_rgb is not None:
        for mat in _iter_mesh_materials(rc):
            md = mat.get("RootChunk") or mat.get("Data") or mat
            for v in md.get("values", []):
                if isinstance(v, dict) and "EmissiveColor" in v:
                    ec = v["EmissiveColor"]
                    ec["Red"], ec["Green"], ec["Blue"], ec["Alpha"] = emissive_rgb[0], emissive_rgb[1], emissive_rgb[2], 255
                if emissive_ev is not None and isinstance(v, dict) and "EmissiveEV" in v:
                    v["EmissiveEV"] = emissive_ev

    # Strip any trailing EP1 materialEntries/appearances if present (0 ep1 compliance)
    if new_mlsetup_path:
        ep1_apps = {"krausser", "nusa", "amazon", "reed"}
        rc["appearances"] = [
            a for a in rc.get("appearances", [])
            if a.get("Data", {}).get("name", {}).get("$value") not in ep1_apps
        ]
    return doc


def build_single_default_app(
    src_app_json: Path,
    archive_rel: str,
    source_app_name: str,
    mesh_swaps: dict[str, str],
) -> dict[str, Any]:
    doc = json.loads(src_app_json.read_text(encoding="utf-8"))
    doc["Header"]["ArchiveFileName"] = archive_rel
    rc = doc["Data"]["RootChunk"]

    chosen = None
    for app in rc.get("appearances", []):
        if app.get("Data", {}).get("name", {}).get("$value") == source_app_name:
            chosen = copy.deepcopy(app)
            break
    if chosen is None and rc.get("appearances"):
        chosen = copy.deepcopy(rc["appearances"][0])
    if chosen is None:
        raise RuntimeError(f"No appearances found in {src_app_json}")

    ad = chosen["Data"]
    ad["name"] = cname("default")

    for comp in ad.get("components", []):
        if not isinstance(comp, dict):
            continue
        m = comp.get("mesh")
        if isinstance(m, dict) and "DepotPath" in m:
            cur_dep = m["DepotPath"].get("$value", "")
            for old_suffix, new_dep in mesh_swaps.items():
                if cur_dep.lower().endswith(old_suffix.lower()):
                    m["DepotPath"]["$value"] = new_dep
                    comp["meshAppearance"] = cname("default")
                    break

    rc["appearances"] = [chosen]
    # Remove any EP1 resource references from commonCookData if present
    rc["commonCookData"] = None
    return doc


def update_items_factory_csv(paths_tpl_csv: Path) -> None:
    if not paths_tpl_csv.is_file():
        raise FileNotFoundError(paths_tpl_csv)
    doc = json.loads(paths_tpl_csv.read_text(encoding="utf-8"))
    doc["Data"]["RootChunk"]["compiledData"] = [
        ["icarus_tpp_head", "project_icarus\\entities\\icarus_tpp_head.ent", "false"],
        ["icarus_fpp_head", "project_icarus\\entities\\icarus_fpp_head.ent", "false"],
        ["icarus_valkyrie9_app", f"{OUT_PREFIX}\\icarus_valkyrie9.app", "false"],
        ["icarus_valkyrie9_base1_app", f"{OUT_PREFIX}\\icarus_valkyrie9_base1.app", "false"],
        ["icarus_valkyrie9_mag_app", f"{OUT_PREFIX}\\icarus_valkyrie9_mag.app", "false"],
        ["icarus_valkyrie9_mag_empty_app", f"{OUT_PREFIX}\\icarus_valkyrie9_mag_empty.app", "false"],
        ["icarus_valkyrie9_scope_app", f"{OUT_PREFIX}\\icarus_valkyrie9_scope.app", "true"],
        ["icarus_valkyrie9_silencer_app", f"{OUT_PREFIX}\\icarus_valkyrie9_silencer.app", "true"],
    ]
    paths_tpl_csv.write_text(json.dumps(doc, indent=2), encoding="utf-8")


def main() -> None:
    print("[1/4] Ensuring base-game weapon & attachment templates...")
    tpl = ensure_vanilla_weapon_templates()

    pal_carbon = pick_palette_from_mltemplate(tpl["tpl_carbon"])
    pal_metal = pick_palette_from_mltemplate(tpl["tpl_metal"])
    pal_plastic = pick_palette_from_mltemplate(tpl["tpl_plastic"])

    carbon_blk = pal_carbon["black"][0]
    gunmetal_blk = pal_metal["gunmetal"][0]
    cyan_metal = pal_metal["cyan"][0]
    cyan_plastic = pal_plastic["cyan"][0]

    print(f"      Carbon Matte Black : {carbon_blk} RGB={pal_carbon['black'][1]}")
    print(f"      Dark Titanium Metal: {gunmetal_blk} RGB={pal_metal['gunmetal'][1]}")
    print(f"      Electric Cyan Metal: {cyan_metal} RGB={pal_metal['cyan'][1]}")
    print(f"      Electric Cyan Tech : {cyan_plastic} RGB={pal_plastic['cyan'][1]}")

    out_dir = MOD_ROOT / "wolvenkit_src/archive/project_icarus/weapons/icarus_valkyrie9"
    out_dir.mkdir(parents=True, exist_ok=True)

    print("[2/4] Building custom Carbon Black + Electric Cyan .mlsetup files...")
    body_ml_rel = f"{OUT_PREFIX}\\icarus_valkyrie9_body.mlsetup"
    body_rules = {
        0: {"template_path": CARBON_TEMPLATE, "color_key": carbon_blk, "mat_tile": 2.2, "reset_levels": True},
        2: {"template_path": CARBON_TEMPLATE, "color_key": carbon_blk, "mat_tile": 2.2, "reset_levels": True},
        3: {"template_path": PLASTIC_TEMPLATE, "color_key": carbon_blk, "reset_levels": True},
        4: {"template_path": METAL_TEMPLATE, "color_key": gunmetal_blk, "reset_levels": True},
        5: {"color_key": carbon_blk},
        6: {"template_path": CARBON_TEMPLATE, "color_key": carbon_blk, "mat_tile": 2.0, "reset_levels": True},
        7: {"template_path": PLASTIC_TEMPLATE, "color_key": carbon_blk, "reset_levels": True},
        8: {"template_path": CARBON_TEMPLATE, "color_key": carbon_blk, "mat_tile": 2.0, "reset_levels": True},
        9: {"template_path": CARBON_TEMPLATE, "color_key": carbon_blk, "mat_tile": 2.0, "reset_levels": True},
        10: {"template_path": CARBON_TEMPLATE, "color_key": carbon_blk, "mat_tile": 2.0, "reset_levels": True},
        11: {"template_path": PLASTIC_TEMPLATE, "color_key": cyan_plastic, "opacity": 0.90, "reset_levels": True},
        12: {"template_path": METAL_TEMPLATE, "color_key": gunmetal_blk, "reset_levels": True},
        13: {"template_path": METAL_TEMPLATE, "color_key": gunmetal_blk, "reset_levels": True},
        14: {"color_key": carbon_blk},
        15: {"color_key": carbon_blk},
        16: {"color_key": carbon_blk},
        17: {"color_key": carbon_blk},
        18: {"template_path": METAL_TEMPLATE, "color_key": cyan_metal, "opacity": 0.85, "reset_levels": True},
        19: {"template_path": METAL_TEMPLATE, "color_key": gunmetal_blk, "reset_levels": True},
    }
    (out_dir / "icarus_valkyrie9_body.mlsetup.json").write_text(
        json.dumps(build_mlsetup(tpl["kyubi_base_ml"], body_ml_rel, body_rules), indent=2),
        encoding="utf-8",
    )

    mag_ml_rel = f"{OUT_PREFIX}\\icarus_valkyrie9_mag.mlsetup"
    mag_rules = {
        0: {"template_path": CARBON_TEMPLATE, "color_key": carbon_blk, "mat_tile": 2.2, "reset_levels": True},
        2: {"color_key": carbon_blk},
        3: {"template_path": METAL_TEMPLATE, "color_key": gunmetal_blk, "reset_levels": True},
        4: {"template_path": METAL_TEMPLATE, "color_key": gunmetal_blk, "reset_levels": True},
        # L5 kept untouched so brass bullets remain authentic
        6: {"color_key": carbon_blk},
        8: {"color_key": carbon_blk},
        9: {"color_key": carbon_blk},
        10: {"color_key": carbon_blk},
        11: {"template_path": METAL_TEMPLATE, "color_key": cyan_metal, "opacity": 0.75, "reset_levels": True},
        12: {"template_path": METAL_TEMPLATE, "color_key": gunmetal_blk, "reset_levels": True},
        13: {"color_key": carbon_blk},
        14: {"color_key": carbon_blk},
        15: {"color_key": carbon_blk},
        16: {"template_path": METAL_TEMPLATE, "color_key": cyan_metal, "opacity": 0.65, "reset_levels": True},
    }
    (out_dir / "icarus_valkyrie9_mag.mlsetup.json").write_text(
        json.dumps(build_mlsetup(tpl["kyubi_mag_ml"], mag_ml_rel, mag_rules), indent=2),
        encoding="utf-8",
    )

    scope_ml_rel = f"{OUT_PREFIX}\\icarus_valkyrie9_scope.mlsetup"
    # Keep scope close to original sniper_01 dark metallic/graphite look with zero bright cyan bezel
    scope_rules: dict[int, dict[str, Any]] = {
        0: {"template_path": CARBON_TEMPLATE, "color_key": carbon_blk, "mat_tile": 2.0, "reset_levels": True},
        1: {"template_path": CARBON_TEMPLATE, "color_key": carbon_blk, "mat_tile": 2.0, "reset_levels": True},
        3: {"template_path": CARBON_TEMPLATE, "color_key": carbon_blk, "mat_tile": 2.0, "reset_levels": True},
        7: {"template_path": CARBON_TEMPLATE, "color_key": carbon_blk, "mat_tile": 2.0, "reset_levels": True},
    }
    (out_dir / "icarus_valkyrie9_scope.mlsetup.json").write_text(
        json.dumps(build_mlsetup(tpl["scope_ml"], scope_ml_rel, scope_rules), indent=2),
        encoding="utf-8",
    )

    silencer_ml_rel = f"{OUT_PREFIX}\\icarus_valkyrie9_silencer.mlsetup"
    silencer_rules = {
        0: {"template_path": CARBON_TEMPLATE, "color_key": carbon_blk, "mat_tile": 2.4, "reset_levels": True},
        1: {"template_path": METAL_TEMPLATE, "color_key": gunmetal_blk, "reset_levels": True},
        2: {"template_path": METAL_TEMPLATE, "color_key": cyan_metal, "opacity": 0.90, "reset_levels": True},
    }
    (out_dir / "icarus_valkyrie9_silencer.mlsetup.json").write_text(
        json.dumps(build_mlsetup(tpl["silencer_ml"], silencer_ml_rel, silencer_rules), indent=2),
        encoding="utf-8",
    )

    print("[3/4] Building custom cloned .mesh and .app JSON files...")
    body_mesh_rel = f"{OUT_PREFIX}\\icarus_valkyrie9_body.mesh"
    leds_mesh_rel = f"{OUT_PREFIX}\\icarus_valkyrie9_leds.mesh"
    mag_mesh_rel = f"{OUT_PREFIX}\\icarus_valkyrie9_mag.mesh"
    mage_mesh_rel = f"{OUT_PREFIX}\\icarus_valkyrie9_mag_empty.mesh"
    scope_mesh_rel = f"{OUT_PREFIX}\\icarus_valkyrie9_scope.mesh"
    scope_cap_mesh_rel = f"{OUT_PREFIX}\\icarus_valkyrie9_scope_cap.mesh"
    silencer_mesh_rel = f"{OUT_PREFIX}\\icarus_valkyrie9_silencer.mesh"

    (out_dir / "icarus_valkyrie9_body.mesh.json").write_text(
        json.dumps(build_patched_mesh(tpl["kyubi_base_mesh"], body_mesh_rel, body_ml_rel), indent=2),
        encoding="utf-8",
    )
    (out_dir / "icarus_valkyrie9_leds.mesh.json").write_text(
        json.dumps(build_patched_mesh(tpl["kyubi_leds_mesh"], leds_mesh_rel, None, emissive_rgb=(0, 240, 255), emissive_ev=12.0), indent=2),
        encoding="utf-8",
    )
    (out_dir / "icarus_valkyrie9_mag.mesh.json").write_text(
        json.dumps(build_patched_mesh(tpl["kyubi_mag_mesh"], mag_mesh_rel, mag_ml_rel), indent=2),
        encoding="utf-8",
    )
    (out_dir / "icarus_valkyrie9_mag_empty.mesh.json").write_text(
        json.dumps(build_patched_mesh(tpl["kyubi_mage_mesh"], mage_mesh_rel, mag_ml_rel), indent=2),
        encoding="utf-8",
    )
    (out_dir / "icarus_valkyrie9_scope.mesh.json").write_text(
        json.dumps(build_patched_mesh(tpl["scope_mesh"], scope_mesh_rel, scope_ml_rel), indent=2),
        encoding="utf-8",
    )
    (out_dir / "icarus_valkyrie9_scope_cap.mesh.json").write_text(
        json.dumps(build_patched_mesh(tpl["scope_cap_mesh"], scope_cap_mesh_rel, scope_ml_rel), indent=2),
        encoding="utf-8",
    )
    (out_dir / "icarus_valkyrie9_silencer.mesh.json").write_text(
        json.dumps(build_patched_mesh(tpl["silencer_mesh"], silencer_mesh_rel, silencer_ml_rel), indent=2),
        encoding="utf-8",
    )

    swaps = {
        "w_rifle_assault__tsunami_kyubi__base1_01.mesh": body_mesh_rel,
        "w_rifle_assault__tsunami_kyubi__base1_01_leds.mesh": leds_mesh_rel,
        "w_rifle_assault__tsunami_kyubi__mag_std_01.mesh": mag_mesh_rel,
        "w_rifle_assault__tsunami_kyubi__mag_stdr_01.mesh": mage_mesh_rel,
        "w_att__scope_sniper_01_01.mesh": scope_mesh_rel,
        "w_att__scope_sniper_01_01_cap.mesh": scope_cap_mesh_rel,
        "w_att__power_04_01.mesh": silencer_mesh_rel,
    }
    (out_dir / "icarus_valkyrie9.app.json").write_text(
        json.dumps(build_single_default_app(tpl["kyubi_app"], f"{OUT_PREFIX}\\icarus_valkyrie9.app", "legendary", swaps), indent=2),
        encoding="utf-8",
    )
    (out_dir / "icarus_valkyrie9_base1.app.json").write_text(
        json.dumps(build_single_default_app(tpl["kyubi_base_app"], f"{OUT_PREFIX}\\icarus_valkyrie9_base1.app", "legendary", swaps), indent=2),
        encoding="utf-8",
    )
    (out_dir / "icarus_valkyrie9_mag.app.json").write_text(
        json.dumps(build_single_default_app(tpl["kyubi_mag_app"], f"{OUT_PREFIX}\\icarus_valkyrie9_mag.app", "legendary", swaps), indent=2),
        encoding="utf-8",
    )
    (out_dir / "icarus_valkyrie9_mag_empty.app.json").write_text(
        json.dumps(build_single_default_app(tpl["kyubi_mage_app"], f"{OUT_PREFIX}\\icarus_valkyrie9_mag_empty.app", "legendary", swaps), indent=2),
        encoding="utf-8",
    )
    (out_dir / "icarus_valkyrie9_scope.app.json").write_text(
        json.dumps(build_single_default_app(tpl["scope_app"], f"{OUT_PREFIX}\\icarus_valkyrie9_scope.app", "default", swaps), indent=2),
        encoding="utf-8",
    )
    (out_dir / "icarus_valkyrie9_silencer.app.json").write_text(
        json.dumps(build_single_default_app(tpl["silencer_app"], f"{OUT_PREFIX}\\icarus_valkyrie9_silencer.app", "default", swaps), indent=2),
        encoding="utf-8",
    )

    print("[4/4] Registering factory paths in icarus_items.csv.json...")
    csv_path = MOD_ROOT / "wolvenkit_src/archive/project_icarus/factories/icarus_items.csv.json"
    update_items_factory_csv(csv_path)
    print(f"[DONE] Valkyrie-9 custom weapon assets generated in {out_dir}")


if __name__ == "__main__":
    main()
