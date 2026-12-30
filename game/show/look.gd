class_name Look
extends RefCounted
## What the city should look like, worked out from the game's state and nothing
## else. Everything in game/show/ draws what this says. Nothing here, or there,
## ever changes the state.

## What turns up at the depot, and after how many buildings (or, before the
## first, how many things) are down.
const DEPOT := [
	{"id": "cones", "things": 0, "buildings": 0},
	{"id": "skip", "things": 25, "buildings": 0},
	{"id": "cabin", "things": 0, "buildings": 1},
	{"id": "floodlights", "things": 0, "buildings": 4},
	{"id": "second_skip", "things": 0, "buildings": 10},
	{"id": "crane", "things": 0, "buildings": 25},
	{"id": "office", "things": 0, "buildings": 50},
]
const HOMES := [16, 130]
const BIRDS_FROM := 0.08
const BIRDS_MOST := 48

var things := 0            ## Broken by hand, ever.
var down := 0              ## Buildings.
var left := 0
var done := 0.0            ## How much of the city that can be worked in so far is down, 0 to 1.
var here := 0.0            ## And of the district you're in.
var depot: Array[String] = []
var bricks := 0            ## Stacks of saved bricks at the depot.
var skip_full := 0.0
var crew := 0
var busy := 1.0            ## How fast the crew work.
var homes := 0             ## Lit houses in New Saltmere.
var birds := 0
var machines: Array[String] = []   ## The kinds you own, the biggest first.
var work_at := -1          ## The number of the lot they're on, if it's in this district.


static func of(session: Session) -> Look:
	var l := Look.new()
	var p := session.progress
	for id: String in p.broken:
		if not Catalog.thing(id).get("building", false):
			l.things += int(p.broken[id])
	var all := 0
	var in_place := [0, 0]
	for lot in session.city.lots:
		l.left += 0 if lot.down else 1
		if lot.district() < Catalog.BUILT:
			all += 1
			l.down += 1 if lot.down else 0
		if lot.district() == p.place:
			in_place[0] += 1
			in_place[1] += 1 if lot.down else 0
	l.done = float(l.down) / maxi(1, all)
	l.here = float(in_place[1]) / maxi(1, in_place[0])
	for d: Dictionary in DEPOT:
		if l.down >= int(d.buildings) and (l.things >= int(d.things) or l.down > 0):
			l.depot.append(d.id)
	l.bricks = mini(24, ceili(l.down / 2.0))
	l.skip_full = clampf(fmod(l.things, 400.0) / 400.0 + (0.15 if l.things > 0 else 0.0), 0.0, 1.0)
	l.crew = p.crew()
	for m: Dictionary in Catalog.machines():
		if p.machine(m.id) > 0:
			l.machines.push_front(m.id)
	var on := session.working_on()
	if on and on.district() == p.place:
		l.work_at = on.number
	l.busy = 1.0 + 0.05 * l.crew
	# Quick at first, so the first few houses show on the hill.
	l.homes = roundi(lerpf(HOMES[0], HOMES[1], sqrt(l.done)))
	l.birds = 0 if l.here < BIRDS_FROM else roundi(lerpf(6, BIRDS_MOST, l.here))
	return l
