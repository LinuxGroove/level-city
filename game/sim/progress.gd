class_name Progress
extends RefCounted
## You: money, upgrades, tools and what you've done so far.

signal changed

const TUNE_UPS := 4
## The share of what you break that's left as rubble, the hours away in which
## the crew can sort it, and how many of them it takes to do it all.
const RUBBLE := 0.1
const HOURS := 8.0
const ALL_HANDS := 8.0
## What reputation buys for every city after: what it is and how much it takes.
const PERKS := {
	"gloves": ["Start with work gloves", 3], "chain": ["A second and a half longer to keep a chain", 4],
	"crew": ["Start with a crew of three", 5], "tune": ["A fifth tune-up for every tool", 6],
}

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
var letters := {}          ## Letters.ALL index as text: "read", "pocket" or "done".
var rubble := 0.0          ## What the crew could sort while you're away.
var mopping := 0.0         ## Seconds into the crew's next old building.
var reputation := 0        ## Not spent yet.
var perks := {}            ## Perk id: true.
var kept := 0              ## Keepsakes sent on in cities before this one.
var past := []             ## Totals of the cities before: {"name", "earned", "played"}.
var saved_at := 0.0        ## The clock when it was last saved.
var notes := {}            ## Hints and lines already shown.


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


func pay(value: float, chain := 1.0, clean := false, shot := false) -> float:
	var got := Rules.payout(value, chain, level("salvage_rate"), clean, shot) * Rules.crew_bonus(level("crew"))
	money += got
	earned += got
	rubble += got * RUBBLE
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
static func usable(t: Dictionary) -> bool:
	return not t.gun or LGSettings.get_value("play", "guns", true)


func buy_permit(d: int, price := float(Catalog.district(d).permit)) -> bool:
	if d != district + 1 or not _spend(price):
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


func most_tune_ups() -> int:
	return TUNE_UPS + (1 if perks.has("tune") else 0)


func can_tune(id: String) -> bool:
	return id != "bare_hands" and tools.has(id) and int(tools[id]) < most_tune_ups()


func buy_tune_up(id: String) -> bool:
	if not can_tune(id) or not _spend(Rules.tune_price(Catalog.tool(id), int(tools[id]))):
		return false
	tools[id] = int(tools[id]) + 1
	changed.emit()
	return true


func hold(id: String) -> void:
	if tools.has(id) and held != id:
		held = id
		changed.emit()


## The tools you own, in the order they're sold.
func rack() -> Array[String]:
	var out: Array[String] = []
	for t: Dictionary in Catalog.tools():
		if tools.has(t.id) and usable(t):
			out.append(t.id)
	return out


## A letter's reached a new state.
func mark(k: int, state: String) -> void:
	letters[str(k)] = state
	changed.emit()


func state_of(k: int) -> String:
	return letters.get(str(k), "")


func sent() -> int:
	return letters.keys().filter(func(k: String): return letters[k] == "done" and Letters.keepsake(int(k)) != "").size()


## What the crew have made of the rubble in this many seconds away.
func sort_rubble(seconds: float) -> float:
	if seconds <= 60.0 or level("crew") == 0:
		return 0.0
	var got := rubble * minf(1.0, seconds / 3600.0 / HOURS) * minf(1.0, level("crew") / ALL_HANDS)
	rubble -= got
	money += got
	earned += got
	changed.emit()
	return got


func buy_perk(id: String) -> bool:
	if perks.has(id) or reputation < int(PERKS[id][1]):
		return false
	reputation -= int(PERKS[id][1])
	perks[id] = true
	return true


func count_broken(id: String) -> void:
	broken[id] = int(broken.get(id, 0)) + 1


## True the first time it's asked about `id`, for lines that show once.
func first_time(id: String) -> bool:
	if notes.has(id):
		return false
	notes[id] = true
	return true


func to_dict() -> Dictionary:
	return {"money": money, "earned": earned, "played": played, "levels": levels, "tools": tools, "held": held,
		"district": district, "place": place, "broken": broken, "best_chain": best_chain, "notes": notes,
		"letters": letters, "rubble": rubble, "mopping": mopping, "reputation": reputation, "perks": perks, "kept": kept, "past": past, "saved_at": saved_at}


func from_dict(d: Dictionary) -> void:
	for k: String in to_dict():
		if d.has(k):
			set(k, d[k])
	district = clampi(int(district), 0, Catalog.BUILT - 1)
	place = clampi(int(place), 0, district)
	if not tools.has("bare_hands"):
		tools["bare_hands"] = 0
	if not tools.has(held) or not usable(Catalog.tool(held)):
		held = "bare_hands"
	changed.emit()


func _spend(price: float) -> bool:
	if money + 0.001 < price:
		return false
	money = maxf(0.0, money - price)
	return true
