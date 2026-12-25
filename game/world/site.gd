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
## Where Dot and the crew stand, seen from the van: where, which way they face
## (degrees), and what they're doing.
const STAND := [[Vector3(-1.9, 0, 1.4), -100.0, "Idle_FoldArms_Loop"], [Vector3(-2.3, 0, -0.6), -60.0, "Idle_Loop"], [Vector3(-2.9, 0, 0.5), 80.0, "Idle_TalkingPhone_Loop"],
	[Vector3(-1.8, 0, -2.6), -120.0, "Idle_FoldArms_Loop"], [Vector3(-3.1, 0, -2.2), 40.0, "Idle_Loop"], [Vector3(-0.9, 0, 3.6), -30.0, "Idle_Loop"]]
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
## On the way to another city: what's here isn't to be saved over it.
var leaving := false
var people: Array[Person] = []
var _since := 0.0
var _survey := false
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
	for lot in Game.city.in_district(place):
		var h := House.make(lot, Street.lot_xform(place, lot.number), debris)
		h.warned.connect(_on_warned)
		h.fell.connect(_on_fell)
		houses.append(h)
		add_child(h)
	van = _make_van()
	add_child(van)
	van.global_transform = Street.parking_near(place, Vector3(-46, 0, 0))
	if empty:
		return
	_crew()
	Game.progress.changed.connect(_crew)
	Game.mopped.connect(_on_mopped)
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
	clipboard.closed.connect(_grab)
	pause = PauseMenu.new()
	add_child(pause)
	pause.closed.connect(_grab)
	player.looked_at.connect(hud.show_target)
	player.bounced.connect(hud.show_bounce)
	player.hands_changed.connect(hud.refresh_hands)
	player.use_pressed.connect(_use)
	Game.said.connect(hud.say)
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
		if not leaving:
			Game.save_game()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _begin() -> void:
	opening = null
	player.active = true
	player.camera.make_current()
	hud.visible = true
	_grab()
	if Game.progress.first_time("dot_start"):
		if Game.city.number > 0:
			Game.say(DOT, "Welcome to %s. Same as before: start small, and mind the trees." % Game.city.name())
		else:
			Game.say(DOT, "Start small. Anything left behind is ours to break, except the trees. If it doesn't break, come back stronger.")
	if place > 0 and Game.progress.first_time("dot_market" if place == 1 else "dot_place_%d" % place):
		Game.say(DOT, HERE_LINES[place])
	elif Game.sorted > 0.0:
		Game.say(DOT, "The crew sorted the rubble while you were away. That's %s." % Rules.money(Game.sorted))
	Game.sorted = 0.0


func _grab() -> void:
	if player and opening == null:
		hud.visible = true
		player.active = true
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if empty or opening or ending:
		return
	if event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		pause.open()
	elif event.is_action_pressed("clipboard"):
		get_viewport().set_input_as_handled()
		open_clipboard("me")
	elif event.is_action_pressed("survey"):
		survey(not _survey)


func open_clipboard(page: String) -> void:
	player.active = false
	hud.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	clipboard.open(page)


func at_van() -> bool:
	return player.global_position.distance_to(van.global_position) < VAN_REACH


func _use() -> void:
	var t := player.target
	if t and t.has_meta("thing") and (t.get_meta("house") as House).keeping(t.get_meta("thing")):
		take_keepsake(t.get_meta("house"))
	elif at_van() and Game.hand_in() > 0:
		Fx.at.play("buy", player.global_position, -8.0)
	elif at_van():
		open_clipboard("tools")
	elif player.armed():
		player.reload()


## Something a resident wants sent on: into your pocket, and then to the van.
func take_keepsake(h: House) -> void:
	var k := h.lot.letter
	Game.progress.mark(k, "pocket")
	h.take_letter()
	player.looked_at.emit(player.target)
	Fx.at.play("buy", player.global_position, -10.0, 0.8)
	Game.say(DOT, "%s. Drop it at the van and we'll send it up the hill." % Letters.keepsake(k))


## Packs up and drives to another district you have the permit for.
func travel(to: int) -> void:
	if to == place or to > Game.progress.district:
		return
	Game.progress.place = to
	Game.save_game()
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
	near = near.slice(0, OPEN_MOST)
	if far and far not in near:
		near = near.slice(0, OPEN_MOST - 1) + [far]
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

func _on_warned(h: House, seconds: float) -> void:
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
	player.shake(1.0)
	street.thin_skyline()
	hud.show_collapse(h, result)
	for p in people:
		p.cheer()
	LGPlaytest.moment("collapse", {"house": h.lot.number})
	if Game.progress.first_time("dot_fell"):
		Game.say(DOT, "One down. Three hundred and thirty-three to go. No rush.")
	elif Game.city.standing() == 0:
		_all_down()
	elif Game.city.in_district(place).all(func(l: Lot): return l.down):
		Game.say(DOT, DONE_LINES[place])
	elif Game.permit_open() and Game.progress.first_time("dot_permit_%d" % Game.progress.district):
		Game.say(DOT, "That's more than half of it. %s is yours when you can pay for the permit. It's on your map." % Catalog.district(Game.progress.district + 1).name)


## The last building's down, or you'd like to see it again.
func end() -> void:
	if ending or not is_inside_tree():
		return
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
	end()


func _on_mopped(lot: Lot) -> void:
	street.thin_skyline()
	if Game.city.standing() == 0:
		_all_down()
		return
	if Game.progress.first_time("dot_mop"):
		Game.say(DOT, "The crew have started finishing off %s. Half pay for you, no walking." % Catalog.district(lot.district()).name)


## Dot's always by the van; the crew turn up as you take them on.
func _crew() -> void:
	var want := mini(STAND.size(), 1 + Game.progress.level("crew"))
	while people.size() < want:
		var i := people.size()
		var p := Person.make(DOT if i == 0 else "Crew", i, STAND[i][2])
		van.add_child(p)
		p.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(STAND[i][1])), STAND[i][0])
		people.append(p)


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
