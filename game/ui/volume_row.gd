class_name VolumeRow
extends HBoxContainer
## One kind of sound: a switch that remembers how loud it was, and a slider.

var _key := ""
var _switch: Button
var _slider: HSlider
var _figure: Label


static func make(label: String, key: String, width: int) -> VolumeRow:
	var r := VolumeRow.new()
	r._key = key
	r.add_theme_constant_override("separation", 10)
	var l := SiteTheme.label(label, 16, SiteTheme.TEXT, false)
	l.custom_minimum_size.x = 82
	r.add_child(l)
	r._switch = Glass.button("", r.toggle, 62, false, 38)
	r._switch.name = "switch"
	r.add_child(r._switch)
	var s := HSlider.new()
	r._slider = s
	s.min_value = 0.0
	s.max_value = 1.0
	s.step = 0.1
	s.custom_minimum_size = Vector2(width - 82 - 62 - 44 - 30, 38)
	s.size_flags_vertical = SIZE_SHRINK_CENTER
	var groove := SiteTheme.box(Color(1, 1, 1, 0.18), 0)
	groove.content_margin_top = 3
	groove.content_margin_bottom = 3
	s.add_theme_stylebox_override("slider", groove)
	for full: String in ["grabber_area", "grabber_area_highlight"]:
		s.add_theme_stylebox_override(full, SiteTheme.box(SiteTheme.YELLOW, 0))
	var ring := SiteTheme.box(Color.TRANSPARENT, 0)
	ring.border_color = Color.WHITE
	ring.set_border_width_all(2)
	s.add_theme_stylebox_override("focus", ring)
	r.add_child(s)
	r._figure = SiteTheme.label("", 15, SiteTheme.DIM.lightened(0.2))
	r._figure.custom_minimum_size.x = 44
	r._figure.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	r.add_child(r._figure)
	r._show()
	s.value_changed.connect(r._turn)
	return r


func level() -> float:
	return float(LGSettings.get_value("audio", _key))


## Off, or back to as loud as it was.
func toggle() -> void:
	_turn(0.0 if level() > 0.0 else maxf(0.1, float(LGSettings.get_value("audio", _key + "_was", 0.6))))


func _turn(v: float) -> void:
	v = roundi(v * 10.0) / 10.0    # As the other settings list writes them.
	if v > 0.0:
		LGSettings.set_value("audio", _key + "_was", v)
	LGSettings.set_value("audio", _key, v)
	_show()


func _show() -> void:
	var v := level()
	_switch.text = "On" if v > 0.0 else "Off"
	Glass.paint(_switch, v > 0.0)
	_slider.set_value_no_signal(v)
	_figure.text = "%d%%" % roundi(v * 100.0)
