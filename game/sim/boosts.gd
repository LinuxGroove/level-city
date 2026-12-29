class_name Boosts
extends RefCounted
## Adds up everything that makes you better: marks on upgrades, awards, perks
## and a surge. The catalogue says what each gives. A boost that starts at 1
## multiplies; the others add. Awards are added to each other, and perks to
## each other, and only then multiplied, so no pile of small ones runs away.
## The balance script does the same sum, and data/boost_cases.json checks it.

const WORDS := {
	"pay": "money", "damage": "damage", "speed": "swings", "pace": "quicker on your feet", "clean_pay": "to what a clean break multiplies by",
	"surge_time": "seconds of surge",
}


static func of(levels: Dictionary, awards: Dictionary, perks: Dictionary, surge := false) -> Dictionary:
	var out: Dictionary = Catalog.data().boosts.duplicate()
	for u: Dictionary in Catalog.upgrades():
		@warning_ignore("integer_division")
		for i in int(levels.get(u.id, 0)) / int(u.every):
			_give(out, u.mark)
	var total := {}
	for a: Dictionary in Catalog.awards():
		if awards.has(a.id):
			_add(total, a.gives, 1)
	_give(out, total)
	total = {}
	for p: Dictionary in Catalog.perks():
		_add(total, p.gives, int(perks.get(p.id, 0)))
	_give(out, total)
	if surge:
		var s: Dictionary = Catalog.data().surge
		_give(out, {"pay": s.pay, "speed": s.speed, "pace": s.pace})
	return out


static func _add(total: Dictionary, what: Dictionary, times: int) -> void:
	if times > 0:
		for k: String in what:
			total[k] = total.get(k, 0.0) + what[k] * times


static func _give(out: Dictionary, what: Dictionary) -> void:
	for k: String in what:
		out[k] = out[k] * (1.0 + what[k]) if float(Catalog.data().boosts[k]) == 1.0 else out[k] + what[k]


## "+4% money", for a tag on an award.
static func words(what: Dictionary) -> String:
	var out := []
	for k: String in what:
		out.append("%s %s" % [Num.percent(what[k]) if float(Catalog.data().boosts[k]) == 1.0 else "+%s" % Num.plain(what[k]), WORDS.get(k, k)])
	return ", ".join(out)
