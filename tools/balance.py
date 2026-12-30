#!/usr/bin/env python3
"""Level Best's numbers (idea 56): the item catalogue, tools and upgrades, and a
bot that plays the whole city with them, so the pacing in the spec is measured
rather than guessed. Standard library only.

    python3 tools/balance.py            # pacing and checks: what's built, then the whole plan
    python3 tools/balance.py --built    # only what can be played so far, and the cities after it
    python3 tools/balance.py --tables   # the spec's tables
    python3 tools/balance.py --assets ..

--assets takes the folder that holds the kenney-assets and quaternius-assets
checkouts, and checks that every model the catalogue names exists.
The bot is a stand-in for a player, not a model of one: its walking times,
chain bonus and shopping habits are guesses until a play test replaces them.
"""
import argparse
import multiprocessing
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from firm import MACHINES, PLANS, ROW, Firm  # noqa: E402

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
# How much of the plan the game has so far, and the tools it can't use yet.
# Catalog.BUILT and NOT_YET say the same, and a test compares them.
BUILT = 6
NOT_YET = []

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

# Every tool but bare hands takes tune-ups at the depot's bench: the share
# of the tool's price each costs, and what each does to its damage.
TUNE_PRICES = [0.15, 0.30, 0.55, 0.90, 1.40]   # the fifth takes a perk
TUNE = 1.18

# An upgrade costs price * growth ** level, and what it gives only adds up, so
# every one of them slows down by itself. What keeps them worth buying is the
# mark: each time a level reaches a multiple of `every`, something multiplies.
# Inside one district income is level, so prices that multiply come further and
# further apart. The Depot is there for that: dear to start, slow to rise.
# name, first price, price growth, levels, what a level does, (every, what, by, in words), district it starts in,
# and the plan that brings it, if one does
UPGRADES = [
    ("Strength", 10, 1.58, 40, "+1 Strength and +9% damage", (10, "damage", 0.20, "20% more damage"), 0),
    ("Swing speed", 12, 1.55, 40, "+2% swings a second", (10, "speed", 0.08, "8% more swings"), 0),
    ("Follow-through", 500, 6.70, 8, "+1 thing hit by each swing", (4, "damage", 0.15, "15% more damage"), 0),
    ("Footwork", 14, 1.92, 24, "-2.5% time between targets", (8, "pace", 0.08, "8% quicker on your feet"), 0),
    ("Good eye", 68, 1.66, 30, "+0.5% chance of a clean break, which pays 5x", (10, "clean_pay", 1, "a clean break pays 1x more"), 0),
    ("Salvage rate", 35, 1.93, 28, "+8% money for everything", (7, "pay", 0.12, "12% more money"), 0),
    ("Crew", 6_000, 6.60, 8, "one more worker, each adding 7% of your own rate", (4, "pay", 0.10, "10% more money"), 1),
    ("Depot", 25_000, 1.15, 120, "+2% money for everything", (10, "pay", 0.08, "8% more money"), 1),
    ("Aftershock", 3_000, 2.30, 10, "+3% chance that a thing you break shakes the next one loose", (5, "damage", 0.15, "15% more damage"), 0, "Loose joints"),
    ("Foremen", 9_000, 1.75, 40, "+4% speed for every machine", (5, "plant", 0.20, "20% faster machines"), 0, "Site office"),
    ("Dominoes", 130_000, 4.20, 8, "+4% chance that a falling building takes next door with it", (4, "domino", 0.04, "4% more on top"), 1, "Party walls"),
]
# What a level of those does, for the ones that are boosts themselves.
LEVEL_GIVES = {"Aftershock": {"aftershock": 0.03}, "Foremen": {"plant": 0.04}, "Dominoes": {"domino": 0.04}}
UP = {u[0]: i for i, u in enumerate(UPGRADES)}

# --- What lasts from city to city ---------------------------------------------

# What a boost starts from. The ones at 1.0 are multipliers: what each source
# gives is added up within the source, and the sources multiply. The rest add.
BOOSTS = {"pay": 1.0, "damage": 1.0, "speed": 1.0, "pace": 1.0, "price": 1.0, "job_wait": 1.0, "supports": 1.0,
          "plant": 1.0, "machine_price": 1.0, "plan_price": 1.0, "heavy": 1.0, "throw": 1.0, "reach": 1.0, "bag": 1.0, "reload": 1.0,
          "strength": 0, "crew": 0, "clean_pay": 5, "chain_max": 2.0, "chain_time": 3.0, "surge_time": 20.0,
          "keep": 0.25, "clearance": 0.50, "tune_ups": 4, "start_tools": 0,
          "hits": 0, "clean": 0, "aftershock": 0, "domino": 0, "fall_time": 6.0, "tidy": 0.25, "haul": 0.50, "night": 0, "job_bonus": 0.5}

# Awards last for good, and each gives a little for ever.
# name, what's counted, how many, what it gives, in words
AWARDS = [
    ("First crumbs", "things", 25, {"pay": 0.02}, "Break 25 things"),
    ("Getting into it", "things", 250, {"damage": 0.03}, "Break 250 things"),
    ("Thousand up", "things", 1_000, {"pay": 0.04}, "Break 1,000 things"),
    ("Nothing left on the shelf", "things", 5_000, {"damage": 0.06}, "Break 5,000 things"),
    ("Dust to dust", "things", 25_000, {"pay": 0.08}, "Break 25,000 things"),
    ("One down", "buildings", 1, {"damage": 0.03}, "Bring down a building"),
    ("Row of ten", "buildings", 10, {"pay": 0.03}, "Bring down 10 buildings"),
    ("Clear view", "buildings", 50, {"pace": 0.04}, "Bring down 50 buildings"),
    ("Skyline", "buildings", 120, {"pay": 0.05}, "Bring down 120 buildings"),
    ("Five hundred", "buildings", 500, {"damage": 0.10}, "Bring down 500 buildings"),
    ("Clean hands", "clean", 10, {"pay": 0.02}, "Make 10 clean breaks"),
    ("Surgeon", "clean", 250, {"clean_pay": 1}, "Make 250 clean breaks"),
    ("Don't stop", "full_chains", 1, {"speed": 0.02}, "Get a chain as long as it goes"),
    ("Never stopped", "full_chains", 50, {"speed": 0.04}, "Get 50 chains as long as they go"),
    ("On a roll", "surges", 1, {"pay": 0.02}, "Have a surge"),
    ("Rolling", "surges", 40, {"surge_time": 3.0}, "Have 40 surges"),
    ("On call", "jobs", 1, {"pay": 0.02}, "Finish a rush job for Dot"),
    ("Dot's favourite", "jobs", 25, {"pay": 0.05}, "Finish 25 rush jobs"),
    ("Good arm", "threw", 25, {"damage": 0.03}, "Throw 25 things"),
    ("Toolbox", "tools", 4, {"damage": 0.03}, "Own four tools at once"),
    ("One of each", "kinds", 30, {"pay": 0.04}, "Break 30 different kinds of thing"),
    ("Maple Court", "districts", 1, {"pay": 0.04}, "Bring down all of a district"),
    ("Six figures", "earned", 100_000, {"pay": 0.02}, "Earn $100,000 in all"),
    ("Eight figures", "earned", 10_000_000, {"pay": 0.04}, "Earn $10 million in all"),
    ("Second city", "cities", 1, {"damage": 0.05}, "Sign for another city"),
    ("Five cities", "cities", 5, {"pay": 0.10}, "Sign for five more cities"),
    ("Hands off", "wrecked", 10, {"plant": 0.05}, "10 buildings down by machine"),
    ("Runs itself", "wrecked", 150, {"plant": 0.10}, "150 buildings down by machine"),
    ("Big operator", "wrecked", 1_000, {"plant": 0.15}, "1,000 buildings down by machine"),
    ("Works on paper", "plans", 10, {"pay": 0.03}, "Buy 10 plans in one city"),
    ("Drawn up in full", "plans", 33, {"pay": 0.08}, "Buy every plan in one city"),
    ("Next door too", "dominoes", 1, {"damage": 0.03}, "A building taken by next door"),
    ("Down the street", "dominoes", 25, {"plant": 0.10}, "25 buildings taken by next door"),
]

# When most of a city is down you can sign for the next. You leave your money,
# upgrades and tools, and take your name: reputation, spent on these for good.
# Costs `cost` points, and `step` more for each level.
# Each comes after the one it needs.
# name, branch, cost, step, levels, needs, what a level gives, in words
PERKS = [
    ("Own gloves", "Hands", 1, 1, 3, None, {"start_tools": 1}, "Start a city with gloves, then an axe, then a pickaxe"),
    ("Old muscle", "Hands", 2, 1, 4, "Own gloves", {"strength": 2}, "+2 Strength that you never paid for"),
    ("Rhythm", "Hands", 2, 2, 3, "Own gloves", {"chain_time": 0.5, "chain_max": 0.25}, "The chain waits half a second longer and goes up to 0.25 higher"),
    ("Read the walls", "Hands", 2, 1, 4, "Own gloves", {"supports": -0.10}, "Buildings fall with 10% fewer of their walls gone"),
    ("Fifth tune-up", "Hands", 6, 0, 1, "Old muscle", {"tune_ups": 1}, "Every tool takes one more tune-up"),
    ("Good name", "Trade", 1, 1, 5, None, {"pay": 0.12}, "+12% money for everything"),
    ("Trade prices", "Trade", 2, 1, 4, "Good name", {"price": -0.06}, "Upgrades, tools and tune-ups cost 6% less"),
    ("Friends at the council", "Trade", 3, 2, 2, "Good name", {"clearance": -0.10}, "The next permit opens when 10% less is down"),
    ("Salvage yard", "Trade", 3, 2, 3, "Trade prices", {"keep": 0.10}, "Things buried in a collapse pay 10% more of their worth"),
    ("Old hands", "Firm", 1, 1, 3, None, {"crew": 1}, "One more worker, from the first day"),
    ("Knows the way", "Firm", 2, 1, 4, "Old hands", {"pace": 0.08}, "8% quicker on your feet"),
    ("Second wind", "Firm", 2, 1, 3, "Old hands", {"surge_time": 5.0}, "Surges last 5 seconds longer"),
    ("Dot's diary", "Firm", 2, 2, 2, "Old hands", {"job_wait": -0.20}, "Rush jobs come 20% sooner"),
    ("Seasoned", "Firm", 3, 1, 9_999, "Second wind", {"pay": 0.10, "damage": 0.10, "plant": 0.10}, "+10% money, damage and machine speed, as often as you like"),
    ("Plant on call", "Firm", 2, 1, 5, "Old hands", {"plant": 0.30}, "Every machine is 30% faster"),
    ("Drawings on file", "Trade", 2, 1, 4, "Good name", {"plan_price": -0.15}, "Plans cost 15% less"),
]
START_TOOLS = ["Work gloves", "Axe", "Pickaxe"]
# Every city pays and charges CITY_MONEY times the one before, and is tougher by
# the same amount each time (not the same share). Points grow by the same amount
# too, so the levels of Seasoned they buy keep up with the toughness for ever.
CITY_MONEY = 5.0
CITY_TOUGH = 0.15
CITY_MONEY_MOST = 1e60
# Points for a whole district, and how much more in each later city. A part of a
# district pays its share to the power of POINTS_BEND: a little less than its
# share, so you can leave early, but finishing the job pays better by the hour.
POINTS = 6
POINTS_MORE = 0.25
POINTS_BEND = 1.2

# A surge: break this many things with the chain full and everything pays and
# moves faster for a while (surge_time above). It can't fill during one.
SURGE = {"breaks": 25, "pay": 1.0, "speed": 0.30, "pace": 0.15}
# A rush job from Dot: so many of a thing against the clock. It pays job_bonus of
# whatever you earned on it again, and starts a surge `surge` times as long.
JOBS = {"wait": 240.0, "awake": 45.0, "from": 60, "surge": 1.5,
        "kinds": [{"id": "things", "count": 15, "seconds": 60}, {"id": "material", "count": 8, "seconds": 75},
                  {"id": "building", "count": 1, "seconds": 180}]}


def points(done, city):
    """Reputation for leaving a city with these shares of its districts down."""
    return int(sum(POINTS * d ** POINTS_BEND for d in done) * (1 + POINTS_MORE * (city - 1)) + 1e-6)


def boosts(levels, awards=(), perks=None, surge=False, plans=()):
    """Every boost there is, from all the places they come from."""
    out = dict(BOOSTS)

    def give(what):
        for k, v in what.items():
            out[k] = out[k] * (1 + v) if BOOSTS[k] == 1.0 else out[k] + v

    for u, n in zip(UPGRADES, levels):
        every, what, by, _ = u[5]
        for _ in range(n // every):
            give({what: by})
        if n and u[0] in LEVEL_GIVES:
            give({k: v * n for k, v in LEVEL_GIVES[u[0]].items()})
    for p in plans:
        give(ROW[p][5])
    for source in ([a[3] for a in AWARDS if a[0] in awards],
                   [{k: v * n for k, v in p[6].items()} for p in PERKS for n in [(perks or {}).get(p[0], 0)] if n]):
        total = {}
        for what in source:
            for k, v in what.items():
                total[k] = total.get(k, 0) + v
        give(total)
    if surge:
        give({k: v for k, v in SURGE.items() if k != "breaks"})
    return out


# What you can do besides swing; the bot does neither. A heavy swing takes `wind`
# times a normal one to draw back, for `damage` times the damage, and drawn all
# the way counts as `strength` more Strength and `hits` more things hit. You can
# pick up what needs `lift` less Strength than your hands have; thrown, it does
# `damage` times what your fist would, plus its own integrity.
HEAVY = {"wind": 1.5, "damage": 2.5, "strength": 2, "hits": 1}
THROW = {"lift": 8, "damage": 4}
CHAIN = 1.25          # the bot's average chain bonus (the cap is 2.0)
SURGES = 1.08         # and what surges and rush jobs add to its money, on average
WALK = 1.8            # seconds between targets with no Footwork
TRAVEL = 20           # seconds between buildings with no Footwork
SHOP = 3              # seconds spent on each purchase
MIN_DT = 0.35         # nobody lines up targets faster than this
KEEP = 0.25           # the share of its worth a thing pays when a collapse takes it
MOP_UP = 150          # seconds the crew take over each building in a district two behind yours
MOP_UP_PAY = 0.50     # what that pays, against doing it yourself
SETUP = [40, 60, 80, 100, 130, 240]  # seconds to plan a collapse, by district


class Career:
    """What the bot takes with it from one city to the next."""

    # What to want first. Seasoned takes what's left, for ever.
    WANTS = ["Good name", "Own gloves", "Old hands", "Old muscle", "Rhythm", "Good name", "Read the walls", "Knows the way", "Old muscle",
             "Read the walls", "Knows the way", "Own gloves", "Trade prices", "Read the walls", "Second wind", "Good name", "Knows the way",
             "Plant on call", "Old hands", "Trade prices", "Read the walls", "Knows the way", "Old muscle", "Plant on call", "Drawings on file", "Fifth tune-up", "Own gloves", "Good name", "Plant on call"]

    def __init__(self):
        self.city, self.points, self.perks, self.awards, self.stats = 1, 0, {}, set(), {}

    def check(self):
        for a in AWARDS:
            if a[0] not in self.awards and self.stats.get(a[1], 0) >= a[2]:
                self.awards.add(a[0])

    def move_on(self, done):
        self.points += points(done, self.city)
        self.city += 1
        self.stats["cities"] = self.city - 1
        self.check()
        rows = {p[0]: p for p in PERKS}
        while True:
            got = {}
            want = "Seasoned"
            for name in self.WANTS:
                got[name] = got.get(name, 0) + 1
                if self.perks.get(name, 0) < got[name]:
                    want = name
                    break
            have = self.perks.get(want, 0)
            cost = rows[want][2] + rows[want][3] * have
            if cost > self.points:
                return
            self.points -= cost
            self.perks[want] = have + 1


class Bot(Firm):
    """Works through the city one building at a time: strips what is worth
    stripping, brings the shell down if it can, and moves on if it can't."""

    def __init__(self, walk=1.0, skill=1.0, guns=True, districts=6, career=None):
        self.career = career or Career()
        self.lv = [0] * len(UPGRADES)
        self.start_firm()
        self.scale = min(CITY_MONEY ** (self.career.city - 1), CITY_MONEY_MOST)
        self.tough = 1 + CITY_TOUGH * (self.career.city - 1)
        self.for_sale = [k for k in range(len(TOOLS)) if TOOLS[k][7] < districts and (guns or not TOOLS[k][9])
                         and (districts > BUILT or TOOLS[k][0] not in NOT_YET)]
        self.known = {}
        self.quick_by, self.quick_now, self.quick_for = {}, {}, None
        self.widest = max(t[6] for t in TOOLS)
        self.tools = [0] + [k for k in range(len(TOOLS)) if TOOLS[k][0] in START_TOOLS[:self.boost(self.lv)["start_tools"]]]
        self.districts = districts
        self.tuned = [0] * len(TOOLS)
        self.money = 0.0
        self.t = 0.0
        self.district = 0
        self.walk, self.skill, self.guns = walk, skill, guns
        self.lots = []        # [shell row, {item index: how many are left}]
        for d in range(districts):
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
        self.broke = 0.0       # the longest spell with nothing at all it could afford
        self.broke_from = None
        self.goal = 0.0
        self.total = [sum(r[8] * r[9] for r in ITEMS + BUILDINGS if r[5] == d) for d in range(6)]
        self.gone = [0.0] * 6
        self.kinds = set()

    def boost(self, lv):
        """boosts() for these levels, worked out once for each set of awards."""
        key = (tuple(lv), len(self.career.awards), len(self.plans), "".join(self.plans[-1:]))
        if key not in self.known:
            self.known[key] = boosts(lv, self.career.awards, self.career.perks, plans=self.plans)
        return self.known[key]

    def cost(self, price):
        return price * self.scale * self.boost(self.lv)["price"]

    def price(self, i):
        return self.cost(UPGRADES[i][1] * UPGRADES[i][2] ** self.lv[i])

    def count(self, what, n=1):
        """Keeps the tallies the awards go by. The bot never throws or takes a job."""
        c = self.career
        c.stats[what] = c.stats.get(what, 0) + n
        c.check()

    def quick(self, r, n, lv, tools, up):
        """seconds(), remembered: most purchases don't change how long most things take."""
        key = (lv[0] + up["strength"], lv[1], lv[2], lv[3], up["damage"], up["speed"], up["pace"], up["supports"], up["hits"], up["aftershock"], tuple(tools), tuple(self.tuned))
        if key != self.quick_for:
            self.quick_for = key
            if len(self.quick_by) > 400:
                self.quick_by.clear()
            self.quick_now = self.quick_by.setdefault(key, {})
        n = min(n, self.widest + lv[2] + int(up["hits"]))    # A swing can't catch more than this.
        what = (r[0], n)
        if what not in self.quick_now:
            self.quick_now[what] = self.seconds(r, n, lv, tools)
        return self.quick_now[what]

    def seconds(self, r, n, lv, tools):
        """(seconds for one of row r, n of them here, and the share of its value
        it pays) with the best tool owned, or None."""
        best = None
        shell = r in BUILDINGS
        up = self.boost(lv)
        muscle = lv[0] + up["strength"]
        for k in tools:
            _, _, classes, force, dmg, speed, area, _, good, gun = TOOLS[k]
            strength = 1 + muscle + force
            if r[4] not in classes or strength < r[6]:
                continue
            over = min(1.0 + 0.05 * (strength - r[6]), 2.0)
            hit = dmg * TUNE ** self.tuned[k] * 1.09 ** muscle * over * (GOOD_AT if r[3] in good else 1)
            hit *= up["damage"] / self.tough
            sps = speed * (1 + 0.02 * lv[1]) * up["speed"] * self.skill
            swings = max(1, -(-r[7] // hit))
            foot = self.foot(lv)
            if shell and gun:
                continue
            if shell:
                # Tools from later districts need less planning for a small one.
                dt = TRAVEL * foot + (SETUP[r[5]] * 0.45 ** max(0, TOOLS[k][7] - r[5]) + swings / sps) * up["supports"]
            else:
                # A wider swing catches neighbours, but rooms aren't solid
                # furniture: count the square root of the extra.
                step = WALK * foot * (GUN_WALK if gun else 1)
                dt = max(MIN_DT, step + swings / sps) / min(area + lv[2] + up["hits"], n) ** 0.5 / (1 + up["aftershock"])
            pay = GUN_PAY if gun else 1.0
            if best is None or pay / dt > best[1] / best[0]:
                best = (dt, pay)
        return best

    def foot(self, lv):
        return self.walk * 0.975 ** lv[3] / self.boost(lv)["pace"]

    def pay(self, lv):
        """What a dollar's worth pays. The crew's share is money, not time."""
        up = self.boost(lv)
        return (self.scale * (1 + (CHAIN - 1) * (up["chain_max"] - 1)) * (1 + (SURGES - 1) * up["surge_time"] / 20) * up["pay"]
                * (1 + 0.08 * lv[5]) * (1 + 0.02 * lv[7]) * (1 + (0.005 * lv[4] + up["clean"]) * (up["clean_pay"] - 1)) * (1 + 0.07 * (lv[6] + up["crew"])))

    def plan(self, lot, lv, tools):
        """(money a second, [item indexes to strip, best first], collapse?)"""
        shell, stuff = lot
        up = self.boost(lv)
        keep = up["keep"]
        jobs = []
        for i, n in stuff.items():
            dt = self.quick(ITEMS[i], n, lv, tools, up)
            if dt:
                dt, pay = dt
                jobs.append((ITEMS[i][8] * pay / dt, i, n, dt, pay))
        jobs.sort(reverse=True)
        fall = self.quick(shell, 1, lv, tools, up)
        fall = fall and fall[0]
        inside = sum(ITEMS[i][8] * n for i, n in stuff.items())
        best = (0.0, [], False)
        if fall:
            best = ((shell[8] + keep * inside) / fall, [], True)
            worth, secs = shell[8] + keep * inside, fall
        else:
            worth, secs = 0.0, TRAVEL * self.foot(lv)
        take = []
        for _, i, n, dt, pay in jobs:
            worth += ITEMS[i][8] * n * (pay - (keep if fall else 0.0))
            secs += n * dt
            take.append(i)
            if worth / secs > best[0]:
                best = (worth / secs, list(take), bool(fall))
        return best[0] * self.pay(lv), best[1], best[2]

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
        if self.gone[self.districts - 1] <= 0.9 * self.total[self.districts - 1]:
            self.gaps.append((self.t - self.last_buy, self.t))
        self.last_buy = self.t
        self.t += SHOP

    def shop(self):
        self.open = self.options()
        while True:
            now = self.income()
            made = self.takings()
            choices = self.firm_choices()
            for i, u in enumerate(UPGRADES):
                if self.lv[i] < u[3] and self.district >= u[6] and (len(u) < 8 or u[7] in self.plans):
                    lv = list(self.lv)
                    lv[i] += 1
                    choices.append((self.price(i), self.income(lv) - now + (self.takings(lv) - made if made else 0.0), "up", i))
            nxt = [k for k in self.for_sale if k not in self.tools and TOOLS[k][7] <= self.district]
            for k in nxt[:2]:
                choices.append((self.cost(TOOLS[k][1]), max(self.income(None, self.tools + [k]) - now, now * 0.25), "tool", k))
            for k in self.tools[1:]:
                if self.tuned[k] < self.boost(self.lv)["tune_ups"]:
                    cost = self.cost(TOOLS[k][1] * TUNE_PRICES[self.tuned[k]])
                    self.tuned[k] += 1
                    gain = self.income() - now
                    self.tuned[k] -= 1
                    if gain > 0:
                        choices.append((cost, gain, "tune", k))
            d = self.district + 1
            if d < self.districts and self.gone[self.district] >= self.boost(self.lv)["clearance"] * self.total[self.district]:
                # A district that is all the way down opens the next one free.
                free = not any(o[0][5] == self.district for o in self.lots)
                choices.append((0 if free else PERMITS[d] * self.scale, now * 2.0 + 1, "permit", d))
            if not choices:
                self.goal = float("inf")
                return
            # A bot saving up isn't stuck. One that can't afford anything is.
            # Nor does it count at the very end, with a tenth of the last street left.
            if min(c[0] for c in choices) <= self.money or self.gone[self.districts - 1] > 0.9 * self.total[self.districts - 1]:
                self.broke_from = None
            else:
                self.broke_from = self.t if self.broke_from is None else self.broke_from
                self.broke = max(self.broke, self.t - self.broke_from)
            # Shortest payback, counting the wait to afford it.
            cost, _, what, i = min(choices, key=lambda c: c[0] / max(c[1], now * 0.004, 1e-9)
                                   + max(0, c[0] - self.money) / max(now + made, 1e-9))
            if cost > self.money:
                self.goal = cost
                return
            self.money -= cost
            if what == "up":
                self.lv[i] += 1
                self.buy("%s %d" % (UPGRADES[i][0], self.lv[i]))
            elif what == "machine":
                self.plant[i] += 1
                self.buy("%s %d" % (MACHINES[i][0], self.plant[i]))
            elif what == "plan":
                self.plans.append(i)
                self.career.stats["plans"] = max(self.career.stats.get("plans", 0), len(self.plans))
                self.buy("PLAN " + i)
            elif what == "tune":
                self.tuned[i] += 1
                self.buy("Tune-up %s %d" % (TOOLS[i][0], self.tuned[i]))
            elif what == "tool":
                self.tools.append(i)
                self.career.stats["tools"] = max(self.career.stats.get("tools", 0), len(self.tools))
                self.buy("TOOL " + TOOLS[i][0])
            else:
                self.district = i
                self.buy("DISTRICT " + DISTRICTS[i])
                self.open = self.options()

    def earn(self, r, n, secs, share=1.0):
        self.crew_clock += secs
        got = n * r[8] * self.pay(self.lv) * share
        self.t += secs
        self.money += got
        self.earned += got
        self.gone[r[5]] += r[8] * n
        if share == 1.0 or secs:
            self.kinds.add(r[0])
            self.career.stats["kinds"] = max(self.career.stats.get("kinds", 0), len(self.kinds))
            self.count("clean", n * 0.005 * self.lv[4])
            self.count("buildings" if r in BUILDINGS else "things", n)
        if self.gone[r[5]] >= 0.999 * self.total[r[5]]:
            self.count("districts", 1)
        self.count("earned", got)

    def mop_up(self):
        """The crew finish off districts two behind you, if you have a crew."""
        while self.lv[6] and self.crew_clock > MOP_UP:
            self.crew_clock -= MOP_UP
            old = [o for o in self.lots if o[0][5] <= self.district - 2 and o is not self.here]
            if not old:
                return
            lot = old[0]
            self.mopped += 1
            self.flatten(lot, MOP_UP_PAY)

    def lot_worth(self, lot):
        return lot[0][8] + sum(ITEMS[i][8] * n for i, n in lot[1].items())

    def chainless(self):
        """What pay() counts for the chain, which nobody but you keeps up."""
        return 1 + (CHAIN - 1) * (self.boost(self.lv)["chain_max"] - 1)

    def flatten(self, lot, share, inside=None):
        """A building that went without the bot: `share` of its worth, and of what's inside."""
        worth = self.lot_worth(lot)
        got = (lot[0][8] * share + (worth - lot[0][8]) * (share if inside is None else inside)) * self.pay(self.lv) / self.chainless()
        self.money += got
        self.earned += got
        self.count("earned", got)
        self.count("buildings")
        self.gone[lot[0][5]] += worth
        if self.gone[lot[0][5]] >= 0.999 * self.total[lot[0][5]]:
            self.count("districts")
        self.lots.remove(lot)

    def play(self, limit=100 * 3600, until=1.0):
        """Plays until the last district is `until` of the way down, or it's all gone."""
        firsts = set()
        yard = 0
        since = 0
        while self.lots and self.t < limit:
            if until < 1.0 and self.gone[self.districts - 1] >= until * self.total[self.districts - 1]:
                return True
            if self.money >= self.goal or since > 25:
                self.shop()
                since = 0
            since += 1
            self.run_firm()
            self.mop_up()
            if not self.lots:
                break
            if self.here not in self.lots:
                self.open = self.options()
                if not self.open:
                    self.shop()
                self.here = max(self.open, key=lambda o: self.plan(o, self.lv, self.tools)[0])
                self.t += TRAVEL * self.foot(self.lv)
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
                    self.earn(ITEMS[i], n, 0, self.boost(self.lv)["keep"])
                self.lots.remove(self.here)
                self.here = None
                self.domino(r[5])
            if r[0] not in firsts:
                firsts.add(r[0])
                self.log.append((self.t, "first " + r[0]))
        self.yard = yard
        return not self.lots


def clock(t):
    return "%d:%02d" % (t // 3600, t % 3600 // 60)


def short(n):
    if n >= 1e15:
        return "%.2e" % n
    for div, s in ((1e12, "T"), (1e9, "B"), (1e6, "M"), (1e3, "k")):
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


BOTS = {"steady": (1.0, 1.0, True), "quick": (0.7, 1.15, True), "slow": (1.8, 0.75, True), "no guns": (1.0, 1.0, False)}
# A wall is more minutes than this with nothing at all a bot can afford, and a
# lull is more than this between two purchases, saving up or not. Neither counts
# once a tenth of the last district is all that's left.
WALL = 15
LULL = 15
# The whole point of the firm is that it snowballs: each district has to take the
# steady bot less time than the one before, give or take this share.
SNOWBALL = 0.10
# Cities differ a little in where the last few purchases fall, so one may take
# this share longer than the one before.
WOBBLE = 0.02


def one_city(job):
    label, districts = job
    b = Bot(*BOTS[label], districts=districts)
    return label, districts, b.play(), b


def many_cities(job):
    """City after city with what's built: how long each takes."""
    label, until, count = job
    walk, skill, guns = BOTS[label]
    career = Career()
    rows = []
    for _ in range(count):
        b = Bot(walk, skill, guns, BUILT, career)
        done = b.play(until=until)
        shares = [b.gone[d] / b.total[d] for d in range(BUILT)]
        gained = points(shares, career.city)
        rows.append((career.city, done, b.t, b.broke, gained, dict(career.perks), len(career.awards), b.earned))
        career.move_on(shares)
    return label, until, rows


def far_city(city):
    """A city a long way on, reached by finishing every one before it."""
    career = Career()
    for a in AWARDS:
        career.stats[a[1]] = 1e99
    for _ in range(city - 1):
        career.move_on([1.0] * BUILT)
    b = Bot(1.0, 1.0, True, BUILT, career)
    return city, b.play(), b.t, career.perks.get("Seasoned", 0), b.earned


def show(label, districts, done, b, log):
    gap = max(b.gaps)
    print("\n%s bot, %d districts: %s in %s, %s things broken one by one and %s in collapses, $%s earned, "
          "%d minutes in the practice yard, %d buildings finished by the crew, longest gap between purchases %.0f min (at %s), last purchase %s" % (
              label, districts, "city down" if done else "NOT FINISHED", clock(b.t), format(b.by_hand, ","),
              format(b.buried, ","), short(b.earned), b.yard, b.mopped, gap[0] / 60, clock(gap[1]), clock(b.last_buy)))
    if label == "steady" or log:
        for t, what in b.log:
            if log or what.split()[0] in ("TOOL", "DISTRICT") or what[6:] in [x[0] for x in BUILDINGS] \
                    or what in ("first Room wall", "first Family car"):
                print("  %6s  %s" % (clock(t), what))
        print("  levels:", ", ".join("%s %d/%d" % (u[0], b.lv[i], u[3]) for i, u in enumerate(UPGRADES)))
        times = [t for t, what in b.log if not what.startswith("first")]
        print("  purchases in each half hour:", " ".join(str(sum(1 for t in times if i * 1800 <= t < (i + 1) * 1800))
                                                       for i in range(int(b.t // 1800) + 1)))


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
    with multiprocessing.Pool() as pool:
        ones = pool.map_async(one_city, [(b, BUILT) for b in BOTS], 1)
        chains = pool.map_async(many_cities, [("steady", 1.0, 6), ("steady", 0.5, 6), ("slow", 1.0, 3)], 1)
        far = pool.map_async(far_city, [25, 100], 1)
        for label, districts, done, b in ones.get():
            show(label, districts, done, b, a.log)
            print("  longest with nothing it could afford: %.0f min" % (b.broke / 60))
            if not done or b.yard or b.broke > WALL * 60 or max(b.gaps)[0] > LULL * 60:
                ok = False
                print("FAIL  stuck, over %d minutes unable to buy anything, or over %d between purchases" % (WALL, LULL))
            starts = [0.0] + [t for t, what in b.log if what.startswith("DISTRICT")] + [b.t]
            took = [y - x for x, y in zip(starts, starts[1:])]
            print("  minutes in each district: %s; %d buildings brought down by machines, %s" % (
                " ".join("%.0f" % (s / 60) for s in took), b.wrecked, ", ".join("%d %s" % (n, m[0].lower()) for n, m in zip(b.plant, MACHINES))))
            if label == "steady" and any(y > x * (1 + SNOWBALL) for x, y in zip(took, took[1:])):
                ok = False
                print("FAIL  it doesn't speed up as it goes")
        for label, until, rows in chains.get():
            print("\n%s bot, city after city, leaving each at %d%% of the last district:" % (label, until * 100))
            for city, done, t, gap, gained, perks, awards, earned in rows:
                print("  city %d  %5s  %2.0f min at most with nothing to buy  +%d reputation (%.1f an hour)  %d awards  $%s  %s" % (
                    city, clock(t), gap / 60, gained, gained / t * 3600, awards, short(earned), perks))
            if not all(r[1] and r[3] <= WALL * 60 for r in rows):
                ok = False
                print("FAIL  stuck, or over %d minutes unable to buy anything" % WALL)
            if any(y[2] > x[2] * (1 + WOBBLE) for x, y in zip(rows, rows[1:])):
                ok = False
                print("FAIL  a later city takes longer than the one before")
        for city, done, t, seasoned, earned in far.get():
            print("city %d: %s in %s with Seasoned %d, $%s" % (city, "down" if done else "NOT FINISHED", clock(t), seasoned, short(earned)))
            ok = ok and done and t < 1.5 * 3600
    print("\nall good" if ok else "\nFAIL")
    return ok


if __name__ == "__main__":
    sys.exit(0 if main() else 1)
