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
	return roundf(tool.price * float(Catalog.data().tune_prices[tune_ups]))


## To the nearest cent.
static func cents(v: float) -> float:
	return roundf(v * 100.0) / 100.0


## "$1,234", "$12.3K", "$4.56M", rounded down, so it never says you have more
## than you do.
static func money(v: float) -> String:
	return _short(v, false)


## The same rounded up, for prices: if what you have reads as enough, it is.
static func price(v: float) -> String:
	return _short(v, true)


static func _short(v: float, up: bool) -> String:
	v = maxf(0.0, v) if is_finite(v) else 0.0
	v = ceilf(v) if up else floorf(v)
	if v < 100_000.0:
		var s := str(int(v))
		return "$" + (s.left(-3) + "," + s.right(3) if s.length() > 3 else s)
	const UNITS := [[1e12, "T"], [1e9, "B"], [1e6, "M"], [1e3, "K"]]
	for i in UNITS.size():
		var unit: float = UNITS[i][0]
		if v < unit:
			continue
		var places := 0 if v >= unit * 100.0 else 1 if v >= unit * 10.0 else 2
		var step := unit / pow(10, places)    # Whole, so the division is exact enough to round.
		var n := (ceilf(v / step) if up else floorf(v / step)) * step
		if i > 0 and n >= UNITS[i - 1][0]:
			return _short(n, up)
		return "$%.*f%s" % [places, n / unit, UNITS[i][1]]
	return "$0"
