class_name Progress
extends RefCounted
## You: money, upgrades, tools and what you've done so far.

signal changed

const TUNE_UPS := 4

var money := 0.0
var earned := 0.0
var played := 0.0          ## Seconds of play.
var levels := {}           ## Upgrade id: level.
var tools := {"bare_hands": 0}   ## Tool id: tune-ups fitted.
var held := "bare_hands"
var district := 0
var broken := {}           ## Thing id: how many you've broken by hand.
var best_chain := 1.0
var notes := {}            ## Hints and lines already shown.


func level(id: String) -> int:
	return int(levels.get(id, 0))


func tool() -> Dictionary:
	return Catalog.tool(held)


func strength() -> int:
	return Rules.strength(level("strength"), tool())


func damage_to(thing: Dictionary, with := "") -> float:
	var id := with if with != "" else held
	return Rules.damage(Catalog.tool(id), thing, level("strength"), int(tools.get(id, 0)))


func blocked_by(thing: Dictionary) -> String:
	return Rules.blocked_by(tool(), thing, level("strength"))


## The first tool you own that could break it now, or "".
func owned_tool_for(thing: Dictionary) -> String:
	for t: Dictionary in Catalog.tools():
		if tools.has(t.id) and Rules.blocked_by(t, thing, level("strength")) == "":
			return t.id
	return ""


func pay(value: float, chain := 1.0, clean := false, shot := false) -> float:
	var got := Rules.payout(value, chain, level("salvage_rate"), clean, shot) * Rules.crew_bonus(level("crew"))
	money += got
	earned += got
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
	return not tools.has(id) and int(Catalog.tool(id).district) <= district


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
	if tools.has(id) and held != id:
		held = id
		changed.emit()


## The tools you own, in the order they're sold.
func rack() -> Array[String]:
	var out: Array[String] = []
	for t: Dictionary in Catalog.tools():
		if tools.has(t.id):
			out.append(t.id)
	return out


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
		"district": district, "broken": broken, "best_chain": best_chain, "notes": notes}


func from_dict(d: Dictionary) -> void:
	for k: String in to_dict():
		if d.has(k):
			set(k, d[k])
	district = int(district)
	if not tools.has("bare_hands"):
		tools["bare_hands"] = 0
	if not tools.has(held):
		held = "bare_hands"
	changed.emit()


func _spend(price: float) -> bool:
	if money + 0.001 < price:
		return false
	money = maxf(0.0, money - price)
	return true
