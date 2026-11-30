"""
Project Icarus (Proyecto Ícaro) — Milestone 1.2 Asset Generator.

Generates (100% Base Game 2.x compatible, 0 ep1, 100% Open Permissions):
  1. 4 custom full-body 30 FPS flight animations (`icarus_fly_ascend`, `icarus_fly_hover`,
     `icarus_fly_cruise`, `icarus_fly_descend`) for both Male (`_ma`) and Female (`_wa`)
     152-bone player skeletons, packed into `icarus_flight_ma.anims.json` and
     `icarus_flight_wa.anims.json`.
  2. ArchiveXL entity patch templates (`icarus_flight_patch_ma.ent.json` and
     `icarus_flight_patch_wa.ent.json`) injecting `IcarusFlightAnimset` onto `root`.
  3. Non-destructive `player_base.animgraph.json` cloning vanilla `player_base.animgraph`
     and adding a `Blend2` + 5-state `IcarusFlightSM` driven by global `AnimFeature_IcarusFlight`.
  4. 4 silent anti-gravity `.ogg` audio effects (48 kHz) + Audioware `ProjectIcarus.yaml`.
  5. Mandatory 3-view (Front / Side / Isometric) FK skeleton QA render (`icarus_poses_qa.png`).
"""

from __future__ import annotations

import argparse
import base64
import copy
import json
import math
import shutil
import struct
import subprocess
import tempfile
from pathlib import Path
from typing import Any

import numpy as np
from PIL import Image, ImageDraw

MOD_ROOT = Path(__file__).resolve().parents[1]
WORKSPACE_ROOT = MOD_ROOT.parents[1]
WK_CLI = WORKSPACE_ROOT / "tools" / "sdk" / "wolvenkit_cli" / "WolvenKit.CLI.exe"
CP_CONTENT_DIR = Path(r"C:\Program Files (x86)\Steam\steamapps\common\Cyberpunk 2077\archive\pc\content")
SCRATCH_DIR = Path(r"C:\Users\educa\.gemini\antigravity\brain\76afb989-961c-4dbc-99f2-445a2173e84a\scratch")
CACHE_DIR = SCRATCH_DIR / "wk_hito12_cache"

FPS = 30
DURATION = 2.40
NUM_FRAMES = 73  # 0..72 inclusive so frame 72 == frame 0 for seamless looping


def find_ffmpeg() -> str:
    ff = shutil.which("ffmpeg")
    if ff:
        return ff
    fb = Path(r"C:\Users\educa\AppData\Local\Microsoft\WinGet\Links\ffmpeg.EXE")
    if fb.is_file():
        return str(fb)
    raise FileNotFoundError("ffmpeg.exe not found.")


def cname(val: str) -> dict[str, Any]:
    return {"$type": "CName", "$storage": "string", "$value": val}


def resref(path: str, flags: str = "Default") -> dict[str, Any]:
    return {
        "DepotPath": {"$type": "ResourcePath", "$storage": "string", "$value": path},
        "Flags": flags,
    }


def null_resref(flags: str = "Default") -> dict[str, Any]:
    return {
        "DepotPath": {"$type": "ResourcePath", "$storage": "uint64", "$value": "0"},
        "Flags": flags,
    }


# ---------------------------------------------------------------------------
# Quaternion & Forward Kinematics Math (x, y, z, w)
# ---------------------------------------------------------------------------

def qnorm(q: tuple[float, float, float, float]) -> tuple[float, float, float, float]:
    x, y, z, w = q
    n = math.sqrt(x * x + y * y + z * z + w * w)
    if n < 1e-12:
        return (0.0, 0.0, 0.0, 1.0)
    x, y, z, w = x / n, y / n, z / n, w / n
    if w < 0.0:
        x, y, z, w = -x, -y, -z, -w
    return (x, y, z, w)


def qmul(q1: tuple[float, float, float, float], q2: tuple[float, float, float, float]) -> tuple[float, float, float, float]:
    x1, y1, z1, w1 = q1
    x2, y2, z2, w2 = q2
    return (
        w1 * x2 + x1 * w2 + y1 * z2 - z1 * y2,
        w1 * y2 - x1 * z2 + y1 * w2 + z1 * x2,
        w1 * z2 + x1 * y2 - y1 * x2 + z1 * w2,
        w1 * w2 - x1 * x2 - y1 * y2 - z1 * z2,
    )


def qconj(q: tuple[float, float, float, float]) -> tuple[float, float, float, float]:
    return (-q[0], -q[1], -q[2], q[3])


def qrot(q: tuple[float, float, float, float], v: tuple[float, float, float]) -> tuple[float, float, float]:
    x, y, z, w = q
    vx, vy, vz = v
    tx = 2.0 * (y * vz - z * vy)
    ty = 2.0 * (z * vx - x * vz)
    tz = 2.0 * (x * vy - y * vx)
    return (
        vx + w * tx + y * tz - z * ty,
        vy + w * ty + z * tx - x * tz,
        vz + w * tz + x * ty - y * tx,
    )


def q_euler_xyz_deg(rx: float, ry: float, rz: float) -> tuple[float, float, float, float]:
    """Intrinsic/extrinsic world-axis rotation: first X, then Y, then Z (degrees)."""
    hx, hy, hz = math.radians(rx) * 0.5, math.radians(ry) * 0.5, math.radians(rz) * 0.5
    qx = (math.sin(hx), 0.0, 0.0, math.cos(hx))
    qy = (0.0, math.sin(hy), 0.0, math.cos(hy))
    qz = (0.0, 0.0, math.sin(hz), math.cos(hz))
    return qnorm(qmul(qz, qmul(qy, qx)))


def ensure_vanilla_templates() -> dict[str, Path]:
    """Extracts and serializes vanilla templates once into SCRATCH_DIR/wk_hito12_cache."""
    CACHE_DIR.mkdir(parents=True, exist_ok=True)
    targets = {
        "rig_ma": ("basegame_1_engine.archive", r"base\characters\entities\player\player_man_skeleton.rig", "player_man_skeleton.rig.json"),
        "rig_wa": ("basegame_1_engine.archive", r"base\characters\entities\player\player_woman_skeleton.rig", "player_woman_skeleton.rig.json"),
        "animgraph": ("basegame_1_engine.archive", r"base\gameplay\anim_graphs\player_base.animgraph", "player_base.animgraph.json"),
        "loco_animgraph": ("basegame_1_engine.archive", r"base\gameplay\anim_graphs\player_locomotion.animgraph", "player_locomotion.animgraph.json"),
        "anims_tpl": ("basegame_4_animation.archive", r"base\animations\player\male\body\tpp_pma_locomotion.anims", "tpp_pma_locomotion.anims.json"),
        "ent_tpl": ("basegame_4_appearance.archive", r"base\characters\entities\player\player_ma_fpp.ent", "player_ma_fpp.ent.json"),
        "fpp_head_ent": ("basegame_4_appearance.archive", r"base\characters\head\player_base_heads\h0_000_c__basehead_customisation.ent", "h0_000_c__basehead_customisation.ent.json"),
        "items_csv": ("basegame_4_gamedata.archive", r"base\gameplay\factories\items\cyberware.csv", "cyberware.csv.json"),
    }

    missing = [k for k, (_, _, jname) in targets.items() if not (CACHE_DIR / jname).is_file()]
    if missing:
        raw_dir = CACHE_DIR / "_raw"
        raw_dir.mkdir(parents=True, exist_ok=True)
        by_arch: dict[str, list[str]] = {}
        for k in missing:
            arch, rel, _ = targets[k]
            by_arch.setdefault(arch, []).append(rel.replace("\\", r"[\\/]"))

        for arch, patterns in by_arch.items():
            regex = "^(" + "|".join(patterns) + ")$"
            cmd = [
                str(WK_CLI), "unbundle", str(CP_CONTENT_DIR / arch),
                "-o", str(raw_dir), "-r", regex, "-v", "Minimal",
            ]
            subprocess.run(cmd, check=True, capture_output=True, text=True)

        to_serialize = []
        for k in missing:
            _, rel, _ = targets[k]
            f = raw_dir / rel
            if not f.is_file():
                raise FileNotFoundError(f"Failed to unbundle {rel}")
            to_serialize.append(str(f))

        subprocess.run(
            [str(WK_CLI), "convert", "serialize", *to_serialize, "-o", str(CACHE_DIR)],
            check=True, capture_output=True, text=True,
        )

    return {k: CACHE_DIR / jname for k, (_, _, jname) in targets.items()}


# ---------------------------------------------------------------------------
# Pose Definitions in Body-World Axes (+X Right, -X Left, +Y Forward, +Z Up)
# ---------------------------------------------------------------------------

def _apply_relaxed_fingers(j: dict[str, tuple[float, float, float]], curl_scale: float = 1.0) -> None:
    """Adds subtle, natural finger flexion so hands never look stiffly flat in 3rd person."""
    c1 = 20.0 * curl_scale
    c2 = 24.0 * curl_scale
    for finger in ("Index", "Middle", "Ring", "Pinky"):
        j[f"LeftHand{finger}1"] = (0.0, -c1, 0.0)
        j[f"LeftHand{finger}2"] = (0.0, -c2, 0.0)
        j[f"RightHand{finger}1"] = (0.0, c1, 0.0)
        j[f"RightHand{finger}2"] = (0.0, c2, 0.0)
    j["LeftHandThumb1"] = (0.0, -10.0 * curl_scale, 8.0 * curl_scale)
    j["LeftHandThumb2"] = (0.0, -14.0 * curl_scale, 0.0)
    j["RightHandThumb1"] = (0.0, 10.0 * curl_scale, -8.0 * curl_scale)
    j["RightHandThumb2"] = (0.0, 14.0 * curl_scale, 0.0)


def eval_flight_pose(clip_name: str, phase: float) -> tuple[dict[str, tuple[float, float, float]], tuple[float, float, float]]:
    """
    Returns (bone_world_euler_deltas_deg, hips_world_offset_xyz) for a given normalized phase [0..1].
    Axes convention verified on player_man_skeleton.rig:
      - rx < 0 leans torso forward / bends knee backward / swings leg back; rx > 0 pitches torso back / raises knee forward.
      - ry < 0 lowers LeftArm (-X toward -Z); ry > 0 raises LeftArm.
      - ry > 0 lowers RightArm (+X toward -Z); ry < 0 raises RightArm.
      - rz < 0 swings LeftArm forward (+Y); rz > 0 swings LeftArm backward (-Y).
      - rz > 0 swings RightArm forward (+Y); rz < 0 swings RightArm backward (-Y).
    """
    s1 = math.sin(2.0 * math.pi * phase)
    c1 = math.cos(2.0 * math.pi * phase)
    s2 = math.sin(4.0 * math.pi * phase)

    j: dict[str, tuple[float, float, float]] = {}
    hips_off = (0.0, 0.0, 0.0)

    if clip_name == "icarus_fly_ascend":
        # Vertical ascent: chest open & proud, arms tucked naturally alongside torso, left knee bent gently
        hips_off = (0.0, 0.0, 0.06 * s1)
        j["Hips"] = (6.0 + 2.0 * s1, 0.0, 0.0)
        j["Spine"] = (4.0, 0.0, 0.0)
        j["Spine2"] = (5.0, 0.0, 0.0)
        j["Neck"] = (5.0, 0.0, 0.0)
        j["Head"] = (8.0 + 2.0 * c1, 0.0, 0.0)

        j["LeftShoulder"] = (0.0, -4.0, 4.0)
        j["LeftArm"] = (-6.0, -72.0 + 3.0 * s1, 16.0)
        j["LeftForeArm"] = (0.0, -4.0, -18.0 - 3.0 * s1)
        j["LeftHand"] = (0.0, -8.0, 0.0)

        j["RightShoulder"] = (0.0, 4.0, -4.0)
        j["RightArm"] = (-6.0, 72.0 - 3.0 * s1, -16.0)
        j["RightForeArm"] = (0.0, 4.0, 18.0 + 3.0 * s1)
        j["RightHand"] = (0.0, 8.0, 0.0)

        j["LeftUpLeg"] = (34.0 + 3.0 * s1, 4.0, 0.0)
        j["LeftLeg"] = (-62.0 - 3.0 * s1, 0.0, 0.0)
        j["LeftFoot"] = (-38.0, 0.0, 0.0)

        j["RightUpLeg"] = (-10.0 - 2.0 * s1, -3.0, 0.0)
        j["RightLeg"] = (-12.0, 0.0, 0.0)
        j["RightFoot"] = (-42.0, 0.0, 0.0)
        _apply_relaxed_fingers(j, 1.0)

    elif clip_name == "icarus_fly_hover":
        # Calm, heroic suspended levitation: arms relaxed naturally down at sides with soft elbow bend
        hips_off = (0.0, 0.0, 0.08 * s1)
        j["Hips"] = (-8.0 + 2.0 * s1, 2.0 * c1, 0.0)
        j["Spine"] = (3.0, 0.0, 0.0)
        j["Spine2"] = (3.0 - 1.0 * s1, 0.0, 0.0)
        j["Neck"] = (2.0, 0.0, 0.0)
        j["Head"] = (2.0 + 1.5 * c1, 0.0, 0.0)

        j["LeftShoulder"] = (0.0, -4.0, 2.0)
        j["LeftArm"] = (-4.0, -70.0 + 3.0 * s1, 10.0)
        j["LeftForeArm"] = (0.0, -4.0, -28.0 - 3.0 * c1)
        j["LeftHand"] = (0.0, -8.0, 0.0)

        j["RightShoulder"] = (0.0, 4.0, -2.0)
        j["RightArm"] = (-4.0, 70.0 - 3.0 * s1, -10.0)
        j["RightForeArm"] = (0.0, 4.0, 28.0 + 3.0 * c1)
        j["RightHand"] = (0.0, 8.0, 0.0)

        j["LeftUpLeg"] = (28.0 + 3.0 * s1, 5.0, 0.0)
        j["LeftLeg"] = (-54.0 - 4.0 * s1, 0.0, 0.0)
        j["LeftFoot"] = (-35.0, 0.0, 0.0)

        j["RightUpLeg"] = (-8.0 - 2.5 * s1, -3.0, 0.0)
        j["RightLeg"] = (-18.0 + 2.5 * s1, 0.0, 0.0)
        j["RightFoot"] = (-40.0, 0.0, 0.0)
        _apply_relaxed_fingers(j, 1.0)

    elif clip_name == "icarus_fly_forward":
        # Natural 48-deg aerodynamic forward flight: torso angled smoothly forward, arms swept tightly back along ribs
        hips_off = (0.0, 0.0, 0.06 + 0.03 * s1)
        j["Hips"] = (-48.0 + 2.0 * s1, 0.0, 0.0)
        j["Spine"] = (5.0, 0.0, 0.0)
        j["Spine1"] = (5.0, 0.0, 0.0)
        j["Spine2"] = (4.0, 0.0, 0.0)
        j["Neck"] = (12.0, 0.0, 0.0)
        j["Neck1"] = (10.0, 0.0, 0.0)
        j["Head"] = (14.0 - 1.5 * s1, 0.0, 0.0)

        j["LeftShoulder"] = (0.0, -6.0, 8.0)
        j["LeftArm"] = (-2.0, -76.0 + 2.5 * s1, 22.0)
        j["LeftForeArm"] = (0.0, -3.0, -10.0)
        j["LeftHand"] = (0.0, -6.0, 0.0)

        j["RightShoulder"] = (0.0, 6.0, -8.0)
        j["RightArm"] = (-2.0, 76.0 - 2.5 * s1, -22.0)
        j["RightForeArm"] = (0.0, 3.0, 10.0)
        j["RightHand"] = (0.0, 6.0, 0.0)

        j["LeftUpLeg"] = (-14.0 + 2.0 * s1, 2.5, 0.0)
        j["LeftLeg"] = (-16.0 - 2.0 * s1, 0.0, 0.0)
        j["LeftFoot"] = (-45.0, 0.0, 0.0)

        j["RightUpLeg"] = (-20.0 - 2.0 * s1, -2.5, 0.0)
        j["RightLeg"] = (-24.0 + 2.0 * s1, 0.0, 0.0)
        j["RightFoot"] = (-45.0, 0.0, 0.0)
        _apply_relaxed_fingers(j, 0.9)

    elif clip_name == "icarus_fly_cruise":
        # Sleek 75-deg horizontal high-speed cruise: arms tucked tightly alongside torso/hips, streamlined legs
        hips_off = (0.0, 0.0, 0.10 + 0.025 * s2)
        j["Hips"] = (-75.0 + 1.8 * s1, 0.0, 0.0)
        j["Spine"] = (6.0, 0.0, 0.0)
        j["Spine1"] = (6.0, 0.0, 0.0)
        j["Spine2"] = (5.0, 0.0, 0.0)
        j["Neck"] = (16.0, 0.0, 0.0)
        j["Neck1"] = (14.0, 0.0, 0.0)
        j["Head"] = (20.0 - 1.5 * s1, 0.0, 0.0)

        j["LeftShoulder"] = (0.0, -6.0, 6.0)
        j["LeftArm"] = (0.0, -80.0 + 2.0 * s1, 14.0)
        j["LeftForeArm"] = (0.0, -2.0, -6.0)
        j["LeftHand"] = (0.0, -5.0, 0.0)

        j["RightShoulder"] = (0.0, 6.0, -6.0)
        j["RightArm"] = (0.0, 80.0 - 2.0 * s1, -14.0)
        j["RightForeArm"] = (0.0, 2.0, 6.0)
        j["RightHand"] = (0.0, 5.0, 0.0)

        j["LeftUpLeg"] = (-16.0 + 1.5 * s1, 2.0, 0.0)
        j["LeftLeg"] = (-8.0, 0.0, 0.0)
        j["LeftFoot"] = (-45.0, 0.0, 0.0)

        j["RightUpLeg"] = (-18.0 - 1.5 * s1, -2.0, 0.0)
        j["RightLeg"] = (-10.0, 0.0, 0.0)
        j["RightFoot"] = (-45.0, 0.0, 0.0)
        _apply_relaxed_fingers(j, 0.7)

    elif clip_name == "icarus_fly_descend":
        # Controlled upright landing brake: arms close/poised at sides, knees softly cushioned
        hips_off = (0.0, 0.0, -0.04 + 0.03 * s1)
        j["Hips"] = (-12.0 + 2.0 * s1, 0.0, 0.0)
        j["Spine"] = (4.0, 0.0, 0.0)
        j["Spine2"] = (4.0, 0.0, 0.0)
        j["Neck"] = (-2.0, 0.0, 0.0)
        j["Head"] = (-4.0, 0.0, 0.0)

        j["LeftShoulder"] = (0.0, -2.0, 0.0)
        j["LeftArm"] = (-8.0, -64.0 + 3.0 * s1, 6.0)
        j["LeftForeArm"] = (0.0, -8.0, -34.0 - 3.0 * s1)
        j["LeftHand"] = (0.0, -8.0, 0.0)

        j["RightShoulder"] = (0.0, 2.0, 0.0)
        j["RightArm"] = (-8.0, 64.0 - 3.0 * s1, -6.0)
        j["RightForeArm"] = (0.0, 8.0, 34.0 + 3.0 * s1)
        j["RightHand"] = (0.0, 8.0, 0.0)

        j["LeftUpLeg"] = (36.0 + 3.0 * s1, 5.0, 0.0)
        j["LeftLeg"] = (-64.0 - 3.0 * s1, 0.0, 0.0)
        j["LeftFoot"] = (10.0, 0.0, 0.0)

        j["RightUpLeg"] = (26.0 - 3.0 * s1, -5.0, 0.0)
        j["RightLeg"] = (-50.0 + 3.0 * s1, 0.0, 0.0)
        j["RightFoot"] = (8.0, 0.0, 0.0)
        _apply_relaxed_fingers(j, 0.9)

    else:
        raise ValueError(f"Unknown clip {clip_name}")

    return j, hips_off


def compute_rig_rest_fk(rig_rc: dict[str, Any]) -> tuple[list[str], list[int], list[tuple[float, float, float]], list[tuple[float, float, float, float]], list[tuple[float, float, float]], list[tuple[float, float, float, float]]]:
    bn = [b["$value"] for b in rig_rc["boneNames"]]
    par = [int(p) for p in rig_rc["boneParentIndexes"]]
    local_t: list[tuple[float, float, float]] = []
    local_q: list[tuple[float, float, float, float]] = []
    world_p: list[tuple[float, float, float]] = []
    world_q: list[tuple[float, float, float, float]] = []

    for i, bt in enumerate(rig_rc["boneTransforms"]):
        lt = (float(bt["Translation"]["X"]), float(bt["Translation"]["Y"]), float(bt["Translation"]["Z"]))
        lq = qnorm((float(bt["Rotation"]["i"]), float(bt["Rotation"]["j"]), float(bt["Rotation"]["k"]), float(bt["Rotation"]["r"])))
        local_t.append(lt)
        local_q.append(lq)
        p = par[i]
        if p < 0:
            world_p.append(lt)
            world_q.append(lq)
        else:
            rp = qrot(world_q[p], lt)
            world_p.append((world_p[p][0] + rp[0], world_p[p][1] + rp[1], world_p[p][2] + rp[2]))
            world_q.append(qnorm(qmul(world_q[p], lq)))

    return bn, par, local_t, local_q, world_p, world_q


def synthesize_clip_frames(
    rig_rc: dict[str, Any],
    clip_name: str,
) -> dict[str, Any]:
    bn, par, local_t, local_q, rest_wp, rest_wq = compute_rig_rest_fk(rig_rc)
    num_joints = len(bn)
    name_to_idx = {n: i for i, n in enumerate(bn)}
    hips_idx = name_to_idx["Hips"]

    # Determine set of animated bones (any bone referenced in eval_flight_pose)
    sample_j, _ = eval_flight_pose(clip_name, 0.0)
    anim_bone_names = set(sample_j.keys()) | {"Hips"}
    anim_bone_indices = sorted(name_to_idx[n] for n in anim_bone_names if n in name_to_idx)

    # For each frame, compute local_t_frame[i] and local_q_frame[i] for animated bones,
    # plus full FK world positions on frame 0 for QA visualization.
    frame_local_t: list[dict[int, tuple[float, float, float]]] = []
    frame_local_q: list[dict[int, tuple[float, float, float, float]]] = []
    qa_world_pos_f0: list[tuple[float, float, float]] = []

    for f in range(NUM_FRAMES):
        ph = float(f) / float(NUM_FRAMES - 1)
        joint_euler, hips_off = eval_flight_pose(clip_name, ph)

        r_cum = [(0.0, 0.0, 0.0, 1.0)] * num_joints
        cur_lt = dict((i, local_t[i]) for i in anim_bone_indices)
        cur_lq = dict((i, local_q[i]) for i in anim_bone_indices)

        # Modify Hips local translation in Root space
        ht = local_t[hips_idx]
        cur_lt[hips_idx] = (ht[0] + hips_off[0], ht[1] + hips_off[1], ht[2] + hips_off[2])

        # Compute cumulative body-world delta rotation per bone
        for i in range(num_joints):
            p = par[i]
            parent_rcum = r_cum[p] if p >= 0 else (0.0, 0.0, 0.0, 1.0)
            bname = bn[i]
            if bname in joint_euler:
                rx, ry, rz = joint_euler[bname]
                rj = q_euler_xyz_deg(rx, ry, rz)
            else:
                rj = (0.0, 0.0, 0.0, 1.0)
            r_cum[i] = qnorm(qmul(parent_rcum, rj))

            if i in cur_lq:
                q_w_new = qnorm(qmul(r_cum[i], rest_wq[i]))
                q_parent_new = qnorm(qmul(r_cum[p], rest_wq[p])) if p >= 0 else (0.0, 0.0, 0.0, 1.0)
                cur_lq[i] = qnorm(qmul(qconj(q_parent_new), q_w_new))

        frame_local_t.append(cur_lt)
        frame_local_q.append(cur_lq)

        if f == 0:
            wp = [(0.0, 0.0, 0.0)] * num_joints
            wq = [(0.0, 0.0, 0.0, 1.0)] * num_joints
            for i in range(num_joints):
                lt_i = cur_lt.get(i, local_t[i])
                lq_i = cur_lq.get(i, local_q[i])
                p = par[i]
                if p < 0:
                    wp[i] = lt_i
                    wq[i] = lq_i
                else:
                    rp = qrot(wq[p], lt_i)
                    wp[i] = (wp[p][0] + rp[0], wp[p][1] + rp[1], wp[p][2] + rp[2])
                    wq[i] = qnorm(qmul(wq[p], lq_i))
            qa_world_pos_f0 = wp

    return {
        "name": clip_name,
        "bn": bn,
        "par": par,
        "local_t": local_t,
        "local_q": local_q,
        "anim_bone_indices": anim_bone_indices,
        "frame_local_t": frame_local_t,
        "frame_local_q": frame_local_q,
        "qa_world_pos_f0": qa_world_pos_f0,
    }


def pack_red_quat(q: tuple[float, float, float, float]) -> tuple[int, float, float, float]:
    """Packs unit quaternion (x, y, z, w) into REDengine 4 half-angle format (sign_bit, px, py, pz)."""
    qx, qy, qz, qw = q
    n = math.sqrt(qx * qx + qy * qy + qz * qz + qw * qw)
    if n < 1e-12:
        return (0, 0.0, 0.0, 0.0)
    qx, qy, qz, qw = qx / n, qy / n, qz / n, qw / n
    sign_bit = 0x8000 if qw < 0.0 else 0
    denom = math.sqrt(1.0 + abs(qw))
    return (sign_bit, qx / denom, qy / denom, qz / denom)


def pack_fullbody_anim_buffer(
    rig_rc: dict[str, Any],
    clip_data: dict[str, Any],
) -> tuple[bytes, int, int, int]:
    """
    Packs full-body Normal animation in exact REDengine 4 `animAnimationBufferCompressed`
    raw-rotation format verified against `tpp_pma_locomotion.anims`:
      - animKeysRaw: 16 B (`<HHfff`: time_u16, idx_flags, x, y, z) strictly bone-major ((bone, time) monotonic)
      - constAnimKeys: 16 B (`<HHfff`: idx_flags, 0, x, y, z) strictly bone-sorted
      - constTrackKeys: 8 B (`<HHf`: track_idx, 0, val)
    """
    num_joints = len(clip_data["bn"])
    num_tracks = len(rig_rc.get("trackNames", []))
    anim_set = set(clip_data["anim_bone_indices"])
    hips_idx = clip_data["bn"].index("Hips")

    raw_bytes = bytearray()
    n_raw = 0
    for bidx in clip_data["anim_bone_indices"]:
        prev_q: tuple[float, float, float, float] | None = None
        for f in range(NUM_FRAMES):
            t_u16 = int(round((float(f) / float(NUM_FRAMES - 1)) * 65535.0))
            if bidx == hips_idx:
                tx, ty, tz = clip_data["frame_local_t"][f][bidx]
                raw_bytes += struct.pack("<HHfff", t_u16, bidx & 0x1FFF, float(tx), float(ty), float(tz))
                n_raw += 1

            q = clip_data["frame_local_q"][f][bidx]
            if prev_q is not None:
                if (q[0] * prev_q[0] + q[1] * prev_q[1] + q[2] * prev_q[2] + q[3] * prev_q[3]) < 0.0:
                    q = (-q[0], -q[1], -q[2], -q[3])
            prev_q = q
            sign_bit, px, py, pz = pack_red_quat(q)
            raw_bytes += struct.pack("<HHfff", t_u16, sign_bit | 0x2000 | (bidx & 0x1FFF), float(px), float(py), float(pz))
            n_raw += 1

    const_bytes = bytearray()
    n_const = 0
    for bidx in range(num_joints):
        if bidx != hips_idx:
            tx, ty, tz = clip_data["local_t"][bidx]
            const_bytes += struct.pack("<HHfff", bidx & 0x1FFF, 0, float(tx), float(ty), float(tz))
            n_const += 1
        if bidx not in anim_set:
            sign_bit, px, py, pz = pack_red_quat(clip_data["local_q"][bidx])
            const_bytes += struct.pack("<HHfff", sign_bit | 0x2000 | (bidx & 0x1FFF), 0, float(px), float(py), float(pz))
            n_const += 1

    vis_tracks = {
        "chestSpineStretchFactor",
        "headBodyPartVis",
        "leftArmBodyPartVis",
        "rightArmBodyPartVis",
        "legsBodyPartVis",
    }
    track_names = [t.get("$value", "") for t in rig_rc.get("trackNames", [])]
    track_bytes = bytearray()
    for tidx in range(num_tracks):
        tname = track_names[tidx] if tidx < len(track_names) else ""
        tval = 1.0 if tname in vis_tracks else 0.0
        track_bytes += struct.pack("<HHf", tidx, 0, tval)

    blob = bytes(raw_bytes) + bytes(const_bytes) + bytes(track_bytes)
    expected = n_raw * 16 + n_const * 16 + num_tracks * 8
    assert len(blob) == expected, f"Buffer size mismatch: {len(blob)} != {expected}"
    return blob, n_raw, n_const, num_tracks


def build_anims_json(
    tpl_anims_json: dict[str, Any],
    rig_rc: dict[str, Any],
    rig_depot_path: str,
    archive_depot_path: str,
    clip_names: list[str],
) -> tuple[dict[str, Any], dict[str, dict[str, Any]]]:
    doc = copy.deepcopy(tpl_anims_json)
    doc["Header"]["ArchiveFileName"] = archive_depot_path
    rc = doc["Data"]["RootChunk"]
    rc["rig"] = resref(rig_depot_path, "Default")

    tpl_entry = copy.deepcopy(rc["animations"][0])
    chunk_blob = bytearray()
    entries: list[dict[str, Any]] = []
    qa_clips: dict[str, dict[str, Any]] = {}

    for idx, cname_str in enumerate(clip_names):
        clip_data = synthesize_clip_frames(rig_rc, cname_str)
        qa_clips[cname_str] = clip_data
        blob, n_raw, n_const, n_tracks = pack_fullbody_anim_buffer(rig_rc, clip_data)
        offset = len(chunk_blob)
        chunk_blob += blob

        ent = copy.deepcopy(tpl_entry)
        ent["HandleId"] = str(idx * 3)
        aw = ent["Data"]["animation"]
        aw["HandleId"] = str(idx * 3 + 1)
        ad = aw["Data"]
        ad["name"] = cname(cname_str)
        ad["duration"] = DURATION
        ad["animationType"] = "Normal"
        ad["motionExtraction"] = None
        ad["frameClamping"] = 0
        ad["frameClampingStartFrame"] = -1
        ad["frameClampingEndFrame"] = -1
        ad["tags"] = {"$type": "redTagList", "tags": []}

        abw = ad["animBuffer"]
        abw["HandleId"] = str(idx * 3 + 2)
        ab = abw["Data"]
        ab["duration"] = DURATION
        ab["numFrames"] = NUM_FRAMES
        ab["numJoints"] = len(clip_data["bn"])
        ab["numTracks"] = n_tracks
        ab["numAnimKeys"] = 0
        ab["numAnimKeysRaw"] = n_raw
        ab["numConstAnimKeys"] = n_const
        ab["numTrackKeys"] = 0
        ab["numConstTrackKeys"] = n_tracks
        ab["hasRawRotations"] = 1
        ab["isScaleConstant"] = 1
        ab["extraDataNames"] = []
        ab["fallbackFrameIndices"] = [0]
        ab["animKeys"] = None
        ab["animKeysRaw"] = None
        ab["constAnimKeys"] = None
        ab["trackKeys"] = None
        ab["constTrackKeys"] = None
        ab["tempBuffer"] = None
        ab["inplaceCompressedBuffer"] = None
        ab["defferedBuffer"] = None
        ab["dataAddress"] = {
            "$type": "animAnimDataAddress",
            "fsetInBytes": offset,
            "unkIndex": 0,
            "zeInBytes": len(blob),
        }
        entries.append(ent)

    rc["animations"] = entries
    rc["animationDataChunks"] = [
        {
            "$type": "animAnimDataChunk",
            "buffer": {
                "BufferId": "0",
                "Flags": 0,
                "Bytes": base64.b64encode(bytes(chunk_blob)).decode("ascii"),
            },
        }
    ]
    return doc, qa_clips


# ---------------------------------------------------------------------------
# QA 3-View Pose Renderer (Front / Side / Isometric)
# ---------------------------------------------------------------------------

def render_poses_qa(qa_clips: dict[str, dict[str, Any]], out_png: Path) -> None:
    bones_pairs = [
        ("Hips", "Spine"), ("Spine", "Spine1"), ("Spine1", "Spine2"), ("Spine2", "Spine3"),
        ("Spine3", "Neck"), ("Neck", "Neck1"), ("Neck1", "Head"),
        ("Spine3", "LeftShoulder"), ("LeftShoulder", "LeftArm"), ("LeftArm", "LeftForeArm"), ("LeftForeArm", "LeftHand"),
        ("Spine3", "RightShoulder"), ("RightShoulder", "RightArm"), ("RightArm", "RightForeArm"), ("RightForeArm", "RightHand"),
        ("Hips", "LeftUpLeg"), ("LeftUpLeg", "LeftLeg"), ("LeftLeg", "LeftFoot"), ("LeftFoot", "LeftToeBase"),
        ("Hips", "RightUpLeg"), ("RightUpLeg", "RightLeg"), ("RightLeg", "RightFoot"), ("RightFoot", "RightToeBase"),
    ]
    order = ["icarus_fly_ascend", "icarus_fly_hover", "icarus_fly_forward", "icarus_fly_cruise", "icarus_fly_descend"]
    titles = [
        "ASCEND (Elevacion)",
        "HOVER (Flotacion)",
        "FORWARD GLIDE (Planeo)",
        "CRUISE 3D (Crucero)",
        "DESCEND (Descenso)",
    ]

    cell_w, cell_h = 440, 300
    img = Image.new("RGB", (cell_w * 3, cell_h * len(order)), (17, 21, 29))
    draw = ImageDraw.Draw(img)

    def proj_front(p: tuple[float, float, float]) -> tuple[float, float]:
        return p[0], p[2]

    def proj_side(p: tuple[float, float, float]) -> tuple[float, float]:
        return p[1], p[2]

    def proj_iso(p: tuple[float, float, float]) -> tuple[float, float]:
        ang_z = math.radians(-35.0)
        ang_x = math.radians(20.0)
        x1 = p[0] * math.cos(ang_z) - p[1] * math.sin(ang_z)
        y1 = p[0] * math.sin(ang_z) + p[1] * math.cos(ang_z)
        z2 = p[2] * math.cos(ang_x) - y1 * math.sin(ang_x)
        return x1, z2

    for row_idx, (cname_str, title) in enumerate(zip(order, titles)):
        cd = qa_clips[cname_str]
        bn = cd["bn"]
        wp = cd["qa_world_pos_f0"]
        idx_map = {n: i for i, n in enumerate(bn)}

        views = [
            (0, f"{title} - FRONT (X,Z)", proj_front),
            (1, f"{title} - SIDE (+Y fwd,Z)", proj_side),
            (2, f"{title} - ISO 3D", proj_iso),
        ]
        for col_idx, lbl, pfn in views:
            ox = col_idx * cell_w
            oy = row_idx * cell_h
            draw.rectangle([ox + 8, oy + 8, ox + cell_w - 8, oy + cell_h - 8], fill=(23, 29, 40), outline=(42, 52, 68))

            def to_px(p: tuple[float, float, float]) -> tuple[int, int]:
                u, v = pfn(p)
                px = int(ox + cell_w * 0.5 + u * 125.0)
                py = int(oy + cell_h * 0.85 - v * 125.0)
                return px, py

            # Ground reference line (Z=0)
            g0 = to_px((-0.8, 0.0, 0.0))
            g1 = to_px((0.8, 0.0, 0.0))
            draw.line([g0, g1], fill=(55, 65, 81), width=1)

            for a_name, b_name in bones_pairs:
                pa = to_px(wp[idx_map[a_name]])
                pb = to_px(wp[idx_map[b_name]])
                col = (92, 214, 255) if "Left" in b_name else ((255, 158, 100) if "Right" in b_name else (226, 232, 240))
                draw.line([pa, pb], fill=col, width=4)
                draw.ellipse([pb[0] - 3, pb[1] - 3, pb[0] + 3, pb[1] + 3], fill=col)

            hp = to_px(wp[idx_map["Head"]])
            draw.ellipse([hp[0] - 7, hp[1] - 7, hp[0] + 7, hp[1] + 7], fill=(34, 197, 94))
            draw.text((ox + 18, oy + 16), lbl, fill=(226, 232, 240))

    out_png.parent.mkdir(parents=True, exist_ok=True)
    img.save(out_png)


# ---------------------------------------------------------------------------
# ArchiveXL Patch Entities & player_base.animgraph Injection
# ---------------------------------------------------------------------------

def build_patch_entity_json(
    tpl_ent_json: dict[str, Any],
    archive_depot_path: str,
    anims_depot_path: str,
) -> dict[str, Any]:
    doc = copy.deepcopy(tpl_ent_json)
    doc["Header"]["ArchiveFileName"] = archive_depot_path
    rc = doc["Data"]["RootChunk"]
    rc["appearances"] = []
    rc["backendDataOverrides"] = []
    rc["bindingOverrides"] = []
    rc["compiledData"] = None
    rc["includes"] = []
    rc["inplaceResources"] = []
    rc["resolvedDependencies"] = []
    rc["entity"] = None
    rc["visualTagsSchema"] = None
    rc["components"] = [
        {
            "$type": "entAnimationSetupExtensionComponent",
            "animations": {
                "$type": "animAnimSetup",
                "cinematics": [],
                "gameplay": [
                    {
                        "$type": "animAnimSetupEntry",
                        "animSet": resref(anims_depot_path, "Default"),
                        "priority": 100,
                        "variableNames": [],
                    }
                ],
            },
            "controlBinding": {
                "HandleId": "1",
                "Data": {
                    "$type": "entAnimationControlBinding",
                    "bindName": cname("root"),
                    "enabled": 1,
                    "enableMask": {
                        "$type": "entTagMask",
                        "excludedTags": {
                            "$type": "redTagList",
                            "tags": [cname("NoBinding")],
                        },
                        "hardTags": {"$type": "redTagList", "tags": []},
                        "softTags": {"$type": "redTagList", "tags": []},
                    },
                },
            },
            "id": "884411009911002211",
            "isOverrideContainer": 0,
            "isReplicable": 0,
            "name": cname("IcarusFlightAnimset"),
        }
    ]
    return doc


def build_icarus_tpp_head_entity_json(
    tpl_fpp_head_ent: dict[str, Any],
    tpl_player_fpp_ent: dict[str, Any],
) -> dict[str, Any]:
    """Builds a standalone CharacterCustomization head entity with isHiddenInFpp=0 (including groupName='TPP')."""
    doc = copy.deepcopy(tpl_fpp_head_ent)
    doc["Header"]["ArchiveFileName"] = "project_icarus\\entities\\icarus_tpp_head.ent"
    rc = doc["Data"]["RootChunk"]

    wanted_specs = [
        ("gameuiCharacterCustomizationFaceController", "9011000000000001000", True, "IcarusHead_TPP", "TPP"),
        ("gameuiCharacterCustomizationFaceController", "9011000000000001001", True, "IcarusHead_Face", "face"),
        ("gameuiCharacterCustomizationHairstyleController", "9011000000000001002", True, "IcarusHead_Hair", "hairs"),
        ("gameuiCharacterCustomizationBeardController", "9011000000000001003", True, "IcarusHead_Beard", "beards"),
        ("entMorphTargetManagerComponent", "9011000000000001004", False, "IcarusHead_Morph", None),
        ("entVisualControllerComponent", "9011000000000001005", False, "IcarusHead_Visual", None),
    ]

    src_by_type: dict[str, dict[str, Any]] = {}
    for comp in tpl_player_fpp_ent["Data"]["RootChunk"].get("components", []):
        ctype = comp.get("$type", "")
        if ctype not in src_by_type:
            src_by_type[ctype] = comp

    six_components: list[dict[str, Any]] = []
    cruid_dict: dict[str, str] = {"0": "0"}
    for idx, (ctype, new_cruid, clear_hidden, override_name, override_group) in enumerate(wanted_specs, start=1):
        if ctype not in src_by_type:
            raise RuntimeError(f"Missing expected component {ctype} in player_ma_fpp.ent")
        comp = copy.deepcopy(src_by_type[ctype])
        comp["id"] = new_cruid
        if override_name is not None:
            comp["name"] = cname(override_name)
        if override_group is not None:
            comp["groupName"] = cname(override_group)
        if clear_hidden:
            comp["isHiddenInFpp"] = 0
        six_components.append(comp)
        cruid_dict[str(idx)] = new_cruid

    rc["components"] = copy.deepcopy(six_components)
    cd_data = rc["compiledData"]["Data"]
    base_item_chunk = copy.deepcopy(cd_data["Chunks"][0])
    cd_data["Chunks"] = [base_item_chunk] + copy.deepcopy(six_components)
    cd_data["CruidDict"] = cruid_dict

    for container_name, chunks in [("components", rc["components"]), ("compiledData.Chunks", cd_data["Chunks"][1:])]:
        found = {
            (c.get("$type"), c.get("groupName", {}).get("$value") if isinstance(c.get("groupName"), dict) else None): c
            for c in chunks
        }
        if len(chunks) != 6:
            raise AssertionError(f"Expected 6 components in {container_name}, got {len(chunks)}")
        for ctype, _, clear_hidden, _, override_group in wanted_specs:
            key = (ctype, override_group)
            if key not in found:
                raise AssertionError(f"Missing {key} in {container_name}")
            if clear_hidden and found[key].get("isHiddenInFpp") != 0:
                raise AssertionError(f"Expected isHiddenInFpp=0 on {key} in {container_name}")

    return doc


def build_icarus_fpp_head_entity_json(
    tpl_fpp_head_ent: dict[str, Any],
    tpl_player_fpp_ent: dict[str, Any],
) -> dict[str, Any]:
    """Builds a symmetric CharacterCustomization FPP restore entity with isHiddenInFpp=1."""
    doc = copy.deepcopy(tpl_fpp_head_ent)
    doc["Header"]["ArchiveFileName"] = "project_icarus\\entities\\icarus_fpp_head.ent"
    rc = doc["Data"]["RootChunk"]

    wanted_specs = [
        ("gameuiCharacterCustomizationFaceController", "9011000000000002001", 1, "IcarusFppHead_Face", "face"),
        ("gameuiCharacterCustomizationHairstyleController", "9011000000000002002", 1, "IcarusFppHead_Hair", "hairs"),
        ("gameuiCharacterCustomizationBeardController", "9011000000000002003", 1, "IcarusFppHead_Beard", "beards"),
        ("entMorphTargetManagerComponent", "9011000000000002004", None, "IcarusFppHead_Morph", None),
        ("entVisualControllerComponent", "9011000000000002005", None, "IcarusFppHead_Visual", None),
    ]

    src_by_type: dict[str, dict[str, Any]] = {}
    for comp in tpl_player_fpp_ent["Data"]["RootChunk"].get("components", []):
        ctype = comp.get("$type", "")
        if ctype not in src_by_type:
            src_by_type[ctype] = comp

    five_components: list[dict[str, Any]] = []
    cruid_dict: dict[str, str] = {"0": "0"}
    for idx, (ctype, new_cruid, hidden_val, override_name, override_group) in enumerate(wanted_specs, start=1):
        if ctype not in src_by_type:
            raise RuntimeError(f"Missing expected component {ctype} in player_ma_fpp.ent")
        comp = copy.deepcopy(src_by_type[ctype])
        comp["id"] = new_cruid
        comp["name"] = cname(override_name)
        if override_group is not None:
            comp["groupName"] = cname(override_group)
        if hidden_val is not None:
            comp["isHiddenInFpp"] = hidden_val
        five_components.append(comp)
        cruid_dict[str(idx)] = new_cruid

    rc["components"] = copy.deepcopy(five_components)
    cd_data = rc["compiledData"]["Data"]
    base_item_chunk = copy.deepcopy(cd_data["Chunks"][0])
    cd_data["Chunks"] = [base_item_chunk] + copy.deepcopy(five_components)
    cd_data["CruidDict"] = cruid_dict

    for container_name, chunks in [("components", rc["components"]), ("compiledData.Chunks", cd_data["Chunks"][1:])]:
        found = {
            (c.get("$type"), c.get("groupName", {}).get("$value") if isinstance(c.get("groupName"), dict) else None): c
            for c in chunks
        }
        if len(chunks) != 5:
            raise AssertionError(f"Expected 5 components in {container_name}, got {len(chunks)}")
        for ctype, _, hidden_val, _, override_group in wanted_specs:
            key = (ctype, override_group)
            if key not in found:
                raise AssertionError(f"Missing {key} in {container_name}")
            if hidden_val is not None and found[key].get("isHiddenInFpp") != 1:
                raise AssertionError(f"Expected isHiddenInFpp=1 on {key} in {container_name}")

    return doc


def build_icarus_items_factory_csv_json(tpl_csv: dict[str, Any]) -> dict[str, Any]:
    """Builds the ArchiveXL item factory CSV registering icarus_tpp_head and icarus_fpp_head."""
    doc = copy.deepcopy(tpl_csv)
    doc["Header"]["ArchiveFileName"] = "project_icarus\\factories\\icarus_items.csv"
    doc["Data"]["RootChunk"]["compiledData"] = [
        ["icarus_tpp_head", "project_icarus\\entities\\icarus_tpp_head.ent", "false"],
        ["icarus_fpp_head", "project_icarus\\entities\\icarus_fpp_head.ent", "false"],
        ["icarus_valkyrie9_app", "project_icarus\\weapons\\icarus_valkyrie9\\icarus_valkyrie9.app", "false"],
        ["icarus_valkyrie9_base1_app", "project_icarus\\weapons\\icarus_valkyrie9\\icarus_valkyrie9_base1.app", "false"],
        ["icarus_valkyrie9_mag_app", "project_icarus\\weapons\\icarus_valkyrie9\\icarus_valkyrie9_mag.app", "false"],
        ["icarus_valkyrie9_mag_empty_app", "project_icarus\\weapons\\icarus_valkyrie9\\icarus_valkyrie9_mag_empty.app", "false"],
        ["icarus_valkyrie9_scope_app", "project_icarus\\weapons\\icarus_valkyrie9\\icarus_valkyrie9_scope.app", "true"],
        ["icarus_valkyrie9_silencer_app", "project_icarus\\weapons\\icarus_valkyrie9\\icarus_valkyrie9_silencer.app", "true"],
    ]
    return doc


def _max_hid(obj: Any) -> int:
    mx = 0
    if isinstance(obj, dict):
        if "HandleId" in obj:
            try:
                mx = max(mx, int(obj["HandleId"]))
            except Exception:
                pass
        for v in obj.values():
            mx = max(mx, _max_hid(v))
    elif isinstance(obj, list):
        for v in obj:
            mx = max(mx, _max_hid(v))
    return mx


def _base_node(hid: int, ntype: str, **fields: Any) -> dict[str, Any]:
    d: dict[str, Any] = {
        "$type": ntype,
        "debugName": cname("None"),
        "id": 4294967295,
        "poseInfoLogger": None,
        "visAxes": 0,
        "visMask": None,
        "visNames": 0,
        "visPostPose": 0,
        "visPostPoseColor": {"$type": "Color", "Alpha": 0, "Blue": 0, "Green": 0, "Red": 0},
        "visPrePose": 0,
        "visPrePoseColor": {"$type": "Color", "Alpha": 0, "Blue": 0, "Green": 0, "Red": 0},
        "visRigPartMask": cname("None"),
        "visWhenActive": 0,
    }
    d.update(fields)
    return {"HandleId": str(hid), "Data": d}


def build_patched_player_base_animgraph(tpl_ag_json: dict[str, Any]) -> dict[str, Any]:
    doc = copy.deepcopy(tpl_ag_json)
    doc["Header"]["ArchiveFileName"] = "base\\gameplay\\anim_graphs\\player_base.animgraph"
    rc = doc["Data"]["RootChunk"]

    feat_name = "IcarusFlight"
    feat_class = "AnimFeature_IcarusFlight"
    if feat_name not in {f.get("name", {}).get("$value") for f in rc.get("animFeatures", [])}:
        rc.setdefault("animFeatures", []).append(
            {
                "$type": "animAnimFeatureEntry",
                "className": cname(feat_class),
                "debugEnabled": 0,
                "forceAllocate": 0,
                "name": cname(feat_name),
            }
        )

    # Root is nodesToInit[0] (animAnimNode_Root), containing nodes[0] = animAnimNode_Output (HandleId "1")
    root_node = rc["nodesToInit"][0]["Data"]
    out_node = None
    for nd in root_node.get("nodes", []):
        if isinstance(nd, dict) and nd.get("Data", {}).get("$type") == "animAnimNode_Output":
            out_node = nd["Data"]
            break
    if out_node is None:
        raise RuntimeError("animAnimNode_Output not found inside player_base.animgraph rootNode.")

    orig_root_pose = copy.deepcopy(out_node["node"]["node"])

    nxt = _max_hid(rc) + 10
    init_ids: list[int] = []

    def alloc(is_node: bool = True) -> int:
        nonlocal nxt
        cid = nxt
        nxt += 1
        if is_node:
            init_ids.append(cid)
        return cid

    def make_tr(phase_val: int, target_idx: int, dur: float = 0.20) -> dict[str, Any]:
        tr_id = alloc(False)
        cond_id = alloc(False)
        interp_id = alloc(False)
        return {
            "HandleId": str(tr_id),
            "Data": {
                "$type": "animAnimStateTransitionDescription",
                "actionAnimDatabaseRef": null_resref("Default"),
                "animFeatureName": cname("None"),
                "canRequestInertialization": 0,
                "condition": {
                    "HandleId": str(cond_id),
                    "Data": {
                        "$type": "animAnimStateTransitionCondition_IntFeature",
                        "compareFunc": "Equal",
                        "compareValue": phase_val,
                        "debugInput": 0,
                        "featureName": cname(feat_name),
                        "featurePropertyName": cname("phase"),
                    },
                },
                "duration": dur,
                "interpolator": {
                    "HandleId": str(interp_id),
                    "Data": {
                        "$type": "animAnimStateTransitionInterpolator_Blend",
                        "interpolationType": "Linear",
                        "visTransitionDuration": 1,
                    },
                },
                "isEnabled": 1,
                "isForcedToTrue": 0,
                "isOutTransitionFromAction": 0,
                "priority": 0,
                "supportBlendFromPose": 0,
                "syncMethod": None,
                "targetStateIndex": target_idx,
            },
        }

    def make_sk_state(state_name: str, anim_name: str, out_tr_indices: list[int]) -> dict[str, Any]:
        st_id = alloc(True)
        so_id = alloc(True)
        sk_id = alloc(True)
        sk_node = _base_node(
            sk_id,
            "animAnimNode_SkAnim",
            animation=cname(anim_name),
            animLoopEventName=cname("None"),
            applyInertializationOnAnimSetSwap=1,
            applyMotion=0,
            clipEnd=0,
            clipEndByEvent=cname("None"),
            clipFront=0,
            clipFrontByEvent=cname("None"),
            collectEvents=0,
            convertToAdditive=0,
            debug=0,
            debugFootsteps=0,
            fireAnimLoopEvent=0,
            isLooped=1,
            motionProvider=None,
            popDataByTag=cname("None"),
            pushDataByTag=cname("None"),
            pushSafeCutTag=cname("None"),
            resume=0,
        )
        so_node = _base_node(so_id, "animAnimNode_Output", node={"$type": "animPoseLink", "node": sk_node})
        return {
            "HandleId": str(st_id),
            "Data": {
                "$type": "animAnimNode_State",
                "debugName": cname("None"),
                "id": 4294967295,
                "name": cname(state_name),
                "nodes": [so_node, {"HandleRefId": str(sk_id)}],
                "outTransitionIndices": out_tr_indices,
                "poseInfoLogger": None,
                "preventTransitionsInActivationFrame": 0,
                "requiredQualityDistanceCategory": 4,
                "tags": [],
                "visAxes": 0,
                "visMask": None,
                "visNames": 0,
                "visPostPose": 0,
                "visPostPoseColor": {"$type": "Color", "Alpha": 0, "Blue": 0, "Green": 0, "Red": 0},
                "visPrePose": 0,
                "visPrePoseColor": {"$type": "Color", "Alpha": 0, "Blue": 0, "Green": 0, "Red": 0},
                "visRigPartMask": cname("None"),
                "visWhenActive": 0,
            },
        }

    # Frozen state
    frz_st_id = alloc(True)
    frz_out_id = alloc(True)
    frz_term_id = alloc(True)
    frz_term = _base_node(frz_term_id, "animAnimNode_IdentityPoseTerminator")
    frz_out = _base_node(frz_out_id, "animAnimNode_Output", node={"$type": "animPoseLink", "node": frz_term})
    frozen_state = {
        "HandleId": str(frz_st_id),
        "Data": {
            "$type": "animAnimNode_StateFrozen",
            "debugName": cname("None"),
            "id": 4294967295,
            "name": cname("None"),
            "nodes": [frz_out],
            "outTransitionIndices": [],
            "poseInfoLogger": None,
            "preventTransitionsInActivationFrame": 0,
            "requiredQualityDistanceCategory": 4,
            "tags": [],
            "visAxes": 0,
            "visMask": None,
            "visNames": 0,
            "visPostPose": 0,
            "visPostPoseColor": {"$type": "Color", "Alpha": 0, "Blue": 0, "Green": 0, "Red": 0},
            "visPrePose": 0,
            "visPrePoseColor": {"$type": "Color", "Alpha": 0, "Blue": 0, "Green": 0, "Red": 0},
            "visRigPartMask": cname("None"),
            "visWhenActive": 0,
        },
    }

    # 6 states matching phase = 0..5 (0=Idle, 1=Ascend, 2=Hover, 3=Cruise, 4=Descend, 5=Forward)
    state_specs = [
        ("IcarusIdle", "icarus_fly_hover"),
        ("IcarusAscend", "icarus_fly_ascend"),
        ("IcarusHover", "icarus_fly_hover"),
        ("IcarusCruise", "icarus_fly_cruise"),
        ("IcarusDescend", "icarus_fly_descend"),
        ("IcarusForward", "icarus_fly_forward"),
    ]
    transitions: list[dict[str, Any]] = []
    states: list[dict[str, Any]] = []
    for s_idx, (sname, anim_name) in enumerate(state_specs):
        out_trs: list[int] = []
        for t_idx in range(len(state_specs)):
            if t_idx == s_idx:
                continue
            out_trs.append(len(transitions))
            dur = 0.16 if t_idx == 3 or s_idx == 3 else 0.20
            transitions.append(make_tr(t_idx, t_idx, dur=dur))
        states.append(make_sk_state(sname, anim_name, out_trs))

    sm_id = alloc(True)
    any_interp_id = alloc(False)
    sm_node = {
        "HandleId": str(sm_id),
        "Data": {
            "$type": "animAnimNode_StateMachine",
            "anyStateInterpolator": {
                "HandleId": str(any_interp_id),
                "Data": {
                    "$type": "animAnimStateTransitionInterpolator_Blend",
                    "interpolationType": "Linear",
                    "visTransitionDuration": 1,
                },
            },
            "conditionalEntries": [],
            "debugFlag": 0,
            "debugName": cname("None"),
            "defaultStateIndex": 0,
            "frozenState": frozen_state,
            "globalTransitions": [],
            "id": 4294967295,
            "notifyOnEnterState": 0,
            "poseInfoLogger": None,
            "states": states,
            "transitions": transitions,
            "visAxes": 0,
            "visMask": None,
            "visNames": 0,
            "visPostPose": 0,
            "visPostPoseColor": {"$type": "Color", "Alpha": 0, "Blue": 0, "Green": 0, "Red": 0},
            "visPrePose": 0,
            "visPrePoseColor": {"$type": "Color", "Alpha": 0, "Blue": 0, "Green": 0, "Red": 0},
            "visRigPartMask": cname("None"),
            "visWhenActive": 0,
        },
    }

    def make_bone_branch(bone_names: list[str]) -> dict[str, Any]:
        bm_id = alloc(False)
        return {
            "HandleId": str(bm_id),
            "Data": {
                "$type": "animPoseBlendMethod_BoneBranch",
                "bones": [
                    {
                        "$type": "animOverrideBlendBoneInfo",
                        "transformIndex": {
                            "$type": "animTransformIndex",
                            "name": cname(bname),
                        },
                        "weight": 1,
                    }
                    for bname in bone_names
                ],
            },
        }

    legs_weight_id = alloc(True)
    legs_weight_node = _base_node(
        legs_weight_id,
        "animAnimNode_FloatInput",
        debugInput=0,
        group=cname(feat_name),
        name=cname("legsWeight"),
    )

    legs_ov_id = alloc(True)
    legs_ov_node = _base_node(
        legs_ov_id,
        "animAnimNode_BlendOverride",
        blendAllTracks=0,
        blendMethod=make_bone_branch(["LeftUpLeg", "RightUpLeg"]),
        blendTrackMode="AGBT_Interpolate",
        bones=[],
        getDeltaMotionFromOverride=0,
        inputNode={"$type": "animPoseLink", "node": orig_root_pose},
        overrideInputNode={"$type": "animPoseLink", "node": sm_node},
        postProcess=None,
        syncMethod=None,
        timeWarpingEnabled=0,
        tracks=[],
        weightNode={"$type": "animFloatLink", "node": legs_weight_node},
    )

    arms_weight_id = alloc(True)
    arms_weight_node = _base_node(
        arms_weight_id,
        "animAnimNode_FloatInput",
        debugInput=0,
        group=cname(feat_name),
        name=cname("armsWeight"),
    )

    arms_ov_id = alloc(True)
    arms_ov_node = _base_node(
        arms_ov_id,
        "animAnimNode_BlendOverride",
        blendAllTracks=0,
        blendMethod=make_bone_branch(["LeftShoulder", "RightShoulder"]),
        blendTrackMode="AGBT_Interpolate",
        bones=[],
        getDeltaMotionFromOverride=0,
        inputNode={"$type": "animPoseLink", "node": legs_ov_node},
        overrideInputNode={"$type": "animPoseLink", "node": {"HandleRefId": str(sm_id)}},
        postProcess=None,
        syncMethod=None,
        timeWarpingEnabled=0,
        tracks=[],
        weightNode={"$type": "animFloatLink", "node": arms_weight_node},
    )

    body_weight_id = alloc(True)
    body_weight_node = _base_node(
        body_weight_id,
        "animAnimNode_FloatInput",
        debugInput=0,
        group=cname(feat_name),
        name=cname("weight"),
    )

    body_ov_id = alloc(True)
    body_ov_node = _base_node(
        body_ov_id,
        "animAnimNode_BlendOverride",
        blendAllTracks=0,
        blendMethod=make_bone_branch(["Hips", "LeftUpLeg", "RightUpLeg"]),
        blendTrackMode="AGBT_Interpolate",
        bones=[],
        getDeltaMotionFromOverride=0,
        inputNode={"$type": "animPoseLink", "node": arms_ov_node},
        overrideInputNode={"$type": "animPoseLink", "node": {"HandleRefId": str(sm_id)}},
        postProcess=None,
        syncMethod=None,
        timeWarpingEnabled=0,
        tracks=[],
        weightNode={"$type": "animFloatLink", "node": body_weight_node},
    )

    out_node["node"]["node"] = body_ov_node
    for hid in init_ids:
        rc["nodesToInit"].append({"HandleRefId": str(hid)})

    return doc


def build_patched_player_locomotion_animgraph(tpl_loco_ag_json: dict[str, Any]) -> dict[str, Any]:
    """Wraps player_locomotion.animgraph root SM so vanilla Ground/Jog/Sprint clips stop evaluating during flight."""
    doc = copy.deepcopy(tpl_loco_ag_json)
    doc["Header"]["ArchiveFileName"] = "base\\gameplay\\anim_graphs\\player_locomotion.animgraph"
    rc = doc["Data"]["RootChunk"]

    feat_name = "IcarusFlight"
    feat_class = "AnimFeature_IcarusFlight"
    if feat_name not in {f.get("name", {}).get("$value") for f in rc.get("animFeatures", [])}:
        rc.setdefault("animFeatures", []).append(
            {
                "$type": "animAnimFeatureEntry",
                "className": cname(feat_class),
                "debugEnabled": 0,
                "forceAllocate": 0,
                "name": cname(feat_name),
            }
        )

    root_node = rc["nodesToInit"][0]["Data"]
    out_node = None
    for nd in root_node.get("nodes", []):
        if isinstance(nd, dict) and nd.get("Data", {}).get("$type") == "animAnimNode_Output":
            out_node = nd["Data"]
            break
    if out_node is None:
        raise RuntimeError("animAnimNode_Output not found inside player_locomotion.animgraph rootNode.")

    orig_root_pose = copy.deepcopy(out_node["node"]["node"])
    orig_hid = orig_root_pose.get("HandleId")
    if not orig_hid:
        raise RuntimeError("Expected inline orig_root_pose with HandleId inside player_locomotion.animgraph.")

    nxt = _max_hid(rc) + 10
    init_ids: list[int] = []

    def alloc(is_node: bool = True) -> int:
        nonlocal nxt
        cid = nxt
        nxt += 1
        if is_node:
            init_ids.append(cid)
        return cid

    def make_tr(compare_func: str, compare_value: int, target_idx: int, dur: float) -> dict[str, Any]:
        tr_id = alloc(False)
        cond_id = alloc(False)
        interp_id = alloc(False)
        return {
            "HandleId": str(tr_id),
            "Data": {
                "$type": "animAnimStateTransitionDescription",
                "actionAnimDatabaseRef": null_resref("Default"),
                "animFeatureName": cname("None"),
                "canRequestInertialization": 0,
                "condition": {
                    "HandleId": str(cond_id),
                    "Data": {
                        "$type": "animAnimStateTransitionCondition_IntFeature",
                        "compareFunc": compare_func,
                        "compareValue": compare_value,
                        "debugInput": 0,
                        "featureName": cname(feat_name),
                        "featurePropertyName": cname("phase"),
                    },
                },
                "duration": dur,
                "interpolator": {
                    "HandleId": str(interp_id),
                    "Data": {
                        "$type": "animAnimStateTransitionInterpolator_Blend",
                        "interpolationType": "Linear",
                        "visTransitionDuration": 1,
                    },
                },
                "isEnabled": 1,
                "isForcedToTrue": 0,
                "isOutTransitionFromAction": 0,
                "priority": 0,
                "supportBlendFromPose": 0,
                "syncMethod": None,
                "targetStateIndex": target_idx,
            },
        }

    # State 0: NormalLocomotion (wraps untouched vanilla root SM; do not re-add orig_hid to nodesToInit)
    s0_id = alloc(True)
    s0_out_id = alloc(True)
    s0_out_node = _base_node(s0_out_id, "animAnimNode_Output", node={"$type": "animPoseLink", "node": orig_root_pose})
    state0 = {
        "HandleId": str(s0_id),
        "Data": {
            "$type": "animAnimNode_State",
            "debugName": cname("None"),
            "id": 4294967295,
            "name": cname("NormalLocomotion"),
            "nodes": [s0_out_node, {"HandleRefId": str(orig_hid)}],
            "outTransitionIndices": [0],
            "poseInfoLogger": None,
            "preventTransitionsInActivationFrame": 0,
            "requiredQualityDistanceCategory": 4,
            "tags": [],
            "visAxes": 0,
            "visMask": None,
            "visNames": 0,
            "visPostPose": 0,
            "visPostPoseColor": {"$type": "Color", "Alpha": 0, "Blue": 0, "Green": 0, "Red": 0},
            "visPrePose": 0,
            "visPrePoseColor": {"$type": "Color", "Alpha": 0, "Blue": 0, "Green": 0, "Red": 0},
            "visRigPartMask": cname("None"),
            "visWhenActive": 0,
        },
    }

    # State 1: IcarusFlightSilent (neutral looped jump_loop_0 with collectEvents=0 -> zero FootPlant/Foley events)
    s1_id = alloc(True)
    s1_out_id = alloc(True)
    sk_id = alloc(True)
    sk_node = _base_node(
        sk_id,
        "animAnimNode_SkAnim",
        animation=cname("jump_loop_0"),
        animLoopEventName=cname("None"),
        applyInertializationOnAnimSetSwap=1,
        applyMotion=0,
        clipEnd=0,
        clipEndByEvent=cname("None"),
        clipFront=0,
        clipFrontByEvent=cname("None"),
        collectEvents=0,
        convertToAdditive=0,
        debug=0,
        debugFootsteps=0,
        fireAnimLoopEvent=0,
        isLooped=1,
        motionProvider=None,
        popDataByTag=cname("None"),
        pushDataByTag=cname("None"),
        pushSafeCutTag=cname("None"),
        resume=0,
    )
    s1_out_node = _base_node(s1_out_id, "animAnimNode_Output", node={"$type": "animPoseLink", "node": sk_node})
    state1 = {
        "HandleId": str(s1_id),
        "Data": {
            "$type": "animAnimNode_State",
            "debugName": cname("None"),
            "id": 4294967295,
            "name": cname("IcarusFlightSilent"),
            "nodes": [s1_out_node, {"HandleRefId": str(sk_id)}],
            "outTransitionIndices": [1],
            "poseInfoLogger": None,
            "preventTransitionsInActivationFrame": 0,
            "requiredQualityDistanceCategory": 4,
            "tags": [],
            "visAxes": 0,
            "visMask": None,
            "visNames": 0,
            "visPostPose": 0,
            "visPostPoseColor": {"$type": "Color", "Alpha": 0, "Blue": 0, "Green": 0, "Red": 0},
            "visPrePose": 0,
            "visPrePoseColor": {"$type": "Color", "Alpha": 0, "Blue": 0, "Green": 0, "Red": 0},
            "visRigPartMask": cname("None"),
            "visWhenActive": 0,
        },
    }

    frz_st_id = alloc(True)
    frz_out_id = alloc(True)
    frz_term_id = alloc(True)
    frz_term = _base_node(frz_term_id, "animAnimNode_IdentityPoseTerminator")
    frz_out = _base_node(frz_out_id, "animAnimNode_Output", node={"$type": "animPoseLink", "node": frz_term})
    frozen_state = {
        "HandleId": str(frz_st_id),
        "Data": {
            "$type": "animAnimNode_StateFrozen",
            "debugName": cname("None"),
            "id": 4294967295,
            "name": cname("None"),
            "nodes": [frz_out],
            "outTransitionIndices": [],
            "poseInfoLogger": None,
            "preventTransitionsInActivationFrame": 0,
            "requiredQualityDistanceCategory": 4,
            "tags": [],
            "visAxes": 0,
            "visMask": None,
            "visNames": 0,
            "visPostPose": 0,
            "visPostPoseColor": {"$type": "Color", "Alpha": 0, "Blue": 0, "Green": 0, "Red": 0},
            "visPrePose": 0,
            "visPrePoseColor": {"$type": "Color", "Alpha": 0, "Blue": 0, "Green": 0, "Red": 0},
            "visRigPartMask": cname("None"),
            "visWhenActive": 0,
        },
    }

    tr_0_to_1 = make_tr("Greater", 0, 1, dur=0.08)
    tr_1_to_0 = make_tr("LessEqual", 0, 0, dur=0.12)

    sm_id = alloc(True)
    any_interp_id = alloc(False)
    sm_node = {
        "HandleId": str(sm_id),
        "Data": {
            "$type": "animAnimNode_StateMachine",
            "anyStateInterpolator": {
                "HandleId": str(any_interp_id),
                "Data": {
                    "$type": "animAnimStateTransitionInterpolator_Blend",
                    "interpolationType": "Linear",
                    "visTransitionDuration": 1,
                },
            },
            "conditionalEntries": [],
            "debugFlag": 0,
            "debugName": cname("None"),
            "defaultStateIndex": 0,
            "frozenState": frozen_state,
            "globalTransitions": [],
            "id": 4294967295,
            "notifyOnEnterState": 0,
            "poseInfoLogger": None,
            "states": [state0, state1],
            "transitions": [tr_0_to_1, tr_1_to_0],
            "visAxes": 0,
            "visMask": None,
            "visNames": 0,
            "visPostPose": 0,
            "visPostPoseColor": {"$type": "Color", "Alpha": 0, "Blue": 0, "Green": 0, "Red": 0},
            "visPrePose": 0,
            "visPrePoseColor": {"$type": "Color", "Alpha": 0, "Blue": 0, "Green": 0, "Red": 0},
            "visRigPartMask": cname("None"),
            "visWhenActive": 0,
        },
    }

    out_node["node"]["node"] = sm_node
    for hid in init_ids:
        rc["nodesToInit"].append({"HandleRefId": str(hid)})

    return doc


# ---------------------------------------------------------------------------
# Silent Anti-Gravity Audio Synthesis (48 kHz Ogg Vorbis via numpy + ffmpeg)
# ---------------------------------------------------------------------------

def _write_ogg(samples: np.ndarray, out_ogg: Path, sr: int = 48000) -> None:
    ffmpeg = find_ffmpeg()
    out_ogg.parent.mkdir(parents=True, exist_ok=True)
    pcm = np.clip(samples, -0.98, 0.98)
    pcm_i16 = (pcm * 32767.0).astype(np.int16)

    with tempfile.NamedTemporaryFile(suffix=".wav", delete=False) as tf:
        wav_path = Path(tf.name)
    try:
        # Write stereo/mono PCM WAV header manually (zero extra dependencies)
        data_bytes = pcm_i16.tobytes()
        with wav_path.open("wb") as wf:
            wf.write(b"RIFF")
            wf.write(struct.pack("<I", 36 + len(data_bytes)))
            wf.write(b"WAVEfmt ")
            wf.write(struct.pack("<IHHIIHH", 16, 1, 1, sr, sr * 2, 2, 16))
            wf.write(b"data")
            wf.write(struct.pack("<I", len(data_bytes)))
            wf.write(data_bytes)

        subprocess.run(
            [ffmpeg, "-y", "-i", str(wav_path), "-c:a", "libvorbis", "-q:a", "6", str(out_ogg)],
            check=True, capture_output=True,
        )
    finally:
        if wav_path.is_file():
            wav_path.unlink()


def generate_audio_assets() -> None:
    sr = 48000
    rng = np.random.default_rng(7711)

    # 1. Engage: warm sub-harmonic anti-gravity swell (0.80 s)
    t1 = np.linspace(0.0, 0.80, int(sr * 0.80), endpoint=False)
    env1 = np.sin(np.pi * np.clip(t1 / 0.14, 0.0, 1.0) * 0.5) * np.exp(-t1 * 2.2)
    f_sweep = 65.0 + 115.0 * (1.0 - np.exp(-t1 * 5.0))
    phase1 = 2.0 * np.pi * np.cumsum(f_sweep) / sr
    sig1 = (0.55 * np.sin(phase1) + 0.25 * np.sin(2.0 * phase1) + 0.12 * np.sin(3.0 * phase1)) * env1 * 0.28
    _write_ogg(sig1, MOD_ROOT / "files/r6/audioware/ProjectIcarus/audio/sfx/icarus_grav_engage.ogg", sr)

    # 2. Disengage: gentle downward harmonic release (0.70 s)
    t2 = np.linspace(0.0, 0.70, int(sr * 0.70), endpoint=False)
    env2 = np.sin(np.pi * np.clip(t2 / 0.06, 0.0, 1.0) * 0.5) * np.exp(-t2 * 3.4)
    f_down = 165.0 * np.exp(-t2 * 2.2) + 45.0
    phase2 = 2.0 * np.pi * np.cumsum(f_down) / sr
    sig2 = (0.60 * np.sin(phase2) + 0.25 * np.sin(0.5 * phase2)) * env2 * 0.25
    _write_ogg(sig2, MOD_ROOT / "files/r6/audioware/ProjectIcarus/audio/sfx/icarus_grav_disengage.ogg", sr)

    # 3. Hover loop: serene, ultra-quiet low gravimetric hum (4.00 s, exact 0.25 Hz multiples -> seamless)
    dur = 4.00
    t3 = np.linspace(0.0, dur, int(sr * dur), endpoint=False)
    mod3 = 1.0 + 0.14 * np.sin(2.0 * np.pi * 0.50 * t3)
    sig3 = (
        0.55 * np.sin(2.0 * np.pi * 54.0 * t3)
        + 0.28 * np.sin(2.0 * np.pi * 81.0 * t3)
        + 0.12 * np.sin(2.0 * np.pi * 108.0 * t3)
        + 0.05 * np.sin(2.0 * np.pi * 162.0 * t3)
    ) * mod3 * 0.11
    _write_ogg(sig3, MOD_ROOT / "files/r6/audioware/ProjectIcarus/audio/sfx/icarus_grav_hover_loop.ogg", sr)

    # 4. Cruise loop: soft high-altitude air glide + warm harmonic field (4.00 s, seamless)
    noise = rng.normal(0.0, 1.0, len(t3))
    # Smooth band-limited wind via FFT (140 Hz - 520 Hz soft rolloff)
    freqs = np.fft.rfftfreq(len(t3), 1.0 / sr)
    spec = np.fft.rfft(noise)
    bp = np.exp(-0.5 * ((freqs - 280.0) / 140.0) ** 2)
    bp[freqs < 40.0] = 0.0
    wind = np.fft.irfft(spec * bp, n=len(t3))
    wind = wind / max(float(np.max(np.abs(wind))), 1e-6)
    hum4 = (
        0.50 * np.sin(2.0 * np.pi * 72.0 * t3)
        + 0.25 * np.sin(2.0 * np.pi * 108.0 * t3)
        + 0.15 * np.sin(2.0 * np.pi * 144.0 * t3)
    )
    sig4 = (0.09 * wind + 0.09 * hum4) * (1.0 + 0.10 * np.sin(2.0 * np.pi * 0.75 * t3))
    _write_ogg(sig4, MOD_ROOT / "files/r6/audioware/ProjectIcarus/audio/sfx/icarus_grav_cruise_loop.ogg", sr)

    yaml_path = MOD_ROOT / "files/r6/audioware/ProjectIcarus/ProjectIcarus.yaml"
    yaml_path.parent.mkdir(parents=True, exist_ok=True)
    yaml_path.write_text(
        "# Proyecto Ícaro (Project Icarus) — Audioware Anti-Gravity SFX\n"
        "version: 1.0.0\n"
        "sfx:\n"
        "  icarus_grav_engage:\n"
        "    file: ./audio/sfx/icarus_grav_engage.ogg\n"
        "  icarus_grav_disengage:\n"
        "    file: ./audio/sfx/icarus_grav_disengage.ogg\n"
        "  icarus_grav_hover_loop:\n"
        "    file: ./audio/sfx/icarus_grav_hover_loop.ogg\n"
        "  icarus_grav_cruise_loop:\n"
        "    file: ./audio/sfx/icarus_grav_cruise_loop.ogg\n",
        encoding="utf-8",
    )


def main() -> None:
    parser = argparse.ArgumentParser(description="Project Icarus Milestone 1.2 asset generator.")
    parser.add_argument(
        "--only-loco-animgraph",
        action="store_true",
        help="Only generate patched player_locomotion.animgraph.json without touching .xl/.yaml/other assets.",
    )
    args = parser.parse_args()

    print("[1/5] Ensuring vanilla CR2W templates...")
    paths = ensure_vanilla_templates()

    if args.only_loco_animgraph:
        print("[LOCO] Patching player_locomotion.animgraph.json only...")
        tpl_loco_ag = json.loads(paths["loco_animgraph"].read_text(encoding="utf-8"))
        loco_ag_patched = build_patched_player_locomotion_animgraph(tpl_loco_ag)
        loco_ag_path = MOD_ROOT / "wolvenkit_src/archive/base/gameplay/anim_graphs/player_locomotion.animgraph.json"
        loco_ag_path.parent.mkdir(parents=True, exist_ok=True)
        loco_ag_path.write_text(json.dumps(loco_ag_patched, indent=2), encoding="utf-8")
        print(f"[DONE] Written {loco_ag_path}")
        return

    rig_ma_rc = json.loads(paths["rig_ma"].read_text(encoding="utf-8"))["Data"]["RootChunk"]
    rig_wa_rc = json.loads(paths["rig_wa"].read_text(encoding="utf-8"))["Data"]["RootChunk"]
    tpl_ag = json.loads(paths["animgraph"].read_text(encoding="utf-8"))
    tpl_loco_ag = json.loads(paths["loco_animgraph"].read_text(encoding="utf-8"))
    tpl_anims = json.loads(paths["anims_tpl"].read_text(encoding="utf-8"))
    tpl_ent = json.loads(paths["ent_tpl"].read_text(encoding="utf-8"))
    tpl_fpp_head_ent = json.loads(paths["fpp_head_ent"].read_text(encoding="utf-8"))
    tpl_csv = json.loads(paths["items_csv"].read_text(encoding="utf-8"))

    clip_names = [
        "icarus_fly_ascend",
        "icarus_fly_hover",
        "icarus_fly_forward",
        "icarus_fly_cruise",
        "icarus_fly_descend",
    ]

    print("[2/5] Synthesizing 152-bone flight animations (Male + Female)...")
    anims_ma, qa_ma = build_anims_json(
        tpl_anims, rig_ma_rc,
        "base\\characters\\entities\\player\\player_man_skeleton.rig",
        "project_icarus\\animations\\icarus_flight_ma.anims",
        clip_names,
    )
    anims_wa, _ = build_anims_json(
        tpl_anims, rig_wa_rc,
        "base\\characters\\entities\\player\\player_woman_skeleton.rig",
        "project_icarus\\animations\\icarus_flight_wa.anims",
        clip_names,
    )

    anim_dir = MOD_ROOT / "wolvenkit_src/archive/project_icarus/animations"
    anim_dir.mkdir(parents=True, exist_ok=True)
    (anim_dir / "icarus_flight_ma.anims.json").write_text(json.dumps(anims_ma, indent=2), encoding="utf-8")
    (anim_dir / "icarus_flight_wa.anims.json").write_text(json.dumps(anims_wa, indent=2), encoding="utf-8")

    qa_png = SCRATCH_DIR / "icarus_poses_qa.png"
    render_poses_qa(qa_ma, qa_png)
    print(f"      QA render saved: {qa_png}")

    print("[3/5] Building ArchiveXL patch entities and ProjectIcarus.xl...")
    ent_dir = MOD_ROOT / "wolvenkit_src/archive/project_icarus/entities"
    ent_dir.mkdir(parents=True, exist_ok=True)
    ent_ma = build_patch_entity_json(
        tpl_ent,
        "project_icarus\\entities\\icarus_flight_patch_ma.ent",
        "project_icarus\\animations\\icarus_flight_ma.anims",
    )
    ent_wa = build_patch_entity_json(
        tpl_ent,
        "project_icarus\\entities\\icarus_flight_patch_wa.ent",
        "project_icarus\\animations\\icarus_flight_wa.anims",
    )
    (ent_dir / "icarus_flight_patch_ma.ent.json").write_text(json.dumps(ent_ma, indent=2), encoding="utf-8")
    (ent_dir / "icarus_flight_patch_wa.ent.json").write_text(json.dumps(ent_wa, indent=2), encoding="utf-8")

    tpp_head_ent = build_icarus_tpp_head_entity_json(tpl_fpp_head_ent, tpl_ent)
    (ent_dir / "icarus_tpp_head.ent.json").write_text(json.dumps(tpp_head_ent, indent=2), encoding="utf-8")

    fpp_head_ent = build_icarus_fpp_head_entity_json(tpl_fpp_head_ent, tpl_ent)
    (ent_dir / "icarus_fpp_head.ent.json").write_text(json.dumps(fpp_head_ent, indent=2), encoding="utf-8")

    fac_dir = MOD_ROOT / "wolvenkit_src/archive/project_icarus/factories"
    fac_dir.mkdir(parents=True, exist_ok=True)
    items_csv = build_icarus_items_factory_csv_json(tpl_csv)
    (fac_dir / "icarus_items.csv.json").write_text(json.dumps(items_csv, indent=2), encoding="utf-8")

    xl_path = MOD_ROOT / "files/archive/pc/mod/ProjectIcarus.xl"
    xl_path.write_text(
        "# Proyecto Ícaro (Project Icarus) — ArchiveXL manifest\n"
        "journal:\n"
        "  - project_icarus\\journal\\project_icarus.journal\n"
        "factories:\n"
        "  - project_icarus\\factories\\icarus_items.csv\n"
        "localization:\n"
        "  onscreens:\n"
        "    en-us: project_icarus\\localization\\en-us.json\n"
        "    es-es: project_icarus\\localization\\es-es.json\n"
        "    es-mx: project_icarus\\localization\\es-es.json\n"
        "resource:\n"
        "  patch:\n"
        "    project_icarus\\entities\\icarus_flight_patch_ma.ent:\n"
        "      - base\\characters\\entities\\player\\player_ma_fpp.ent\n"
        "      - ep1\\characters\\entities\\player\\player_ma_fpp_ep1.ent\n"
        "    project_icarus\\entities\\icarus_flight_patch_wa.ent:\n"
        "      - base\\characters\\entities\\player\\player_wa_fpp.ent\n"
        "      - ep1\\characters\\entities\\player\\player_wa_fpp_ep1.ent\n",
        encoding="utf-8",
    )

    print("[4/5] Patching player_base.animgraph.json and player_locomotion.animgraph.json...")
    ag_patched = build_patched_player_base_animgraph(tpl_ag)
    ag_path = MOD_ROOT / "wolvenkit_src/archive/base/gameplay/anim_graphs/player_base.animgraph.json"
    ag_path.parent.mkdir(parents=True, exist_ok=True)
    ag_path.write_text(json.dumps(ag_patched, indent=2), encoding="utf-8")

    loco_ag_patched = build_patched_player_locomotion_animgraph(tpl_loco_ag)
    loco_ag_path = MOD_ROOT / "wolvenkit_src/archive/base/gameplay/anim_graphs/player_locomotion.animgraph.json"
    loco_ag_path.parent.mkdir(parents=True, exist_ok=True)
    loco_ag_path.write_text(json.dumps(loco_ag_patched, indent=2), encoding="utf-8")

    print("[5/5] Synthesizing Audioware silent anti-gravity SFX...")
    generate_audio_assets()
    print("[DONE] All Milestone 1.2 assets generated successfully.")


if __name__ == "__main__":
    main()
