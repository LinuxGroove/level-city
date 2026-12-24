#!/usr/bin/env python3
"""Draws the game's own typeface and writes it as two TrueType files:

    pip install fonttools shapely
    python3 tools/font/make_font.py            assets/fonts/LevelBestSign.ttf, LevelBestText.ttf

Every letter is a few straight lines given a thickness, with the curves cut as
flat facets, so the lettering is made like the models it sits beside: chunky,
low-poly and bevelled. Sign is the heavy cut for headings, buttons and money.
It has capitals only (small letters give a second set, knocked about
differently, so a pair never matches), and each has lost a corner or two.
Text is the same drawing, lighter and whole, with real small letters.
"""
import math
import os
import random

from fontTools.feaLib.builder import addOpenTypeFeaturesFromString
from fontTools.fontBuilder import FontBuilder
from fontTools.pens.ttGlyphPen import TTGlyphPen
from shapely.geometry import LinearRing, LineString, Polygon, box
from shapely.geometry.polygon import orient
from shapely.ops import unary_union

OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))), "assets", "fonts")
CAP = 700
FAR = 90   # How far a slanted stroke runs on, to be trimmed level.

CAPS = "ABCDEFGHIJKLMNOPQRSTUVWXYZ"
WIDTHS = {"I": 0.0, "J": 0.86, "L": 0.84, "E": 0.88, "F": 0.86, "M": 1.32, "W": 1.42, "T": 0.98, "Q": 1.04, "O": 1.04,
          "G": 1.04, "1": 0.62, "V": 1.08, "A": 1.08, "Y": 1.04, "X": 1.06}


def capital(ch, t, base):
    w = max(t, base * WIDTHS.get(ch, 1.0))
    L, R, B, U, M, C = t / 2, w - t / 2, t / 2, CAP - t / 2, CAP / 2, w / 2
    c = base * 0.23
    H = CAP
    ring = [(L + c, B), (R - c, B), (R, B + c), (R, U - c), (R - c, U), (L + c, U), (L, U - c), (L, B + c), (L + c, B)]
    s = c * 0.8
    lines = {
        "A": [[(L - 32, -FAR), (C - t * 0.22, U), (C + t * 0.22, U), (R + 32, -FAR)], [(L + base * 0.14, M * 0.55), (R - base * 0.14, M * 0.55)]],
        "B": [[(L, 0), (L, H)], [(L, U), (R - s - 18, U), (R - 18, U - s), (R - 18, M + s), (R - s - 18, M)],
              [(L, M), (R - s, M), (R, M - s), (R, B + s), (R - s, B), (L, B)]],
        "C": [[(R, M + H * 0.13), (R, U - c), (R - c, U), (L + c, U), (L, U - c), (L, B + c), (L + c, B), (R - c, B), (R, B + c), (R, M - H * 0.13)]],
        "D": [[(L, 0), (L, H)], [(L, U), (R - c * 1.15, U), (R, U - c * 1.15), (R, B + c * 1.15), (R - c * 1.15, B), (L, B)]],
        "E": [[(w, U), (L, U), (L, B), (w, B)], [(L, M), (w - base * 0.1, M)]],
        "F": [[(w, U), (L, U), (L, 0)], [(L, M - 10), (w - base * 0.1, M - 10)]],
        "G": [[(R, U - c * 0.95), (R - c, U), (L + c, U), (L, U - c), (L, B + c), (L + c, B), (R - c, B), (R, B + c), (R, M - 20), (C, M - 20)]],
        "H": [[(L, 0), (L, H)], [(R, 0), (R, H)], [(L, M), (R, M)]],
        "I": [[(C, 0), (C, H)]],
        "J": [[(R, H), (R, B + c), (R - c, B), (L + c, B), (L, B + c), (L, M * 0.72)]],
        "K": [[(L, 0), (L, H)], [(R + 40, H + FAR), (L + t * 0.55, M), (R + 48, -FAR)]],
        "L": [[(L, H), (L, B), (w, B)]],
        "M": [[(L, 0), (L, H)], [(R, 0), (R, H)], [(L, U), (C, M * 0.62), (R, U)]],
        "N": [[(L, 0), (L, H)], [(R, 0), (R, H)], [(L, H - t * 0.35), (R, t * 0.35)]],
        "O": [ring],
        "P": [[(L, 0), (L, H)], [(L, U), (R - s, U), (R, U - s), (R, M - 30 + s), (R - s, M - 30), (L, M - 30)]],
        "Q": [ring, [(C + 10, M * 0.62), (R + 40, -40)]],
        "R": [[(L, 0), (L, H)], [(L, U), (R - s, U), (R, U - s), (R, M - 10 + s), (R - s, M - 10), (L, M - 10)], [(C - 10, M), (R + 40, -FAR)]],
        "S": [[(R, U - c * 0.8), (R - c, U), (L + c, U), (L, U - c), (L, M + c * 0.75), (L + c, M), (R - c, M), (R, M - c * 0.75),
               (R, B + c), (R - c, B), (L + c, B), (L, B + c * 0.8)]],
        "T": [[(0, U), (w, U)], [(C, 0), (C, H)]],
        "U": [[(L, H), (L, B + c), (L + c, B), (R - c, B), (R, B + c), (R, H)]],
        "V": [[(L - 32, H + FAR), (C - t * 0.2, B), (C + t * 0.2, B), (R + 32, H + FAR)]],
        "W": [[(L - 14, H + FAR), (w * 0.27, B), (C, H * 0.66), (w * 0.73, B), (R + 14, H + FAR)]],
        "X": [[(L - 50, -FAR), (R + 50, H + FAR)], [(L - 50, H + FAR), (R + 50, -FAR)]],
        "Y": [[(L - 50, H + FAR), (C, M - 10), (R + 50, H + FAR)], [(C, M), (C, 0)]],
        "Z": [[(0, U), (R + 6, U), (L - 6, B), (w, B)]],
    }[ch]
    return w, lines


def digit(ch, t, base):
    w = base * (0.64 if ch == "1" else 0.98)
    L, R, B, U, M, C, H = t / 2, w - t / 2, t / 2, CAP - t / 2, CAP / 2, w / 2, CAP
    c = base * 0.23
    ring = [(L + c, B), (R - c, B), (R, B + c), (R, U - c), (R - c, U), (L + c, U), (L, U - c), (L, B + c), (L + c, B)]
    s = c * 0.85
    low = [(L + s, B), (R - s, B), (R, B + s), (R, M - s + 14), (R - s, M + 14), (L + s, M + 14), (L, M - s + 14), (L, B + s), (L + s, B)]
    return w, {
        "0": [ring],
        "1": [[(R - 8, 0), (R - 8, H)], [(R - 8, U + 10), (-20, U - base * 0.2)]],
        "2": [[(L, U - c * 1.05), (L, U - c), (L + c, U), (R - c, U), (R, U - c), (R, M + c * 0.5), (L, B + c * 0.35), (L, B), (w, B)]],
        "3": [[(L, U - c * 0.75), (L + c, U), (R - c, U), (R, U - c), (R, M + s * 0.8), (R - s * 0.8, M), (C - 30, M)],
              [(R - s * 0.8, M), (R, M - s * 0.8), (R, B + c), (R - c, B), (L + c, B), (L, B + c * 0.75)]],
        "4": [[(R - base * 0.13, 0), (R - base * 0.13, H)], [(R - base * 0.13, U + 8), (L, M * 0.62), (w, M * 0.62)]],
        "5": [[(w - 20, U), (L, U), (L, M + 40), (R - c, M + 40), (R, M + 40 - c), (R, B + c), (R - c, B), (L + c, B), (L, B + c * 0.75)]],
        "6": [low, [(L, M - s), (L, U - c), (L + c, U), (R - c, U), (R, U - c * 0.8)]],
        "7": [[(0, U), (R + 4, U), (C - base * 0.12, -FAR)]],
        "8": [low, [(L + s, M + 14), (L + 14, M + s), (L + 14, U - s), (L + s + 14, U), (R - s - 14, U), (R - 14, U - s), (R - 14, M + s), (R - s, M + 14)]],
        "9": [[(w - x, H - y) for x, y in low], [(R, M + s), (R, B + c), (R - c, B), (L + c, B), (L, B + c * 0.8)]],
    }[ch]


X_HIGH = 512
DESC = -180


def small(ch, t, base):
    n = base * 0.86
    w = {"i": t, "l": t, "j": n * 0.5, "f": n * 0.68, "t": n * 0.7, "r": n * 0.68, "m": n * 1.55, "w": n * 1.45, "k": n * 0.98,
         "s": n * 0.92, "z": n * 0.92, "c": n * 0.92, "v": n * 1.0}.get(ch, n)
    X, D = X_HIGH, DESC
    L, R, B, U, M, C = t / 2, w - t / 2, t / 2, X - t / 2, X / 2, w / 2
    c = base * 0.19
    ring = [(L + c, B), (R - c, B), (R, B + c), (R, U - c), (R - c, U), (L + c, U), (L, U - c), (L, B + c), (L + c, B)]
    arch = [(L, U - c * 0.9), (L + c * 0.9, U), (R - c, U), (R, U - c), (R, 0)]
    dot = lambda x: [(x, CAP - t * 0.62), (x, CAP + t * 0.5)]
    return w, {
        "a": [[(L + 20, U), (R - c, U), (R, U - c), (R, 0)], [(R, M + 24), (L + c, M + 24), (L, M + 24 - c * 0.7), (L, B + c * 0.7), (L + c, B), (R - c * 0.6, B), (R, B + c * 0.6)]],
        "b": [[(L, 0), (L, CAP)], ring], "d": [[(R, 0), (R, CAP)], ring],
        "c": [[(R, U - c * 0.95), (R - c, U), (L + c, U), (L, U - c), (L, B + c), (L + c, B), (R - c, B), (R, B + c * 0.95)]],
        "e": [[(L, M - 4), (R, M - 4), (R, U - c), (R - c, U), (L + c, U), (L, U - c), (L, B + c), (L + c, B), (R - c * 0.4, B), (R, B + c * 0.4)]],
        "f": [[(w, CAP - t / 2), (w * 0.36 + c, CAP - t / 2), (w * 0.36, CAP - t / 2 - c), (w * 0.36, 0)], [(0, U), (w * 0.96, U)]],
        "g": [ring, [(R, X), (R, D + t / 2 + c), (R - c, D + t / 2), (L + 20, D + t / 2)]],
        "h": [[(L, 0), (L, CAP)], arch], "i": [[(C, 0), (C, X)], dot(C)],
        "j": [[(R, X), (R, D + t / 2 + c * 0.7), (R - c * 0.7, D + t / 2), (0, D + t / 2)], dot(R)],
        "k": [[(L, 0), (L, CAP)], [(R + 40, X + FAR), (L + t * 0.5, M - 6), (R + 48, -FAR)]],
        "l": [[(C, 0), (C, CAP)]],
        "m": [[(L, 0), (L, X)], [(L, U - c * 0.8), (L + c * 0.8, U), (C - c * 0.8, U), (C, U - c * 0.8), (C, 0)],
              [(C, U - c * 0.8), (C + c * 0.8, U), (R - c * 0.8, U), (R, U - c * 0.8), (R, 0)]],
        "n": [[(L, 0), (L, X)], arch], "o": [ring],
        "p": [[(L, D), (L, X)], ring], "q": [[(R, D), (R, X)], ring],
        "r": [[(L, 0), (L, X)], [(L, U - c), (L + c, U), (w, U)]],
        "s": [[(R, U - c * 0.45), (R - c * 0.7, U), (L + c * 0.7, U), (L, U - c * 0.6), (L, M + c * 0.5), (L + c * 0.7, M), (R - c * 0.7, M),
               (R, M - c * 0.5), (R, B + c * 0.6), (R - c * 0.7, B), (L + c * 0.7, B), (L, B + c * 0.45)]],
        "t": [[(w * 0.36, CAP * 0.94), (w * 0.36, B + c), (w * 0.36 + c, B), (w, B)], [(0, U), (w * 0.96, U)]],
        "u": [[(R, 0), (R, X)], [(L, X), (L, B + c), (L + c, B), (R - c * 0.9, B), (R, B + c * 0.9)]],
        "v": [[(L - 34, X + FAR), (C - t * 0.15, B), (C + t * 0.15, B), (R + 34, X + FAR)]],
        "w": [[(L - 18, X + FAR), (w * 0.27, B), (C, X * 0.8), (w * 0.73, B), (R + 18, X + FAR)]],
        "x": [[(L - 60, -FAR), (R + 60, X + FAR)], [(L - 60, X + FAR), (R + 60, -FAR)]],
        "y": [[(L, X), (L, B + c), (L + c, B), (R, B)], [(R, X), (R, D + t / 2 + c), (R - c, D + t / 2), (L + 20, D + t / 2)]],
        "z": [[(0, U), (R + 4, U), (L - 4, B), (w, B)]],
    }[ch]


def mark(ch, t, base):
    """Punctuation: width, strokes. A dot is a short stroke as tall as it's wide."""
    H, M, f = CAP, CAP / 2, base
    d = t * 1.06
    pt = lambda x, y: [(x, y), (x, y + d)]
    q = f * 0.42
    table = {
        ".": (d, [pt(d / 2, 0)]), ",": (d, [[(d / 2 + 6, d), (d / 2 - 28, -d * 0.75)]]), ":": (d, [pt(d / 2, 0), pt(d / 2, M)]),
        ";": (d, [[(d / 2 + 6, d), (d / 2 - 28, -d * 0.75)], pt(d / 2, M)]),
        "!": (d, [pt(d / 2, 0), [(d / 2, H * 0.3), (d / 2, H)]]),
        "?": (f * 0.86, [pt(f * 0.4, 0), [(t / 2, H - t / 2 - f * 0.16), (t / 2 + f * 0.2, H - t / 2), (f * 0.86 - t / 2 - f * 0.2, H - t / 2), (f * 0.86 - t / 2, H - t / 2 - f * 0.2),
                         (f * 0.86 - t / 2, M + f * 0.12), (f * 0.4, M * 0.86), (f * 0.4, H * 0.28)]]),
        "'": (t, [[(t / 2, H), (t / 2, H * 0.68)]]), '"': (t * 2.5, [[(t / 2, H), (t / 2, H * 0.68)], [(t * 2, H), (t * 2, H * 0.68)]]),
        "-": (f * 0.55, [[(0, M * 0.9), (f * 0.55, M * 0.9)]]), "\u2013": (f * 0.8, [[(0, M * 0.9), (f * 0.8, M * 0.9)]]),
        "_": (f * 0.9, [[(0, -t * 0.7), (f * 0.9, -t * 0.7)]]),
        "+": (f * 0.86, [[(0, M), (f * 0.86, M)], [(f * 0.43, M - f * 0.43), (f * 0.43, M + f * 0.43)]]),
        "=": (f * 0.86, [[(0, M + t * 0.95), (f * 0.86, M + t * 0.95)], [(0, M - t * 0.95), (f * 0.86, M - t * 0.95)]]),
        "\u00d7": (f * 0.8, [[(t * 0.35, M - f * 0.3), (f * 0.8 - t * 0.35, M + f * 0.3)], [(t * 0.35, M + f * 0.3), (f * 0.8 - t * 0.35, M - f * 0.3)]]),
        "/": (f * 0.72, [[(t * 0.1, -FAR), (f * 0.72 - t * 0.1, H + FAR)]]), "\\": (f * 0.72, [[(t * 0.1, H + FAR), (f * 0.72 - t * 0.1, -FAR)]]),
        "|": (t, [[(t / 2, -100), (t / 2, H + 60)]]),
        "(": (q, [[(q, H + 40 - t / 2), (q - f * 0.1, H + 40 - t / 2), (t / 2, H * 0.8), (t / 2, H * 0.2), (q - f * 0.1, -40 + t / 2), (q, -40 + t / 2)]]),
        "[": (q, [[(q, H + 30 - t / 2), (t / 2, H + 30 - t / 2), (t / 2, -30 + t / 2), (q, -30 + t / 2)]]),
        "<": (f * 0.7, [[(f * 0.7 - t * 0.2, M + f * 0.4), (t * 0.7, M), (f * 0.7 - t * 0.2, M - f * 0.4)]]),
        "*": (f * 0.62, [[(f * 0.31 + f * 0.27 * math.cos(a), H * 0.76 + f * 0.27 * math.sin(a)), (f * 0.31 - f * 0.27 * math.cos(a), H * 0.76 - f * 0.27 * math.sin(a))]
                         for a in (math.pi / 2, math.pi / 6, -math.pi / 6)]),
        "#": (f * 1.05, [[(f * 0.3, 0), (f * 0.38, H)], [(f * 0.68, 0), (f * 0.76, H)], [(0, H * 0.32), (f * 1.05, H * 0.32)], [(0, H * 0.68), (f * 1.05, H * 0.68)]]),
        "^": (f * 0.7, [[(t * 0.4, H * 0.62), (f * 0.35, H - t * 0.6), (f * 0.7 - t * 0.4, H * 0.62)]]),
        "~": (f * 0.8, [[(t * 0.3, M - 40), (f * 0.25, M + 40), (f * 0.55, M - 40), (f * 0.8 - t * 0.3, M + 40)]]),
        "`": (f * 0.3, [[(f * 0.05, H), (f * 0.25, H * 0.78)]]),
        "\u00b7": (d, [pt(d / 2, M - d / 2)]), "\u2026": (d * 4.4, [pt(d / 2, 0), pt(d * 2.2, 0), pt(d * 3.9, 0)]),
    }
    table["\u2019"] = table["\u2018"] = table["'"]
    table["\u201c"] = table["\u201d"] = table['"']
    table["\u2014"] = (f * 1.1, [[(0, M * 0.9), (f * 1.1, M * 0.9)]])
    for a, b in (")(", "][", "><"):
        w, lines = table[b]
        table[a] = (w, [[(w - x, y) for x, y in l] for l in lines])
    if ch in table:
        return table[ch]
    if ch == "$":
        w, lines = capital("S", t, base * 0.98)
        squash = [[(x, M + (y - M) * 0.92) for x, y in l] for l in lines]
        return w, squash + [[(w / 2, -70), (w / 2, 40)], [(w / 2, H - 40), (w / 2, H + 70)]]
    if ch == "%":
        w, r, k = f * 1.35, f * 0.25, t * 0.0
        o = lambda x, y: [(x + r * math.cos(a), y + r * 1.12 * math.sin(a)) for a in [math.pi / 8 + i * math.pi / 4 for i in range(9)]]
        return w, [o(r + t * 0.42, H - r * 1.12 - t * 0.42), o(w - r - t * 0.42, r * 1.12 + t * 0.42), [(w * 0.2, -FAR), (w * 0.8, H + FAR)]]
    if ch == "&":
        w = f * 1.12
        L, B, U, R = t / 2, t / 2, H - t / 2, w * 0.74
        return w, [[(w + 20, -FAR * 0.6), (L + f * 0.13, H * 0.68), (L + f * 0.13, U - f * 0.12), (L + f * 0.27, U), (R - f * 0.2, U), (R - f * 0.06, U - f * 0.12),
                    (R - f * 0.06, H * 0.68), (L, H * 0.34), (L, B + f * 0.18), (L + f * 0.2, B), (R - f * 0.12, B), (w - t * 0.4, H * 0.42)]]
    if ch == "@":
        w = f * 1.3
        L, R, B, U, c = t / 2, w - t / 2, t / 2, H - t / 2, f * 0.25
        return w, [[(R - c * 0.4, B), (L + c, B), (L, B + c), (L, U - c), (L + c, U), (R - c, U), (R, U - c), (R, H * 0.3), (R - f * 0.3, H * 0.3)],
                   [(R - f * 0.3, H * 0.66), (L + f * 0.32, H * 0.66), (L + f * 0.32, H * 0.32), (R - f * 0.3, H * 0.32), (R - f * 0.3, H * 0.7)]]
    if ch == "{":
        w, lines = table["["]
        return w * 1.2, [[(x + w * 0.2, y) for x, y in l] for l in lines] + [[(0, M), (w * 0.2 + t / 2, M)]]
    if ch == "}":
        w, lines = mark("{", t, base)
        return w, [[(w - x, y) for x, y in l] for l in lines]
    raise KeyError(ch)


MARKS = ".,:;!?'\"-_+=/\\|()[]<>*#^~`$%&@{}\u2013\u2014\u2018\u2019\u201c\u201d\u00d7\u00b7\u2026"


def thick(lines, t, lo, hi):
    parts = []
    for l in lines:
        closed = l[0] == l[-1] or math.dist(l[0], l[-1]) < 1
        g = LinearRing(l[:-1]) if closed else LineString(l)
        parts.append(g.buffer(t / 2, cap_style="flat", join_style="mitre", mitre_limit=1.6))
    return unary_union(parts).intersection(box(-400, lo, 3000, hi)).simplify(1.5)


def facets(shape, by):
    """Cuts the sharp outer corners off flat, as a bevel would."""
    out = []
    for p in getattr(shape, "geoms", [shape]):
        pts = list(orient(p).exterior.coords)[:-1]
        new = []
        for i, b in enumerate(pts):
            a, c = pts[i - 1], pts[(i + 1) % len(pts)]
            u, v = (a[0] - b[0], a[1] - b[1]), (c[0] - b[0], c[1] - b[1])
            lu, lv = math.hypot(*u), math.hypot(*v)
            turn = -u[0] * v[1] + u[1] * v[0]  # positive: an outer corner
            square = abs(u[0] * v[0] + u[1] * v[1]) / (lu * lv) < 0.6
            k = min(by, lu * 0.3, lv * 0.3)
            if turn > 0 and square and k > 4:
                new += [(b[0] + u[0] / lu * k, b[1] + u[1] / lu * k), (b[0] + v[0] / lv * k, b[1] + v[1] / lv * k)]
            else:
                new.append(b)
        out.append(Polygon(new, [r.coords for r in p.interiors]))
    return unary_union(out)


def knocks(shape, rnd, n):
    """Knocks bits out: a broken corner, and a nick in a long edge."""
    for p in list(getattr(shape, "geoms", [shape])):
        pts = list(orient(p).exterior.coords)[:-1]
        edges = [(pts[i], pts[(i + 1) % len(pts)]) for i in range(len(pts))]
        long = [e for e in edges if math.dist(*e) > 170]
        rnd.shuffle(long)
        for a, b in long[:n]:
            d = math.dist(a, b)
            u = ((b[0] - a[0]) / d, (b[1] - a[1]) / d)
            inward = (-u[1], u[0])
            at = rnd.choice([0.0, 1.0]) * d if rnd.random() < 0.6 else rnd.uniform(0.3, 0.7) * d
            deep, wide = rnd.uniform(26, 46), rnd.uniform(34, 62)
            q = lambda s, z: (a[0] + u[0] * s + inward[0] * z, a[1] + u[1] * s + inward[1] * z)
            bite = Polygon([q(at - wide, -20), q(at - wide * 0.72, 0), q(at - wide * 0.1, deep), q(at + wide * 0.35, deep * 0.55), q(at + wide * 0.8, 0), q(at + wide, -20)])
            shape = shape.difference(bite.buffer(0))
    return shape


def draw(shape, dx):
    pen = TTGlyphPen(None)
    for p in getattr(shape, "geoms", [shape]):
        if p.area < 200:
            continue
        p = orient(p, -1.0)   # TrueType: outsides clockwise
        for ring in [p.exterior] + list(p.interiors):
            pts = [(round(x + dx), round(y)) for x, y in list(ring.coords)[:-1]]
            pts = [q for i, q in enumerate(pts) if q != pts[i - 1]]
            if len(pts) > 2:
                pen.moveTo(pts[0])
                for q in pts[1:]:
                    pen.lineTo(q)
                pen.closePath()
    return pen.glyph()


KERN = {"sign": [("A", "VTYW", -55), ("VTYW", "A", -55), ("L", "TVY", -70), ("FPT", "A", -50), ("RK", "TVY", -14)],
        "text": [("A", "VTYW", -45), ("VTYW", "A", -45), ("L", "TVY", -55), ("FPT", "A", -40), ("TVYF", "aeocsgqdu", -45), ("TVYWPF", ".,", -70), ("rvwy", ".,", -40), ("r", "aeocgqd", -8)]}


def make(kind, name, t, base, side, tnum):
    order, glyphs, metrics, cmap = [".notdef", "space"], {}, {}, {32: "space", 160: "space"}
    pen = TTGlyphPen(None)
    glyphs["space"] = pen.glyph()
    metrics["space"] = (round(base * (0.5 if kind == "sign" else 0.47)), 0)
    glyphs[".notdef"] = draw(box(0, 0, base * 0.8, CAP).difference(box(t * 0.6, t * 0.6, base * 0.8 - t * 0.6, CAP - t * 0.6)), side)
    metrics[".notdef"] = (round(base * 0.8 + side * 2), side)
    for ch in CAPS + CAPS.lower() + "0123456789" + MARKS:
        lo, hi = 0, CAP
        if ch in CAPS or (kind == "sign" and ch.isalpha()):
            w, lines = capital(ch.upper(), t, base)
        elif ch.isalpha():
            w, lines = small(ch, t, base)
            lo, hi = (DESC if ch in "gjpqy" else 0), (X_HIGH if ch in "acegmnopqrsuvwxyz" else CAP + t)
        elif ch.isdigit():
            w, lines = digit(ch, t, base)
        else:
            w, lines = mark(ch, t, base)
            if ch not in "/\\%&":
                lo, hi = DESC, CAP + 80
        if kind == "text" and ch == "k":
            # Only its stem is tall.
            raw = unary_union([thick(lines[:1], t, 0, CAP), thick(lines[1:], t, 0, X_HIGH)])
        else:
            raw = thick(lines, t, lo, hi)
        shape = facets(raw, 30 if kind == "sign" else 10)
        if kind == "sign" and (ch.isalnum() or ch in "$!?&"):
            shape = knocks(shape, random.Random("level best " + ch), 2 if ch.isalpha() else 1)
        n = "uni%04X" % ord(ch)
        x0, x1 = shape.bounds[0], shape.bounds[2]
        # Digits share a width, so money doesn't jiggle as it counts up.
        adv = round(tnum if ch.isdigit() else x1 - x0 + side * 2)
        order.append(n)
        cmap[ord(ch)] = n
        glyphs[n] = draw(shape, (adv - (x1 - x0)) / 2 - x0)
        metrics[n] = (adv, 0)
    fb = FontBuilder(1000, isTTF=True)
    fb.setupGlyphOrder(order)
    fb.setupCharacterMap(cmap)
    fb.setupGlyf(glyphs)
    fb.setupHorizontalMetrics({n: (metrics[n][0], glyphs[n].xMin if hasattr(glyphs[n], "xMin") and glyphs[n].numberOfContours else 0) for n in order})
    fb.setupHorizontalHeader(ascent=920, descent=-250)
    fb.setupNameTable({"familyName": name, "styleName": "Regular", "fullName": name, "psName": name.replace(" ", ""), "version": "Version 1.000",
                       "copyright": "Made for the game by LinuxGroove (tools/font/make_font.py)"})
    fb.setupOS2(sTypoAscender=920, sTypoDescender=-250, sTypoLineGap=0, usWinAscent=920, usWinDescent=250, sxHeight=CAP if kind == "sign" else X_HIGH, sCapHeight=CAP,
                usWeightClass=800 if kind == "sign" else 500)
    fb.setupPost()
    rules = []
    for left, right, by in KERN[kind]:
        both = (lambda s: s + s.lower()) if kind == "sign" else (lambda s: s)
        rules.append("  pos [%s] [%s] %d;" % (" ".join("uni%04X" % ord(c) for c in both(left)), " ".join("uni%04X" % ord(c) for c in both(right)), by))
    addOpenTypeFeaturesFromString(fb.font, "languagesystem DFLT dflt;\nlanguagesystem latn dflt;\nfeature kern {\n%s\n} kern;" % "\n".join(rules))
    fb.font["head"].created = fb.font["head"].modified = 3_800_000_000   # the same file every time
    fb.font.recalcTimestamp = False
    os.makedirs(OUT, exist_ok=True)
    path = os.path.join(OUT, name.replace(" ", "") + ".ttf")
    fb.save(path)
    print(path, len(order), "glyphs", os.path.getsize(path), "bytes")


if __name__ == "__main__":
    make("sign", "Level Best Sign", 162, 590, 30, 634)
    make("text", "Level Best Text", 92, 530, 40, 575)
