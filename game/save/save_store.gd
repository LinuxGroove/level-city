class_name SaveStore
extends RefCounted
## The saves on the shelf: the current one, two older ones, the one from before
## you last started again or loaded a string, and any that couldn't be read. It
## never writes over a save it couldn't read without putting that aside first.

const SAVE := "save.json"
const OLDER := ["save.json.1", "save.json.2"]
const BEFORE := "save.before.json"
## Older copies are this many seconds apart, not one autosave.
const COPY_EVERY := 600.0

## What load() found.
const NOTHING := "nothing"
const FINE := "ok"
## The newest one couldn't be read, so this is an older copy.
const OLDER_COPY := "older"

var shelf: SaveShelf
var _copied_at := -INF


func _init(p_shelf: SaveShelf = null) -> void:
	shelf = p_shelf if p_shelf else SaveShelf.best()


## Returns {"found"}: NOTHING, FINE, OLDER_COPY, SaveCodec.BROKEN or
## SaveCodec.NEWER, with "session" and "saved_at" if there's a game to play.
func load() -> Dictionary:
	var found := NOTHING
	for name: String in [SAVE] + OLDER:
		if not shelf.has(name):
			continue
		var text := shelf.read(name)
		var got := SaveCodec.from_text(text)
		if got.has("session"):
			got["found"] = FINE if found == NOTHING else OLDER_COPY
			return got
		shelf.write("%s.%s" % [SAVE, got.error], text)
		if got.error == SaveCodec.NEWER:
			# An older copy would only look like lost progress.
			return {"found": SaveCodec.NEWER}
		found = SaveCodec.BROKEN
	return {"found": found}


## `now` is Unix time and `ticks` any clock that only goes forward, in seconds.
func save(session: Session, now: float, ticks: float) -> bool:
	var text := SaveCodec.to_text(session, now)
	if ticks - _copied_at >= COPY_EVERY and shelf.has(SAVE):
		_copied_at = ticks
		# Only a good save pushes a good copy out.
		if SaveCodec.from_text(shelf.read(SAVE)).has("session"):
			if shelf.has(OLDER[0]):
				shelf.write(OLDER[1], shelf.read(OLDER[0]))
			shelf.write(OLDER[0], shelf.read(SAVE))
	return shelf.write(SAVE, text)


## Puts the current save where starting again and loading a string can't touch it.
func keep_before() -> void:
	var text := shelf.read(SAVE)
	if SaveCodec.from_text(text).has("session"):
		shelf.write(BEFORE, text)


func has_before() -> bool:
	return shelf.has(BEFORE)


## Swaps the current save with the one from before. False if it can't be read.
func go_back() -> bool:
	var text := shelf.read(BEFORE)
	if not SaveCodec.from_text(text).has("session"):
		return false
	keep_before()
	return shelf.write(SAVE, text)
