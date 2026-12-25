extends Node
## The game being played (autoload: Game): the city, your progress, the chain,
## and the save. Scenes tell it what broke; it does the sums.

signal earned(amount: float, what: Dictionary)
signal chain_changed(chain: float)
signal bought(what: String)
signal said(who: String, text: String)

const SAVE := "user://save.json"
const VERSION := 1
const KEEP := 3
const AUTOSAVE := 20.0

var city: City
var progress: Progress
var chain := 1.0
var chain_left := 0.0
## Off for tests and tools, so they never touch a real save.
var saving := true
var playing := false
var _since_save := 0.0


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
	_since_save += delta
	if _since_save >= AUTOSAVE:
		save_game()


## You broke a thing in `lot`. Returns {"paid", "clean", "chain"}.
func broke(lot: Lot, thing_index: int, shot := false) -> Dictionary:
	var t := Catalog.thing(lot.get_plan().things[thing_index].id)
	lot.gone[thing_index] = true
	lot.out.erase(thing_index)
	progress.count_broken(t.id)
	var clean := randf() < Rules.clean_chance(progress.level("good_eye"))
	var paid := progress.pay(t.value, chain, clean, shot)
	var at := chain
	bump_chain()
	earned.emit(paid, t)
	return {"paid": paid, "clean": clean, "chain": at}


func bump_chain() -> void:
	chain = minf(chain + Rules.CHAIN_STEP, Rules.CHAIN_MAX)
	chain_left = Rules.CHAIN_TIME
	progress.best_chain = maxf(progress.best_chain, chain)
	chain_changed.emit(chain)


## A building came down: its own value, and a quarter of what was still inside.
func collapsed(lot: Lot) -> Dictionary:
	var inside := lot.inside_left(true)
	var buried := lot.things_left(true)
	var shell := progress.pay(lot.building.value)
	var rest := progress.pay(inside * float(Catalog.data().keep))
	lot.down = true
	progress.count_broken(lot.building.id)
	earned.emit(shell + rest, lot.building)
	save_game()
	return {"shell": shell, "buried_pay": rest, "buried": buried, "stripped": lot.gone.size()}


## The share of a district that has to be down before the next one's permit.
const PERMIT_AT := 0.5


## Whether the next district's permit can be bought yet, money aside.
func permit_open() -> bool:
	return progress.district + 1 < Catalog.BUILT and city.district_done(progress.district) >= PERMIT_AT


func buy_permit() -> bool:
	return permit_open() and progress.buy_permit(progress.district + 1)


func say(who: String, text: String) -> void:
	said.emit(who, text)


func has_save() -> bool:
	return FileAccess.file_exists(SAVE) or FileAccess.file_exists(SAVE + ".1")


func snapshot() -> Dictionary:
	return {"version": VERSION, "progress": progress.to_dict(), "city": city.to_dict()}


func restore(d: Dictionary) -> bool:
	if int(d.get("version", 0)) != VERSION:
		return false
	# Check both sections before touching the game, so a damaged save leaves it as it was.
	if typeof(d.get("progress")) != TYPE_DICTIONARY or typeof(d.get("city")) != TYPE_DICTIONARY:
		return false
	new_game()
	progress.from_dict(d.progress)
	city.from_dict(d.city)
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
			var err := DirAccess.rename_absolute(older, "%s.%d" % [SAVE, i])
			if err != OK:
				# Keep the current save as it is rather than overwrite a copy we failed to keep.
				push_warning("Couldn't rotate %s: %s" % [older, error_string(err)])
				DirAccess.remove_absolute(SAVE + ".tmp")
				return
	var swapped := DirAccess.rename_absolute(SAVE + ".tmp", SAVE)
	if swapped != OK:
		push_warning("Couldn't save: " + error_string(swapped))


## Loads the newest save that can be read.
func load_game() -> bool:
	for path: String in [SAVE, SAVE + ".1", SAVE + ".2"]:
		if FileAccess.file_exists(path):
			var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
			if d is Dictionary and restore(d):
				return true
	return false
