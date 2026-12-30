class_name Career
extends RefCounted
## What you take from city to city: your reputation and the perks it bought,
## your awards, and the tallies they go by.

const STATS := ["things", "buildings", "clean", "full_chains", "surges", "jobs", "threw", "tools", "kinds", "districts", "earned", "cities", "wrecked", "plans", "dominoes"]
const NAMES := ["Saltmere", "Cinderwick", "Low Haven", "Marram", "Stonewater", "Old Ferrow", "Gullhaven", "Ashby Sound"]
const CITIES_MOST := 1000

var city := 1              ## The one you're in, counting from 1.
var points := 0            ## Reputation not spent yet.
var perks := {}            ## Perk id: level.
var awards := {}           ## Award id: true.
var stats := {}            ## Tally: how many, over your whole career.


func stat(id: String) -> float:
	return float(stats.get(id, 0.0))


func count(id: String, by := 1.0) -> void:
	if is_finite(by) and by > 0.0:
		stats[id] = minf(stat(id) + by, Progress.MOST)


## For tallies that are the most of something at once.
func reach(id: String, to: float) -> void:
	if is_finite(to) and to > stat(id):
		stats[id] = minf(to, Progress.MOST)


## The awards earned since the last time this was asked, now yours.
func take_awards() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for a: Dictionary in Catalog.awards():
		if not awards.has(a.id) and stat(a.stat) >= float(a.at):
			awards[a.id] = true
			out.append(a)
	return out


# --- Perks -------------------------------------------------------------------

func perk(id: String) -> int:
	return int(perks.get(id, 0))


func perk_cost(id: String) -> int:
	return _perk_cost_at(perk(id), id)


func _perk_cost_at(owned: int, id: String) -> int:
	var p := Catalog.perk(id)
	return int(p.cost) + int(p.step) * owned


func perk_deal(id: String, want := 1) -> Dictionary:
	return Deal.of(_perk_cost_at.bind(id), perk(id), int(Catalog.perk(id).levels), want, points)


func perk_maxed(id: String) -> bool:
	return perk(id) >= int(Catalog.perk(id).levels)


## Whether the perk it grows from has been bought.
func perk_open(id: String) -> bool:
	var needs: String = Catalog.perk(id).needs
	return needs == "" or perk(needs) > 0


func can_buy_perk(id: String) -> bool:
	return not Catalog.perk(id).is_empty() and perk_open(id) and not perk_maxed(id) and points >= perk_cost(id)


func buy_perk(id: String, want := 1) -> bool:
	if not can_buy_perk(id):
		return false
	var deal := perk_deal(id, want)
	if not deal.able:
		return false
	points -= int(deal.price)
	perks[id] = perk(id) + int(deal.count)
	return true


# --- Cities ------------------------------------------------------------------

## What everything pays and costs here, against the first city.
func scale() -> float:
	var c: Dictionary = Catalog.data().city
	return minf(pow(c.money, city - 1), c.money_most)


## How much more everything takes to break. It goes up by the same amount each
## time, as reputation does, so perks can always keep up.
func toughness() -> float:
	return 1.0 + float(Catalog.data().city.tough) * (city - 1)


## The reputation for leaving with these shares of the districts down.
func points_for(done: Array) -> int:
	var c: Dictionary = Catalog.data().city
	var sum := 0.0
	for share: float in done:
		sum += float(c.points) * pow(clampf(share, 0.0, 1.0), c.points_bend)
	return int(sum * (1.0 + float(c.points_more) * (city - 1)) + 1e-6)


static func city_name(number: int) -> String:
	@warning_ignore("integer_division")
	var again := (number - 1) / NAMES.size()
	return NAMES[(number - 1) % NAMES.size()] + (" %d" % (again + 1) if again else "")


# --- Saving --------------------------------------------------------------------

func to_dict() -> Dictionary:
	return {"city": city, "points": points, "perks": perks, "awards": awards.keys(), "stats": stats}


func from_dict(d: Dictionary) -> void:
	city = int(SaveCodec.number(d, "city", 1, 1, CITIES_MOST))
	points = int(SaveCodec.number(d, "points", 0, 0, 1e9))
	perks = {}
	var had := SaveCodec.dictionary(d, "perks")
	for p: Dictionary in Catalog.perks():    # Each comes after the one it needs.
		var n := int(SaveCodec.number(had, p.id, 0, 0, int(p.levels)))
		if n > 0 and perk_open(p.id):
			perks[p.id] = n
	awards = {}
	var given: Variant = d.get("awards")
	for a: Dictionary in Catalog.awards():
		if given is Array and a.id in given:
			awards[a.id] = true
	stats = {}
	had = SaveCodec.dictionary(d, "stats")
	for id: String in STATS:
		var n := SaveCodec.number(had, id, 0.0, 0.0, Progress.MOST)
		if n > 0.0:
			stats[id] = n
