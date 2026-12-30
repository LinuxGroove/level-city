extends Node
## The game being played (autoload: Game). Joins the Session, which holds all
## the state and rules, to the engine: real time goes in, saves go out, and the
## session's signals are passed on, so nothing else has to know when a load
## puts a new session in place of the old one.

signal earned(amount: float, what: Dictionary)
signal chain_changed(chain: float)
signal warned(lot: Lot, seconds: float)
signal fell(lot: Lot, result: Dictionary)
## Money, tools, upgrades or the district changed.
signal progress_changed
signal bought(what: String)
## The meter or the time left of a surge jumped: see Session.surge.
signal surge_changed
signal job_offered(job: Dictionary)
signal job_over(job: Dictionary, won: bool)
signal awarded(award: Dictionary)
signal said(who: String, text: String)
## The crew finished off a building in a district you've moved on from.
signal mopped(lot: Lot)
## Machines finished off a building somewhere else.
signal wrecked(lot: Lot)
## There's more in `away_work` to tell you about.
signal worked_away
## There's more in `sorted` to tell you about.
signal rubble_sorted

const AUTOSAVE := 20.0
## A gap between frames longer than this was time away, not a slow frame.
const AWAY_AFTER := 5.0

var session: Session
var store: SaveStore
var city: City:
	get: return session.city
var progress: Progress:
	get: return session.progress
var chain: float:
	get: return session.chain
## Off for tests and tools, so they never touch a real save.
var saving := true
var playing := false
var _since_save := 0.0
var _seen := 0.0           ## Unix time up to which everything's been counted.
var _couldnt := false
## What the crew made from the rubble while you were away, till it's been told.
var sorted := 0.0
## And what the machines brought down: [buildings, money].
var away_work := [0, 0.0]


func _ready() -> void:
	new_game()
	bought.connect(func(_what): save_game())
	if OS.has_feature("web"):
		BrowserShelf.on_leaving(_leaving)
	LGSettings.changed.connect(_on_setting)


func new_game() -> void:
	_use(Session.new(), _now())


func _use(s: Session, seen: float) -> void:
	session = s
	_seen = seen
	_since_save = 0.0
	s.earned.connect(earned.emit)
	s.chain_changed.connect(chain_changed.emit)
	s.warned.connect(warned.emit)
	s.fell.connect(_on_fell)
	s.mopped.connect(mopped.emit)
	s.wrecked.connect(wrecked.emit)
	s.worked_away.connect(_on_worked_away)
	s.rubble_sorted.connect(_on_rubble_sorted)
	s.answered.connect(_on_answered)
	sorted = 0.0
	away_work = [0, 0.0]
	s.progress.changed.connect(progress_changed.emit)
	s.surge.changed.connect(surge_changed.emit)
	s.surge.job_offered.connect(job_offered.emit)
	s.surge.job_over.connect(job_over.emit)
	s.awarded.connect(awarded.emit)
	_apply_guns()
	_apply_numbers()
	progress_changed.emit()
	chain_changed.emit(s.chain)


func _on_setting(section: String, key: String, _value: Variant) -> void:
	if section == "play" and key == "guns":
		_apply_guns()
	elif section == "play" and key == "numbers":
		_apply_numbers()
		progress_changed.emit()


func _apply_numbers() -> void:
	Num.style = str(LGSettings.get_value("play", "numbers", Num.SHORT))


func _apply_guns() -> void:
	progress.allow_guns(bool(LGSettings.get_value("play", "guns", true)))


func _on_fell(lot: Lot, result: Dictionary) -> void:
	fell.emit(lot, result)
	save_game()


func _on_rubble_sorted(amount: float) -> void:
	sorted += amount
	rubble_sorted.emit()


func _on_worked_away(buildings: int, amount: float) -> void:
	away_work = [away_work[0] + buildings, away_work[1] + amount]
	worked_away.emit()


func _on_answered(k: int, paid: float, found: bool) -> void:
	var keep := Letters.keepsake(k)
	say(Letters.ALL[k][1], ("The crew found %s in the rubble. " % (keep.left(1).to_lower() + keep.substr(1)) if found else "") + "%s  +%s" % [Letters.ALL[k][3], Num.money(paid)])


static func _now() -> float:
	return Time.get_unix_time_from_system()


func _process(delta: float) -> void:
	if not playing or get_tree().paused:
		return
	if delta >= AWAY_AFTER:
		delta = 0.0    # A stall is time away as well, however it's reported.
	_catch_up(_now(), delta)
	session.tick(delta)
	_since_save += delta
	if _since_save >= AUTOSAVE:
		save_game()


## Counts a gap that no frame accounts for: a hidden tab, a long pause, a
## laptop that was shut. A clock set back counts for nothing.
func _catch_up(now: float, frame := 0.0) -> void:
	var gap := now - _seen - frame
	_seen = now
	if gap >= AWAY_AFTER:
		session.away(gap)


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST]:
		_leaving()


## A tab or a phone's app may never get another frame after this.
func _leaving() -> void:
	if playing:
		save_game()


func say(who: String, text: String) -> void:
	said.emit(who, text)


# --- Saves -------------------------------------------------------------------

func _shelf() -> SaveStore:
	if store == null:
		store = SaveStore.new()
	return store


## Whether it was kept.
func save_game() -> bool:
	_since_save = 0.0
	if not saving:
		return false
	_catch_up(_now())
	var ok := _shelf().save(session, _seen, Time.get_ticks_msec() / 1000.0)
	if not ok and not _couldnt:
		push_warning("Couldn't save the game")
		say("Not saved", "The game couldn't be saved. Is there room for it? It'll keep trying.")
	_couldnt = not ok
	return ok


## Loads the newest save that can be read, and counts the time since. Returns
## what it found: see SaveStore.load.
func load_game() -> String:
	var got := _shelf().load()
	if got.has("session"):
		_resume(got)
	else:
		new_game()
	return got.found


func _resume(got: Dictionary) -> void:
	_use(got.session, _now())
	if got.saved_at > 0.0:
		session.away(_seen - got.saved_at)


## Starts a new city, keeping the old one where go_back can find it.
func start_again() -> void:
	_keep_this_one()
	new_game()


## Puts the city you're about to leave aside, as it is this second and not as it
## was at the last autosave. At the title the shelf is ahead of what's in here.
func _keep_this_one() -> void:
	if playing:
		save_game()
	if saving:
		_shelf().keep_before()


## Leaves for the next city. Returns the reputation it paid, or 0 if it can't.
func sign_contract() -> int:
	var got := session.sign_contract()
	if got > 0:
		save_game()
	return got


## The game as a string to copy, with any time away counted up to now.
func export_code() -> String:
	_catch_up(_now())
	return SaveCodec.to_code(session, _now())


## Plays on from a copied string. Returns "" or why it couldn't, in which case
## nothing has changed.
func import_code(code: String) -> String:
	var got := SaveCodec.from_code(code)
	if got.has("error"):
		return SaveCodec.WHY[got.error]
	_keep_this_one()
	_resume(got)
	save_game()
	return ""


func can_go_back() -> bool:
	return saving and _shelf().has_before()


## Back to the city from before the last start again or loaded string.
func go_back() -> bool:
	if not can_go_back():
		return false
	if playing:
		save_game()    # This one's put in its place, so keep the last of it.
	return _shelf().go_back() and load_game() == SaveStore.FINE
