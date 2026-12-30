class_name SaveCodec
extends RefCounted
## Turns a Session into text and back: the file's JSON, and the string players
## copy out. Knows every version of the save there has been.
##
## To change the format: raise VERSION, add a step to _migrate, and leave the
## older steps alone.

const VERSION := 4
const GAME := "level-best"
const CODE := "LEVELBEST"
## More than any real save, so a hostile string can't fill the memory.
const MOST := 4 * 1024 * 1024

const BROKEN := "broken"
const NEWER := "newer"
const WHY := {
	BROKEN: "That isn't a whole Level Best save. Check that you copied all of it.",
	NEWER: "That save is from a newer version of the game. Update the game to use it.",
}


## `now` is the time in Unix seconds.
static func to_text(session: Session, now: float) -> String:
	var d := session.to_dict()
	d.merge({"game": GAME, "version": VERSION, "saved_at": now})
	# Full precision: without it the last digits of a number are lost.
	return JSON.stringify(d, "", true, true)


## Returns {"session", "saved_at"}, or {"error"} with BROKEN or NEWER.
static func from_text(text: String) -> Dictionary:
	var json := JSON.new()
	if text.length() > MOST or json.parse(text) != OK or not json.data is Dictionary:
		return {"error": BROKEN}
	var d: Dictionary = json.data
	var version := int(number(d, "version", 0, 0, 1e6))
	if version > VERSION:
		return {"error": NEWER}
	if version < 1 or d.get("game", GAME) != GAME or not d.get("progress") is Dictionary or not d.get("city") is Dictionary:
		return {"error": BROKEN}
	d = _migrate(d, version)
	return {"session": Session.from_dict(d), "saved_at": number(d, "saved_at", 0.0, 0.0, 1e12)}


static func _migrate(d: Dictionary, from: int) -> Dictionary:
	if from < 2:
		# Version 1 dated gardens by the time played, and didn't say when it was saved.
		d["clock"] = dictionary(d, "progress").get("played", 0.0)
	if from < 3:
		_to_three(d)
	# Version 4 added the residents' cards and the crew's rubble, both empty to
	# begin with: reading a save fills in what's missing.
	return d


## Version 3 split three steep upgrades into twice as many gentler levels, and
## began to count a career. What had been done already counts towards it.
static func _to_three(d: Dictionary) -> void:
	var p := dictionary(d, "progress")
	var levels := dictionary(p, "levels")
	for id: String in ["swing_speed", "footwork", "good_eye"]:
		if levels.has(id):
			levels[id] = number(levels, id, 0, 0, 1e6) * 2.0
	var stats := {"things": 0.0, "buildings": 0.0, "earned": number(p, "earned", 0.0, 0.0, Progress.MOST),
		"full_chains": 1.0 if number(p, "best_chain", 1.0, 1.0, 2.0) >= 2.0 else 0.0}
	var broken := dictionary(p, "broken")
	for id: Variant in broken:
		var row := Catalog.thing(str(id))
		if not row.is_empty():
			stats["buildings" if row.building else "things"] += number(broken, id, 0.0, 0.0, 1e9)
	# The first builds with all six districts were version 1 too. They counted
	# cities from 0, and sold four things for reputation: that comes back.
	var points := number(p, "reputation", 0.0, 0.0, 1e6)
	for id: Variant in dictionary(p, "perks"):
		points += {"gloves": 3, "chain": 4, "crew": 5, "tune": 6}.get(id, 0)
	d["career"] = {"stats": stats, "city": number(d, "number", 0.0, 0.0, 1e6) + 1.0, "points": points}


## The save as one line to copy: a mark, a checksum and the packed text. The
## checksum catches a string that was cut short. It isn't a lock: this is a
## game for one, and the save is the player's own.
static func to_code(session: Session, now: float) -> String:
	var packed := to_text(session, now).to_utf8_buffer().compress(FileAccess.COMPRESSION_GZIP)
	return "%s-%s-%s" % [CODE, _sum(packed), Marshalls.raw_to_base64(packed)]


static func from_code(code: String) -> Dictionary:
	# Mail and chat programs like to fold long lines.
	for c in [" ", "\n", "\r", "\t"]:
		code = code.replace(c, "")
	var parts := code.split("-")
	if code.length() > MOST or parts.size() != 3 or parts[0] != CODE:
		return {"error": BROKEN}
	# Checked first, since decoding anything else prints errors.
	var plain := RegEx.create_from_string("^(?:[A-Za-z0-9+/]{4})*(?:[A-Za-z0-9+/]{2}==|[A-Za-z0-9+/]{3}=)?$")
	if parts[2] == "" or plain.search(parts[2]) == null:
		return {"error": BROKEN}
	var packed := Marshalls.base64_to_raw(parts[2])
	if _sum(packed) != parts[1]:
		return {"error": BROKEN}
	return from_text(packed.decompress_dynamic(MOST, FileAccess.COMPRESSION_GZIP).get_string_from_utf8())


static func _sum(bytes: PackedByteArray) -> String:
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(bytes)
	return h.finish().hex_encode().left(8)


# --- Reading what might be anything ------------------------------------------------

static func number(d: Dictionary, key: Variant, fallback: float, low: float, high: float) -> float:
	var v: Variant = d.get(key)
	return clampf(v, low, high) if (v is float or v is int) and is_finite(v) else fallback


static func dictionary(d: Dictionary, key: Variant) -> Dictionary:
	var v: Variant = d.get(key)
	return v if v is Dictionary else {}
