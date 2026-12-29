class_name Progress
extends RefCounted
## You: money, upgrades, tools and what you've done so far.

signal changed

const TUNE_UPS := 4
## Far more than the whole city pays, and still exact to the cent.
const MOST := 1e13

var money := 0.0
var earned := 0.0
var played := 0.0          ## Seconds of play.
var levels := {}           ## Upgrade id: level.
var tools := {"bare_hands": 0}   ## Tool id: tune-ups fitted.
var held := "bare_hands"
var district := 0          ## The furthest one you have the permit for.
var place := 0             ## The one you're working in.
var broken := {}           ## Thing id: how many you've broken by hand.
var best_chain := 1.0
var notes := {}            ## Hints and lines already shown.
var guns := true           ## Whether guns are in the game: see allow_guns.


func level(id: String) -> int:
	return int(levels.get(id, 0))


func tool() -> Dictionary:
	return Catalog.tool(held)


func strength() -> int:
	return Rules.strength(level("strength"), tool())


func damage_to(thing: Dictionary, with := "", wind := 0.0) -> float:
	var id := with if with != "" else held
	return Rules.damage(Catalog.tool(id), thing, level("strength"), int(tools.get(id, 0)), wind)


func blocked_by(thing: Dictionary, wind := 0.0) -> String:
	return Rules.blocked_by(tool(), thing, level("strength"), wind)


func can_lift(thing: Dictionary) -> bool:
	return Rules.can_lift(tool(), thing, level("strength"))


func throw_damage(thrown: Dictionary, thing: Dictionary, with := "") -> float:
	var id := with if with != "" else held
	return Rules.throw_damage(Catalog.tool(id), thrown, thing, level("strength"), int(tools.get(id, 0)))


## The first tool you own that could break it now, or "".
func owned_tool_for(thing: Dictionary) -> String:
	for t: Dictionary in Catalog.tools():
		if tools.has(t.id) and usable(t) and Rules.blocked_by(t, thing, level("strength")) == "":
			return t.id
	return ""


## What breaking something of this value pays you.
func worth(value: float, chain := 1.0, clean := false, shot := false) -> float:
	return Rules.cents(Rules.payout(value, chain, level("salvage_rate"), clean, shot) * Rules.crew_bonus(level("crew")))


func pay(value: float, chain := 1.0, clean := false, shot := false) -> float:
	var got := worth(value, chain, clean, shot)
	# Rounded every time, so odd fractions of a cent never pile up.
	money = minf(Rules.cents(money + got), MOST)
	earned = minf(Rules.cents(earned + got), MOST)
	changed.emit()
	return got


func upgrade_price(id: String) -> float:
	return Rules.upgrade_price(Catalog.upgrade(id), level(id))


func maxed(id: String) -> bool:
	return level(id) >= int(Catalog.upgrade(id).levels)


func buy_upgrade(id: String) -> bool:
	if maxed(id) or not _spend(upgrade_price(id)):
		return false
	levels[id] = level(id) + 1
	changed.emit()
	return true


func on_sale(id: String) -> bool:
	return not tools.has(id) and id not in Catalog.NOT_YET and usable(Catalog.tool(id)) and int(Catalog.tool(id).district) <= district


## Guns can be turned off in the settings, and then they're not in the game.
func usable(t: Dictionary) -> bool:
	return guns or not t.gun


func allow_guns(on: bool) -> void:
	guns = on
	if not usable(tool()):
		held = "bare_hands"
	changed.emit()


func buy_permit(d: int) -> bool:
	if d != district + 1 or not _spend(float(Catalog.district(d).permit)):
		return false
	district = d
	changed.emit()
	return true


func buy_tool(id: String) -> bool:
	if not on_sale(id) or not _spend(Catalog.tool(id).price):
		return false
	tools[id] = 0
	held = id
	changed.emit()
	return true


func can_tune(id: String) -> bool:
	return id != "bare_hands" and tools.has(id) and int(tools[id]) < TUNE_UPS


func buy_tune_up(id: String) -> bool:
	if not can_tune(id) or not _spend(Rules.tune_price(Catalog.tool(id), int(tools[id]))):
		return false
	tools[id] = int(tools[id]) + 1
	changed.emit()
	return true


func hold(id: String) -> void:
	if tools.has(id) and held != id and usable(Catalog.tool(id)):
		held = id
		changed.emit()


## The tools you own, in the order they're sold.
func rack() -> Array[String]:
	var out: Array[String] = []
	for t: Dictionary in Catalog.tools():
		if tools.has(t.id) and usable(t):
			out.append(t.id)
	return out


func count_broken(id: String) -> void:
	broken[id] = int(broken.get(id, 0)) + 1


## Counts something you've done, for hints that stop after a few times.
func tally(id: String) -> void:
	notes[id] = int(notes.get(id, 0)) + 1


## True the first time it's asked about `id`, for lines that show once.
func first_time(id: String) -> bool:
	if notes.has(id):
		return false
	notes[id] = true
	return true


func to_dict() -> Dictionary:
	return {"money": money, "earned": earned, "played": played, "levels": levels, "tools": tools, "held": held,
		"district": district, "place": place, "broken": broken, "best_chain": best_chain, "notes": notes}


## Takes only what makes sense: known things, and numbers in their range.
func from_dict(d: Dictionary) -> void:
	money = Rules.cents(SaveCodec.number(d, "money", 0.0, 0.0, MOST))
	earned = Rules.cents(SaveCodec.number(d, "earned", 0.0, 0.0, MOST))
	played = SaveCodec.number(d, "played", 0.0, 0.0, 1e12)
	best_chain = SaveCodec.number(d, "best_chain", 1.0, 1.0, Rules.CHAIN_MAX)
	levels = {}
	var had := SaveCodec.dictionary(d, "levels")
	for u: Dictionary in Catalog.upgrades():
		var n := int(SaveCodec.number(had, u.id, 0, 0, int(u.levels)))
		if n > 0:
			levels[u.id] = n
	tools = {"bare_hands": 0}
	had = SaveCodec.dictionary(d, "tools")
	for t: Dictionary in Catalog.tools():
		if had.has(t.id) and t.id != "bare_hands":
			tools[t.id] = int(SaveCodec.number(had, t.id, 0, 0, TUNE_UPS))
	held = str(d.get("held", ""))
	if not tools.has(held):
		held = "bare_hands"
	broken = {}
	had = SaveCodec.dictionary(d, "broken")
	for id: String in had:
		if not Catalog.thing(id).is_empty():
			broken[id] = int(SaveCodec.number(had, id, 0, 0, 1e9))
	notes = {}
	had = SaveCodec.dictionary(d, "notes")
	for id: String in had:
		notes[id] = true if had[id] is bool else int(SaveCodec.number(had, id, 0, 0, 1e9))
	district = int(SaveCodec.number(d, "district", 0, 0, Catalog.BUILT - 1))
	place = int(SaveCodec.number(d, "place", 0, 0, district))
	changed.emit()


func _spend(price: float) -> bool:
	if not is_finite(price) or price < 0.0 or money < price:
		return false
	money = Rules.cents(money - price)
	return true
