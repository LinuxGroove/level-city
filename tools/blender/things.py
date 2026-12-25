#!/usr/bin/env python3
"""Every breakable thing: assets/things/<id>.glb whole, and <id>_pieces.glb
cut up, both at real size with the origin on the floor.

    python tools/blender/things.py --quaternius ../quaternius-assets --kenney ../kenney-assets [id ...]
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

PROPS = "Q/Fantasy Props MegaKit[Standard]/Exports/glTF/%s.gltf"
NATURE = "Q/Stylized Nature MegaKit[Standard]/glTF/%s.gltf"
CITY = "Q/Downtown City MegaKit[Source]/Exports/glTF (Godot)/%s.gltf"
MARKET = "K/3D assets/Mini Market/Models/GLB format/%s.glb"
ARCADE = "K/3D assets/Mini Arcade/Models/GLB format/%s.glb"
FURNITURE = "K/3D assets/Furniture Kit/Models/GLTF format/%s.glb"
SUBURB = "K/3D assets/City Kit - Suburban/Models/GLB format/%s.glb"
SHOPS = "K/3D assets/City Kit - Commercial/Models/GLB format/%s.glb"
ROADS = "K/3D assets/City Kit - Roads/Models/GLB format/%s.glb"
INDUSTRY = "K/3D assets/City Kit - Industrial/Models/GLB format/%s.glb"
FACTORY = "K/3D assets/Factory Kit/Models/GLB format/%s.glb"
CARS = "K/3D assets/Car Kit/Models/GLB format/%s.glb"
STREET = "Q/Modular Street Pack by Quaternius/OBJ/%s.obj"
LAMP = STREET % "Streetlight_Double"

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
    # Outside in Maple Court
    ("flower_pot", PROPS % "Vase_2", 0.62, 8, "earth", (1, 1, 1)),
    ("dustbin", FURNITURE % "trashcan", 2.0, 7, "metal", (1, 1, 1)),
    ("garden_gnome", None, 1.0, 9, "ceramic", (1, 1, 1)),
    ("letterbox", None, 1.0, 8, "wood", (1, 1, 2)),
    ("garden_fence", SUBURB % "fence", 4.0, 10, "wood", (0.5, 1, 3)),
    ("garden_bench", PROPS % "Bench", 0.72, 10, "wood", (2.5, 0.8, 0.8)),
    ("water_butt", PROPS % "Barrel", 1.0, 11, "wood", (0.6, 0.6, 2.5)),
    ("lamp_post", LAMP, 4.0, 11, "metal", (1, 1, 2)),
    # Outside on Market Row
    ("traffic_cone", CARS % "cone", 1.2, 6, "paper", (1, 1, 1)),
    ("cafe_chair", FURNITURE % "chairCushion", 1.9, 8, "wood", (0.7, 0.7, 2)),
    ("fruit_crate", PROPS % "FarmCrate_Apple", 1.1, 9, "wood", (1.5, 1, 1)),
    ("cafe_table", FURNITURE % "tableRound", 1.9, 8, "wood", (1, 1, 1)),
    ("parasol", SHOPS % "detail-parasol-a", 5.5, 9, "paper", (1, 1, 1)),
    ("shopping_trolley", MARKET % "shopping-cart", 2.4, 9, "metal", (1, 1, 1)),
    ("bottle_bank", MARKET % "bottle-return", 1.7, 11, "metal", (1, 1, 1)),
    ("market_stall", PROPS % "Stall_Empty", 0.95, 14, "wood", (0.8, 0.8, 2)),
    ("market_lamp", LAMP, 4.6, 11, "metal", (1, 1, 2)),
    # Old Town
    ("road_sign", STREET % "Sign_Stop", 4.6, 6, "metal", (1, 1, 2)),
    ("traffic_light", STREET % "TrafficLight_2", 3.4, 9, "metal", (1, 1, 2)),
    ("bollard", CITY % "Prop_Bollard", 1.0, 6, "metal", (1, 1, 1.5)),
    ("street_lamp", LAMP, 4.6, 11, "metal", (1, 1, 2)),
    ("dumpster", ROADS % "dumpster", 6.0, 11, "metal", (1, 1, 1)),
    ("stone_planter", CITY % "Prop_Planter_Single", 0.8, 11, "earth", (1, 1, 1)),
    ("fire_escape", CITY % "Prop_FireEscape_Center", 1.0, 15, "metal", (1.5, 1, 1)),
    ("family_car", CARS % "sedan", 1.7, 14, "metal", (1, 1, 1)),
    ("front_steps", CITY % "Stairs_Entrance_Concrete", 1.0, 11, "rock", (1, 1, 1)),
    ("brick_wall", CITY % "Brick_Plain_3", 1.0, 16, "brick", (1, 9, 1)),
    ("delivery_van", CARS % "delivery", 1.7, 15, "metal", (1, 1, 1)),
    ("sofa", FURNITURE % "loungeSofa", 1.9, 10, "paper", (1, 1, 1)),
    ("washing_machine", FURNITURE % "washer", 1.9, 9, "metal", (1, 1, 1)),
    ("wardrobe", FURNITURE % "bookcaseClosedDoors", 2.2, 11, "wood", (0.7, 1, 2.4)),
    # The Works
    ("conveyor", FACTORY % "conveyor-long", 1.5, 11, "metal", (1, 1, 1)),
    ("control_screen", FACTORY % "screen-wide", 1.5, 9, "circuit", (1, 1, 1)),
    ("glass_pipe", FACTORY % "pipe-glass-large", 1.5, 10, "glass", (1, 1, 1)),
    ("machine_press", FACTORY % "machine", 1.5, 13, "metal", (1, 1, 1)),
    ("hopper", FACTORY % "hopper-high-round", 1.5, 12, "metal", (1, 1, 1)),
    ("road_slab", STREET % "Street_Straight", 2.0, 10, "rock", (1, 1, 9)),
    ("robot_arm", FACTORY % "robot-arm-a", 1.2, 12, "circuit", (1, 1, 1)),
    ("concrete_floor", CITY % "Floor_4x4", 1.0, 11, "rock", (1, 1, 9)),
    ("storage_tank", INDUSTRY % "detail-tank", 3.0, 12, "metal", (1, 1, 1)),
    ("gantry_crane", FACTORY % "crane", 1.5, 16, "metal", (1, 1, 1)),
    ("packing_crate", FACTORY % "box-large", 1.3, 10, "wood", (2, 1, 1)),
    ("giant_cog", FACTORY % "cog-a", 1.6, 8, "metal", (1, 1, 5)),
    ("floodlight", LAMP, 5.6, 11, "metal", (1, 1, 2)),
    # Midtown
    ("office_glazing", CITY % "Metal_FullWindow", 1.0, 16, "glass", (1, 9, 1)),
    ("server_screen", FACTORY % "screen-panel-wide", 1.5, 10, "circuit", (1, 1, 1)),
    ("stone_cornice", CITY % "Cornice_Marble_Center", 1.0, 9, "rock", (1, 1, 1)),
    ("lift_door", None, 1.0, 9, "metal", (1, 9, 1)),
    ("entrance_arch", CITY % "Prop_EntranceArch", 1.0, 16, "rock", (1, 1, 1)),
    ("air_conditioners", CITY % "Prop_ACUnit", 1.5, 9, "metal", (1, 1, 1)),
    ("lobby_column", CITY % "Marble_Column_Large_Center", 1.0, 12, "rock", (1, 1, 1)),
    ("fire_engine", CARS % "firetruck", 1.7, 16, "metal", (1, 1, 1)),
    ("road_bridge_span", STREET % "Street_Bridge", 2.6, 16, "rock", (1, 1, 1)),
    ("office_chair", FURNITURE % "chairDesk", 1.7, 8, "metal", (1, 1, 1)),
    ("office_desk", FURNITURE % "desk", 2.0, 10, "wood", (2, 1, 1)),
    ("computer", FURNITURE % "computerScreen", 1.7, 7, "circuit", (1, 4, 1)),
    ("coffee_machine", FURNITURE % "kitchenCoffeeMachine", 2.0, 7, "circuit", (1, 1, 1)),
    ("taxi", CARS % "taxi", 1.7, 14, "metal", (1, 1, 1)),
    ("avenue_lamp", LAMP, 4.8, 11, "metal", (1, 1, 2)),
    # The Spires
    ("curtain_wall_bay", CITY % "Metal_Panel_Window_4", 1.0, 20, "glass", (1, 9, 1)),
    ("steel_frame", CITY % "Metal_Column_4", 1.0, 7, "metal", (1, 1, 2)),
    ("core_wall", CITY % "Concrete_Plain_4", 1.0, 14, "rock", (1, 9, 1)),
    ("limousine", CARS % "suv-luxury", 1.7, 14, "metal", (1, 1, 1)),
    ("plaza_planter", CITY % "Prop_Planter_Single", 1.0, 12, "earth", (1, 1, 1)),
    ("plaza_lamp", LAMP, 5.2, 11, "metal", (1, 1, 2)),
    ("boardroom_table", FURNITURE % "tableGlass", 2.4, 11, "glass", (1, 1, 1)),
    ("server_rack", FACTORY % "machine-fortified", 1.5, 12, "circuit", (1, 1, 1)),
    ("sculpture", None, 1.0, 14, "metal", (1, 1, 1)),
]
# The share of the faces kept of models drawn very fine.
THIN = {"fruit_crate": 0.4, "market_stall": 0.4, "water_butt": 0.4, "fire_escape": 0.6, "family_car": 0.6, "taxi": 0.6,
        "delivery_van": 0.6, "fire_engine": 0.5}
THIN.update({row[0]: 0.35 for row in THINGS if row[1] == LAMP})
# Shapes made here, as [shape, size, middle, material]: size is across, deep
# and up; a cone's narrow end is up.
MADE = {
    "garden_gnome": [["ball", (0.30, 0.26, 0.34), (0, 0, 0.17), "trousers"], ["ball", (0.27, 0.24, 0.28), (0, 0, 0.30), "gnome_blue"],
                     ["ball", (0.19, 0.18, 0.20), (0, 0, 0.47), "hands"], ["ball", (0.17, 0.12, 0.20), (0, -0.06, 0.40), "carpetWhite"],
                     ["cone", (0.22, 0.22, 0.30), (0, 0, 0.67), "Red"], ["ball", (0.05, 0.05, 0.05), (0, -0.10, 0.48), "hands"],
                     ["ball", (0.11, 0.17, 0.09), (-0.07, -0.05, 0.045), "boots"], ["ball", (0.11, 0.17, 0.09), (0.07, -0.05, 0.045), "boots"]],
    "letterbox": [["box", (0.09, 0.09, 1.0), (0, 0, 0.5), "wood"], ["box", (0.24, 0.42, 0.20), (0, 0, 1.08), "Red"],
                  ["tube", (0.24, 0.24, 0.42), (0, 0, 1.18), "Red", "along"], ["box", (0.16, 0.02, 0.03), (0, -0.215, 1.12), "metalDark"],
                  ["box", (0.02, 0.05, 0.14), (0.13, 0.05, 1.22), "hivis"]],
    "lift_door": [["box", (1.12, 0.07, 2.36), (-0.57, 0, 1.18), "metalMedium"], ["box", (1.12, 0.07, 2.36), (0.57, 0, 1.18), "metalMedium"],
                  ["box", (0.22, 0.2, 2.6), (-1.25, 0, 1.3), "metalDark"], ["box", (0.22, 0.2, 2.6), (1.25, 0, 1.3), "metalDark"],
                  ["box", (2.28, 0.2, 0.24), (0, 0, 2.48), "metalDark"], ["box", (0.5, 0.04, 0.12), (0, -0.11, 2.48), "hivis"]],
    "sculpture": [["box", (2.0, 2.0, 0.5), (0, 0, 0.25), "Stone"], ["ball", (1.5, 1.5, 1.5), (0, 0, 1.2), "bronze"],
                  ["ball", (1.0, 1.0, 1.0), (0.18, 0, 2.3), "bronze"], ["ball", (0.66, 0.66, 0.66), (-0.05, 0, 3.05), "bronze"],
                  ["cone", (0.4, 0.4, 0.9), (0.02, 0, 3.75), "bronze"]],
}
# Kept where the kit has them, rather than stood on the floor: they hang on, or
# are, the wall.
HUNG = ("awning", "shop_sign", "shop_window", "shopfront_wall", "dead_tree", "tree_stump",
        "fire_escape", "front_steps", "brick_wall", "concrete_floor", "office_glazing", "stone_cornice", "entrance_arch",
        "curtain_wall_bay", "core_wall")
# The mini kits' shared picture of colours, by the name Mats has for it.
PALETTES = {MARKET: "market", ARCADE: "arcade", SUBURB: "suburb", SHOPS: "shops", ROADS: "roads", INDUSTRY: "industry",
            FACTORY: "factory", CARS: "van"}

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


def made(parts):
    """A mesh and its materials from a MADE list."""
    bm, mats = bmesh.new(), []
    for part in parts:
        shape, size, mid, mat = part[:4]
        if mat not in mats:
            mats.append(mat)
        had = set(bm.faces)
        if shape == "box":
            bmesh.ops.create_cube(bm, size=1.0)
        elif shape == "ball":
            bmesh.ops.create_uvsphere(bm, u_segments=14, v_segments=9, radius=0.5)
        else:
            bmesh.ops.create_cone(bm, cap_ends=True, segments=16, radius1=0.5, radius2=0.03 if shape == "cone" else 0.5, depth=1.0)
        new = [f for f in bm.faces if f not in had]
        verts = list({v for f in new for v in f.verts})
        at = Matrix.Translation(mid)
        if len(part) > 4:
            at = at @ Matrix.Rotation(math.pi / 2, 4, "X")
        bmesh.ops.transform(bm, verts=verts, matrix=at @ Matrix.Diagonal((*size, 1)))
        for f in new:
            f.material_index = mats.index(mat)
            f.smooth = shape != "box"
    return bm, mats


def thing(row, args):
    name, path, scale, count, inside, stretch = row
    if path is None:
        c.empty()
        build(row, *made(MADE[name]))
        return
    path = path.replace("Q/", args.quaternius + "/", 1) if path[0] == "Q" else path.replace("K/", args.kenney + "/", 1)
    c.empty()
    bm, mats = c.load(path, scale)
    for kit, palette in PALETTES.items():
        if row[1].startswith(kit.split("%")[0]):
            mats = [palette if m == "colormap" else m for m in mats]
    if row[1] == LAMP:
        mats = ["lamp_iron" if m == "Green" else m for m in mats]
    if name == "garden_fence":
        mats = ["LightWood"]    # The kit's is orange.
    if name in THIN:
        bm = c.thinned(bm, THIN[name])
    if name == "front_steps":
        bm.transform(Matrix.Diagonal((1, 0.6, 0.45, 1)))    # A stoop, not a flight.
    if name in ("shop_window", "office_glazing", "curtain_wall_bay"):
        # You can see into the real shop, so not the painted one.
        fake = mats.index("MI_FakeInterior")
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.material_index == fake], context="FACES")
    if name == "shopfront_wall":
        bm.transform(Matrix.Diagonal((1, 1, 4 / 3, 1)))    # Street level is 4 m here.
    build(row, bm, mats)


def build(row, bm, mats):
    name, _, _, count, inside, stretch = row
    grounded(bm, name in HUNG)
    o = c.add(bm, name, mats, centre=False)
    c.save("assets/things/%s.glb" % name)
    bpy.data.objects.remove(o)
    mats.append(inside if inside == "earth" else "inside_" + inside)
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


STEEL = ("factory", "industry")    # Palettes whose lavender metal wants to look like metal.


def steel(im):
    """The muted purples as greys; the bright colours stay as they are."""
    h, s, v = im.convert("HSV").split()
    muted = [40 if 150 <= a <= 200 and b < 150 else 100 for a, b in zip(h.getdata(), s.getdata())]
    s.putdata([b * k // 100 for b, k in zip(s.getdata(), muted)])
    from PIL import Image
    return Image.merge("HSV", (h, s, v)).convert("RGB")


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
        if palette == "van":
            continue    # The van has it already, in assets/street/.
        from PIL import Image
        src = os.path.join(os.path.dirname(kit % "x").replace("K/", args.kenney + "/", 1), "Textures", "colormap.png")
        im = Image.open(src).convert("RGB")
        if palette in STEEL:
            im = steel(im)
        im.save(os.path.join(c.ROOT, "assets/things", palette + ".webp"), lossless=True)
    for row in PANELS:
        if not args.only or row[0] in args.only:
            panel(row, args)


main()
