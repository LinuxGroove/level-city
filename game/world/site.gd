class_name Site
extends Node3D
## A district with you in it: puts the houses on their lots, opens the ones
## you're near, parks the van, and joins the player to the screens.

const OPEN_AT := 9.0
const CLOSE_AT := 14.0
const OPEN_MOST := 3
const VAN_REACH := 4.2
const VAN_FOLLOWS := 38.0
const DOT := "Dot"
## Where Dot stands by the van, and which way they face. The crew are at the depot.
const DOT_AT := Vector3(-1.9, 0, 1.4)
const DOT_FACES := -100.0
## What Dot says when you first get somewhere, and when it's all down.
const HERE_LINES := ["", "Market Row. The brick at the back holds a shop up; the glass at the front is just for you. There's breaching gear in the van, if you want it.",
	"Old Town. Four storeys each, and all of it on the ground floor walls. The cars are ours too. Nobody came back for them.",
	"The Works. The brick's only there for the rain: it's the steel posts that hold the roof. The chimneys want a proper charge.",
	"Midtown. Twelve concrete columns under every one. Set your charges, step back, and set them off together.",
	"The Spires. The big ones. It's the piers in the core that matter. Take your time; they've stood empty nine years."]
const DONE_LINES := ["That's Maple Court. Listen to that. Birds.", "That's the whole Row. You can see the hill from here now.",
	"Old Town's gone back to being a hill with a road on it. I grew up three doors from that last one.", "The Works. First quiet shift it's ever had.",
	"Midtown. You can see right across the canal.", "That's the last of it."]
const WATCHES := ["wood", "glass"]

## Just the place, with nobody in it, for the title screen.
var empty := false
var place := 0             ## Which district.
var street: Street
var debris: Debris
var houses: Array[House] = []
var player: Player
var hud: Hud
var clipboard: Clipboard
var pause: PauseMenu
var van: Node3D
var opening: Opening
var ending: Ending
var dot: Person
var _since := 0.0
var _survey := false
var showing: Showing
var overlook: Overlook
var _marks: Array[MeshInstance3D] = []


func _ready() -> void:
	if not empty:
		place = Game.progress.place
	street = Street.new()
	street.place = place
	add_child(street)
	debris = Debris.new()
	add_child(debris)
	add_child(Fx.new())
	add_child(Batch.new())
	for lot in Game.city.in_district(place):
		var h := House.make(lot, Street.lot_xform(place, lot.number), debris)
		h.fell.connect(_on_fell)
		houses.append(h)
		add_child(h)
	showing = Showing.new()
	add_child(showing)
	van = _make_van()
	add_child(van)
	van.global_transform = Street.parking_near(place, Vector3(-46, 0, 0))
	if empty:
		return
	dot = Person.make(DOT, 0, "Idle_FoldArms_Loop")
	van.add_child(dot)
	dot.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(DOT_FACES)), DOT_AT)
	Game.mopped.connect(_on_mopped)
	Game.wrecked.connect(_on_wrecked)
	Game.rubble_sorted.connect(_tell_sorted)
	Game.worked_away.connect(_tell_sorted)
	player = Player.new()
	add_child(player)
	player.global_position = Vector3(-49, 0.1, -3.2)
	player.face(houses[0].global_position + Vector3(0, 1.6, 4))
	hud = Hud.new()
	add_child(hud)
	hud.site = self
	clipboard = Clipboard.new()
	add_child(clipboard)
	clipboard.site = self
	clipboard.opened.connect(hud.make_room)
	clipboard.closed.connect(func():
		hud.make_room("")
		_grab())
	hud.rails.picked.connect(func(page: String): open_clipboard(page))
	pause = PauseMenu.new()
	add_child(pause)
	pause.closed.connect(_grab)
	player.looked_at.connect(hud.show_target)
	player.bounced.connect(hud.show_bounce)
	player.hands_changed.connect(hud.refresh_hands)
	player.use_pressed.connect(_use)
	Game.said.connect(hud.say)
	Game.warned.connect(_on_warned)
	Game.job_offered.connect(_on_job)
	LGFocusPause.watch(self, pause.open)
	LGPlaytest.follow(player)
	Game.playing = true
	_open_near()
	if Game.progress.first_time("opening") and not OS.get_cmdline_user_args().has("--play"):
		player.active = false
		opening = Opening.new()
		add_child(opening)
		opening.finished.connect(_begin)
	else:
		_begin()


func _exit_tree() -> void:
	if not empty:
		Game.playing = false
		# Anything still in your hands or in the air goes back where it was.
		for h in houses:
			h.lot.out.clear()
		Game.session.settle()    # One still creaking comes down as you go.
		Game.save_game()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _begin() -> void:
	opening = null
	player.active = true
	player.camera.make_current()
	hud.visible = true
	_grab()
	if Game.progress.first_time("dot_start"):
		Game.say(DOT, "Start small. Anything left behind is ours to break, except the trees. If it doesn't break, come back stronger.")
	if Game.session.career.city > 1 and Game.progress.first_time("dot_city"):
		Game.say(DOT, "%s. Same trouble underneath, tougher brick on top. They've heard of you here: see what your name gets you, on the clipboard." % Career.city_name(Game.session.career.city))
	if place > 0 and Game.progress.first_time("dot_market" if place == 1 else "dot_place_%d" % place):
		Game.say(DOT, HERE_LINES[place])
	else:
		_tell_sorted()


func _tell_sorted() -> void:
	if opening or Game.sorted <= 0.0 and Game.away_work[0] == 0:
		return
	var lines: Array[String] = []
	if Game.sorted > 0.0:
		lines.append("The crew sorted the rubble while you were away. That's %s." % Num.money(Game.sorted))
	if Game.away_work[0] > 0:
		lines.append("The machines brought down %d building%s%s. That's %s." % [Game.away_work[0], "" if Game.away_work[0] == 1 else "s",
			" as well" if Game.sorted > 0.0 else " while you were away", Num.money(Game.away_work[1])])
	Game.say(DOT, " ".join(lines))
	Game.sorted = 0.0
	Game.away_work = [0, 0.0]


func _grab() -> void:
	if player and opening == null and ending == null:
		hud.visible = true
		player.active = true
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if empty or opening or overlook or ending:
		return
	if event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		pause.open()
	elif event.is_action_pressed("clipboard"):
		get_viewport().set_input_as_handled()
		open_clipboard(clipboard.page)
	elif event.is_action_pressed("survey"):
		survey(not _survey)
	else:
		for p in Clipboard.PAGES:
			if event.is_action_pressed("page_" + p.id):
				get_viewport().set_input_as_handled()
				open_clipboard(p.id)


## A page at the side of the screen, or away with it if it's the one that's up.
func open_clipboard(page: String) -> void:
	player.active = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	clipboard.toggle(page)


## Up in the air for a look round. You stay where you are.
func look_from_above() -> void:
	if overlook:
		return
	player.active = false
	hud.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	overlook = Overlook.new()
	overlook.start(place, player.global_position, player.rotation.y)
	add_child(overlook)
	overlook.closed.connect(func():
		overlook = null
		player.camera.make_current()
		_grab())


func at_van() -> bool:
	return player.global_position.distance_to(van.global_position) < VAN_REACH


func _use() -> void:
	var t := player.target
	if t and t.has_meta("thing") and (t.get_meta("house") as House).keeping(t.get_meta("thing")):
		take_keepsake(t.get_meta("house"))
	elif at_van() and Game.session.hand_in() > 0:
		Fx.at.play("buy", player.global_position, -8.0)
	elif at_van():
		open_clipboard("tools")
	elif player.armed():
		player.reload()


## Something a resident wants sent on: into your pocket, and then to the van.
func take_keepsake(h: House) -> void:
	var k := h.lot.letter
	Game.session.take_keepsake(h.lot)
	h.take_letter()
	player.looked_at.emit(player.target)
	Fx.at.play("buy", player.global_position, -10.0, 0.8)
	Game.say(DOT, "%s. Drop it at the van and we'll send it up the hill." % Letters.keepsake(k))


## Packs up and drives to another district you have the permit for.
func travel(to: int) -> void:
	if not Game.session.travel(to):
		return
	Game.save_game()
	LGScenes.change_scene("res://game/world/site.tscn")


## There's another game in Game now: a save was loaded. Makes the place again.
func start_over() -> void:
	player.carry.put_down()
	LGScenes.change_scene("res://game/world/site.tscn")


## Leaves for the next city, with everything still in this one's hands put down.
func sign_contract() -> void:
	player.carry.put_down()
	if Game.sign_contract() > 0:
		LGPlaytest.event("signed", {"city": Game.session.career.city})
		LGScenes.change_scene("res://game/world/site.tscn")


## The nearest house still up, or null.
func nearest_house(point: Vector3) -> House:
	var best: House = null
	var how := INF
	for h in houses:
		if not h.lot.down:
			var d := distance_to(h, point)
			if d < how:
				how = d
				best = h
	return best


## From a point to a building's walls, or the edge of its yard, along the ground.
static func distance_to(h: House, point: Vector3) -> float:
	var p := h.to_local(point)
	var out := h.lot.get_plan().reach()
	return Vector2(maxf(0, absf(p.x) - out.x), maxf(0, absf(p.z) - out.y)).length()


func _process(delta: float) -> void:
	_since += delta
	if empty or _since < 0.2:
		return
	_since = 0.0
	_open_near()
	if player.global_position.y < -8.0:
		player.global_position = Vector3(player.global_position.x, 1.0, player.global_position.z)
	if van.global_position.distance_to(player.global_position) > VAN_FOLLOWS and not _in_view(van.global_position):
		var spot := Street.parking_near(place, player.global_position)
		if not _in_view(spot.origin):
			van.global_transform = spot


func _in_view(point: Vector3) -> bool:
	return player.camera.is_position_in_frustum(point + Vector3.UP)


func _open_near() -> void:
	var at := player.global_position
	var near := houses.filter(func(h: House): return not h.lot.down and distance_to(h, at) < OPEN_AT)
	# One you've a gun trained on counts as near, so there's something to hit.
	var far: House = player.aimed if player.hands.aiming and player.aimed and not player.aimed.lot.down else null
	near.sort_custom(func(a: House, b: House): return distance_to(a, at) < distance_to(b, at))
	# Machines keep off whatever you're at.
	var yours: Array[Lot] = []
	for h: House in near:
		yours.append(h.lot)
	near = near.slice(0, OPEN_MOST)
	if far and far not in near:
		near = near.slice(0, OPEN_MOST - 1) + [far]
	for h in houses:
		if h.is_open and h.lot not in yours:
			yours.append(h.lot)
	Game.session.yours = yours
	for h in houses:
		if player.charges.on(h):
			continue
		if h.is_open and h not in near and (distance_to(h, at) > CLOSE_AT or near.size() >= OPEN_MOST):
			h.close()
	for h: House in near:
		if not h.is_open:
			h.open()
			if _survey:
				survey(true)


# --- Survey ------------------------------------------------------------------

## Shows the walls that hold the nearest house up, through everything.
func survey(on: bool) -> void:
	for m in _marks:
		if is_instance_valid(m):
			m.queue_free()
	_marks.clear()
	_survey = on
	hud.show_survey(on)
	var h := nearest_house(player.global_position)
	if not on or h == null or not h.is_open:
		return
	for i in h.structure.supports:
		if h.lot.walls_gone.has(i):
			continue
		var p: Dictionary = h.lot.plan.panels[i]
		var m := MeshInstance3D.new()
		var box := BoxMesh.new()
		var mass: bool = p.kind == "mass"
		box.size = p.size + Vector3(0.06, -0.1, 0.06) if mass else Vector3(p.width - 0.12, p.tall - 0.1, 0.26)
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(1.0, 0.77, 0.18, 0.17)
		mat.no_depth_test = true
		box.material = mat
		m.mesh = box
		h.add_child(m)
		m.transform = p.xform * Transform3D(Basis.IDENTITY, Vector3(0, p.tall / 2.0, 0.0 if mass else -0.1))
		_marks.append(m)


# --- Houses coming down --------------------------------------------------------

func _on_warned(lot: Lot, seconds: float) -> void:
	var i := houses.find_custom(func(o: House): return o.lot == lot)
	if i < 0 or not houses[i].is_open:
		return    # In another district, or too far off to be near.
	var h := houses[i]
	survey(false)
	hud.countdown(seconds)
	if Game.progress.first_time("dot_warn"):
		Game.say(DOT, "That's the last wall it was standing on. Out you come. Quickly!")
	await get_tree().create_timer(seconds - 0.25, false).timeout
	if is_instance_valid(h) and h.contains(player.global_position, 1.5):
		# Nothing can hurt you: you're simply already outside.
		player.global_position = h.safe_spot()
		player.velocity = Vector3.ZERO
		player.face(h.global_position + Vector3.UP * 3)


func _on_fell(h: House, result: Dictionary) -> void:
	street.thin_skyline()
	var machines: bool = result.get("machines", false)
	player.shake(clampf(1.0 - distance_to(h, player.global_position) / 80.0, 0.0, 1.0) if machines else 1.0)
	if not machines:
		hud.show_collapse(h, result)
		dot.cheer()
		LGPlaytest.moment("collapse", {"house": h.lot.number})
	if machines and Game.progress.first_time("dot_machines"):
		Game.say(DOT, "There goes one nobody laid a hand on. They'll keep off whatever you're working on.")
	elif not machines and Game.progress.first_time("dot_fell"):
		Game.say(DOT, "One down by hand. %d to go. No rush." % Game.city.standing())
	elif Game.city.standing() == 0:
		_all_down()
	elif Game.city.in_district(place).all(func(l: Lot): return l.down):
		Game.say(DOT, DONE_LINES[place])
	elif Game.session.can_sign() and Game.progress.first_time("dot_sign"):
		Game.say(DOT, "There's another city down the coast with the same trouble. Stay and finish, or sign for it now: it's on your clipboard, under Reputation.")
	elif Game.session.permit_open() and Game.progress.first_time("dot_permit_%d" % Game.progress.district):
		Game.say(DOT, "That's more than half of it. %s is yours when you can pay for the permit. It's on your map." % Catalog.district(Game.progress.district + 1).name)


func _on_job(_job: Dictionary) -> void:
	Fx.at.play("buy", player.global_position, -10.0, 0.8)
	if Game.progress.first_time("dot_job"):
		Game.say(DOT, "Rush job for you, up on the left. Do it in time and there's a bonus in it.")


## The last building's down, or you'd like to see it again.
func end() -> void:
	if ending or not is_inside_tree():
		return
	if clipboard.is_open:
		clipboard.close()
	if overlook:
		overlook.close()
	player.active = false
	hud.visible = false
	street.thin_skyline()
	Game.save_game()
	ending = Ending.new()
	ending.site = self
	add_child(ending)


func ending_over() -> void:
	ending = null
	player.camera.make_current()
	_grab()


func _all_down() -> void:
	Game.say(DOT, DONE_LINES[-1])
	await get_tree().create_timer(8.0, false).timeout
	if Game.city.standing() == 0:    # You may have signed for another by now.
		end()


## Machines finished one off without a countdown: in another district, or in this
## one while you were away.
func _on_wrecked(lot: Lot) -> void:
	for h in houses:
		if h.lot == lot:
			h.gone()
	street.thin_skyline()
	if Game.city.standing() == 0:
		_all_down()


func _on_mopped(lot: Lot) -> void:
	street.thin_skyline()
	if Game.city.standing() == 0:
		_all_down()
		return
	if Game.progress.first_time("dot_mop"):
		Game.say(DOT, "The crew have started finishing off %s. Half pay for you, no walking." % Catalog.district(lot.district()).name)


func _make_van() -> Node3D:
	var b := StaticBody3D.new()
	b.name = "Van"
	b.collision_layer = Layers.WORLD | Layers.PROTECTED
	b.collision_mask = 0
	var m := MeshInstance3D.new()
	m.mesh = Kit.mesh("res://assets/street/van.glb")
	b.add_child(m)
	Kit.box_shape(b, Vector3(2.4, 2.8, 5.4), Vector3(0, 1.4, 0))
	return b
