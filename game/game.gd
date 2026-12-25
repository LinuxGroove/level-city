extends Node
## The game being played (autoload: Game): the city, your progress, the chain,
## and the save. Scenes tell it what broke; it does the sums.

signal earned(amount: float, what: Dictionary)
signal chain_changed(chain: float)
signal bought(what: String)
signal said(who: String, text: String)
## The crew finished off a building in a district you've moved on from.
signal mopped(lot: Lot)

const SAVE := "user://save.json"
const VERSION := 1
const KEEP := 3
## The crew take this long over each building in a district two behind yours,
## for half of what's left in it.
const MOP_UP := 150.0
const MOP_PAY := 0.5
const DOT := "Dot"
const AUTOSAVE := 20.0
## What a building that falls in its own footprint pays on top.
const TIDY_PAY := 0.25

var city: City
var progress: Progress
var chain := 1.0
var chain_left := 0.0
## Off for tests and tools, so they never touch a real save.
var saving := true
var playing := false
var _since_save := 0.0
## What the crew made from the rubble while the game was shut, till it's been told.
var sorted := 0.0


func _ready() -> void:
	new_game()


func new_game() -> void:
	city = City.new()
	progress = Progress.new()
	chain = 1.0
	chain_left = 0.0


func _process(delta: float) -> void:
	if not playing or get_tree().paused:
		return
	progress.played += delta
	if chain_left > 0.0:
		chain_left -= delta
		if chain_left <= 0.0:
			chain = 1.0
			chain_changed.emit(chain)
	_mop_up(delta)
	_since_save += delta
	if _since_save >= AUTOSAVE:
		save_game()


## You broke a thing in `lot`. Returns {"paid", "clean", "chain"}.
func broke(lot: Lot, thing_index: int, shot := false) -> Dictionary:
	var t := Catalog.thing(lot.get_plan().things[thing_index].id)
	lot.gone[thing_index] = true
	lot.out.erase(thing_index)
	progress.count_broken(t.id)
	if lot.letter >= 0 and Letters.keepsake(lot.letter) == "" and thing_index == lot.letter_on():
		answer(lot)
	var clean := randf() < Rules.clean_chance(progress.level("good_eye"))
	var paid := progress.pay(t.value, chain, clean, shot)
	var at := chain
	bump_chain()
	earned.emit(paid, t)
	return {"paid": paid, "clean": clean, "chain": at}


func bump_chain() -> void:
	chain = minf(chain + Rules.CHAIN_STEP, Rules.CHAIN_MAX)
	chain_left = Rules.CHAIN_TIME + (Rules.CHAIN_LONGER if progress.perks.has("chain") else 0.0)
	progress.best_chain = maxf(progress.best_chain, chain)
	chain_changed.emit(chain)


## A building came down: its own value, and a quarter of what was still inside.
func collapsed(lot: Lot) -> Dictionary:
	var inside := lot.inside_left(true)
	var buried := lot.things_left(true)
	var tidy := Structure.new(lot).tidy()
	var shell := progress.pay(lot.building.value * (1.0 + TIDY_PAY if tidy else 1.0))
	var rest := progress.pay(inside * float(Catalog.data().keep))
	lot.down = true
	if lot.letter >= 0 and progress.state_of(lot.letter) not in ["done", "pocket"]:
		answer(lot)
	progress.count_broken(lot.building.id)
	earned.emit(shell + rest, lot.building)
	save_game()
	return {"shell": shell, "buried_pay": rest, "buried": buried, "stripped": lot.gone.size(), "tidy": tidy}


## The share of a district that has to be down before the next one's permit.
const PERMIT_AT := 0.5


## Whether the next district's permit can be bought yet, money aside.
func permit_open() -> bool:
	return progress.district + 1 < Catalog.BUILT and city.district_done(progress.district) >= PERMIT_AT


func buy_permit() -> bool:
	return permit_open() and progress.buy_permit(progress.district + 1, permit_price())


## Nothing, once every last building in the district before is down.
func permit_price() -> float:
	return 0.0 if city.district_done(progress.district) > 0.9999 else float(Catalog.district(progress.district + 1).permit)


## Somebody's got what they asked for: paid, and a word back.
func answer(lot: Lot) -> void:
	var k := lot.letter
	var keep := Letters.keepsake(k)
	var found := keep != "" and progress.state_of(k) != "pocket"
	progress.mark(k, "done")
	var paid := progress.pay(Letters.pay(k, lot.district()) * pow(City.DEARER, city.number))
	earned.emit(paid, {})
	say(Letters.ALL[k][1], ("The crew found %s in the rubble. " % (keep.left(1).to_lower() + keep.substr(1)) if found else "") + "%s  +%s" % [Letters.ALL[k][3], Rules.money(paid)])


## Keepsakes you've picked up go on the van. Returns how many.
func hand_in() -> int:
	var n := 0
	for lot in city.lots:
		if lot.letter >= 0 and progress.state_of(lot.letter) == "pocket":
			answer(lot)
			n += 1
	return n


func _mop_up(delta: float) -> void:
	if progress.level("crew") == 0 or progress.district < 2:
		return
	progress.mopping += delta
	if progress.mopping < MOP_UP:
		return
	progress.mopping = 0.0
	for lot in city.lots:
		if lot.district() > progress.district - 2:
			return
		var letter := lot.letter >= 0 and progress.state_of(lot.letter) != "done"
		if lot.down or letter or lot.district() == progress.place:
			continue
		var paid := progress.pay(lot.worth_left() * MOP_PAY)
		lot.down = true
		lot.cleared_at = progress.played
		earned.emit(paid, lot.building)
		mopped.emit(lot)
		return


## Everything's down: on to the next city, with what you've learned.
func next_city() -> void:
	var was := progress
	var name := city.name()
	city = City.new(city.number + 1)
	progress = Progress.new()
	progress.past = was.past + [{"name": name, "earned": was.earned, "played": was.played}]
	progress.kept = was.kept + was.sent()
	progress.reputation = was.reputation
	progress.perks = was.perks
	progress.notes = {"opening": true}
	if progress.perks.has("gloves"):
		progress.tools["work_gloves"] = 0
		progress.held = "work_gloves"
	if progress.perks.has("crew"):
		progress.levels["crew"] = 3
	chain = 1.0
	chain_left = 0.0
	save_game()


## A point for every district and every keepsake, once a city.
func earn_reputation() -> int:
	if not progress.first_time("reputation"):
		return 0
	var got: int = Catalog.data().districts.size() + progress.sent()
	progress.reputation += got
	return got


func say(who: String, text: String) -> void:
	said.emit(who, text)


func has_save() -> bool:
	return FileAccess.file_exists(SAVE) or FileAccess.file_exists(SAVE + ".1")


func snapshot() -> Dictionary:
	progress.saved_at = Time.get_unix_time_from_system()
	return {"version": VERSION, "number": city.number, "progress": progress.to_dict(), "city": city.to_dict()}


func restore(d: Dictionary) -> bool:
	if int(d.get("version", 0)) != VERSION:
		return false
	new_game()
	city = City.new(int(d.get("number", 0)))
	progress.from_dict(d.progress)
	city.from_dict(d.city)
	if progress.saved_at > 0.0:
		sorted += progress.sort_rubble(Time.get_unix_time_from_system() - progress.saved_at)
		progress.saved_at = Time.get_unix_time_from_system()
	return true


func save_game() -> void:
	_since_save = 0.0
	if not saving:
		return
	# Write beside the old one, then swap, so a crash can't leave half a save.
	var f := FileAccess.open(SAVE + ".tmp", FileAccess.WRITE)
	if f == null:
		push_warning("Couldn't save: " + error_string(FileAccess.get_open_error()))
		return
	f.store_string(JSON.stringify(snapshot()))
	f.close()
	for i in range(KEEP - 1, 0, -1):
		var older := SAVE if i == 1 else "%s.%d" % [SAVE, i - 1]
		if FileAccess.file_exists(older):
			DirAccess.rename_absolute(older, "%s.%d" % [SAVE, i])
	DirAccess.rename_absolute(SAVE + ".tmp", SAVE)


## Loads the newest save that can be read.
func load_game() -> bool:
	for path: String in [SAVE, SAVE + ".1", SAVE + ".2"]:
		if FileAccess.file_exists(path):
			var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
			if d is Dictionary and restore(d):
				return true
	return false
