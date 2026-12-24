class_name SiteTheme
extends RefCounted
## Level Best's look for the shared theme: flat navy plates and hi-vis yellow,
## like the signs on a site hoarding. Both typefaces are the game's own (see
## tools/font/make_font.py): Sign for headings, buttons and money, Text for
## anything longer than a few words.

const TEXT := Color("f3f1ea")
const DIM := Color("a4acc0")
const YELLOW := Color("ffc42e")
const RED := Color("ff7a68")
const GREEN := Color("7ddc84")
const NAVY := Color("1d2233")
const PLATE := Color(0.114, 0.133, 0.2, 0.9)
const PLATE_LIGHT := Color("2b3249")

static var sign_font := _face("Sign")
static var text_font := _face("Text")


static func apply(root: Window, base_size := 22) -> void:
	var t := LGTheme.build(base_size)
	t.default_font = text_font
	t.set_color("font_color", "Label", TEXT)
	t.set_constant("outline_size", "Label", 0)
	for v in ["InkLabel", "InkHeader", "InkTitle"]:
		t.set_color("font_color", v, TEXT)
	for v in ["Button", "OptionButton", "MenuButton", "HeaderMedium", "HeaderLarge", "InkHeader", "InkTitle"]:
		t.set_font("font", v, sign_font)
	for v in ["HeaderMedium", "HeaderLarge"]:
		t.set_color("font_color", v, YELLOW)
		t.set_constant("outline_size", v, 0)
	t.set_font_size("font_size", "Button", int(base_size * 0.86))
	t.set_type_variation("DimLabel", "Label")
	t.set_color("font_color", "DimLabel", DIM)
	t.set_font_size("font_size", "DimLabel", int(base_size * 0.82))
	for v in ["Button", "OptionButton", "MenuButton"]:
		_buttons(t, v, PLATE_LIGHT, TEXT)
	_buttons(t, "DangerButton", Color("4a2830"), Color("ffc9c0"))
	for v in ["PanelContainer", "Panel"]:
		t.set_stylebox("panel", v, box(PLATE, 22))
	t.set_stylebox("normal", "LineEdit", box(Color("141826"), 12))
	t.set_color("font_color", "LineEdit", TEXT)
	root.theme = t
	ThemeDB.get_default_theme().merge_with(t)
	ThemeDB.get_default_theme().default_font = t.default_font
	ThemeDB.get_default_theme().default_font_size = t.default_font_size


## One of the game's typefaces, with Godot's own behind it for anything they
## don't have, such as accents in a player's name.
static func _face(cut: String) -> Font:
	var f: FontFile = load("res://assets/fonts/LevelBest%s.ttf" % cut)
	f.fallbacks = [ThemeDB.fallback_font]
	return f


static func _buttons(t: Theme, type: String, bg: Color, ink: Color) -> void:
	t.set_stylebox("normal", type, box(bg, 12, 20))
	t.set_stylebox("hover", type, box(bg.lightened(0.1), 12, 20))
	t.set_stylebox("pressed", type, box(bg.darkened(0.25), 12, 20))
	t.set_stylebox("disabled", type, box(Color(bg, 0.45), 12, 20))
	var f := box(YELLOW, 12, 20)
	t.set_stylebox("focus", type, f)
	for c in ["font_color", "font_hover_color", "font_pressed_color"]:
		t.set_color(c, type, ink)
	t.set_color("font_focus_color", type, NAVY)
	t.set_color("font_hover_pressed_color", type, NAVY)
	t.set_color("font_disabled_color", type, Color(ink, 0.4))


static func box(bg: Color, margin := 14, side := -1) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(8)
	s.set_content_margin_all(margin)
	if side >= 0:
		s.content_margin_left = side
		s.content_margin_right = side
	return s


static func label(text: String, size: int, colour := TEXT, sign := true) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", sign_font if sign else text_font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", colour)
	return l


static func plate(margin := 14) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", box(PLATE, margin))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


static func bar(width: float, height := 10.0, colour := YELLOW) -> ProgressBar:
	var b := ProgressBar.new()
	b.show_percentage = false
	b.max_value = 1.0
	b.step = 0.0
	b.custom_minimum_size = Vector2(width, height)
	var back := box(Color("3d455e"), 0)
	back.set_corner_radius_all(int(height / 2))
	var fill := box(colour, 0)
	fill.set_corner_radius_all(int(height / 2))
	b.add_theme_stylebox_override("background", back)
	b.add_theme_stylebox_override("fill", fill)
	return b
