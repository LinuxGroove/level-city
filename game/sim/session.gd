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
## It's down and paid for: {"shell", "buried_pay", "buried", "stripped", "tidy"}.
signal fell(lot: Lot, result: Dictionary)
## The crew finished off a building in a district you've moved on from.
signal mopped(lot: Lot)
## Machines finished off a building where you couldn't see it. One in the
## district you're in creaks and falls like any other.
signal wrecked(lot: Lot)
## What machines brought down while you were away, and what it paid.
signal worked_away(buildings: int, amount: float)
## What the crew made of the rubble while you were away.
signal rubble_sorted(amount: float)
## Somebody's got what their card asked for: see Letters. `found` is when the
## crew dug a keepsake out of the rubble because you hadn't.
signal answered(letter: int, paid: float, found: bool)
## You've earned an award, and it already counts.
signal awarded(award: Dictionary)

## How long a building creaks for before it goes, unless a plan makes it less.
const COUNTDOWN := 6.0
## The share of the last district that has to be down before you can sign for
## another city.
const SIGN_AT := 0.5
## The crew take this long over each building in a district two behind yours,
## for this share of what's left in it.
const MOP_UP := 150.0
const MOP_PAY := 0.5
## The most time away that counts, for one absence.
const AWAY_MOST := 8.0 * 3600.0
## What you earn a minute is judged over about this many seconds.
const JUDGED := 240.0

var city := City.new()
var progress := Progress.new()
var career: Career:
	get: return progress.career
var surge := Surge.new()
## Seconds that have gone by in the city, played or away. Gardens grow by it.
var clock := 0.0
var chain := 1.0
var chain_left := 0.0
var rng := RandomNumberGenerator.new()
var _links := 0
var _taken := 0.0          ## What came in lately, fading as it gets older.
var _worked := 0.0         ## Seconds it came in over, fading alike.
var _falling := {}         ## Lot: seconds until it goes.
## The buildings you're in or next to, which machines leave alone. Site's to say.
var yours: Array[Lot] = []
var _on: Lot               ## What the machines are working on, or null.


func _init() -> void:
	surge.changed.connect(_on_surge_changed)
	surge.job_over.connect(_on_job_over)
	progress.changed.connect(check_awards)
	surge.wait = _job_wait()


## Moves the game on. Safe with any number: nonsense is ignored. Goes from one
## event to the next, so what happens in a long tick happens in order.
func tick(delta: float) -> void:
	if not is_finite(delta) or delta <= 0.0:
		return
	progress.played += delta
	while delta > 0.0:
		var step := minf(delta, _soonest())
		delta -= step
		clock += step
		_fade(step)
		if chain_left > 0.0:
			chain_left -= step
			if chain_left <= 1e-9:
				_end_chain()
		for lot: Lot in _falling.keys():
			_falling[lot] -= step
			if _falling[lot] <= 1e-9:
				_collapse(lot, clock)
		if _mopping():
			progress.mopping += step
			if progress.mopping >= MOP_UP - 1e-9:
				progress.mopping = 0.0
				_mop_up()
		_work(step)
		surge.tick(step)
		if surge.wants_job:
			_ring()


func _fade(step: float) -> void:
	var kept := exp(-step / JUDGED)
	_taken *= kept
	_worked = _worked * kept + JUDGED * (1.0 - kept)


## What you've been earning a minute lately, or 0 if it's too soon to say. It's
## not saved.
func a_minute() -> float:
	return _taken / _worked * 60.0 if _worked >= 20.0 else 0.0


func _took(amount: float) -> void:
	_taken += amount
	career.count("earned", amount)


## Seconds until the next thing that happens by itself.
func _soonest() -> float:
	var out := surge.soonest()
	if chain_left > 0.0:
		out = minf(out, chain_left)
	for left: float in _falling.values():
		out = minf(out, left)
	if _mopping():
		out = minf(out, MOP_UP - progress.mopping)
	var rate := progress.work_rate()
	if rate > 0.0 and working_on():
		out = minf(out, maxf(0.0, _worth(_on) - progress.work) / rate)
	return maxf(out, 1e-9)


## Time that passed without you: the window hidden, the machine asleep, the
## game closed. Only the city's clock moves; your chain and a creaking building
## wait for you. The crew sort the rubble and, with a plan for it, the machines
## work on. Returns the seconds that counted.
## Whatever is ever earned while away belongs here, as one sum over that number.
func away(seconds: float) -> float:
	if not is_finite(seconds) or seconds <= 0.0:
		return 0.0
	var counted := minf(seconds, AWAY_MOST)
	clock += counted
	var got := progress.sort_rubble(counted / AWAY_MOST)
	if got > 0.0:
		career.count("earned", got)
		rubble_sorted.emit(got)
	_work_away(counted * minf(1.0, float(progress.boosts().night)) * progress.work_rate())
	return counted


# --- Breaking things ---------------------------------------------------------

## You broke a thing in `lot`. Returns {"paid", "clean", "chain", "again"};
## nothing is paid for the same thing twice. "again" is when it shakes something
## else loose, which is House's to find.
func break_thing(lot: Lot, i: int, shot := false) -> Dictionary:
	if lot.gone.has(i) or not _here(lot):
		return {"paid": 0.0, "clean": false, "chain": chain}
	var t := Catalog.thing(lot.get_plan().things[i].id)
	lot.gone[i] = true
	lot.out.erase(i)
	progress.count_broken(t.id)
	var clean := rng.randf() < progress.clean_chance()
	var at := chain
	var paid := progress.pay(t.value, at, clean, shot)
	career.count("things")
	_took(paid)
	if clean:
		career.count("clean")
	_bump_chain()
	earned.emit(paid, t)
	_counted(t, paid)
	if lot.letter >= 0 and Letters.keepsake(lot.letter) == "" and i == lot.letter_on():
		_answer(lot)
	var shaken := float(progress.boosts().aftershock)
	return {"paid": paid, "clean": clean, "chain": at, "again": shaken > 0.0 and rng.randf() < shaken}


## Whether a lot is in this city. The last one may still be on the screen for a
## moment after you've signed for another, and it doesn't pay any more.
func _here(lot: Lot) -> bool:
	return city.lots[lot.index] == lot


func break_glass(lot: Lot, i: int) -> void:
	if _here(lot):
		lot.glass_gone[i] = true


## A panel of the shell went. Starts the building's fall if it was the last one
## holding it up.
func break_panel(lot: Lot, i: int) -> void:
	if lot.down or lot.walls_gone.has(i) or not _here(lot):
		return
	lot.walls_gone[i] = true
	_bump_chain()
	if lot.get_plan().panels[i].support:
		_give_way(lot)


## Starts a building's fall if there's too little left holding it up.
func _give_way(lot: Lot) -> void:
	if not lot.down and not _falling.has(lot) and Structure.new(lot).falls():
		var secs := maxf(1.0, float(progress.boosts().fall_time))
		_falling[lot] = secs
		warned.emit(lot, secs)


func is_falling(lot: Lot) -> bool:
	return _falling.has(lot)


## Brings down now whatever has nothing left holding it up: when you leave in
## the middle of a countdown, or a save was made during one.
func settle() -> void:
	for lot in city.lots:
		if not lot.down and not lot.walls_gone.is_empty() and Structure.new(lot).falls():
			_collapse(lot, clock)


## Pays for the building, and a quarter of what was still inside. Machines get a
## share of the lot instead.
func _collapse(lot: Lot, at: float) -> void:
	_falling.erase(lot)
	if lot.down:
		return
	var inside := lot.inside_left(true)
	var buried := lot.things_left(true)
	var tidy := not lot.wrecked and Structure.new(lot).tidy()
	var up := progress.boosts()
	var shell := progress.pay(lot.building.value * (progress.haul() if lot.wrecked else 1.0 + float(up.tidy) if tidy else 1.0))
	var rest := progress.pay(inside * (progress.haul() if lot.wrecked else float(up.keep)))
	_flatten(lot, at)
	if lot.wrecked:
		career.count("wrecked")
		check_awards()
	progress.count_broken(lot.building.id)
	_took(shell + rest)
	earned.emit(shell + rest, lot.building)
	if not lot.wrecked:
		_counted(lot.building, shell + rest)
		_topple(lot)
	fell.emit(lot, {"shell": shell, "buried_pay": rest, "buried": buried, "stripped": lot.gone.size(), "tidy": tidy, "machines": lot.wrecked})
	_find_letter(lot)


func _flatten(lot: Lot, at: float) -> void:
	_falling.erase(lot)
	lot.down = true
	lot.cleared_at = at
	career.count("buildings")
	if city.in_district(lot.district()).all(func(l: Lot) -> bool: return l.down):
		career.count("districts")


## Whether the crew have old districts to be getting on with.
func _mopping() -> bool:
	return progress.district >= 2 and progress.crew() > 0


## The crew bring down the next building you left behind. Any with a card you
## haven't answered is left for you.
func _mop_up() -> void:
	for lot in city.lots:
		if lot.district() > progress.district - 2:
			return
		if lot.down or lot.district() == progress.place or lot.letter >= 0 and progress.state_of(lot.letter) != "done":
			continue
		var paid := progress.pay(lot.worth_left() * MOP_PAY)
		_flatten(lot, clock)
		_took(paid)
		earned.emit(paid, lot.building)
		mopped.emit(lot)
		check_awards()
		return


## A falling building may take the one next door with it.
func _topple(lot: Lot) -> void:
	var chance := float(progress.boosts().domino)
	if chance <= 0.0 or rng.randf() >= chance:
		return
	var beside := city.next_door(lot).filter(func(l: Lot) -> bool: return not l.down and not _falling.has(l) and not _wanted(l))
	if beside.is_empty():
		return
	career.count("dominoes")
	_undermine(beside[rng.randi() % beside.size()])


## Takes everything that holds a building up. It's in the save that way, so one
## caught halfway down still falls.
func _undermine(lot: Lot) -> void:
	for i in Structure.new(lot).supports:
		lot.walls_gone[i] = true
	_give_way(lot)


# --- Machines --------------------------------------------------------------------

## The building the machines are working through, or null if there's none for
## them: they start with the oldest district and at the far end of it, and leave
## alone what you're at and what somebody's left a card in.
func working_on() -> Lot:
	if _on == null or not _here(_on) or not _for_machines(_on):
		_on = null
		if progress.work_rate() > 0.0:
			for d in progress.district + 1:
				var lots := city.in_district(d)
				lots.reverse()
				var i := lots.find_custom(_for_machines)
				if i >= 0:
					_on = lots[i]
					break
	return _on


## How far through it they are, 0 to 1.
func work_share() -> float:
	return clampf(progress.work / _worth(_on), 0.0, 1.0) if working_on() else 0.0


func _for_machines(lot: Lot) -> bool:
	return not lot.down and not _falling.has(lot) and not _wanted(lot) and lot not in yours


## Whether somebody's left a card in it that hasn't been answered.
func _wanted(lot: Lot) -> bool:
	return lot.letter >= 0 and progress.state_of(lot.letter) != "done"


## The same as Lot.worth_left, without laying out a building nobody's been in.
static func _worth(lot: Lot) -> float:
	return lot.worth_left() if lot.touched() else lot.worth()


func _work(step: float) -> void:
	var rate := progress.work_rate()
	if rate <= 0.0:
		return
	if working_on() == null:
		progress.work = 0.0
		return
	progress.work += rate * step
	var needs := _worth(_on)
	if progress.work < needs * (1.0 - 1e-9):
		return
	progress.work = maxf(0.0, progress.work - needs)
	var lot := _on
	lot.wrecked = true
	if lot.district() == progress.place:
		_undermine(lot)
	else:
		_took(_wreck(lot))
		wrecked.emit(lot)
		check_awards()


## Down in one go, and paid for. For what nobody's there to see.
func _wreck(lot: Lot) -> float:
	var paid := progress.pay(_worth(lot) * progress.haul())
	lot.wrecked = true
	_flatten(lot, clock)
	career.count("wrecked")
	return paid


func _work_away(done: float) -> void:
	if done <= 0.0 or working_on() == null:
		return
	# A surge you left running isn't still running eight hours later.
	var surging := progress.surging
	progress.surging = false
	progress.work += done
	var n := 0
	var paid := 0.0
	while working_on() and progress.work >= _worth(_on):
		var lot := _on
		progress.work -= _worth(lot)
		paid += _wreck(lot)
		n += 1
		wrecked.emit(lot)
	if working_on() == null:
		progress.work = 0.0
	progress.surging = surging
	if n > 0:
		career.count("earned", paid)
		worked_away.emit(n, paid)
		check_awards()


# --- The residents' cards --------------------------------------------------------

## You've picked up what a card asked for.
func take_keepsake(lot: Lot) -> void:
	if _here(lot) and lot.letter >= 0 and Letters.keepsake(lot.letter) != "" and progress.state_of(lot.letter) not in ["pocket", "done"]:
		progress.mark(lot.letter, "pocket")


## The keepsakes in your pocket go on the van. Returns how many.
func hand_in() -> int:
	var n := 0
	for lot in city.lots:
		if lot.letter >= 0 and progress.state_of(lot.letter) == "pocket":
			_answer(lot)
			n += 1
	return n


func _answer(lot: Lot) -> void:
	var k := lot.letter
	var found := Letters.keepsake(k) != "" and progress.state_of(k) != "pocket"
	progress.mark(k, "done")
	var paid := progress.pay(Letters.pay(k, lot.district()))
	_took(paid)
	earned.emit(paid, {})
	answered.emit(k, paid, found)


## Whatever a building took with it, the crew find.
func _find_letter(lot: Lot) -> void:
	if lot.letter >= 0 and progress.state_of(lot.letter) not in ["pocket", "done"]:
		_answer(lot)


func _bump_chain() -> void:
	# Counted in links, so adding 0.05 over and over can't drift.
	_links += 1
	var was := chain
	chain = minf(1.0 + Rules.CHAIN_STEP * _links, progress.chain_max())
	if chain > was and chain >= progress.chain_max():
		career.count("full_chains")
	chain_left = float(progress.boosts().chain_time)
	progress.best_chain = maxf(progress.best_chain, chain)
	chain_changed.emit(chain)


func _end_chain() -> void:
	_links = 0
	chain = 1.0
	chain_left = 0.0
	chain_changed.emit(chain)


# --- Surges, rush jobs and awards ------------------------------------------------

func _counted(row: Dictionary, paid: float) -> void:
	if surge.count(row, paid, chain >= progress.chain_max()):
		_start_surge(1.0)
	check_awards()


func _start_surge(times: float) -> void:
	career.count("surges")
	surge.begin(float(progress.boosts().surge_time) * times)


func _on_surge_changed() -> void:
	if progress.surging != surge.on():
		progress.surging = surge.on()
		progress.changed.emit()


func _job_wait() -> float:
	return float(Catalog.data().jobs.wait) * float(progress.boosts().job_wait) * rng.randf_range(0.75, 1.25)


## Dot rings. The job is always something you can do where you are.
func _ring() -> void:
	surge.wants_job = false
	surge.wait = _job_wait()
	if career.stat("things") < float(Catalog.data().jobs.from):
		return
	var jobs := possible_jobs()
	if not jobs.is_empty():
		surge.offer(jobs[rng.randi() % jobs.size()])


## Every rush job there's plenty left here for, with the tools you own.
func possible_jobs() -> Array[Dictionary]:
	var able := {}
	var left := {}             ## Material: how many things you could break.
	var all := 0
	var shell := false
	for lot in city.in_district(progress.place):
		if lot.down:
			continue
		shell = shell or not _falling.has(lot) and progress.owned_tool_for(lot.building) != ""
		var here := lot.counts.duplicate()
		for i: int in lot.gone:
			here[lot.get_plan().things[i].id] -= 1
		for id: String in here:
			var t := Catalog.thing(id)
			if not able.has(id):
				able[id] = progress.owned_tool_for(t) != ""
			if able[id]:
				left[t.material] = left.get(t.material, 0) + here[id]
				all += here[id]
	var out: Array[Dictionary] = []
	for k: Dictionary in Catalog.data().jobs.kinds:
		var plenty := int(k.count) * 4
		var j := {"id": k.id, "count": int(k.count), "seconds": float(k.seconds)}
		if k.id == "building" and shell or k.id == "things" and all >= plenty:
			out.append(j)
		elif k.id == "material":
			for m: String in left:
				if left[m] >= plenty:
					out.append(j.merged({"material": m}))
	return out


func _on_job_over(job: Dictionary, won: bool) -> void:
	if not won:
		return
	career.count("jobs")
	var bonus := progress.receive(job.made * float(progress.boosts().job_bonus))
	job["bonus"] = bonus
	_took(bonus)
	_start_surge(float(Catalog.data().jobs.surge))


func check_awards() -> void:
	career.reach("tools", progress.tools.size())
	career.reach("kinds", progress.broken.size())
	career.reach("plans", progress.plans.size())
	career.reach("threw", float(progress.notes.get("threw", 0)))
	var got := career.take_awards()
	for a in got:
		awarded.emit(a)
	if not got.is_empty():
		progress.changed.emit()


# --- Another city ----------------------------------------------------------------

## Whether enough of this one's down to leave it.
func can_sign() -> bool:
	return progress.district == Catalog.BUILT - 1 and city.district_done(Catalog.BUILT - 1) >= SIGN_AT and career.city < Career.CITIES_MOST


## The reputation for leaving now.
func points_now() -> int:
	return career.points_for(range(Catalog.BUILT).map(func(d: int) -> float: return city.district_done(d)))


## Leaves this city for the next: a whole one, tougher and better paid. Money,
## upgrades and tools stay behind; your career comes with you. Returns the
## reputation it was worth, or 0 if you can't go yet.
func sign_contract() -> int:
	if not can_sign():
		return 0
	settle()
	var got := points_now()
	_falling.clear()
	yours.clear()
	_on = null
	_end_chain()
	surge.stop()
	career.points += got
	career.city += 1
	career.count("cities")
	city = City.new(career.city)
	clock = 0.0
	_taken = 0.0
	_worked = 0.0
	surge.wait = _job_wait()
	progress.start_city()
	ease_props()
	return got


func buy_perk(id: String, want := 1) -> bool:
	if not career.buy_perk(id, want):
		return false
	ease_props()
	progress.take_start_tools()    # Also says that things have changed.
	_give_way_all()
	return true


func buy_plan(id: String) -> bool:
	if not progress.buy_plan(id):
		return false
	ease_props()
	_give_way_all()
	check_awards()
	return true


## What you've just learnt may be all that some building was waiting for.
func _give_way_all() -> void:
	for lot in city.lots:
		if not lot.walls_gone.is_empty():
			_give_way(lot)


## Tells the lots how many walls it takes now.
func ease_props() -> void:
	for lot in city.lots:
		lot.props = float(progress.boosts().supports)


# --- Getting about -------------------------------------------------------------

## Whether the next district's permit can be bought yet, money aside.
func permit_open() -> bool:
	return progress.district + 1 < Catalog.BUILT and city.district_done(progress.district) >= float(progress.boosts().clearance)


## Nothing, once every last building in the district before is down.
func permit_price() -> float:
	return 0.0 if city.in_district(progress.district).all(func(l: Lot) -> bool: return l.down) else progress.permit_price(progress.district + 1)


func buy_permit() -> bool:
	return permit_open() and progress.buy_permit(progress.district + 1, permit_price())


## Moves you to another district you have the permit for.
func travel(to: int) -> bool:
	if to == progress.place or to < 0 or to > progress.district:
		return false
	progress.place = to
	return true


# --- Saving ----------------------------------------------------------------------

func to_dict() -> Dictionary:
	return {"clock": clock, "career": career.to_dict(), "progress": progress.to_dict(), "city": city.to_dict()}


## A session from saved data. Anything missing, unknown or out of range is left
## out or put right, so a damaged or edited save can't break the game.
static func from_dict(d: Dictionary) -> Session:
	var s := Session.new()
	s.clock = SaveCodec.number(d, "clock", 0.0, 0.0, 1e12)
	s.career.from_dict(SaveCodec.dictionary(d, "career"))
	if s.career.city > 1:
		s.city = City.new(s.career.city)
	s.progress.from_dict(SaveCodec.dictionary(d, "progress"))
	s.city.from_dict(SaveCodec.dictionary(d, "city"), s.clock)
	s.ease_props()
	s.settle()
	# Cards on what was already gone when the first of them were written.
	for lot in s.city.lots:
		if lot.letter >= 0 and (lot.down or Letters.keepsake(lot.letter) == "" and lot.gone.has(lot.letter_on())):
			s._find_letter(lot)
	s.check_awards()
	s.surge.wait = s._job_wait()
	return s
