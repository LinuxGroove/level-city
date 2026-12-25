#!/usr/bin/env python3
"""The hand tools, the big machines' arms and the van: assets/tools/*.glb. The
axe and pickaxe are the Fantasy Props MegaKit's bronze ones with steel heads,
the guns are the Ultimate Gun Pack's, and the rest are made here. A tool's origin is where the right hand holds it, and its handle runs
up +Y in the game, with the working face to +Z.

    python tools/blender/tools.py --quaternius ../quaternius-assets --kenney ../kenney-assets
"""
import argparse
import math
import os
import sys

import bpy  # before bmesh, which comes with it
import bmesh
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import common as c


def headed(path, scale, grip, head_from, turn):
    c.empty()
    bm, mats = c.load(path, scale)
    lo, _ = c.bounds(bm)
    mats.append("steel")
    for f in bm.faces:
        m = f.calc_center_median()
        if m.z - lo.z > head_from and not (abs(m.x) < 0.035 * scale and abs(m.y) < 0.035 * scale):
            f.material_index = len(mats) - 1
    bm.transform(Matrix.Rotation(turn, 4, "Z") @ Matrix.Translation((0, 0, -lo.z - grip)))
    return bm, mats


def bevelled(lo, hi, w):
    b = c.box(lo, hi)
    bmesh.ops.bevel(b, geom=b.edges[:], offset=w, segments=2, affect="EDGES", profile=0.6)
    return b


def merge(parts):
    out = bmesh.new()
    for b, m in parts:
        for f in b.faces:
            f.material_index = m
        t = bpy.data.meshes.new("t")
        b.to_mesh(t)
        out.from_mesh(t)
    return out


def sledge():
    c.empty()
    handle = bmesh.new()
    bmesh.ops.create_cone(handle, cap_ends=True, segments=10, radius1=0.019, radius2=0.015, depth=0.86,
                          matrix=Matrix.Translation((0, 0, 0.22)))
    grip = bmesh.new()
    bmesh.ops.create_cone(grip, cap_ends=True, segments=10, radius1=0.022, radius2=0.021, depth=0.26,
                          matrix=Matrix.Translation((0, 0, -0.07)))
    head = bevelled((-0.045, -0.115, 0.56), (0.045, 0.115, 0.65), 0.014)
    faces = [bevelled((-0.05, s * 0.115 - 0.012, 0.555), (0.05, s * 0.115 + 0.012, 0.655), 0.006) for s in (-1, 1)]
    return merge([(handle, 0), (grip, 1), (head, 2)] + [(f, 3) for f in faces]), ["handle", "grip", "iron", "steel"]


def gun(path, scale, grip):
    """A gun from the Ultimate Gun Pack: `grip` (as it comes, in metres) at
    the origin, and turned so that it points where a tool's working face does."""
    c.empty()
    bm, mats = c.load(path, scale)
    bm.transform(Matrix.Rotation(-math.pi / 2, 4, "Z") @ Matrix.Translation(-Vector(grip)))
    return bm, ["gun_" + m for m in mats]


def rod(a, b, r, segments=14, r2=None):
    """A cylinder from `a` to `b`."""
    a, b = Vector(a), Vector(b)
    bm = bmesh.new()
    turn = (b - a).to_track_quat("Z", "Y").to_matrix().to_4x4()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=segments, radius1=r, radius2=r if r2 is None else r2, depth=(b - a).length,
                          matrix=Matrix.Translation((a + b) / 2) @ turn)
    return bm


def bar(a, b, w, h, bevel=0.0):
    """A square bar from `a` to `b`, `w` wide (along x) and `h` deep."""
    a, b = Vector(a), Vector(b)
    k = c.box((-w / 2, -h / 2, 0), (w / 2, h / 2, (b - a).length))
    if bevel:
        bmesh.ops.bevel(k, geom=k.edges[:], offset=bevel, segments=2, affect="EDGES", profile=0.6)
    d = (b - a).normalized()
    side = Vector((1, 0, 0))
    m = Matrix((side, d.cross(side), d)).transposed().to_4x4()
    m.translation = a
    k.transform(m)
    return k


# These four point along +X while they're made, as the gun pack's do.
AHEAD = Matrix.Rotation(-math.pi / 2, 4, "Z")


def grinder():
    c.empty()
    body = [(rod((-0.02, 0, 0.06), (0.21, 0, 0.06), 0.034), 0), (rod((0.19, 0, 0.06), (0.27, 0, 0.06), 0.028, r2=0.024), 1),
            (bevelled((-0.05, -0.022, 0.03), (0.0, 0.022, 0.095), 0.01), 0), (bevelled((-0.028, -0.016, -0.1), (0.012, 0.016, 0.04), 0.008), 2),
            (rod((0.235, -0.005, 0.06), (0.235, 0.045, 0.06), 0.022), 1), (rod((0.235, 0.03, 0.06), (0.235, 0.034, 0.06), 0.088, 28), 3),
            (rod((0.235, 0.028, 0.06), (0.235, 0.04, 0.06), 0.018), 2), (rod((0.2, 0, 0.09), (0.2, 0, 0.19), 0.015), 2),
            (bevelled((0.15, 0.015, 0.10), (0.27, 0.05, 0.155), 0.012), 1)]
    bm = merge(body)
    bm.transform(AHEAD)
    return bm, ["hivis", "iron", "grip", "steel"]


def breaker():
    c.empty()
    body = [(bevelled((0.0, -0.055, 0.03), (0.3, 0.055, 0.15), 0.025), 0), (rod((0.28, 0, 0.09), (0.42, 0, 0.09), 0.045, r2=0.034), 1),
            (rod((0.42, 0, 0.09), (0.78, 0, 0.09), 0.015), 2), (rod((0.76, 0, 0.09), (0.84, 0, 0.09), 0.015, r2=0.003), 2),
            (bevelled((-0.03, -0.018, -0.1), (0.015, 0.018, 0.05), 0.009), 3), (rod((0.33, -0.05, 0.09), (0.33, 0.05, 0.09), 0.05), 1),
            (rod((0.33, 0, 0.1), (0.33, 0, 0.24), 0.017), 3), (bevelled((0.06, -0.06, 0.06), (0.2, 0.06, 0.12), 0.01), 3)]
    bm = merge(body)
    bm.transform(AHEAD)
    return bm, ["hivis", "iron", "steel", "grip"]


def charge():
    """A charge as it's stuck on, flat against what's behind it."""
    c.empty()
    return merge([(bevelled((-0.09, -0.06, -0.12), (0.09, 0.0, 0.12), 0.012), 0), (bevelled((-0.05, -0.075, -0.05), (0.05, -0.055, 0.05), 0.006), 1),
                  (rod((0.02, -0.07, 0.03), (0.02, -0.085, 0.03), 0.009), 2), (bar((-0.094, -0.03, -0.07), (0.094, -0.03, -0.07), 0.02, 0.02), 1),
                  (rod((-0.03, -0.07, 0.04), (-0.03, -0.075, 0.13), 0.004, 6), 3)]), ["charge", "grip", "hivis", "steel"]


def plan_board():
    """The implosion plan: a clipboard of a control box, with its key and lamps."""
    c.empty()
    parts = [(bevelled((-0.13, -0.03, -0.02), (0.13, 0.03, 0.17), 0.012), 0), (c.box((-0.1, -0.034, 0.06), (0.1, -0.028, 0.15)), 1),
             (rod((0.07, -0.03, 0.02), (0.07, -0.05, 0.02), 0.022), 2), (bevelled((-0.02, -0.02, -0.1), (0.02, 0.02, 0.0), 0.008), 3)]
    parts += [(rod((x, -0.03, 0.03), (x, -0.038, 0.03), 0.007, 8), 4) for x in (-0.09, -0.06, -0.03, 0.0)]
    return merge(parts), ["hivis", "facade_dark", "charge", "grip", "Green"]


def knuckles():
    """One fist of the knuckle rig, over a closed hand: +Z is the thumb's side
    and -Y the way it hits."""
    c.empty()
    parts = [(bevelled((-0.035, -0.055, -0.06), (0.035, -0.02, 0.06), 0.01), 0), (bevelled((-0.045, -0.02, -0.065), (0.0, 0.1, 0.065), 0.012), 1)]
    parts += [(rod((0.0, -0.05, z), (0.0, -0.08, z), 0.016, 10, 0.009), 2) for z in (-0.042, -0.014, 0.014, 0.042)]
    parts += [(rod((-0.05, 0.0, z), (-0.05, 0.11, z), 0.011, 10), 2) for z in (-0.035, 0.035)]
    return merge(parts), ["iron", "hivis", "steel"]


# The machines' arms, a part at a time: each starts at the origin and runs
# along -Y (ahead), so Machine can bend them to wherever they're wanted.
def boom():
    c.empty()
    return merge([(bar((0, 0.2, 0), (0, -2.0, 0.22), 0.34, 0.5, 0.04), 0), (bar((0, -1.95, 0.2), (0, -3.9, 0.0), 0.3, 0.4, 0.04), 0),
                  (rod((-0.24, 0, 0), (0.24, 0, 0), 0.2), 1), (rod((-0.22, -3.9, 0), (0.22, -3.9, 0), 0.17), 1),
                  (rod((0, -0.5, 0.42), (0, -2.1, 0.62), 0.075), 1), (rod((0, -2.0, 0.6), (0, -3.5, 0.3), 0.045), 2)]), ["hivis", "iron", "steel"]


def stick():
    c.empty()
    return merge([(bar((0, 0.45, 0.06), (0, -3.2, 0), 0.26, 0.34, 0.03), 0), (rod((-0.19, -3.2, 0), (0.19, -3.2, 0), 0.13), 1),
                  (rod((0, -0.2, 0.28), (0, -2.0, 0.26), 0.06), 1), (rod((0, -1.9, 0.26), (0, -2.9, 0.18), 0.035), 2)]), ["hivis", "iron", "steel"]


def bucket():
    c.empty()
    parts = [(bar((0, 0.02, 0.0), (0, -0.5, -0.35), 0.8, 0.07), 0), (bar((0, -0.02, 0.0), (0, 0.18, -0.62), 0.8, 0.07), 0),
             (bar((0, 0.16, -0.6), (0, -0.42, -0.74), 0.8, 0.07), 0), (rod((-0.3, 0, 0), (0.3, 0, 0), 0.1), 0)]
    parts += [(bar((x, 0.1, -0.36), (x, -0.36, -0.52), 0.05, 0.5), 0) for x in (-0.39, 0.39)]
    parts += [(bar((x, -0.36, -0.73), (x, -0.62, -0.78), 0.1, 0.06), 1) for x in (-0.33, -0.11, 0.11, 0.33)]
    return merge(parts), ["iron", "steel"]


def jib():
    """The crane's arm, a lattice 7.4 m long."""
    c.empty()
    parts, far, n = [], 7.4, 9
    size = lambda t: 0.36 - 0.2 * t
    for x, z in ((-1, -1), (1, -1), (-1, 1), (1, 1)):
        parts.append((rod((x * size(0), 0, z * size(0)), (x * size(1), -far, z * size(1)), 0.035, 8), 0))
    for i in range(n):
        a, b = i / n, (i + 1) / n
        for x in (-1, 1):
            parts.append((rod((x * size(a), -a * far, -size(a)), (x * size(b), -b * far, size(b)), 0.02, 6), 0))
            parts.append((rod((-size(a), -a * far, x * size(a)), (size(b), -b * far, x * size(b)), 0.02, 6), 0))
    parts.append((rod((-0.2, -far, 0), (0.2, -far, 0), 0.22, 18), 1))
    return merge(parts), ["hivis", "iron"]


def ball():
    c.empty()
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=20, v_segments=14, radius=0.62)
    return merge([(bm, 0), (rod((0, 0, 0.5), (0, 0, 0.86), 0.12, 12, 0.07), 1), (rod((0, 0, -0.06), (0, 0, 0.06), 0.635, 24), 1)]), ["iron", "steel"]


def cab():
    """What you see of the cab you're sat in, from your eyes: the pillars, the
    sill and the levers."""
    c.empty()
    parts = [(bar((x * 0.86, -0.85, -1.2), (x * 0.92, -0.7, 0.95), 0.09, 0.09, 0.015), 0) for x in (-1, 1)]
    parts += [(bevelled((-0.95, -1.0, -0.98), (0.95, -0.72, -0.62), 0.05), 0), (bar((-0.95, -0.72, 0.93), (0.95, -0.72, 0.93), 0.09, 0.09), 0),
              (bevelled((-0.55, -0.74, -0.66), (0.55, -0.6, -0.56), 0.03), 1)]
    for x in (-0.3, 0.3):
        parts += [(rod((x, -0.62, -0.62), (x * 0.96, -0.56, -0.4), 0.014, 10), 1), (rod((x * 0.96, -0.56, -0.41), (x * 0.95, -0.55, -0.33), 0.03, 12, 0.024), 2)]
    return merge(parts), ["hivis", "grip", "charge"]


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--quaternius", required=True)
    ap.add_argument("--kenney", required=True)
    a = ap.parse_args()
    props = os.path.join(os.path.abspath(a.quaternius), "Fantasy Props MegaKit[Standard]/Exports/glTF/%s.gltf")
    guns = os.path.join(os.path.abspath(a.quaternius), "Ultimate Gun Pack by Quaternius/OBJ/%s.obj")
    for name, made in (
            ("axe", lambda: headed(props % "Axe_Bronze", 0.85, 0.16, 0.5, math.pi / 2)),
            ("pickaxe", lambda: headed(props % "Pickaxe_Bronze", 0.72, 0.18, 0.6, math.pi / 2)),
            ("sledgehammer", sledge),
            ("pistol", lambda: gun(guns % "Pistol_1", 0.12, (-0.012, 0, -0.012))),
            ("shotgun", lambda: gun(guns % "Shotgun_1", 0.17, (-0.02, 0, -0.035))),
            ("assault_rifle", lambda: gun(guns % "AssaultRifle_3", 0.17, (-0.02, 0, -0.005))),
            ("long_rifle", lambda: gun(guns % "SniperRifle_1", 0.17, (-0.045, 0, -0.035))),
            ("angle_grinder", grinder), ("demolition_hammer", breaker), ("shaped_charges", charge), ("implosion_plan", plan_board),
            ("knuckle_rig", knuckles), ("boom", boom), ("stick", stick), ("bucket", bucket), ("jib", jib), ("ball", ball), ("cab", cab)):
        bm, mats = made()
        c.add(bm, name, mats, centre=False)
        c.save("assets/tools/%s.glb" % name)
        print("TOOL", name, [tuple(round(v, 2) for v in p) for p in c.bounds(bm)], mats)
    c.empty()
    bm, mats = c.load(os.path.join(os.path.abspath(a.kenney), "3D assets/Car Kit/Models/GLB format/delivery.glb"), 1.7)
    c.add(bm, "van", mats, centre=False)
    c.save("assets/street/van.glb")
    from PIL import Image
    src = os.path.join(a.kenney, "3D assets/Car Kit/Models/GLB format/Textures/colormap.png")
    Image.open(src).convert("RGB").save(os.path.join(c.ROOT, "assets/street/cars.webp"), lossless=True)


main()
