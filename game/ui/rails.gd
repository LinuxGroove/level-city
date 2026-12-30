class_name Rails
extends Control
## The tabs down both sides of the screen: what's on each page, the key that
## opens it, and a glowing count when there's something on it you can afford.

signal picked(page: String)

const WIDTH := 92
const EDGE := 22
const TOP := 352
const LOOK := 0.25         ## Seconds between counts of what you can afford.

var _tabs := {}            ## Page: {"button", "icon", "name", "key", "badge", "number"}
var _open := ""
var _stale := true
var _since := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	for side: String in ["left", "right"]:
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 8)
		col.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(col)
		col.set_anchors_and_offsets_preset(PRESET_TOP_LEFT if side == "left" else PRESET_TOP_RIGHT)
		col.offset_left = EDGE if side == "left" else -EDGE - WIDTH
		col.offset_right = col.offset_left + WIDTH
		col.offset_top = TOP
		for p: Dictionary in Clipboard.PAGES:
			if p.side == side:
				col.add_child(_tab(p))
	var stale := func(): _stale = true
	Game.progress_changed.connect(stale)
	Game.fell.connect(stale.unbind(2))
	LGInput.device_changed.connect(_on_device)
	_on_device("")


func _tab(p: Dictionary) -> Control:
	var glass := Glass.make(0)
	glass.custom_minimum_size = Vector2(WIDTH, 56)
	var b := Button.new()
	b.name = p.id
	b.focus_mode = FOCUS_NONE    # A controller changes page with its shoulder buttons.
	b.tooltip_text = p.tip
	b.pressed.connect(func():
		LGUi.click()
		picked.emit(p.id))
	glass.add_child(b)
	var icon := Icon.make(p.id)
	b.add_child(icon)
	icon.position = Vector2(WIDTH / 2.0 - 10, 9)
	var name := SiteTheme.label(p.name, 13)
	name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.add_child(name)
	name.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	name.offset_top = -22
	name.offset_bottom = -5
	var key := SiteTheme.label(LGInput.label_for_action("page_" + p.id), 12, SiteTheme.DIM)
	b.add_child(key)
	key.position = Vector2(8, 5)
	var badge := PanelContainer.new()
	badge.mouse_filter = MOUSE_FILTER_IGNORE
	var look := SiteTheme.box(SiteTheme.YELLOW, 1, 6)
	look.set_corner_radius_all(11)
	look.shadow_color = Color(SiteTheme.YELLOW, 0.5)
	look.shadow_size = 8
	badge.add_theme_stylebox_override("panel", look)
	badge.visible = false
	var number := SiteTheme.label("", 13, SiteTheme.NAVY)
	number.custom_minimum_size.x = 10
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.add_child(number)
	b.add_child(badge)
	badge.position = Vector2(WIDTH - 30, 5)
	_tabs[p.id] = {"button": b, "icon": icon, "name": name, "key": key, "badge": badge, "number": number, "look": look}
	_paint(p.id)
	return glass


func _on_device(_family: String) -> void:
	for id: String in _tabs:
		_tabs[id].key.visible = not LGInput.is_gamepad()


## Which page is open, or "" for none.
func mark(page: String) -> void:
	_open = page
	for id: String in _tabs:
		_paint(id)


func _paint(id: String) -> void:
	var t: Dictionary = _tabs[id]
	var on := id == _open
	var fills := {"normal": Color(SiteTheme.YELLOW, 0.94) if on else Color.TRANSPARENT, "hover": SiteTheme.YELLOW.lightened(0.2) if on else Color(1, 1, 1, 0.16),
		"pressed": Color(SiteTheme.YELLOW, 0.6)}
	for state: String in fills:
		var s := SiteTheme.box(fills[state], 0)
		s.set_corner_radius_all(12)
		if state == "hover":
			s.border_color = SiteTheme.YELLOW
			s.set_border_width_all(1)
		(t.button as Button).add_theme_stylebox_override(state, s)
	var ink := SiteTheme.NAVY if on else SiteTheme.TEXT
	t.icon.ink = ink
	(t.name as Label).add_theme_color_override("font_color", ink)
	(t.key as Label).add_theme_color_override("font_color", Color(SiteTheme.NAVY, 0.75) if on else SiteTheme.DIM)


## How many things the badge says you could buy on a page.
func offers(page: String) -> int:
	return int(_tabs[page].number.text) if _tabs[page].badge.visible else 0


func _process(delta: float) -> void:
	# A slow breath, never a flash.
	var glow := 0.42 + 0.2 * sin(Time.get_ticks_msec() / 1000.0 * 1.8)
	for id: String in _tabs:
		if _tabs[id].badge.visible:
			_tabs[id].look.shadow_color.a = glow
	_since += delta
	if _stale and _since >= LOOK:
		_since = 0.0
		_stale = false
		recount()


func recount() -> void:
	for id: String in _tabs:
		var n := Offers.count(Game.session, id)
		_tabs[id].badge.visible = n > 0
		_tabs[id].number.text = str(n)
