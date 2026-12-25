class_name Rules
extends RefCounted
## The one formula every hit goes through, from a mug to a tower. Plain
## functions of plain numbers, checked against the balance script's answers in
## data/rules_cases.json.

const CHAIN_STEP := 0.05
const CHAIN_MAX := 2.0
## Seconds you have to break the next thing before the chain starts over.
const CHAIN_TIME := 3.0
const CHAIN_LONGER := 1.5
const CLEAN_PAY := 5.0
## The fifth tune-up, for those who've earned one, as a share of the tool's price.
const FIFTH := 1.4


## `wind` is how far a heavy swing was drawn back, 0 to 1.
static func strength(level: int, tool: Dictionary, wind := 0.0) -> int:
	return 1 + level + int(tool.force) + (int(Catalog.data().heavy.strength) if wind >= 1.0 else 0)


## What stops this tool breaking this thing: "" for nothing, "class" for the
## wrong kind of tool, "strength" for not enough muscle.
static func blocked_by(tool: Dictionary, thing: Dictionary, level: int, wind := 0.0) -> String:
	if not tool.classes.has(thing["class"]):
		return "class"
	return "strength" if strength(level, tool, wind) < int(thing.strength) else ""


static func damage(tool: Dictionary, thing: Dictionary, level: int, tune_ups := 0, wind := 0.0) -> float:
	if blocked_by(tool, thing, level, wind) != "":
		return 0.0
	var over := minf(1.0 + 0.05 * (strength(level, tool, wind) - int(thing.strength)), 2.0)
	var good: float = Catalog.data().good_at if tool.good_at.has(thing.material) else 1.0
	return tool.damage * pow(Catalog.data().tune, tune_ups) * pow(1.09, level) * over * good \
			* (1.0 + (float(Catalog.data().heavy.damage) - 1.0) * wind)


## Whether hands can pick a thing up. Whether it's fixed down is House's business.
static func can_lift(tool: Dictionary, thing: Dictionary, level: int) -> bool:
	return is_hands(tool) and strength(level, tool) >= int(thing.strength) + int(Catalog.data().throw.lift)


static func is_hands(tool: Dictionary) -> bool:
	return tool.classes == ["any"] and not tool.gun


## What `thrown` does to `thing` when it lands on it. A thrown thing is blunt.
static func throw_damage(tool: Dictionary, thrown: Dictionary, thing: Dictionary, level: int, tune_ups := 0) -> float:
	var blunt := tool.duplicate()
	blunt.classes = ["any", "blunt"]
	var d := damage(blunt, thing, level, tune_ups)
	return d * float(Catalog.data().throw.damage) + float(thrown.integrity) if d > 0.0 else 0.0


## Seconds to draw a heavy swing all the way back.
static func wind_time(tool: Dictionary, speed_level: int) -> float:
	return float(Catalog.data().heavy.wind) / swings_per_second(tool, speed_level)


static func payout(value: float, chain: float, salvage_level: int, clean := false, shot := false) -> float:
	return value * chain * (1.0 + 0.08 * salvage_level) * (CLEAN_PAY if clean else 1.0) \
			* (float(Catalog.data().gun_pay) if shot else 1.0)


static func swings_per_second(tool: Dictionary, speed_level: int) -> float:
	return tool.speed * (1.0 + 0.04 * speed_level)


static func hits(tool: Dictionary, follow_level: int, wind := 0.0) -> int:
	return int(tool.hits) + follow_level + (int(Catalog.data().heavy.hits) if wind >= 1.0 else 0)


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
	var shares: Array = Catalog.data().tune_prices
	return roundf(tool.price * (float(shares[tune_ups]) if tune_ups < shares.size() else FIFTH))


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
