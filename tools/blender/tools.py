#!/usr/bin/env python3
"""The hand tools and the van: assets/tools/*.glb. The axe and pickaxe are the
Fantasy Props MegaKit's bronze ones with steel heads; the sledgehammer is made
here. A tool's origin is where the right hand holds it, and its handle runs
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
            ("shotgun", lambda: gun(guns % "Shotgun_1", 0.17, (-0.02, 0, -0.035)))):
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
