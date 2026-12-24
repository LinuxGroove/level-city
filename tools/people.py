#!/usr/bin/env python3
"""Makes the player's arms and the crew's body from a Universal Base Character
(Quaternius, CC0) without touching its skeleton, so the Universal Animation
Library's clips fit as they are. The body has no clothes: this sorts its
triangles into skin, gloves, sleeves, jacket, trousers and boots by the bone
that moves them, and the game puts a material on each. Needs numpy.

    python3 tools/people.py ../quaternius-assets
"""
import json
import os
import struct
import sys

import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BODIES = "Universal Base Characters[Source]/Base Characters/Exports/Godot - UE"
KIND = {5120: np.int8, 5121: np.uint8, 5122: np.int16, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
WIDTH = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}


def zone(bone):
    if bone.startswith(("hand", "index", "middle", "ring", "pinky", "thumb")):
        return "hands"
    if bone.startswith("lowerarm"):
        return "forearms"
    if bone.startswith(("upperarm", "clavicle")):
        return "sleeves"
    if bone.startswith("spine"):
        return "jacket"
    if bone.startswith(("pelvis", "thigh", "calf")):
        return "trousers"
    if bone.startswith(("foot", "ball")):
        return "boots"
    return "head"


def make(library, body, keep, out, extras):
    folder = os.path.join(library, BODIES)
    j = json.load(open(os.path.join(folder, body + ".gltf")))
    raw = open(os.path.join(folder, j["buffers"][0]["uri"]), "rb").read()

    def read(i):
        a = j["accessors"][i]
        v = j["bufferViews"][a["bufferView"]]
        t, w = np.dtype(KIND[a["componentType"]]), WIDTH[a["type"]]
        at = v.get("byteOffset", 0) + a.get("byteOffset", 0)
        step = v.get("byteStride", t.itemsize * w)
        rows = [np.frombuffer(raw, t, w, at + k * step) for k in range(a["count"])] if step != t.itemsize * w else None
        return np.array(rows) if rows else np.frombuffer(raw, t, w * a["count"], at).reshape(-1, w)

    blob, views, accs = bytearray(), [], []

    def write(arr, kind, target=None, norm=False, minmax=False):
        while len(blob) % 4:
            blob.append(0)
        views.append({"buffer": 0, "byteOffset": len(blob), "byteLength": arr.nbytes, **({"target": target} if target else {})})
        blob.extend(arr.tobytes())
        a = {"bufferView": len(views) - 1, "componentType": next(k for k, v in KIND.items() if v == arr.dtype.type),
             "count": len(arr), "type": kind}
        if norm:
            a["normalized"] = True
        if minmax:
            a["min"], a["max"] = arr.min(0).tolist(), arr.max(0).tolist()
        accs.append(a)
        return len(accs) - 1

    skin = j["skins"][0]
    names = [j["nodes"][i]["name"] for i in skin["joints"]]
    materials, meshes = [], {}
    counts = {}
    for mi, mesh in enumerate(j["meshes"]):
        prims = []
        for p in mesh["primitives"]:
            at = p["attributes"]
            pos, joints, weights = read(at["POSITION"]), read(at["JOINTS_0"]), read(at["WEIGHTS_0"])
            top = [zone(names[joints[k][np.argmax(weights[k])]]) for k in range(len(pos))]
            tri = read(p["indices"]).reshape(-1, 3)
            whole = len(pos) < 2500       # eyes and brows, which move with the head
            if whole and not extras:
                continue
            groups = {}
            for t in tri:
                z = j["materials"][p["material"]]["name"] if whole else top[t[0]]
                if whole or z in keep:
                    groups.setdefault(z, []).append(t)
            if not groups:
                continue
            used = np.unique(np.concatenate([np.array(g).ravel() for g in groups.values()]))
            back = np.zeros(len(pos), np.uint32)
            back[used] = np.arange(len(used))
            attrs = {}
            for k, i in at.items():
                a = j["accessors"][i]
                if k.startswith(("COLOR", "TEXCOORD_1")):
                    continue
                attrs[k] = write(np.ascontiguousarray(read(i)[used]), a["type"], 34962, a.get("normalized", False), k == "POSITION")
            for z, g in sorted(groups.items()):
                if z not in materials:
                    materials.append(z)
                idx = back[np.array(g)].astype(np.uint32).reshape(-1, 1)
                counts[z] = counts.get(z, 0) + len(g)
                prims.append({"attributes": attrs, "indices": write(idx, "SCALAR", 34963), "material": materials.index(z)})
        if prims:
            meshes[mi] = {"name": mesh["name"], "primitives": prims}
    order = sorted(meshes)
    nodes = json.loads(json.dumps(j["nodes"]))
    for n in nodes:
        if "mesh" in n:
            if n["mesh"] in meshes:
                n["mesh"] = order.index(n["mesh"])
            else:
                n.pop("mesh")
                n.pop("skin", None)
    ibm = write(np.ascontiguousarray(read(skin["inverseBindMatrices"])), "MAT4")
    g = {"asset": {"version": "2.0", "generator": "tools/people.py"}, "scene": 0, "scenes": j["scenes"], "nodes": nodes,
         "meshes": [meshes[i] for i in order], "materials": [{"name": m} for m in materials],
         "skins": [{**skin, "inverseBindMatrices": ibm}], "accessors": accs, "bufferViews": views,
         "buffers": [{"byteLength": len(blob)}]}
    text = json.dumps(g, separators=(",", ":")).encode()
    text += b" " * (-len(text) % 4)
    blob += b"\0" * (-len(blob) % 4)
    os.makedirs(os.path.dirname(out), exist_ok=True)
    with open(out, "wb") as f:
        f.write(struct.pack("<4sII", b"glTF", 2, 28 + len(text) + len(blob)))
        f.write(struct.pack("<I4s", len(text), b"JSON") + text + struct.pack("<I4s", len(blob), b"BIN\0") + blob)
    print(os.path.relpath(out, ROOT), "%d KB" % (os.path.getsize(out) // 1024), counts)


if __name__ == "__main__":
    lib = sys.argv[1]
    make(lib, "Regular_Male_FullBody", {"hands", "forearms", "sleeves"}, os.path.join(ROOT, "assets/people/arms.glb"), False)
    for who in ("Regular_Female", "Regular_Male"):
        make(lib, who + "_FullBody", {"hands", "forearms", "sleeves", "jacket", "trousers", "boots", "head"},
             os.path.join(ROOT, "assets/people/%s.glb" % who.lower()), True)
