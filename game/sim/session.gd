class_name Session
extends RefCounted
## One game in progress and the only thing that moves it on. It has no nodes,
## no scene tree, no settings and no clock of its own: call tick() with the
## seconds that have passed, tell it what was broken, and listen to what it
## says. It gives the same answer in one long tick as in many short ones.

signal earned(amount: float, what: Dictionary)
signal chain_changed(chain: float)
## A building has lost its last support and comes down in `seconds`.
signal warned(lot: Lot, seconds: float)
## It's down and paid for: {"shell", "buried_pay", "buried", "stripped"}.
signal fell(lot: Lot, result: Dictionary)

## How long a building creaks for before it goes.
const COUNTDOWN := 6.0
## The share of a district that has to be down before the next one's permit.
const PERMIT_AT := 0.5
## The most time away that counts, for one absence.
const AWAY_MOST := 8.0 * 3600.0

var city := City.new()
var progress := Progress.new()
## Seconds that have gone by in the city, played or away. Gardens grow by it.
var clock := 0.0
var chain := 1.0
var chain_left := 0.0
var rng := RandomNumberGenerator.new()
var _links := 0
var _falling := {}         ## Lot: seconds until it goes.


## Moves the game on. Safe with any number: nonsense is ignored.
func tick(delta: float) -> void:
	if not is_finite(delta) or delta <= 0.0:
		return
	var was := clock
	clock += delta
	progress.played += delta
	if chain_left > 0.0:
		chain_left -= delta
		if chain_left <= 0.0:
			_end_chain()
	for lot: Lot in _falling.keys():
		if delta >= _falling[lot]:
			_collapse(lot, was + _falling[lot])
		else:
			_falling[lot] -= delta


## Time that passed without you: the window hidden, the machine asleep, the
## game closed. Only the city's clock moves; your chain and a creaking building
## wait for you. Returns the seconds that counted. Whatever is ever earned
## while away belongs here, as one sum over that number.
func away(seconds: float) -> float:
	if not is_finite(seconds) or seconds <= 0.0:
		return 0.0
	var counted := minf(seconds, AWAY_MOST)
	clock += counted
	return counted


# --- Breaking things ---------------------------------------------------------

## You broke a thing in `lot`. Returns {"paid", "clean", "chain"}; nothing is
## paid for the same thing twice.
func break_thing(lot: Lot, i: int, shot := false) -> Dictionary:
	if lot.gone.has(i):
		return {"paid": 0.0, "clean": false, "chain": chain}
	var t := Catalog.thing(lot.get_plan().things[i].id)
	lot.gone[i] = true
	lot.out.erase(i)
	progress.count_broken(t.id)
	var clean := rng.randf() < Rules.clean_chance(progress.level("good_eye"))
	var at := chain
	var paid := progress.pay(t.value, at, clean, shot)
	_bump_chain()
	earned.emit(paid, t)
	return {"paid": paid, "clean": clean, "chain": at}


func break_glass(lot: Lot, i: int) -> void:
	lot.glass_gone[i] = true


## A panel of the shell went. Starts the building's fall if it was the last one
## holding it up.
func break_panel(lot: Lot, i: int) -> void:
	if lot.down or lot.walls_gone.has(i):
		return
	lot.walls_gone[i] = true
	_bump_chain()
	if not _falling.has(lot) and lot.get_plan().panels[i].support and Structure.new(lot).falls():
		_falling[lot] = COUNTDOWN
		warned.emit(lot, COUNTDOWN)


func is_falling(lot: Lot) -> bool:
	return _falling.has(lot)


## Brings down now whatever has nothing left holding it up: when you leave in
## the middle of a countdown, or a save was made during one.
func settle() -> void:
	for lot in city.lots:
		if not lot.down and not lot.walls_gone.is_empty() and Structure.new(lot).falls():
			_collapse(lot, clock)


## Pays for the building, and a quarter of what was still inside.
func _collapse(lot: Lot, at: float) -> void:
	_falling.erase(lot)
	if lot.down:
		return
	var inside := lot.inside_left(true)
	var buried := lot.things_left(true)
	var shell := progress.pay(lot.building.value)
	var rest := progress.pay(inside * float(Catalog.data().keep))
	lot.down = true
	lot.cleared_at = at
	progress.count_broken(lot.building.id)
	earned.emit(shell + rest, lot.building)
	fell.emit(lot, {"shell": shell, "buried_pay": rest, "buried": buried, "stripped": lot.gone.size()})


func _bump_chain() -> void:
	# Counted in links, so adding 0.05 over and over can't drift.
	_links += 1
	chain = minf(1.0 + Rules.CHAIN_STEP * _links, Rules.CHAIN_MAX)
	chain_left = Rules.CHAIN_TIME
	progress.best_chain = maxf(progress.best_chain, chain)
	chain_changed.emit(chain)


func _end_chain() -> void:
	_links = 0
	chain = 1.0
	chain_left = 0.0
	chain_changed.emit(chain)


# --- Getting about -------------------------------------------------------------

## Whether the next district's permit can be bought yet, money aside.
func permit_open() -> bool:
	return progress.district + 1 < Catalog.BUILT and city.district_done(progress.district) >= PERMIT_AT


func buy_permit() -> bool:
	return permit_open() and progress.buy_permit(progress.district + 1)


## Moves you to another district you have the permit for.
func travel(to: int) -> bool:
	if to == progress.place or to < 0 or to > progress.district:
		return false
	progress.place = to
	return true


# --- Saving ----------------------------------------------------------------------

func to_dict() -> Dictionary:
	return {"clock": clock, "progress": progress.to_dict(), "city": city.to_dict()}


## A session from saved data. Anything missing, unknown or out of range is left
## out or put right, so a damaged or edited save can't break the game.
static func from_dict(d: Dictionary) -> Session:
	var s := Session.new()
	s.clock = SaveCodec.number(d, "clock", 0.0, 0.0, 1e12)
	s.progress.from_dict(SaveCodec.dictionary(d, "progress"))
	s.city.from_dict(SaveCodec.dictionary(d, "city"), s.clock)
	s.settle()
	return s
