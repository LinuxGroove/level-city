class_name Ending
extends CanvasLayer
## The last building's down. A look round what's left, the sign the residents
## put up, the credits, and what Dot's got next.

const TIME := 7.0
const CAPTIONS := [
	"That was the last of it.",
	"Nobody had heard the wind in Saltmere for three hundred years.",
	"The grass came first. Then the birds. Then, one Sunday, everybody else.",
	"They'd left something on the hill road.",
]
## Where the camera is and what it looks at, as shares of the district's size.
const VIEWS := [
	[Vector3(0.0, 14, 0.62), Vector3(0.1, 2, 0.0)], [Vector3(-0.35, 1.7, 0.1), Vector3(0.3, 4, -0.1)],
	[Vector3(-0.2, 26, -0.55), Vector3(0.1, 0, 0.3)],
]
const SIGN := "Thank you.\nMind the step."
const ROLL := 46.0

var site: Site
var _camera: Camera3D
var _text: Label
var _plate: ColorRect
var _at := -1
var _left := 0.0
var _sign_at := Transform3D.IDENTITY
var _roll: Control
var _page: PanelContainer
var _col: VBoxContainer


func _ready() -> void:
	layer = 30
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_camera = Camera3D.new()
	_camera.fov = 58
	_camera.far = 1600
	_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_camera)
	_camera.make_current()
	for h in site.houses:
		h.lot.cleared_at = minf(h.lot.cleared_at, Game.progress.played - Garden.TREES)
		h._garden.refresh()
	_put_up_sign()
	_plate = ColorRect.new()
	_plate.color = SiteTheme.NAVY
	add_child(_plate)
	_plate.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_plate.offset_top = -120
	_text = SiteTheme.label("", 25, SiteTheme.TEXT, false)
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(_text)
	_text.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_text.offset_top = -110
	_text.offset_bottom = -20
	_next()


## Two posts and a painted board, by the first road, facing the way in.
func _put_up_sign() -> void:
	var round_it := Street.bounds(site.place)
	var at := Vector3(round_it.position.x + 12.0, 0, round_it.get_center().y)
	var sign := Node3D.new()
	site.add_child(sign)
	sign.global_transform = Transform3D(Basis(Vector3.UP, -PI / 2 + 0.25), at)
	_sign_at = sign.global_transform
	for q: Array in [[Vector3(0.12, 2.2, 0.12), Vector3(-1.2, 1.1, 0), "wood"], [Vector3(0.12, 2.2, 0.12), Vector3(1.2, 1.1, 0), "wood"],
			[Vector3(2.9, 1.15, 0.06), Vector3(0, 1.6, 0.08), "skirting"]]:
		var m := MeshInstance3D.new()
		m.mesh = Kit.box_mesh(q[0], q[2])
		m.position = q[1]
		sign.add_child(m)
	var words := Label3D.new()
	words.text = SIGN
	words.font = SiteTheme.sign_font
	words.font_size = 96
	words.pixel_size = 0.0036
	words.modulate = SiteTheme.NAVY
	words.outline_size = 0
	words.position = Vector3(0, 1.6, 0.115)
	sign.add_child(words)


func _next() -> void:
	_at += 1
	if _at >= CAPTIONS.size():
		_credits()
		return
	_left = TIME
	_text.text = CAPTIONS[_at].replace("Saltmere", Game.city.name())
	_text.modulate.a = 0.0
	create_tween().tween_property(_text, "modulate:a", 1.0, 0.5)


func _process(delta: float) -> void:
	_left -= delta
	var drift := (TIME - _left) / TIME - 0.5
	if _at < VIEWS.size():
		var v: Array = VIEWS[_at]
		var from := _spot(v[0])
		var to := _spot(v[1])
		var side := (to - from).normalized().cross(Vector3.UP)
		_camera.look_at_from_position(from + side * drift * 3.0, to)
	else:
		_camera.look_at_from_position(_sign_at * Vector3(0.7, 1.7, lerpf(5.4, 4.4, clampf(drift + 0.5, 0, 1))), _sign_at * Vector3(0, 1.75, 0))
	if _roll:
		_roll.position.y -= delta * ROLL
		if _roll.position.y + _roll.size.y < 0.0:
			_offer()
	elif _left <= 0.0 and _page == null:
		_next()


func _spot(share: Vector3) -> Vector3:
	var r := Street.bounds(site.place)
	return Vector3(r.get_center().x + share.x * r.size.x, share.y, r.get_center().y + share.z * r.size.y)


func _input(event: InputEvent) -> void:
	if _page:
		return
	if event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		_offer()
	elif event.is_pressed() and not event.is_echo() and (event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton):
		get_viewport().set_input_as_handled()
		if _roll:
			_offer()
		else:
			_next()


# --- Credits -----------------------------------------------------------------

## What the credits say, as [text, size, colour].
static func lines() -> Array:
	var p := Game.progress
	var out := [[GameConfig.TITLE, 64, SiteTheme.YELLOW], ["%s, taken down by hand" % Game.city.name(), 22, SiteTheme.TEXT], ["", 30, SiteTheme.TEXT],
		["Sent up the hill", 26, SiteTheme.YELLOW]]
	for k in Letters.ALL.size():
		if Letters.keepsake(k) != "" and p.state_of(k) == "done":
			out.append([Letters.keepsake(k), 21, SiteTheme.TEXT])
			out.append(["%s:  %s" % [Letters.ALL[k][1], Letters.ALL[k][3]], 17, SiteTheme.DIM])
	var broken := 0
	for id: String in p.broken:
		broken += int(p.broken[id]) if not Catalog.thing(id).building else 0
	var hours := int(p.played / 3600.0)
	out.append_array([["", 30, SiteTheme.TEXT], ["The job", 26, SiteTheme.YELLOW], ["%d buildings" % Game.city.lots.size(), 21, SiteTheme.TEXT],
		["%s things broken by hand" % _commas(broken), 21, SiteTheme.TEXT], ["%s earned" % Rules.money(p.earned), 21, SiteTheme.TEXT],
		["Best chain x%.2f" % p.best_chain, 21, SiteTheme.TEXT], ["%d h %02d min" % [hours, int(p.played / 60.0) % 60], 21, SiteTheme.TEXT], ["", 30, SiteTheme.TEXT],
		["Models and animation", 26, SiteTheme.YELLOW], ["Quaternius", 21, SiteTheme.TEXT], ["Kenney", 21, SiteTheme.TEXT],
		["", 12, SiteTheme.TEXT], ["Made with Godot by LinuxGroove", 21, SiteTheme.TEXT], ["", 60, SiteTheme.TEXT], ["No trees were harmed.", 21, SiteTheme.DIM]])
	return out


static func _commas(n: int) -> String:
	var s := str(n)
	return s.left(-3) + "," + s.right(3) if s.length() > 3 else s


func _credits() -> void:
	_text.visible = false
	_plate.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_plate.color = Color(SiteTheme.NAVY, 0.72)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	for l: Array in lines():
		var t := SiteTheme.label(l[0], l[1], l[2], l[1] > 25)
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		t.custom_minimum_size.x = 760
		col.add_child(t)
	add_child(col)
	var wide := get_viewport().get_visible_rect().size
	col.position = Vector2((wide.x - 760) / 2.0, wide.y)
	_roll = col


# --- What's next -------------------------------------------------------------

func _offer() -> void:
	if _roll:
		_roll.queue_free()
		_roll = null
	_text.visible = false
	_plate.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_plate.color = Color(SiteTheme.NAVY, 0.72)
	Game.earn_reputation()
	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(centre)
	_page = PanelContainer.new()
	_page.add_theme_stylebox_override("panel", SiteTheme.box(Color(SiteTheme.NAVY, 0.97), 26))
	centre.add_child(_page)
	_col = VBoxContainer.new()
	_col.add_theme_constant_override("separation", 10)
	_page.add_child(_col)
	LGScreenFit.center(_page)
	_fill()


func _fill() -> void:
	for c in _col.get_children():
		_col.remove_child(c)
		c.queue_free()
	var p := Game.progress
	var next: String = City.NAMES[(Game.city.number + 1) % City.NAMES.size()]
	_col.add_child(SiteTheme.label("Dot:  There's another one.", 28, SiteTheme.YELLOW))
	var t := SiteTheme.label("%s, along the coast. Same mine, same trouble. Everything there costs more and pays more. You start with your hands again, and whatever your reputation gets you." % next, 18, SiteTheme.TEXT, false)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.custom_minimum_size.x = 640
	_col.add_child(t)
	_col.add_child(SiteTheme.label("Reputation  %d" % p.reputation, 20, SiteTheme.YELLOW))
	for id: String in Progress.PERKS:
		var perk: Array = Progress.PERKS[id]
		var b := LGUi.button("%s   ·   %s" % [perk[0], "yours" if p.perks.has(id) else str(perk[1])], _take.bind(id), 640)
		b.disabled = p.perks.has(id) or p.reputation < int(perk[1])
		_col.add_child(b)
	_col.add_child(Control.new())
	_col.add_child(LGUi.button("Go to %s" % next, _go, 640))
	_col.add_child(LGUi.button("Stay here a while", _stay, 640))
	LGUi.focus_first(_col)


func _take(id: String) -> void:
	if Game.progress.buy_perk(id):
		Game.save_game()
		_fill()


func _go() -> void:
	Game.next_city()
	site.leaving = true
	LGScenes.change_scene("res://game/world/site.tscn")


func _stay() -> void:
	Game.save_game()
	site.ending_over()
	queue_free()
