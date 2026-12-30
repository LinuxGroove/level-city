class_name Player
extends CharacterBody3D
## You: walking, looking and swinging. Hands and tools are Hands; what a hit
## does is House.

signal looked_at(body: Node3D)
signal bounced(row: Dictionary, why: String)
signal use_pressed
## Something happened to what you're holding: picked up, put down, reloaded.
signal hands_changed

const WALK := 4.2
const JUMP := 4.6
const REACH := 2.5
const EYES := 1.64
## How far round a hit Follow-through finds more to break.
const FOLLOW := 1.3
## How far off your aim a small thing can be and still be what you hit.
const AIM_HELP := 0.3
## Less of a wind-up than this is just a swing.
const HARDLY := 0.12
const GUN_REACH := 40.0
const LONG_REACH := 130.0
## Held against a thing rather than swung at it.
const STEADY := {"angle_grinder": "grind", "demolition_hammer": "knock"}
## How many charges are in the bag. Another's made up in the time a swing takes.
const BAGS := {"shaped_charges": 6, "implosion_plan": 12}
const STICK_TIME := 0.45
## Shotgun pellets and how far they spread, and what each does as a share of the shot.
const PELLETS := 8
const SPREAD := 0.085
const PELLET := 0.5
## How many shots before a reload, and how long that takes.
const MAGS := {"pistol": 12, "shotgun": 5, "assault_rifle": 30, "long_rifle": 5}
const RELOADS := {"pistol": 1.1, "shotgun": 1.7, "assault_rifle": 1.5, "long_rifle": 2.0}

var camera: Camera3D
var hands: Hands
var carry: Carry
var charges: Charges
var machine: Machine
## Off while a menu is up or during the opening.
var active := true
## What you'd hit, or nothing once it has gone, even before the next look.
var target: Node3D:
	get:
		return target if is_instance_valid(target) else null
var _target_id := 0
var target_point := Vector3.ZERO
var _target_out := Vector3.UP      ## Which way what you'd hit faces.
var _ray: RayCast3D
var _near: PhysicsShapeQueryParameters3D
## The house a gun is trained on, so Site can open it in time to be shot at.
var aimed: House
var wound := 0.0           ## How far back a heavy swing is, 0 to 1.
var rounds := {}           ## Gun id: shots left.
var _reloading := 0.0
var _swung_wind := 0.0
var _cool := 0.0
var _hit_in := -1.0
var _pitch := 0.0
var _step := 0.0
var _shake := 0.0
var _bob := 0.0
var _eyes := EYES          ## How high your eyes are now: higher in a cab.
var _eyes_to := EYES
var _bag := {}             ## Charge id: how many are made up.
var _zoom := 1.0


func _ready() -> void:
	collision_layer = Layers.PLAYER
	collision_mask = Layers.WORLD | Layers.STRUCTURE | Layers.THINGS
	floor_max_angle = deg_to_rad(52)
	floor_snap_length = 0.35
	var c := CollisionShape3D.new()
	var s := CapsuleShape3D.new()
	s.radius = 0.28
	s.height = 1.78
	c.shape = s
	c.position.y = 0.89
	add_child(c)
	camera = Camera3D.new()
	camera.position.y = EYES
	# You turn your head between physics ticks. It still rides on your body, which is smoothed.
	camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	camera.near = 0.04
	camera.far = 1600.0
	add_child(camera)
	camera.make_current()
	_ray = RayCast3D.new()
	_ray.target_position = Vector3(0, 0, -REACH)
	_ray.collision_mask = Layers.WORLD | Layers.STRUCTURE | Layers.THINGS | Layers.PROTECTED
	camera.add_child(_ray)
	_near = PhysicsShapeQueryParameters3D.new()
	var tube := CapsuleShape3D.new()
	tube.radius = AIM_HELP
	tube.height = REACH
	_near.shape = tube
	_near.collision_mask = Layers.THINGS
	hands = Hands.new()
	camera.add_child(hands)
	carry = Carry.new()
	camera.add_child(carry)
	charges = Charges.new()
	charges.player = self
	add_child(charges)
	charges.changed.connect(func(): hands_changed.emit())
	machine = Machine.new()
	camera.add_child(machine)
	_dress_hands()
	Game.progress_changed.connect(_on_progress)
	apply_settings()
	LGSettings.changed.connect(func(_s, _k, _v): apply_settings())


func _on_progress() -> void:
	if Game.progress.held != hands._held:
		wound = 0.0
		_reloading = 0.0
		_hit_in = -1.0
		if carry.full() and not Rules.is_hands(Game.progress.tool()) and not carry.put_down():
			carry.throw()    # A tool just bought needs a hand free.
	_dress_hands()
	(_near.shape as CapsuleShape3D).height = reach()    # A plan may have made it longer.


func _dress_hands() -> void:
	var p := Game.progress
	if p.held != hands._held:
		_take_up()
	if hands.fit(int(p.tools.get("work_gloves", 0)), int(p.tools.get(p.held, 0))):
		hands.jolt(1.0)
		if Fx.at:
			Fx.at.chips(camera.global_transform * Vector3(0.2, -0.15, -0.8), "cheer", 0.5)


func _take_up() -> void:
	var id := Game.progress.held
	machine.hold(id)
	hands.visible = machine.kind == ""
	hands.set_process(hands.visible)
	if hands.visible:
		hands.hold(id)
	else:
		hands._held = id
	var tube := _near.shape as CapsuleShape3D
	tube.height = reach()
	_near.transform = Transform3D.IDENTITY


## How far what you're holding gets.
func reach() -> float:
	if armed():
		return LONG_REACH if Game.progress.held == "long_rifle" else GUN_REACH
	return Machine.REACHES.get(Game.progress.held, REACH) * float(Game.progress.boosts().reach)


func armed() -> bool:
	return Game.progress.tool().gun


func apply_settings() -> void:
	camera.fov = float(LGSettings.get_value("play", "fov", 80.0))


func _unhandled_input(event: InputEvent) -> void:
	if not active:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var k := float(LGSettings.get_value("play", "mouse_sensitivity", 0.25)) * 0.0105 * _zoom
		_look(-event.relative.x * k, -event.relative.y * k)
	elif event.is_action_pressed("use"):
		use()
	elif event.is_action_pressed("reload"):
		reload()
	elif carry.full():
		pass    # No changing tools with your hands full.
	elif event.is_action_pressed("tool_next"):
		_step_tool(1)
	elif event.is_action_pressed("tool_back"):
		_step_tool(-1)
	else:
		for i in 9:
			if event.is_action_pressed("tool_%d" % (i + 1)) and i < Game.progress.rack().size():
				Game.progress.hold(Game.progress.rack()[i])


## Picks up, puts down, or whatever Site finds for it to do.
func use() -> void:
	if carry.full():
		if not carry.put_down():
			Fx.at.play("bounce", camera.global_position, -10.0)
		hands.carry(carry.full())
	elif Carry.can_take(target):
		carry.take(target)
		hands.carry(true)
		wound = 0.0
	else:
		use_pressed.emit()
		return
	hands_changed.emit()


func reload() -> void:
	if not armed() or _reloading > 0.0 or rounds_left() >= MAGS[Game.progress.held]:
		return
	_reloading = RELOADS[Game.progress.held] / float(Game.progress.boosts().reload)
	hands.reload(_reloading)
	Fx.at.play("reload", camera.global_position, -10.0)
	hands_changed.emit()


func rounds_left() -> int:
	return int(rounds.get(Game.progress.held, MAGS.get(Game.progress.held, 0)))


func _step_tool(by: int) -> void:
	var rack := Game.progress.rack()
	Game.progress.hold(rack[posmod(rack.find(Game.progress.held) + by, rack.size())])


func _look(yaw: float, pitch: float) -> void:
	if LGSettings.get_value("play", "invert_look", false):
		pitch = -pitch
	rotation.y += yaw
	_pitch = clampf(_pitch + pitch, -1.5, 1.5)
	camera.rotation.x = _pitch


## Points you somewhere, for scenes and tests.
func face(point: Vector3) -> void:
	var to := point - (global_position + Vector3.UP * _eyes)
	rotation.y = atan2(-to.x, -to.z)
	_pitch = atan2(to.y, Vector2(to.x, to.z).length())
	camera.rotation.x = _pitch
	reset_physics_interpolation()


func _physics_process(delta: float) -> void:
	var move := Vector2.ZERO
	if active:
		move = Input.get_vector("left", "right", "forward", "back")
		var stick := Input.get_vector("look_left", "look_right", "look_up", "look_down")
		var turn := float(LGSettings.get_value("play", "stick_sensitivity", 2.0)) * 1.5 * _zoom
		_look(-stick.x * absf(stick.x) * turn * delta, -stick.y * absf(stick.y) * turn * 0.75 * delta)
		if Input.is_action_just_pressed("jump") and is_on_floor():
			velocity.y = JUMP
	var pace := WALK * Game.progress.pace()
	var want := (global_basis * Vector3(move.x, 0, move.y)) * pace
	var grip := 14.0 if is_on_floor() else 4.0
	velocity.x = lerpf(velocity.x, want.x, minf(1.0, grip * delta))
	velocity.z = lerpf(velocity.z, want.z, minf(1.0, grip * delta))
	velocity.y -= 11.5 * delta
	move_and_slide()
	_sit()
	_steps(delta)
	_aim()
	_swinging(delta)


## Up in a cab your eyes are higher, as far as there's room overhead.
func _sit() -> void:
	_eyes_to = EYES
	if machine.kind != "":
		var from := global_position + Vector3.UP * 1.5
		var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.UP * 1.6, Layers.WORLD | Layers.STRUCTURE))
		_eyes_to = Machine.EYES if hit.is_empty() else clampf(hit.position.y - global_position.y - 0.25, EYES, Machine.EYES)


func _steps(delta: float) -> void:
	var speed := Vector2(velocity.x, velocity.z).length()
	if not is_on_floor() or speed < 0.6:
		return
	_step += speed * delta
	_bob += speed * delta * 3.4
	if _step > 1.9:
		_step = 0.0
		var floor_kind := "step_wood" if get_last_slide_collision() and get_last_slide_collision().get_collider().has_meta("house") \
				else "step_concrete" if Game.progress.place > 0 or fposmod(global_position.z + 6.0, 60.0) < 12.0 else "step_grass"
		Fx.at.play(floor_kind, global_position, -16.0)


## Looking down the long rifle's scope, not just raising it.
func scoped() -> bool:
	return Game.progress.held == "long_rifle" and _zoom < 0.45


func _process(delta: float) -> void:
	_shake = move_toward(_shake, 0.0, delta * 3.0)
	var bob := float(LGSettings.get_value("play", "bob", 0.0)) * 0.03 * sin(_bob)
	var shake := float(LGSettings.get_value("play", "shake", 0.0)) * _shake * 0.05
	_zoom = move_toward(_zoom, (0.3 if Game.progress.held == "long_rifle" else 0.72) if armed() and hands.aiming else 1.0, delta * 4.0)
	camera.fov = float(LGSettings.get_value("play", "fov", 80.0)) * _zoom
	hands.visible = machine.kind == "" and not scoped()
	_eyes = lerpf(_eyes, _eyes_to, minf(1.0, delta * 6.0))
	camera.position = Vector3(randf_range(-1, 1) * shake, _eyes + bob + randf_range(-1, 1) * shake, 0)


func shake(amount: float) -> void:
	_shake = maxf(_shake, amount)


## What you'd hit now: straight ahead, unless that's too tough for you and
## something close to it isn't.
func _aim() -> void:
	aimed = null
	var far := reach()
	_ray.target_position.z = -far
	_ray.force_raycast_update()
	var found: Node3D = null
	var stop := far
	if _ray.is_colliding():
		var b := _ray.get_collider() as Node3D
		target_point = _ray.get_collision_point()
		_target_out = _ray.get_collision_normal()
		stop = camera.global_position.distance_to(target_point)
		if b.has_meta("house") or b.has_meta("protected"):
			found = b
	if armed() and found == null and _ray.is_colliding() and _ray.get_collider().get_parent() is House:
		aimed = _ray.get_collider().get_parent()
	elif armed() and found and found.has_meta("house"):
		aimed = found.get_meta("house")
	if not armed() and not _breakable(found) and LGSettings.get_value("play", "aim_help", true):
		var best := AIM_HELP
		var eye := camera.global_position
		var ahead := -camera.global_basis.z
		_near.transform = camera.global_transform * Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 0, -far / 2))
		for r: Dictionary in get_world_3d().direct_space_state.intersect_shape(_near, 32):
			var b := r.collider as Node3D
			if not _breakable(b):
				continue
			var mid := (b.get_meta("house") as House).middle_of(b)
			var off := (mid - eye).cross(ahead).length()
			# Nothing well behind what the ray stopped at.
			if off < best and eye.distance_to(mid) < stop + 0.25:
				best = off
				found = b
				target_point = mid
				_target_out = (eye - mid).normalized()
	# Something freed counts as equal to nothing, so ask which it was.
	var id := found.get_instance_id() if found else 0
	if id != _target_id:
		_target_id = id
		target = found
		looked_at.emit(target)


func _breakable(body: Node3D) -> bool:
	if body == null or not body.has_meta("house"):
		return false
	var house: House = body.get_meta("house")
	return house.can_hit(body) and Game.progress.blocked_by(house.row_of(body)) == ""


func _swinging(delta: float) -> void:
	_cool -= delta
	if _hit_in >= 0.0:
		_hit_in -= delta
		if _hit_in < 0.0:
			_land()
	if _reloading > 0.0:
		_reloading -= delta
		if _reloading <= 0.0:
			rounds[Game.progress.held] = MAGS[Game.progress.held]
			hands_changed.emit()
	if not active:
		wind(0.0)
		carry.aiming = false
		hands.aiming = false
		return
	var back := Input.is_action_pressed("heavy")
	var steady := STEADY.has(Game.progress.held)
	hands.aiming = back and armed() or steady and Input.is_action_pressed("swing")
	if carry.full():
		if Input.is_action_just_pressed("swing") or carry.aiming and not back:
			throw()
		else:
			carry.aiming = back
	elif armed():
		if _cool <= 0.0 and _reloading <= 0.0 and Input.is_action_pressed("swing"):
			shoot()
	elif BAGS.has(Game.progress.held):
		_make_up(delta)
		if Input.is_action_just_pressed("heavy"):
			charges.set_off()
		elif _cool <= 0.0 and Input.is_action_pressed("swing"):
			stick_on()
	elif back and not steady and _cool <= 0.0:
		wind(wound + delta / Game.progress.wind_time())
	elif wound > 0.0:
		swing()
	elif _cool <= 0.0 and Input.is_action_pressed("swing"):
		swing()


## Draws back for a heavy swing. Swing to let it go.
func wind(to: float) -> void:
	if to >= 1.0 and wound < 1.0 and to > 0.0:
		Fx.at.play("swing", camera.global_position, -20.0, 0.6)
	wound = clampf(to, 0.0, 1.0)
	hands.wind(wound)
	machine.wind(wound)


func throw() -> Thrown:
	var t := carry.throw()
	hands.throw()
	_cool = 0.45
	Game.progress.tally("threw")
	hands_changed.emit()
	return t


## Starts a swing; it lands a moment later, when the hand gets there.
func swing() -> void:
	var tool := Game.progress.tool()
	var every := 1.0 / Game.progress.swings_per_second()
	_swung_wind = wound if wound > HARDLY else 0.0
	if _swung_wind >= 1.0:
		Game.progress.tally("heavy")
	wound = 0.0
	_cool = every
	if STEADY.has(tool.id):
		_hit_in = 0.0
		hands.kick(0.22 if tool.id == "angle_grinder" else 0.5)
		Fx.at.play(STEADY[tool.id], camera.global_position, -9.0)
		return
	if machine.kind != "":
		_hit_in = machine.swing(every, target_point if target else camera.global_position - camera.global_basis.z * reach() * 0.8)
		Fx.at.play("ram", camera.global_position, -9.0)
		return
	_hit_in = hands.swing(every)
	Fx.at.play("swing", camera.global_position, -17.0 + 5.0 * _swung_wind, (1.25 if tool.damage < 4 else 0.85) - 0.2 * _swung_wind)


func _land() -> void:
	_aim()
	if target == null:
		return
	var from := camera.global_position
	if target.has_meta("protected"):
		bounced.emit({}, "protected")
		Fx.at.play("bounce", target_point, -8.0)
		return
	var house: House = target.get_meta("house")
	var row := house.row_of(target)
	var why := Game.progress.blocked_by(row, _swung_wind)
	if not house.can_hit(target):
		why = "whole"
	if why != "" or house.falling:
		bounced.emit(row, why)
		Fx.at.play("bounce", target_point, -5.0, 1.3)
		hands.jolt(0.5)
		return
	if Game.progress.held == "angle_grinder":
		Fx.at.sparks(target_point, _target_out)
	var also := _others(house, target)
	_deal(house, target, target_point, from)
	for b: Node3D in also:
		if is_instance_valid(b) and not b.is_queued_for_deletion():
			_deal(house, b, b.global_position, from)
	looked_at.emit(target if target and not target.is_queued_for_deletion() else null)


func _deal(house: House, body: Node3D, at: Vector3, from: Vector3) -> void:
	var broke := house.hit(body, Game.progress.damage_to(house.row_of(body), "", _swung_wind), from, at)
	hands.jolt((0.25 if broke else 0.4) + 0.5 * _swung_wind)
	shake((0.5 if broke else 0.2) + 0.4 * _swung_wind)
	_rumble(broke)


func _rumble(broke: bool) -> void:
	if LGSettings.get_value("play", "rumble", true) and LGInput.is_gamepad():
		Input.start_joy_vibration(maxi(0, LGInput.last_menu_pad), 0.3, 0.7 if broke else 0.3, 0.12)


## The other things this swing reaches: the nearest to the first, of the same
## kind of target, that this tool can break.
func _others(house: House, first: Node3D) -> Array:
	var more := Game.progress.hits(_swung_wind) - 1
	if more <= 0:
		return []
	var q := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = FOLLOW * (2.0 if machine.kind != "" else 1.0)
	q.shape = ball
	q.transform.origin = target_point
	q.collision_mask = Layers.THINGS | Layers.STRUCTURE
	var found := []
	for r: Dictionary in get_world_3d().direct_space_state.intersect_shape(q, 32):
		var b: Node3D = r.collider
		if b == first or b in found or not b.has_meta("house") or b.get_meta("house") != house or not house.can_hit(b):
			continue
		if b.has_meta("thing") == first.has_meta("thing") and Game.progress.blocked_by(house.row_of(b), _swung_wind) == "":
			found.append(b)
	found.sort_custom(func(a: Node3D, b: Node3D): return a.global_position.distance_squared_to(target_point) < b.global_position.distance_squared_to(target_point))
	return found.slice(0, more)


# --- Charges -----------------------------------------------------------------

func charges_left() -> int:
	return int(_bag.get(Game.progress.held, bag_size()))


## How many charges you can carry at once.
func bag_size() -> int:
	return roundi(BAGS.get(Game.progress.held, 0) * float(Game.progress.boosts().bag))


func _make_up(delta: float) -> void:
	var id := Game.progress.held
	var had := charges_left()
	_bag[id] = minf(bag_size(), float(_bag.get(id, bag_size())) + delta * Game.progress.swings_per_second())
	if charges_left() != had:
		hands_changed.emit()


## Puts a charge on what you're looking at. Nothing happens till you set them off.
func stick_on() -> void:
	_cool = STICK_TIME
	if target == null or charges.going:
		return
	if charges_left() < 1:
		Fx.at.play("no", camera.global_position, -14.0)
		return
	if target.has_meta("protected"):
		bounced.emit({}, "protected")
		return
	var house: House = target.get_meta("house")
	var row := house.row_of(target)
	var why := Game.progress.blocked_by(row)
	if why != "" or not house.can_hit(target) or house.falling:
		bounced.emit(row, why if why != "" else "whole")
		Fx.at.play("bounce", target_point, -5.0, 1.3)
		return
	hands.swing(STICK_TIME * 2.0)
	_bag[Game.progress.held] = float(_bag.get(Game.progress.held, bag_size())) - 1.0
	charges.place(target, target_point, _target_out)


# --- Guns --------------------------------------------------------------------

## One shot, from the camera rather than the muzzle, so it lands where the dot
## is. Guns break things and glass, never walls.
func shoot() -> void:
	var tool := Game.progress.tool()
	if target and target.has_meta("person"):
		return    # Never at people.
	if rounds_left() <= 0:
		reload()
		return
	rounds[tool.id] = rounds_left() - 1
	_cool = 1.0 / Game.progress.swings_per_second()
	Fx.at.play(tool.id, camera.global_position, -4.0)
	Fx.at.flash(hands.muzzle())
	hands.kick(1.0 if tool.id in ["shotgun", "long_rifle"] else 0.35 if tool.id == "assault_rifle" else 0.6)
	shake(0.3)
	_rumble(tool.id in ["shotgun", "long_rifle"])
	var struck := {}    # Body: how much of a shot it takes.
	var where := {}
	if tool.id == "shotgun":
		var spread := SPREAD * (0.6 if hands.aiming else 1.0)
		for i in PELLETS:
			var off := Vector2.RIGHT.rotated(i * TAU / PELLETS + randf() * 0.5) * sqrt((i % 4 + randf()) / 4.0) * spread
			_trace((-camera.global_basis.z + camera.global_basis.x * off.x + camera.global_basis.y * off.y).normalized(), PELLET, struck, where)
	else:
		_trace(-camera.global_basis.z, 1.0, struck, where)
	var order := struck.keys()
	order.sort_custom(func(a: Node3D, b: Node3D): return struck[a] > struck[b])
	var left := Game.progress.hits()
	var from := camera.global_position
	for b: Node3D in order:
		if not is_instance_valid(b) or b.is_queued_for_deletion():
			continue
		var house: House = b.get_meta("house")
		var row := house.row_of(b)
		var why := Game.progress.blocked_by(row)
		if left <= 0 or house.falling or b.has_meta("panel") and row != House.GLASS:
			continue
		if why != "":
			if b == target:
				bounced.emit(row, why)
			Fx.at.play("bounce", where[b], -5.0, 1.3)
			continue
		left -= 1
		house.hit(b, Game.progress.damage_to(row) * minf(1.0, struck[b]), from, where[b], true)
	hands_changed.emit()
	if rounds_left() <= 0:
		reload()


## Follows a shot to what it hits, through one pane of glass.
func _trace(ahead: Vector3, share: float, struck: Dictionary, where: Dictionary) -> void:
	var eye := camera.global_position
	var q := PhysicsRayQueryParameters3D.create(eye, eye + ahead * reach(), Layers.WORLD | Layers.STRUCTURE | Layers.THINGS | Layers.PROTECTED)
	for i in 2:
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if hit.is_empty():
			return
		var b := hit.collider as Node3D
		if not b.has_meta("house"):
			Fx.at.dust(hit.position, 0.25)
			return
		struck[b] = struck.get(b, 0.0) + share
		where[b] = hit.position
		if (b.get_meta("house") as House).row_of(b).material != "glass":
			Fx.at.dust(hit.position, 0.25)
			return
		q.exclude = [b.get_rid()]
