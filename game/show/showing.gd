class_name Showing
extends Node3D
## Keeps the scenery in step with the game: the depot, the crew, the town on the
## hill, the birds and the air. It listens to Game, reads the Session, and
## passes a Look on. It never changes either.

const EVERY := 0.4

var look: Look
var air: Atmosphere
var depot: Depot
var crew: Crew
var town: HillTown
var birds: Birds
var fleet: Fleet
var _stale := false
var _since := 0.0


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF    # It moves by the frame, if at all.
	air = Atmosphere.new()
	air.place = Game.progress.place
	depot = Depot.new()
	depot.position = Vector3(-72, 0, 12)
	crew = Crew.new()
	crew.position = depot.position
	town = HillTown.new()
	birds = Birds.new()
	fleet = Fleet.new()
	for n: Node in [air, depot, crew, town, birds, fleet]:
		add_child(n)
	refresh(true)
	Game.progress_changed.connect(func(): _stale = true)
	Game.fell.connect(_on_fell)
	Game.mopped.connect(func(_lot): _stale = true)
	Game.wrecked.connect(func(_lot): _stale = true)
	Game.warned.connect(func(_lot, _secs): _stale = true)
	Game.bought.connect(_on_bought)


## Brings everything up to date, with no fuss if it was like that already.
func refresh(at_once := false) -> void:
	_stale = false
	look = Look.of(Game.session)
	air.clear_to(look.here, at_once)
	for n: Node in [depot, crew, town, birds, fleet]:
		n.show_look(look, at_once)


func _process(delta: float) -> void:
	_since += delta
	if _stale and _since >= EVERY:
		_since = 0.0
		refresh()


func _on_fell(_lot: Lot, result: Dictionary) -> void:
	_stale = true
	if not result.get("machines", false):    # They'd never stop.
		crew.cheer()


func _on_bought(_what: String) -> void:
	_stale = true
