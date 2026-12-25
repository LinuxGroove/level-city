#!/usr/bin/env python3
"""Level Best's numbers (idea 51): the item catalogue, tools and upgrades, and a
bot that plays the whole city with them, so the pacing in the spec is measured
rather than guessed. Standard library only.

    python3 tools/balance.py            # pacing and checks
    python3 tools/balance.py --tables   # the spec's tables
    python3 tools/balance.py --assets ..

--assets takes the folder that holds the kenney-assets and quaternius-assets
checkouts, and checks that every model the catalogue names exists.
The bot is a stand-in for a player, not a model of one: its walking times,
chain bonus and shopping habits are guesses until a play test replaces them.
"""
import argparse
import os
import sys

FUR, FOOD, CAR = "Furniture Kit", "Food Kit", "Car Kit"
ROADS, IND = "City Kit - Roads", "City Kit - Industrial"
MKT, ARC, FAC = "Mini Market", "Mini Arcade", "Factory Kit"
SUB, COM = "City Kit - Suburban", "City Kit - Commercial"
MADE = "Made for the game"    # built by tools/blender/things.py
# Quaternius' packs; the kits above are Kenney's.
CITY, STREET, NATURE, WOODS, PROPS = "City MegaKit", "Street Pack", "Nature MegaKit", "Nature Pack", "Fantasy Props"
QUATERNIUS = {
    CITY: "Downtown City MegaKit[Source]/Exports/glTF (Godot)/%s.gltf",
    STREET: "Modular Street Pack by Quaternius/OBJ/%s.obj",
    NATURE: "Stylized Nature MegaKit[Standard]/glTF/%s.gltf",
    WOODS: "Ultimate Nature Pack by Quaternius/OBJ/%s.obj",
    PROPS: "Fantasy Props MegaKit[Standard]/Exports/glTF/%s.gltf",
}

DISTRICTS = ["Maple Court", "Market Row", "Old Town", "The Works", "Midtown", "The Spires"]
# Permit fee for each district, and the share of the district before it (by
# value) that has to be down first.
PERMITS = [0, 40_000, 400_000, 4_500_000, 35_000_000, 400_000_000]
CLEARANCE = 0.50

# name, kit, model, material, tool class, district, Strength needed, integrity,
# value in dollars, how many the city holds
ITEMS = [
    ("Wine glass", FOOD, "glass-wine", "glass", "any", 0, 1, 1, 1, 400),
    ("Dinner plate", PROPS, "Table_Plate", "ceramic", "any", 0, 1, 2, 2, 650),
    ("Mug", PROPS, "Mug", "ceramic", "any", 0, 2, 3, 3, 475),
    ("Table lamp", FUR, "lampSquareTable", "glass", "any", 0, 2, 4, 5, 225),
    ("Vase", PROPS, "Vase_4", "ceramic", "any", 0, 3, 5, 6, 200),
    ("Row of books", PROPS, "BookGroup_Medium_1", "soft", "any", 0, 3, 7, 7, 300),
    ("Radio", FUR, "radio", "electronics", "any", 0, 4, 6, 12, 100),
    ("Toaster", FUR, "toaster", "electronics", "any", 0, 5, 9, 14, 100),
    ("Bathroom mirror", FUR, "bathroomMirror", "glass", "any", 0, 5, 5, 16, 110),
    ("Dining chair", PROPS, "Chair_1", "wood", "any", 0, 6, 14, 18, 375),
    ("Microwave", FUR, "kitchenMicrowave", "electronics", "any", 0, 7, 16, 30, 80),
    ("Old television", FUR, "televisionVintage", "electronics", "any", 0, 8, 18, 45, 75),
    ("Nightstand", PROPS, "Nightstand_Shelf", "wood", "any", 0, 9, 28, 38, 150),
    ("Dining table", PROPS, "Table_Large", "wood", "blunt", 0, 10, 38, 52, 60),
    ("Bookcase", PROPS, "Bookcase_2", "wood", "blunt", 0, 11, 45, 65, 110),
    ("Kitchen cabinet", FUR, "kitchenCabinet", "wood", "blunt", 0, 12, 60, 80, 300),
    ("Toilet", FUR, "toilet", "ceramic", "blunt", 0, 13, 50, 72, 85),
    ("Bed", PROPS, "Bed_Twin1", "wood", "blunt", 0, 14, 95, 125, 100),
    ("Interior door", CITY, "Door_1", "wood", "pry", 0, 15, 85, 135, 325),
    ("Bathtub", FUR, "bathtub", "ceramic", "blunt", 0, 16, 140, 170, 70),
    ("Fridge", FUR, "kitchenFridge", "metal", "pry", 0, 17, 150, 240, 60),
    ("Tree stump", WOODS, "TreeStump", "wood", "blunt", 0, 17, 170, 190, 60),
    ("Dead tree", NATURE, "DeadTree_1", "wood", "blunt", 0, 19, 240, 290, 90),
    ("Room wall", CITY, "Brick_InteriorWall_3", "masonry", "blunt", 0, 18, 200, 210, 1_050),
    # Outside, in the gardens and on the pavement.
    ("Flower pot", PROPS, "Vase_2", "ceramic", "any", 0, 2, 6, 4, 180),
    ("Dustbin", FUR, "trashcan", "metal", "any", 0, 4, 10, 9, 120),
    ("Garden gnome", MADE, "garden_gnome", "ceramic", "any", 0, 3, 4, 20, 60),
    ("Letterbox", MADE, "letterbox", "metal", "any", 0, 5, 12, 15, 60),
    ("Garden fence", SUB, "fence", "wood", "any", 0, 7, 20, 22, 480),
    ("Garden bench", PROPS, "Bench", "wood", "any", 0, 8, 26, 34, 60),
    ("Water butt", PROPS, "Barrel", "wood", "blunt", 0, 12, 55, 70, 60),
    ("Lamp post", STREET, "Streetlight_Double", "metal", "pry", 0, 18, 180, 260, 60),
    ("Shopping basket", MKT, "shopping-basket", "metal", "any", 1, 10, 30, 55, 255),
    ("Bread display", MKT, "display-bread", "wood", "blunt", 1, 15, 105, 160, 85),
    ("Awning", CITY, "Prop_Awning_Bakery", "soft", "any", 1, 14, 75, 120, 128),
    ("Shop window", CITY, "Marble_ShopWindow", "glass", "any", 1, 16, 60, 220, 320),
    ("Stocked shelf", MKT, "shelf-boxes", "metal", "pry", 1, 19, 230, 350, 320),
    ("Cash register", MKT, "cash-register", "electronics", "pry", 1, 20, 190, 520, 85),
    ("Shop sign", CITY, "Prop_Sign_Bakery", "metal", "pry", 1, 21, 260, 430, 96),
    ("Chest freezer", MKT, "freezer", "metal", "blunt", 1, 21, 330, 470, 95),
    ("Arcade machine", ARC, "arcade-machine", "electronics", "blunt", 1, 22, 300, 780, 75),
    ("Pinball table", ARC, "pinball", "electronics", "blunt", 1, 23, 360, 910, 34),
    ("Vending machine", ARC, "vending-machine", "metal", "pry", 1, 24, 520, 1_050, 85),
    ("Claw machine", ARC, "claw-machine", "glass", "blunt", 1, 25, 400, 1_300, 30),
    ("Garden boulder", NATURE, "Rock_Medium_1", "masonry", "blunt", 1, 27, 640, 740, 70),
    ("Shopfront wall", CITY, "Trim_FirstFloor_Wall", "masonry", "blunt", 1, 26, 700, 820, 895),
    ("Traffic cone", CAR, "cone", "soft", "any", 1, 9, 25, 35, 128),
    ("Cafe chair", FUR, "chairCushion", "wood", "any", 1, 10, 32, 50, 256),
    ("Fruit crate", PROPS, "FarmCrate_Apple", "wood", "any", 1, 11, 34, 58, 192),
    ("Cafe table", FUR, "tableRound", "wood", "any", 1, 11, 40, 60, 128),
    ("Parasol", COM, "detail-parasol-a", "soft", "any", 1, 12, 48, 90, 128),
    ("Shopping trolley", MKT, "shopping-cart", "metal", "any", 1, 13, 70, 140, 64),
    ("Bottle bank", MKT, "bottle-return", "metal", "pry", 1, 18, 210, 300, 32),
    ("Market stall", PROPS, "Stall_Empty", "wood", "blunt", 1, 18, 250, 380, 64),
    ("Market lamp", STREET, "Streetlight_Double", "metal", "pry", 1, 22, 420, 560, 64),
    ("Road sign", STREET, "Sign_Stop", "metal", "cut", 2, 26, 460, 980, 140),
    ("Traffic light", STREET, "TrafficLight_2", "metal", "cut", 2, 27, 620, 1_450, 80),
    ("Bollard", CITY, "Prop_Bollard", "metal", "cut", 2, 27, 520, 1_150, 160),
    ("Street lamp", STREET, "Streetlight_Double", "metal", "cut", 2, 28, 740, 1_600, 180),
    ("Dumpster", ROADS, "dumpster", "metal", "cut", 2, 29, 1_100, 1_900, 80),
    ("Stone planter", CITY, "Prop_Planter_Single", "masonry", "blunt", 2, 29, 950, 1_700, 110),
    ("Fire escape", CITY, "Prop_FireEscape_Center", "metal", "cut", 2, 30, 1_300, 2_300, 220),
    ("Family car", CAR, "sedan", "metal", "cut", 2, 31, 1_700, 4_200, 120),
    ("Front steps", CITY, "Stairs_Entrance_Concrete", "concrete", "blunt", 2, 32, 1_800, 2_900, 180),
    ("Brick wall", CITY, "Brick_Plain_3", "masonry", "blunt", 2, 33, 2_100, 2_600, 1_240),
    ("Delivery van", CAR, "delivery", "metal", "cut", 2, 34, 2_900, 7_400, 60),
    ("Sofa", FUR, "loungeSofa", "soft", "blunt", 2, 26, 420, 900, 144),
    ("Washing machine", FUR, "washer", "metal", "blunt", 2, 27, 560, 1_250, 144),
    ("Wardrobe", FUR, "bookcaseClosedDoors", "wood", "blunt", 2, 28, 680, 1_350, 144),
    ("Conveyor", FAC, "conveyor-long", "metal", "cut", 3, 36, 3_600, 6_800, 285),
    ("Control screen", FAC, "screen-wide", "electronics", "any", 3, 37, 1_900, 9_500, 110),
    ("Glass pipe", FAC, "pipe-glass-large", "glass", "breaker", 3, 38, 2_600, 8_600, 265),
    ("Machine press", FAC, "machine", "metal", "breaker", 3, 40, 8_200, 19_000, 130),
    ("Hopper", FAC, "hopper-high-round", "metal", "cut", 3, 41, 9_000, 16_500, 90),
    ("Road slab", STREET, "Street_Straight", "concrete", "breaker", 3, 42, 11_500, 14_800, 180),
    ("Robot arm", FAC, "robot-arm-a", "electronics", "breaker", 3, 43, 10_500, 36_000, 80),
    ("Concrete floor", CITY, "Floor_4x4", "concrete", "breaker", 3, 44, 14_000, 17_500, 1_145),
    ("Storage tank", IND, "detail-tank", "steel", "cut", 3, 46, 26_000, 52_000, 55),
    ("Gantry crane", FAC, "crane", "steel", "blast", 3, 49, 60_000, 150_000, 26),
    ("Packing crate", FAC, "box-large", "wood", "blunt", 3, 35, 3_000, 5_400, 270),
    ("Giant cog", FAC, "cog-a", "steel", "breaker", 3, 39, 5_200, 12_000, 108),
    ("Floodlight", STREET, "Streetlight_Double", "metal", "cut", 3, 35, 3_200, 6_000, 54),
    ("Office glazing", CITY, "Metal_FullWindow", "glass", "breaker", 4, 47, 15_000, 44_000, 1_400),
    ("Server screen", FAC, "screen-panel-wide", "electronics", "breaker", 4, 48, 17_000, 68_000, 240),
    ("Stone cornice", CITY, "Cornice_Marble_Center", "masonry", "breaker", 4, 49, 27_000, 58_000, 300),
    ("Lift door", MADE, "lift_door", "steel", "cut", 4, 51, 48_000, 96_000, 180),
    ("Entrance arch", CITY, "Prop_EntranceArch", "masonry", "breaker", 4, 53, 75_000, 185_000, 60),
    ("Air conditioners", CITY, "Prop_ACUnit", "metal", "breaker", 4, 52, 42_000, 110_000, 220),
    ("Lobby column", CITY, "Marble_Column_Large_Center", "masonry", "breaker", 4, 54, 90_000, 125_000, 840),
    ("Fire engine", CAR, "firetruck", "steel", "machine", 4, 57, 170_000, 480_000, 16),
    ("Road bridge span", STREET, "Street_Bridge", "concrete", "blast", 4, 59, 260_000, 560_000, 50),
    ("Office chair", FUR, "chairDesk", "soft", "any", 4, 43, 9_000, 21_000, 480),
    ("Office desk", FUR, "desk", "wood", "blunt", 4, 44, 13_000, 30_000, 480),
    ("Computer", FUR, "computerScreen", "electronics", "any", 4, 44, 8_000, 38_000, 480),
    ("Coffee machine", FUR, "kitchenCoffeeMachine", "electronics", "any", 4, 45, 10_500, 49_000, 120),
    ("Taxi", CAR, "taxi", "steel", "cut", 4, 50, 40_000, 88_000, 60),
    ("Avenue lamp", STREET, "Streetlight_Double", "steel", "cut", 4, 48, 30_000, 64_000, 60),
    ("Curtain wall bay", CITY, "Metal_Panel_Window_4", "glass", "machine", 5, 61, 210_000, 620_000, 1_545),
    ("Steel frame", CITY, "Metal_Column_4", "steel", "machine", 5, 66, 700_000, 1_250_000, 960),
    ("Core wall", CITY, "Concrete_Plain_4", "concrete", "machine", 5, 70, 1_500_000, 2_100_000, 515),
    ("Limousine", CAR, "suv-luxury", "steel", "machine", 5, 58, 150_000, 500_000, 48),
    ("Plaza planter", CITY, "Prop_Planter_Single", "concrete", "machine", 5, 59, 180_000, 520_000, 96),
    ("Plaza lamp", STREET, "Streetlight_Double", "steel", "machine", 5, 60, 160_000, 410_000, 48),
    ("Boardroom table", FUR, "tableGlass", "glass", "blunt", 5, 60, 170_000, 450_000, 96),
    ("Server rack", FAC, "machine-fortified", "electronics", "machine", 5, 62, 300_000, 800_000, 192),
    ("Sculpture", MADE, "sculpture", "metal", "machine", 5, 63, 400_000, 900_000, 48),
]
# Whole buildings: the shell, brought down through its supports. Integrity is
# the sum of the supports that have to go; value is the collapse bonus.
BUILDINGS = [
    ("Rowhouse", CITY, "Roof_Slate_Window_1", "masonry", "blunt", 0, 22, 14_000, 5_200, 60),
    ("Corner shop", CITY, "Building_Small_2", "masonry", "blunt", 1, 30, 60_000, 25_500, 64),
    ("Walk-up", CITY, "Building_Small_1", "masonry", "blunt", 2, 37, 220_000, 112_000, 72),
    ("Factory", CITY, "WornBrick_WindowLarge", "steel", "cut", 3, 42, 320_000, 750_000, 44),
    ("Chimney stack", IND, "chimney-large", "masonry", "blast", 3, 51, 1_300_000, 1_420_000, 10),
    ("Office block", CITY, "Building_Medium_2", "concrete", "blast", 4, 56, 12_000_000, 9_800_000, 60),
    ("Skyscraper", CITY, "Building_Large_1", "concrete", "implosion", 5, 73, 130_000_000, 165_000_000, 24),
]

# name, price, classes it brings, Force added to Strength, damage, swings a
# second, things hit by one swing before Follow-through, district it's sold in,
# materials it does 50% more damage to, gun?
TOOLS = [
    ("Bare hands", 0, {"any"}, 0, 1.0, 1.6, 1, 0, (), False),
    ("Work gloves", 150, {"any"}, 2, 1.8, 1.7, 1, 0, (), False),
    ("Axe", 1_600, {"any", "blunt"}, 5, 4.2, 1.6, 1, 0, ("wood",), False),
    ("Pickaxe", 5_000, {"any", "blunt", "pry"}, 7, 9, 1.2, 1, 0, ("masonry", "ceramic"), False),
    ("Sledgehammer", 14_000, {"any", "blunt"}, 10, 24, 0.9, 2, 0, (), False),
    ("Pistol", 60_000, {"any"}, 12, 28, 2.5, 1, 1, ("glass", "electronics"), True),
    ("Angle grinder", 120_000, {"any", "cut"}, 13, 11, 6.0, 1, 1, (), False),
    ("Shotgun", 260_000, {"any", "pry"}, 15, 120, 1.0, 4, 1, ("wood", "glass"), True),
    ("Knuckle rig", 450_000, {"any", "blunt", "pry"}, 15, 70, 1.9, 2, 2, (), False),
    ("Demolition hammer", 1_600_000, {"any", "blunt", "breaker"}, 19, 45, 8.0, 1, 2, ("concrete",), False),
    ("Shaped charges", 9_000_000, {"any", "blast"}, 24, 9_000, 0.25, 3, 3, (), False),
    ("Assault rifle", 16_000_000, {"any", "cut"}, 25, 230, 9.0, 1, 3, ("electronics", "glass"), True),
    ("Excavator", 60_000_000, {"any", "blunt", "pry", "cut", "breaker", "machine"}, 28, 3_200, 1.1, 3, 4, (), False),
    ("Long rifle", 130_000_000, {"any", "cut"}, 31, 24_000, 0.8, 1, 4, ("steel", "glass"), True),
    ("Wrecking ball", 300_000_000, {"any", "blunt", "breaker", "machine"}, 33, 26_000, 0.45, 5, 4, (), False),
    ("Implosion plan", 4_000_000_000, {"blast", "implosion"}, 36, 900_000, 0.12, 6, 5, (), False),
]
GOOD_AT = 1.5         # damage to the materials a tool is good at
GUN_WALK = 0.35       # a gun saves this much of the walk: you turn, not cross the room
GUN_PAY = 0.80        # a shot thing is scattered, so there's less of it to sell

# Every tool but bare hands takes four tune-ups at the depot's bench: the share
# of the tool's price each costs, and what each does to its damage.
TUNE_PRICES = [0.15, 0.30, 0.55, 0.90]
TUNE = 1.18

# name, first price, price growth, levels, what a level does
UPGRADES = [
    ("Strength", 10, 1.58, 40, "+1 Strength and +9% damage"),
    ("Swing speed", 30, 2.40, 20, "+4% swings a second"),
    ("Follow-through", 500, 6.70, 8, "+1 thing hit by each swing"),
    ("Footwork", 40, 3.70, 12, "-5% time between targets"),
    ("Good eye", 180, 2.75, 15, "+1% chance of a clean break, which pays 5x"),
    ("Salvage rate", 35, 1.93, 28, "+8% money for everything"),
    ("Crew", 6_000, 6.60, 8, "one more worker, each adding 7% of your own rate"),
]
UP = {u[0]: i for i, u in enumerate(UPGRADES)}
# What you can do besides swing; the bot does neither. A heavy swing takes `wind`
# times a normal one to draw back, for `damage` times the damage, and drawn all
# the way counts as `strength` more Strength and `hits` more things hit. You can
# pick up what needs `lift` less Strength than your hands have; thrown, it does
# `damage` times what your fist would, plus its own integrity.
HEAVY = {"wind": 1.5, "damage": 2.5, "strength": 2, "hits": 1}
THROW = {"lift": 8, "damage": 4}
CHAIN = 1.25          # the bot's average chain bonus (the cap is 2.0)
WALK = 1.8            # seconds between targets with no Footwork
TRAVEL = 20           # seconds between buildings with no Footwork
SHOP = 3              # seconds spent on each purchase
MIN_DT = 0.35         # nobody lines up targets faster than this
KEEP = 0.25           # the share of its worth a thing pays when a collapse takes it
MOP_UP = 150          # seconds the crew take over each building in a district two behind yours
MOP_UP_PAY = 0.50     # what that pays, against doing it yourself
SETUP = [40, 60, 80, 100, 130, 240]  # seconds to plan a collapse, by district


class Bot:
    """Works through the city one building at a time: strips what is worth
    stripping, brings the shell down if it can, and moves on if it can't."""

    def __init__(self, walk=1.0, skill=1.0, guns=True):
        self.lv = [0] * len(UPGRADES)
        self.tools = [0]
        self.tuned = [0] * len(TOOLS)
        self.money = 0.0
        self.t = 0.0
        self.district = 0
        self.walk, self.skill, self.guns = walk, skill, guns
        self.lots = []        # [shell row, {item index: how many are left}]
        for d in range(6):
            shells = [b for b in BUILDINGS if b[5] == d for _ in range(b[9])]
            for n, shell in enumerate(shells):
                stuff = {}
                for i, r in enumerate(ITEMS):
                    if r[5] == d:
                        k = r[9] * (n + 1) // len(shells) - r[9] * n // len(shells)
                        if k:
                            stuff[i] = k
                self.lots.append([shell, stuff])
        self.here = None
        self.log = []
        self.earned = 0.0
        self.by_hand = self.buried = self.mopped = 0
        self.crew_clock = 0.0
        self.last_buy = 0.0
        self.gaps = []
        self.goal = 0.0
        self.total = [sum(r[8] * r[9] for r in ITEMS + BUILDINGS if r[5] == d) for d in range(6)]
        self.gone = [0.0] * 6

    def price(self, i):
        return UPGRADES[i][1] * UPGRADES[i][2] ** self.lv[i]

    def seconds(self, r, n, lv, tools):
        """(seconds for one of row r, n of them here, and the share of its value
        it pays) with the best tool owned, or None."""
        best = None
        shell = r in BUILDINGS
        for k in tools:
            _, _, classes, force, dmg, speed, area, _, good, gun = TOOLS[k]
            strength = 1 + lv[0] + force
            if r[4] not in classes or strength < r[6]:
                continue
            over = min(1.0 + 0.05 * (strength - r[6]), 2.0)
            hit = dmg * TUNE ** self.tuned[k] * 1.09 ** lv[0] * over * (GOOD_AT if r[3] in good else 1)
            sps = speed * (1 + 0.04 * lv[1]) * self.skill
            swings = max(1, -(-r[7] // hit))
            foot = self.walk * 0.95 ** lv[3]
            if shell and gun:
                continue
            if shell:
                # Tools from later districts need less planning for a small one.
                dt = TRAVEL * foot + SETUP[r[5]] * 0.45 ** max(0, TOOLS[k][7] - r[5]) + swings / sps
            else:
                # A wider swing catches neighbours, but rooms aren't solid
                # furniture: count the square root of the extra.
                step = WALK * foot * (GUN_WALK if gun else 1)
                dt = max(MIN_DT, step + swings / sps) / min(area + lv[2], n) ** 0.5
            pay = GUN_PAY if gun else 1.0
            if best is None or pay / dt > best[1] / best[0]:
                best = (dt, pay)
        return best

    def money_for(self, r, lv):
        return r[8] * CHAIN * (1 + 0.08 * lv[5]) * (1 + 0.04 * lv[4])

    def plan(self, lot, lv, tools):
        """(money a second, [item indexes to strip, best first], collapse?)"""
        shell, stuff = lot
        jobs = []
        for i, n in stuff.items():
            dt = self.seconds(ITEMS[i], n, lv, tools)
            if dt:
                dt, pay = dt
                jobs.append((ITEMS[i][8] * pay / dt, i, n, dt, pay))
        jobs.sort(reverse=True)
        fall = self.seconds(shell, 1, lv, tools)
        fall = fall and fall[0]
        inside = sum(ITEMS[i][8] * n for i, n in stuff.items())
        best = (0.0, [], False)
        if fall:
            best = ((shell[8] + KEEP * inside) / fall, [], True)
            worth, secs = shell[8] + KEEP * inside, fall
        else:
            worth, secs = 0.0, TRAVEL * self.walk * 0.95 ** lv[3]
        take = []
        for _, i, n, dt, pay in jobs:
            worth += ITEMS[i][8] * n * (pay - (KEEP if fall else 0.0))
            secs += n * dt
            take.append(i)
            if worth / secs > best[0]:
                best = (worth / secs, list(take), bool(fall))
        mult = CHAIN * (1 + 0.08 * lv[5]) * (1 + 0.04 * lv[4]) * (1 + 0.07 * lv[6])
        return best[0] * mult, best[1], best[2]

    def options(self):
        """One lot of each distinct state in the open districts."""
        seen = {}
        for lot in self.lots:
            if lot[0][5] <= self.district:
                seen.setdefault((lot[0][0], tuple(sorted(lot[1].items()))), lot)
        return list(seen.values())

    def income(self, lv=None, tools=None):
        lv, tools = lv or self.lv, tools or self.tools
        return max((self.plan(o, lv, tools)[0] for o in self.open), default=0.0)

    def buy(self, what):
        self.log.append((self.t, what))
        self.gaps.append((self.t - self.last_buy, self.t))
        self.last_buy = self.t
        self.t += SHOP

    def shop(self):
        self.open = self.options()
        while True:
            now = self.income()
            choices = []
            for i, u in enumerate(UPGRADES):
                if self.lv[i] < u[3]:
                    lv = list(self.lv)
                    lv[i] += 1
                    choices.append((self.price(i), self.income(lv) - now, "up", i))
            nxt = [k for k in range(len(TOOLS)) if k not in self.tools and TOOLS[k][7] <= self.district
                   and (self.guns or not TOOLS[k][9])]
            for k in nxt[:2]:
                choices.append((TOOLS[k][1], max(self.income(None, self.tools + [k]) - now, now * 0.25), "tool", k))
            for k in self.tools[1:]:
                if self.tuned[k] < len(TUNE_PRICES):
                    cost = TOOLS[k][1] * TUNE_PRICES[self.tuned[k]]
                    self.tuned[k] += 1
                    gain = self.income() - now
                    self.tuned[k] -= 1
                    if gain > 0:
                        choices.append((cost, gain, "tune", k))
            d = self.district + 1
            if d < 6 and self.gone[self.district] >= CLEARANCE * self.total[self.district]:
                # A district that is all the way down opens the next one free.
                free = not any(o[0][5] == self.district for o in self.lots)
                choices.append((0 if free else PERMITS[d], now * 2.0 + 1, "permit", d))
            if not choices:
                self.goal = float("inf")
                return
            # Shortest payback, counting the wait to afford it.
            cost, _, what, i = min(choices, key=lambda c: c[0] / max(c[1], now * 0.004, 1e-9)
                                   + max(0, c[0] - self.money) / max(now, 1e-9))
            if cost > self.money:
                self.goal = cost
                return
            self.money -= cost
            if what == "up":
                self.lv[i] += 1
                self.buy("%s %d" % (UPGRADES[i][0], self.lv[i]))
            elif what == "tune":
                self.tuned[i] += 1
                self.buy("Tune-up %s %d" % (TOOLS[i][0], self.tuned[i]))
            elif what == "tool":
                self.tools.append(i)
                self.buy("TOOL " + TOOLS[i][0])
            else:
                self.district = i
                self.buy("DISTRICT " + DISTRICTS[i])
                self.open = self.options()

    def earn(self, r, n, secs, share=1.0):
        crew = 1 + 0.07 * self.lv[6]
        if r[5] <= self.district:
            self.crew_clock += secs / crew
        got = n * self.money_for(r, self.lv) * share
        self.t += secs / crew
        self.money += got
        self.earned += got
        self.gone[r[5]] += r[8] * n

    def mop_up(self):
        """The crew finish off districts two behind you, if you have a crew."""
        while self.lv[6] and self.crew_clock > MOP_UP:
            self.crew_clock -= MOP_UP
            old = [o for o in self.lots if o[0][5] <= self.district - 2 and o is not self.here]
            if not old:
                return
            lot = old[0]
            worth = lot[0][8] + sum(ITEMS[i][8] * n for i, n in lot[1].items())
            got = MOP_UP_PAY * self.money_for((0,) * 8 + (worth,), self.lv)
            self.money += got
            self.earned += got
            self.mopped += 1
            self.gone[lot[0][5]] += worth
            self.lots.remove(lot)

    def play(self, limit=100 * 3600):
        firsts = set()
        yard = 0
        since = 0
        while self.lots and self.t < limit:
            if self.money >= self.goal or since > 25:
                self.shop()
                since = 0
            since += 1
            self.mop_up()
            if self.here not in self.lots:
                self.open = self.options()
                if not self.open:
                    self.shop()
                self.here = max(self.open, key=lambda o: self.plan(o, self.lv, self.tools)[0])
                self.t += TRAVEL * self.walk * 0.95 ** self.lv[3]
            rate, take, fall = self.plan(self.here, self.lv, self.tools)
            if not rate:
                self.here = None
                self.open = self.options()
                if not self.income():
                    # The practice yard: slow money that never runs out.
                    yard += 1
                    self.t += 60
                    self.money += 0.02 * self.goal
                continue
            shell, stuff = self.here
            if take:
                i = take[0]
                r = ITEMS[i]
                dt, pay = self.seconds(r, stuff[i], self.lv, self.tools)
                n = min(stuff[i], max(1, int(8 / dt)))
                stuff[i] -= n
                if not stuff[i]:
                    del stuff[i]
                self.by_hand += n
                self.earn(r, n, n * dt, pay)
            else:
                r = shell
                self.earn(r, 1, self.seconds(r, 1, self.lv, self.tools)[0])
                for i, n in stuff.items():
                    self.buried += n
                    self.earn(ITEMS[i], n, 0, KEEP)
                self.lots.remove(self.here)
                self.here = None
            if r[0] not in firsts:
                firsts.add(r[0])
                self.log.append((self.t, "first " + r[0]))
        self.yard = yard
        return not self.lots


def clock(t):
    return "%d:%02d" % (t // 3600, t % 3600 // 60)


def short(n):
    for div, s in ((1e9, "B"), (1e6, "M"), (1e3, "k")):
        if n >= div:
            v = n / div
            return ("%.3g" % v) + s
    return "%d" % n


def checks(assets):
    ok = True
    everything = ITEMS + BUILDINGS
    values = [r[8] for r in everything]
    if len(set(values)) != len(values):
        ok = False
        print("FAIL  two things share a value:", sorted(v for v in set(values) if values.count(v) > 1))
    pairs = [(r[4], r[6], r[7]) for r in everything]
    if len(set(pairs)) != len(pairs):
        ok = False
        print("FAIL  two things share class, Strength and integrity")
    for r in everything:
        best = max((1 + 40 + t[3] for t in TOOLS if r[4] in t[2] and t[7] <= r[5] and not t[9]), default=0)
        if best < r[6]:
            ok = False
            print("FAIL  %s can't be broken with what its district sells" % r[0])
        if assets and r[1] != MADE:
            p = os.path.join(assets, "kenney-assets/3D assets", r[1], "Models")
            files = [os.path.join(p, f, r[2] + ".glb") for f in ("GLB format", "GLTF format")]
            if r[1] in QUATERNIUS:
                files = [os.path.join(assets, "quaternius-assets", QUATERNIUS[r[1]] % r[2])]
            if not any(os.path.exists(f) for f in files):
                ok = False
                print("FAIL  no model for %s: %s/%s" % (r[0], r[1], r[2]))
    print("%s  %d kinds of thing, %s of them in the city, worth $%s" % (
        "ok  " if ok else "FAIL", len(everything), format(sum(r[9] for r in everything), ","),
        short(sum(r[8] * r[9] for r in everything))))
    return ok


def tables():
    for d, name in enumerate(DISTRICTS):
        print("\n**%s**\n\n| Thing | Model | Material | Needs | Strength | Integrity | Value | In the city |" % name)
        print("|---|---|---|---|---|---|---|---|")
        for r in [i for i in ITEMS if i[5] == d] + [b for b in BUILDINGS if b[5] == d]:
            nm = "**%s**" % r[0] if r in BUILDINGS else r[0]
            print("| %s | `%s/%s` | %s | %s | %d | %s | $%s | %s |" % (
                nm, r[1], r[2], r[3].capitalize(), r[4].capitalize(), r[6], format(r[7], ","), format(r[8], ","),
                format(r[9], ",")))
    print()
    for t in TOOLS:
        print("| %s | $%s | %s | +%d | %s | %.2g | %d | %s | %s |" % (
            t[0], format(t[1], ","), ", ".join(sorted(t[2] - {"any"})) or "any", t[3], format(t[4], ","), t[5], t[6],
            ", ".join(t[8]) or "–", DISTRICTS[t[7]]))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--tables", action="store_true")
    ap.add_argument("--assets", help="the folder holding both asset checkouts")
    ap.add_argument("--log", action="store_true", help="every purchase")
    a = ap.parse_args()
    ok = checks(a.assets)
    if a.tables:
        tables()
        return ok
    for label, walk, skill, guns in (("steady", 1.0, 1.0, True), ("quick", 0.7, 1.15, True),
                                     ("slow", 1.8, 0.75, True), ("no guns", 1.0, 1.0, False)):
        b = Bot(walk, skill, guns)
        done = b.play()
        gap = max(b.gaps)
        print("\n%s bot: %s in %s, %s things broken one by one and %s in collapses, $%s earned, "
              "%d minutes in the practice yard, %d buildings finished by the crew, longest gap between purchases %.0f min (at %s), last purchase %s" % (
                  label, "city down" if done else "NOT FINISHED", clock(b.t), format(b.by_hand, ","),
                  format(b.buried, ","), short(b.earned), b.yard, b.mopped, gap[0] / 60, clock(gap[1]), clock(b.last_buy)))
        ok = ok and done
        if label == "steady" or a.log:
            for t, what in b.log:
                if a.log or what.split()[0] in ("TOOL", "DISTRICT") or what[6:] in [x[0] for x in BUILDINGS] \
                        or what in ("first Room wall", "first Family car"):
                    print("  %6s  %s" % (clock(t), what))
            print("  levels:", ", ".join("%s %d/%d" % (u[0], b.lv[i], u[3]) for i, u in enumerate(UPGRADES)))
            for m in (5, 10, 30, 60, 120, 240, 480):
                print("  purchases by minute %d: %d" % (m, sum(1 for x in b.log if x[0] <= m * 60 and not
                      x[1].startswith("first"))))
    return ok


if __name__ == "__main__":
    sys.exit(0 if main() else 1)
