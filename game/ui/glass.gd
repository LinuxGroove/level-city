class_name Glass
extends PanelContainer
## A plate of frosted glass, and the buttons that go on one. On low graphics
## quality it's a plain dark plate instead, which costs nothing to draw.

const EDGE := Color(0.62, 0.68, 0.82)

static var _shared: ShaderMaterial

var _margin := 14


static func make(margin := 14) -> Glass:
	var g := Glass.new()
	g._margin = margin
	g.mouse_filter = MOUSE_FILTER_IGNORE
	return g


func _ready() -> void:
	LGSettings.changed.connect(_on_setting)
	_dress()


func _on_setting(_section: String, key: String, _value: Variant) -> void:
	if key == "quality":
		_dress()


func _dress() -> void:
	var frosted := Quality.level() != Quality.LOW
	if frosted and _shared == null:
		_shared = ShaderMaterial.new()
		_shared.shader = preload("res://game/ui/glass.gdshader")
	material = _shared if frosted else null
	var b := SiteTheme.box(SiteTheme.NAVY if frosted else SiteTheme.PLATE, _margin)
	b.set_corner_radius_all(12)
	b.set_border_width_all(1)
	b.border_color = EDGE if frosted else Color(EDGE, 0.35)
	add_theme_stylebox_override("panel", b)


## A pane on the glass: a row, a card.
static func pane(margin := 12, lit := 0.06) -> StyleBoxFlat:
	var s := SiteTheme.box(Color(1, 1, 1, lit), margin)
	s.set_corner_radius_all(9)
	return s


## A button for a glass plate. It swells a little under the pointer and dips
## when it's pressed. `gold` is for one that buys something.
static func button(text: String, action: Callable, width := 120, gold := false, height := 44) -> Button:
	var b := LGUi.button(text, action, width)
	b.custom_minimum_size.y = height
	b.add_theme_font_size_override("font_size", 16)
	paint(b, gold)
	var swell := func(to: float, secs: float): _swell(b, to, secs)
	b.mouse_entered.connect(func(): if not b.disabled: swell.call(1.03, 0.1))
	b.mouse_exited.connect(swell.bind(1.0, 0.14))
	b.button_down.connect(swell.bind(0.96, 0.05))
	b.button_up.connect(func(): swell.call(1.03 if b.is_hovered() and not b.disabled else 1.0, 0.14))
	return b


static func _swell(b: Button, to: float, secs: float) -> void:
	if not b.is_inside_tree():
		return
	if b.has_meta("swell"):
		(b.get_meta("swell") as Tween).kill()
	b.pivot_offset = b.size / 2.0
	var t := b.create_tween()
	t.tween_property(b, "scale", Vector2.ONE * to, secs).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	b.set_meta("swell", t)


static func paint(b: Button, gold: bool) -> void:
	var y := SiteTheme.YELLOW
	var looks := {
		"normal": [y, Color(1, 1, 1, 0.5)] if gold else [Color(1, 1, 1, 0.09), Color(1, 1, 1, 0.16)],
		"hover": [y.lightened(0.3), Color.WHITE] if gold else [Color(1, 1, 1, 0.2), y],
		"pressed": [y.darkened(0.25), y] if gold else [Color(y, 0.4), y],
		"disabled": [Color(1, 1, 1, 0.03), Color(1, 1, 1, 0.07)],
	}
	for state: String in looks:
		var s := SiteTheme.box(looks[state][0], 6, 10)
		s.border_color = looks[state][1]
		s.set_border_width_all(1)
		if gold and state != "disabled":
			s.shadow_color = Color(y, 0.45 if state == "hover" else 0.24)
			s.shadow_size = 9 if state == "hover" else 6
		b.add_theme_stylebox_override(state, s)
	b.add_theme_stylebox_override("hover_pressed", b.get_theme_stylebox("pressed"))
	# Only a ring, so what's under it still says whether you can afford it.
	var ring := SiteTheme.box(Color.TRANSPARENT, 6, 10)
	ring.draw_center = false
	ring.border_color = Color.WHITE
	ring.set_border_width_all(3)
	ring.set_expand_margin_all(3)
	ring.set_corner_radius_all(11)
	b.add_theme_stylebox_override("focus", ring)
	var ink := SiteTheme.NAVY if gold else SiteTheme.TEXT
	for c: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(c, ink)
	b.add_theme_color_override("font_disabled_color", SiteTheme.DIM)
