class_name Rules
extends RefCounted
## The one formula every hit goes through, from a mug to a tower. Plain
## functions of plain numbers, checked against the balance script's answers in
## data/rules_cases.json.

const CHAIN_STEP := 0.05
const CHAIN_MAX := 2.0
## Seconds you have to break the next thing before the chain starts over.
const CHAIN_TIME := 3.0
const CLEAN_PAY := 5.0


static func strength(level: int, tool: Dictionary) -> int:
	return 1 + level + int(tool.force)


## What stops this tool breaking this thing: "" for nothing, "class" for the
## wrong kind of tool, "strength" for not enough muscle.
static func blocked_by(tool: Dictionary, thing: Dictionary, level: int) -> String:
	if not tool.classes.has(thing["class"]):
		return "class"
	return "strength" if strength(level, tool) < int(thing.strength) else ""


static func damage(tool: Dictionary, thing: Dictionary, level: int, tune_ups := 0) -> float:
	if blocked_by(tool, thing, level) != "":
		return 0.0
	var over := minf(1.0 + 0.05 * (strength(level, tool) - int(thing.strength)), 2.0)
	var good: float = Catalog.data().good_at if tool.good_at.has(thing.material) else 1.0
	return tool.damage * pow(Catalog.data().tune, tune_ups) * pow(1.09, level) * over * good


static func payout(value: float, chain: float, salvage_level: int, clean := false, shot := false) -> float:
	return value * chain * (1.0 + 0.08 * salvage_level) * (CLEAN_PAY if clean else 1.0) \
			* (float(Catalog.data().gun_pay) if shot else 1.0)


static func swings_per_second(tool: Dictionary, speed_level: int) -> float:
	return tool.speed * (1.0 + 0.04 * speed_level)


static func hits(tool: Dictionary, follow_level: int) -> int:
	return int(tool.hits) + follow_level


static func clean_chance(eye_level: int) -> float:
	return 0.01 * eye_level


static func crew_bonus(crew_level: int) -> float:
	return 1.0 + 0.07 * crew_level


## How much faster you get about: each level takes 5% off the time.
static func pace(footwork_level: int) -> float:
	return pow(0.95, -footwork_level)


static func upgrade_price(upgrade: Dictionary, level: int) -> float:
	return roundf(upgrade.price * pow(upgrade.growth, level))


static func tune_price(tool: Dictionary, tune_ups: int) -> float:
	return roundf(tool.price * float(Catalog.data().tune_prices[tune_ups]))


## "$1,234", "$12.3K", "$4.56M".
static func money(v: float) -> String:
	if v < 100_000.0:
		var s := str(int(floorf(v)))
		return "$" + (s.left(-3) + "," + s.right(3) if s.length() > 3 else s)
	for unit: Array in [[1e9, "B"], [1e6, "M"], [1e3, "K"]]:
		if v >= unit[0]:
			var n: float = v / unit[0]
			return "$" + ("%.0f" % n if n >= 100.0 else "%.1f" % n if n >= 10.0 else "%.2f" % n) + str(unit[1])
	return "$0"
