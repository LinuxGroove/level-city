#!/usr/bin/env python3
"""Every breakable thing: assets/things/<id>.glb whole, and <id>_pieces.glb
cut up, both at real size with the origin on the floor.

    python tools/blender/things.py --quaternius ../quaternius-assets --kenney ../kenney-assets [id ...]
"""
import argparse
import os
import sys

import bpy  # before bmesh, which comes with it
import bmesh
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import common as c

PROPS = "Q/Fantasy Props MegaKit[Standard]/Exports/glTF/%s.gltf"
NATURE = "Q/Stylized Nature MegaKit[Standard]/glTF/%s.gltf"
CITY = "Q/Downtown City MegaKit[Source]/Exports/glTF (Godot)/%s.gltf"
MARKET = "K/3D assets/Mini Market/Models/GLB format/%s.glb"
ARCADE = "K/3D assets/Mini Arcade/Models/GLB format/%s.glb"
FURNITURE = "K/3D assets/Furniture Kit/Models/GLTF format/%s.glb"

# id, model, scale, pieces, what it's made of inside, how pieces stretch (x, y, up)
THINGS = [
    ("wine_glass", "K/3D assets/Food Kit/Models/GLB format/glass-wine.glb", 0.40, 7, "glass", (1, 1, 1)),
    ("dinner_plate", PROPS % "Table_Plate", 0.85, 6, "ceramic", (1, 1, 9)),
    ("mug", PROPS % "Mug", 0.75, 7, "wood", (1, 1, 2)),
    ("table_lamp", FURNITURE % "lampSquareTable", 1.9, 7, "ceramic", (1, 1, 1)),
    ("vase", PROPS % "Vase_4", 0.70, 10, "ceramic", (1, 1, 1)),
    ("row_of_books", PROPS % "BookGroup_Medium_1", 0.80, 9, "paper", (0.4, 3, 3)),
    ("radio", FURNITURE % "radio", 1.5, 8, "circuit", (1, 1, 1)),
    ("toaster", FURNITURE % "toaster", 1.7, 7, "circuit", (1, 1, 1)),
    ("bathroom_mirror", FURNITURE % "bathroomMirror", 1.9, 9, "glass", (1, 4, 1)),
    ("dining_chair", PROPS % "Chair_1", 0.95, 10, "wood", (0.7, 0.7, 2.5)),
    ("microwave", FURNITURE % "kitchenMicrowave", 1.7, 9, "circuit", (1, 1, 1)),
    ("old_television", FURNITURE % "televisionVintage", 1.8, 11, "circuit", (1, 1, 1)),
    ("nightstand", PROPS % "Nightstand_Shelf", 0.75, 10, "wood", (0.8, 0.8, 2)),
    ("dining_table", PROPS % "Table_Large", 0.9, 12, "wood", (2.5, 0.8, 1)),
    ("bookcase", PROPS % "Bookcase_2", 0.85, 14, "wood", (0.7, 1, 2.4)),
    ("kitchen_cabinet", FURNITURE % "kitchenCabinet", 2.0, 10, "wood", (0.8, 0.8, 2)),
    ("toilet", FURNITURE % "toilet", 1.75, 11, "ceramic", (1, 1, 1)),
    ("bed", PROPS % "Bed_Twin1", 0.85, 15, "wood", (0.8, 2.2, 1)),
    ("interior_door", CITY % "Door_4", 1.0, 11, "wood", (0.5, 2, 3)),
    ("bathtub", FURNITURE % "bathtub", 1.45, 12, "ceramic", (1, 1, 1)),
    ("fridge", FURNITURE % "kitchenFridge", 1.9, 12, "metal", (1, 1, 1)),
    ("tree_stump", "Q/Ultimate Nature Pack by Quaternius/OBJ/TreeStump.obj", 0.85, 9, "wood", (0.7, 0.7, 2.5)),
    ("dead_tree", NATURE % "DeadTree_1", 0.5, 14, "wood", (0.6, 0.6, 2.5)),
    # Market Row
    ("shopping_basket", MARKET % "shopping-basket", 1.4, 7, "metal", (1, 1, 1)),
    ("bread_display", MARKET % "display-bread", 2.2, 12, "wood", (1, 1, 1)),
    ("awning", CITY % "Prop_Awning_Bakery", 1.0, 10, "paper", (1, 1, 1)),
    ("shop_window", CITY % "Marble_ShopWindow", 1.0, 22, "glass", (1, 9, 1)),
    ("stocked_shelf", MARKET % "shelf-boxes", 2.2, 14, "metal", (1, 1, 1)),
    ("cash_register", MARKET % "cash-register", 2.0, 12, "circuit", (1, 1, 1)),
    ("shop_sign", CITY % "Prop_Sign_Bakery", 0.48, 9, "metal", (1, 5, 1)),
    ("chest_freezer", MARKET % "freezer", 2.4, 12, "metal", (1, 1, 1)),
    ("arcade_machine", ARCADE % "arcade-machine", 2.4, 13, "circuit", (1, 1, 1)),
    ("pinball_table", ARCADE % "pinball", 2.2, 13, "circuit", (1, 1, 1)),
    ("vending_machine", ARCADE % "vending-machine", 2.5, 13, "metal", (1, 1, 1)),
    ("claw_machine", ARCADE % "claw-machine", 2.3, 15, "glass", (1, 1, 1)),
    ("garden_boulder", NATURE % "Rock_Medium_1", 0.5, 11, "rock", (1, 1, 1)),
    ("shopfront_wall", CITY % "Trim_FirstFloor_Wall", 1.0, 16, "brick", (1, 9, 1)),
]
# Kept where the kit has them, rather than stood on the floor: they hang on, or
# are, the wall.
HUNG = ("awning", "shop_sign", "shop_window", "shopfront_wall", "dead_tree", "tree_stump")
# The mini kits' shared picture of colours, by the name Mats has for it.
PALETTES = {MARKET: "market", ARCADE: "arcade"}

# Panels: the standing one is the kit's own model; these are its pieces, cut
# from its collision shape. A window's are cut from the frame round the glass
# (x0, up0, x1, up1), which is also what it collides with once the glass is out.
PANELS = [
    ("panel", "Brick_Plain_3", [(-1, 0, 1, 3)], 0.2, 16),
    ("panel_window", "Brick_Window_Trim", None, 0.2, 15),
    ("panel_window_wide", "WhiteBrick_Window", None, 0.2, 26),
    ("panel_door", "DoorFrame_MetalBrick", [(-1, 0, -0.5, 3), (0.5, 0, 1, 3), (-0.5, 2.3, 0.5, 3)], 0.2, 12),
]


def grounded(bm, keep_origin):
    lo, hi = c.bounds(bm)
    off = Vector((0, 0, 0)) if keep_origin else Vector((-(lo.x + hi.x) / 2, -(lo.y + hi.y) / 2, -lo.z))
    bmesh.ops.translate(bm, verts=bm.verts, vec=off)


def thing(row, args):
    name, path, scale, count, inside, stretch = row
    path = path.replace("Q/", args.quaternius + "/", 1) if path[0] == "Q" else path.replace("K/", args.kenney + "/", 1)
    c.empty()
    bm, mats = c.load(path, scale)
    for kit, palette in PALETTES.items():
        if row[1].startswith(kit.split("%")[0]):
            mats = [palette if m == "colormap" else m for m in mats]
    if name == "shop_window":
        # You can see into the real shop, so not the painted one.
        fake = mats.index("MI_FakeInterior")
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.material_index == fake], context="FACES")
    if name == "shopfront_wall":
        bm.transform(Matrix.Diagonal((1, 1, 4 / 3, 1)))    # Street level is 4 m here.
    grounded(bm, name in HUNG)
    o = c.add(bm, name, mats, centre=False)
    c.save("assets/things/%s.glb" % name)
    bpy.data.objects.remove(o)
    mats.append("inside_" + inside)
    parts = c.fracture(bm, count, name, len(mats) - 1, stretch)
    tris = 0
    for i, p in enumerate(parts):
        tris += sum(len(f.verts) - 2 for f in p.faces)
        c.add(p, "p%d" % i, mats)
    c.save("assets/things/%s_pieces.glb" % name)
    lo, hi = c.bounds(bm)
    print("THING %-16s %4.2f x %4.2f x %4.2f m  %2d pieces %5d triangles" % (name, *(hi - lo), len(parts), tris))


def panel(row, args):
    name, model, boxes, thick, count = row
    if boxes is None:
        import json
        boxes = json.load(open(os.path.join(c.ROOT, "data", "panels.json")))[model]["boxes"]
    c.empty()
    mats = ["OUT", "IN", "inside_brick"]
    wide = max(b[2] for b in boxes) - min(b[0] for b in boxes)
    area = sum((b[2] - b[0]) * (b[3] - b[1]) for b in boxes)
    n = 0
    for k, (x0, z0, x1, z1) in enumerate(boxes):
        part = max(1, round(count * (x1 - x0) * (z1 - z0) / area))
        # In Blender's axes the outside of a wall faces -y.
        b = c.box((x0, 0, z0), (x1, thick, z1))
        for p in c.fracture(b, part, name + str(k), 2, (1, 9, 1)) if part > 1 else [b]:
            uv = p.loops.layers.uv.new("UVMap")
            p.faces.ensure_lookup_table()
            bmesh.ops.recalc_face_normals(p, faces=p.faces)
            for f in p.faces:
                y = f.calc_center_median().y
                f.material_index = 0 if y < 1e-3 and f.normal.y < -0.9 else 1 if y > thick - 1e-3 and f.normal.y > 0.9 else 2
                for l in f.loops:
                    v = l.vert.co
                    a, h = (v.x, v.z) if f.material_index < 2 else (v.x + v.y, v.z)
                    l[uv].uv = (a * 0.5 + 0.5, h * 0.5 - 0.5)  # as the kit maps its bricks
            c.add(p, "p%d" % n, mats)
            n += 1
    c.save("assets/things/%s_pieces.glb" % name)
    print("PANEL %-18s %d m wide, %d pieces" % (name, wide, n))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--quaternius", required=True)
    ap.add_argument("--kenney", required=True)
    ap.add_argument("only", nargs="*")
    args = ap.parse_args()
    args.quaternius, args.kenney = os.path.abspath(args.quaternius), os.path.abspath(args.kenney)
    for row in THINGS:
        if not args.only or row[0] in args.only:
            thing(row, args)
    for kit, palette in PALETTES.items():
        from PIL import Image
        src = os.path.join(os.path.dirname(kit % "x").replace("K/", args.kenney + "/", 1), "Textures", "colormap.png")
        Image.open(src).convert("RGB").save(os.path.join(c.ROOT, "assets/things", palette + ".webp"), lossless=True)
    for row in PANELS:
        if not args.only or row[0] in args.only:
            panel(row, args)


main()
