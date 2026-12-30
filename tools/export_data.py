#!/usr/bin/env python3
"""Writes the game's data files from the balance script, so the numbers the
bot was tuned on are the numbers the game uses:

    python3 tools/export_data.py            data/catalog.json and the worked answers
    python3 tools/export_data.py --panels ../quaternius-assets    data/panels.json too

rules_cases.json holds worked answers for tests/ to check the GDScript rules
against. panels.json holds the collision boxes of the kit's windows (once the
glass is out) and door frames, read from the kit's own collision nodes.
"""
import argparse
import json
import os
import random
import re
import sys

sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import balance as b
import firm

DATA = os.path.join(os.path.dirname(HERE), "data")
CITY = "Downtown City MegaKit[Source]/Exports/glTF (Godot)"


def slug(name):
    return re.sub(r"[^a-z0-9]+", "_", name.lower()).strip("_")


def thing(r, building=False):
    return {"id": slug(r[0]), "name": r[0], "material": r[3], "class": r[4], "district": r[5], "strength": r[6],
            "integrity": r[7], "value": r[8], "count": r[9], "building": building}


def catalog():
    return {
        "districts": [{"id": slug(n), "name": n, "permit": b.PERMITS[i]} for i, n in enumerate(b.DISTRICTS)],
        "things": [thing(r) for r in b.ITEMS],
        "buildings": [thing(r, True) for r in b.BUILDINGS],
        "tools": [{"id": slug(t[0]), "name": t[0], "price": t[1], "classes": sorted(t[2]), "force": t[3], "damage": t[4],
                   "speed": t[5], "hits": t[6], "district": t[7], "good_at": list(t[8]), "gun": t[9]} for t in b.TOOLS],
        "upgrades": [{"id": slug(u[0]), "name": u[0], "price": u[1], "growth": u[2], "levels": u[3], "text": u[4],
                      "every": u[5][0], "mark": {u[5][1]: u[5][2]}, "mark_text": u[5][3], "district": u[6],
                      "plan": slug(u[7]) if len(u) > 7 else "", "gives": b.LEVEL_GIVES.get(u[0], {})}
                     for u in b.UPGRADES],
        "machines": [{"id": slug(m[0]), "name": m[0], "price": m[1], "work": m[2], "district": m[3], "plan": slug(m[4] or ""), "text": m[5]}
                     for m in firm.MACHINES],
        "machine": {"most": firm.MACHINE_MOST, "growth": firm.GROWTH, "mark": firm.MARK, "gives": firm.MARK_GIVES},
        "plans": [{"id": slug(p[0]), "name": p[0], "about": p[1], "district": p[2], "price": p[3], "needs": slug(p[4] or ""), "gives": p[5],
                   "text": p[6]} for p in firm.PLANS],
        "tune_prices": b.TUNE_PRICES, "tune": b.TUNE, "good_at": b.GOOD_AT, "gun_pay": b.GUN_PAY, "keep": b.KEEP,
        "clearance": b.CLEARANCE, "built": b.BUILT, "not_yet": [slug(n) for n in b.NOT_YET], "heavy": b.HEAVY, "throw": b.THROW,
        "boosts": b.BOOSTS,
        "awards": [{"id": slug(a[0]), "name": a[0], "stat": a[1], "at": a[2], "gives": a[3], "text": a[4]} for a in b.AWARDS],
        "perks": [{"id": slug(p[0]), "name": p[0], "branch": p[1], "cost": p[2], "step": p[3], "levels": p[4],
                   "needs": slug(p[5] or ""), "gives": p[6], "text": p[7]} for p in b.PERKS],
        "start_tools": [slug(n) for n in b.START_TOOLS],
        "city": {"money": b.CITY_MONEY, "money_most": b.CITY_MONEY_MOST, "tough": b.CITY_TOUGH,
                 "points": b.POINTS, "points_more": b.POINTS_MORE, "points_bend": b.POINTS_BEND},
        "surge": b.SURGE, "jobs": b.JOBS,
    }


def boost_cases(n=80):
    """Worked answers for how marks, awards, perks and a surge add up, and for
    the reputation a city pays."""
    rnd = random.Random(56)
    out = []
    for _ in range(n):
        lv = [rnd.randint(0, u[3]) for u in b.UPGRADES]
        awards = rnd.sample([a[0] for a in b.AWARDS], rnd.randint(0, len(b.AWARDS)))
        perks = {p[0]: rnd.randint(1, min(p[4], 40)) for p in b.PERKS if rnd.random() < 0.6}
        surge = rnd.random() < 0.5
        plans = rnd.sample([p[0] for p in firm.PLANS], rnd.randint(0, len(firm.PLANS)))
        owned = [rnd.choice([0, rnd.randint(1, firm.MACHINE_MOST)]) for _ in firm.MACHINES]
        sums = b.boosts(lv, awards, perks, surge, plans)
        done, city = [rnd.choice([0, 0.5, rnd.random(), 1]) for _ in range(2)], rnd.randint(1, 60)
        out.append({"levels": {slug(u[0]): v for u, v in zip(b.UPGRADES, lv)}, "awards": [slug(x) for x in awards],
                    "perks": {slug(k): v for k, v in perks.items()}, "surge": surge, "boosts": sums,
                    "plans": [slug(x) for x in plans], "machines": {slug(m[0]): n for m, n in zip(firm.MACHINES, owned)}, "work": firm.work(owned, sums),
                    "done": done, "city": city, "points": b.points(done, city)})
    return out


def cases(n=300):
    rnd = random.Random(51)
    out = []
    for _ in range(n):
        t, r = rnd.choice(b.TOOLS), rnd.choice(b.ITEMS + b.BUILDINGS)
        lv, tune = rnd.randint(0, 40), rnd.randint(0, 4)
        wind = rnd.choice([0, 0, 0.5, 1])
        strength = 1 + lv + t[3] + (b.HEAVY["strength"] if wind == 1 else 0)
        ok = r[4] in t[2] and strength >= r[6]
        over = min(1 + 0.05 * (strength - r[6]), 2)
        hit = t[4] * b.TUNE ** tune * 1.09 ** lv * over * (b.GOOD_AT if r[3] in t[8] else 1) * (1 + (b.HEAVY["damage"] - 1) * wind) if ok else 0
        salvage, chain, clean = rnd.randint(0, 28), rnd.choice([1, 1.25, 1.6, 2]), rnd.random() < 0.2
        pay = r[8] * chain * (1 + 0.08 * salvage) * (5 if clean else 1) * (b.GUN_PAY if t[9] else 1)
        out.append({"tool": slug(t[0]), "thing": slug(r[0]), "strength_level": lv, "tune": tune, "wind": wind, "breaks": ok, "damage": hit,
                    "salvage": salvage, "chain": chain, "clean": clean, "payout": pay})
    return out


def kit_boxes(folder, name):
    """The kit's collision hulls for a model, each as its bounding box."""
    j = json.load(open(os.path.join(folder, name + ".gltf")))
    out = []
    for n in j["nodes"]:
        if "mesh" in n and "col" in n["name"].lower():
            at = n.get("translation", [0, 0, 0])
            a = [j["accessors"][p["attributes"]["POSITION"]] for p in j["meshes"][n["mesh"]]["primitives"]]
            lo = [min(q["min"][i] for q in a) + at[i] for i in range(3)]
            hi = [max(q["max"][i] for q in a) + at[i] for i in range(3)]
            out.append((lo, hi, "rotation" in n or "scale" in n))
    return out


def glass_hole(folder, name):
    """The opening (x0, y0, x1, y1) of a window: the bounds of its glass."""
    j = json.load(open(os.path.join(folder, name + ".gltf")))
    lo, hi = [9e9] * 2, [-9e9] * 2
    for n in j["nodes"]:
        if "mesh" in n and "col" not in n["name"].lower():
            at = n.get("translation", [0, 0, 0])
            for p in j["meshes"][n["mesh"]]["primitives"]:
                if "Glass" in j["materials"][p["material"]]["name"]:
                    a = j["accessors"][p["attributes"]["POSITION"]]
                    for i in range(2):
                        lo[i], hi[i] = min(lo[i], a["min"][i] + at[i]), max(hi[i], a["max"][i] + at[i])
    return [round(v, 3) for v in lo + hi]


def panels(library):
    folder = os.path.join(library, CITY)
    out = {}
    for name, half in (("Brick_Window_Trim", 1), ("WhiteBrick_Window", 2)):
        x0, y0, x1, y1 = glass_hole(folder, name)
        out[name] = {"hole": [x0, y0, x1, y1],
                     "boxes": [[-half, 0, x0, 3], [x1, 0, half, 3], [x0, 0, x1, y0], [x0, y1, x1, 3]]}
    return out


def write(name, data):
    os.makedirs(DATA, exist_ok=True)
    with open(os.path.join(DATA, name), "w") as f:
        json.dump(data, f, indent=1)
        f.write("\n")


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--panels", metavar="QUATERNIUS")
    a = ap.parse_args()
    write("catalog.json", catalog())
    write("rules_cases.json", cases())
    write("boost_cases.json", boost_cases())
    if a.panels:
        write("panels.json", panels(a.panels))
        for n in ("DoorFrame_MetalBrick", "DoorFrame_Trim"):
            print(n, [[[round(v, 2) for v in lo], [round(v, 2) for v in hi]] for lo, hi, _ in kit_boxes(os.path.join(a.panels, CITY), n)])
