#!/usr/bin/env python3
"""Copies the kit pieces, textures and sounds the game uses out of the
LinuxGroove asset libraries (Quaternius and Kenney, all CC0), shrinking the
textures on the way. Needs Pillow.

    python3 tools/vendor_assets.py --quaternius ../quaternius-assets --kenney ../kenney-assets

The breakable things, the arms and the hand tools are made from the same
libraries by the scripts in tools/blender/.
"""
import argparse
import glob
import json
import os
import re
import shutil

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CITY = "Downtown City MegaKit[Source]/Exports/glTF (Godot)"
NATURE = "Stylized Nature MegaKit[Standard]/glTF"
PROPS = "Fantasy Props MegaKit[Standard]/Exports/glTF"
PEOPLE = "Universal Base Characters[Source]/Base Characters/Textures"

KIT = """Brick_Plain_3 Brick_Window_Trim
WhiteBrick_Plain_3 WhiteBrick_Window WornBrick_Plain_3 WornBrick_Plain_4 WhiteBrick_Plain_4 Brick_Plain_4
Brick_Window_Square_Single Marble_ShopWindow DoorFrame_Marble Trim_FirstFloor_Wall Cornice_WhiteBrick_Center
Prop_Awning_Bakery Prop_Awning_Carmines Prop_Awning_Pub Prop_Awning Prop_Sign_Bakery Prop_Sign_Carmines Prop_Sign_Deli
Prop_Sign_JadeGarden Prop_Sign_Mays DoorFrame_MetalBrick DoorFrame_Trim Brick_InteriorWall_3
Floor_4x4 Floor_2x2 Roof_Slate_Center Roof_Slate_Window_1 Roof_Slate_Corner Roof_4x4
Cornice_Trim_Center Prop_Planter_Small_Center Prop_ManholeCover Stairs_Entrance_Concrete""".split()
# The kit's materials, less the ones only later districts need.
KIT_TEXTURES = """T_WornBrick T_Shop_Signs T_Ornaments T_RedBrick T_WhiteBrick T_Trim T_MetalConcrete T_RoofSlate T_Concrete T_Dirt
T_MarbleFloor T_CornerDamage T_Noise_Drips T_Concrete_Asphalt""".split()
KIT_MATERIALS = """MI_WornBrick MI_Shop_Signs MI_Awning MI_RedBrick MI_RedBrick_Pale MI_WhiteBrick MI_InteriorWall MI_InteriorFloor MI_InteriorRoof
MI_Trim MI_Trim_Dark MI_Trim_Green MI_Trim_MetalConcrete MI_Roof_Slate MI_Asphalt MI_Concrete MI_Dirt""".split()
PLANTS = """CommonTree_1 CommonTree_3 CommonTree_5 Pine_2 Bush_Common Bush_Common_Flowers Grass_Common_Tall
Grass_Common_Short Grass_Wispy_Tall Flower_3_Group Flower_4_Group Fern_1""".split()
STREET = "Street_Straight Street_Empty Street_4Way Streetlight_Double Sign_Stop".split()
SOUNDS = {
    "Impact Sounds/Audio": """impactGlass_heavy impactGlass_light impactGlass_medium impactMetal_heavy impactMetal_light
        impactMetal_medium impactMining impactPlank_medium impactPlate_heavy impactPlate_light impactPlate_medium
        impactPunch_heavy impactPunch_medium impactSoft_heavy impactSoft_medium impactTin_medium impactWood_heavy
        impactWood_light impactWood_medium impactBell_heavy impactGeneric_light footstep_wood footstep_concrete
        footstep_grass""".split(),
    "Foley Sounds/Audio/Rocks": "rockHit stoneHit stonesHit stoneDrag stoneDragHit".split(),
    "Foley Sounds/Audio/Woosh": ["woosh"],
    "Interface Sounds/Audio": "confirmation error open close glitch".split(),
    "Casino Audio/Audio": "chips-stack- chip-lay-".split(),
}


def shrink(src, dst, size, quality=90):
    im = Image.open(src)
    im = im.convert("RGBA" if "A" in im.getbands() or "transparency" in im.info else "RGB")
    if max(im.size) > size:
        im = im.resize([max(1, round(s * size / max(im.size))) for s in im.size], Image.LANCZOS)
    os.makedirs(os.path.dirname(dst), exist_ok=True)
    im.save(dst, quality=quality, method=6)


def model(src, folder):
    """A glTF without its textures: the game puts the materials on by name."""
    j = json.load(open(src))
    for m in j.get("materials", []):
        for k in ("normalTexture", "occlusionTexture", "emissiveTexture", "extensions"):
            m.pop(k, None)
        for k in ("baseColorTexture", "metallicRoughnessTexture"):
            m.get("pbrMetallicRoughness", {}).pop(k, None)
    for k in ("images", "textures", "samplers"):
        j.pop(k, None)
    j["extensionsUsed"] = [e for e in j.get("extensionsUsed", []) if e.startswith("KHR_mesh")] or None
    j = {k: v for k, v in j.items() if v is not None and k != "extensionsRequired"}
    os.makedirs(folder, exist_ok=True)
    json.dump(j, open(os.path.join(folder, os.path.basename(src)), "w"), separators=(",", ":"))
    for b in j["buffers"]:
        shutil.copy(os.path.join(os.path.dirname(src), b["uri"]), folder)


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--quaternius", required=True)
    p.add_argument("--kenney", required=True)
    p.add_argument("--materials", help="the MegaKit Godot project's addons/quaternius/materials")
    a = p.parse_args()
    q = lambda *s: os.path.join(a.quaternius, *s)
    out = lambda *s: os.path.join(ROOT, "assets", *s)
    for n in KIT:
        model(q(CITY, n + ".gltf"), out("city"))
    for n in PLANTS:
        model(q(NATURE, n + ".gltf"), out("nature"))
    for n in STREET:
        os.makedirs(out("street"), exist_ok=True)
        for ext in (".obj", ".mtl"):
            shutil.copy(q("Modular Street Pack by Quaternius/OBJ", n + ext), out("street"))
    if a.materials:
        for n in KIT_TEXTURES:
            for f in glob.glob(os.path.join(a.materials, n + "*.png")):
                b = os.path.basename(f)[:-4]
                if b.startswith("T_Concrete_Asphalt") and n == "T_Concrete":
                    continue
                shrink(f, out("city/materials", b + ".webp"), 1024)
        for f in ["M_BaseMaterial.gdshader"] + [m + ".tres" for m in KIT_MATERIALS]:
            s = open(os.path.join(a.materials, f)).read()
            s = re.sub(r' uid="uid://[a-z0-9]+"', "", s)
            s = s.replace("res://addons/quaternius/materials/", "res://assets/city/materials/").replace(".png", ".webp")
            open(out("city/materials", f), "w").write(s)
    for n in ("Trim_Furniture", "Trim_Metal", "Trim_Cloth", "Trim_Props"):
        for k in ("BaseColor", "Normal", "ORM"):
            shrink(q(PROPS, f"T_{n}_{k}.png"), out("props", f"T_{n}_{k}.webp"), 1024)
    for n in "Bark_DeadTree Bark_NormalTree Leaves_NormalTree Leaf_Pine Grass Flowers Leaves".split():
        shrink(q(NATURE, n + ".png"), out("nature", n + ".webp"), 512)
    shrink(q(NATURE, "Rocks_Diffuse.png"), out("nature", "Rocks.webp"), 512)
    for who in ("Regular_Male_Light", "Regular_Male_Dark"):
        shrink(q(PEOPLE, f"T_{who}_BaseColor.png"), out("people", f"{who}.webp"), 1024)
    shrink(q(PEOPLE, "T_Regular_Male_Normal.png"), out("people", "Regular_Male_Normal.webp"), 1024)
    for d, names in SOUNDS.items():
        for f in sorted(glob.glob(os.path.join(a.kenney, "Audio", d, "*.ogg"))):
            b = os.path.basename(f)
            if re.sub(r"_?\d+\.ogg$", "", b) in names:
                os.makedirs(out("audio"), exist_ok=True)
                shutil.copy(f, out("audio", b))
    for n in ("smoke_04",):
        for f in glob.glob(os.path.join(a.kenney, "2D assets/Particle Pack/PNG (Transparent)", n + ".png")):
            shrink(f, out("particles", n + ".webp"), 256)


main()
