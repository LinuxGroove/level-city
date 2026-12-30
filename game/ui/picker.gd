class_name Picker
extends HBoxContainer
## A row of buttons where one is always down: how many to buy, the graphics
## quality.

signal picked(value: Variant)

var value: Variant
var _options: Array
var _name := ""


static func make(label: String, options: Array, current: Variant, on_pick: Callable, width: int) -> Picker:
	var p := Picker.new()
	p._options = options
	p._name = label
	p.add_theme_constant_override("separation", 6)
	var each := width
	if label != "":
		var l := SiteTheme.label(label, 15, SiteTheme.TEXT, false)
		l.custom_minimum_size.x = 92
		p.add_child(l)
		each -= 98
	@warning_ignore("integer_division")
	each = (each - 6 * (options.size() - 1)) / options.size()
	for o: Array in options:
		var b := Glass.button(o[1], p.pick.bind(o[0]), each, false, 38)
		b.name = str(o[1])
		p.add_child(b)
	p.value = current
	p._paint()
	p.picked.connect(on_pick)
	return p


func pick(v: Variant) -> void:
	if v != value:
		value = v
		_paint()
		picked.emit(v)


## The next one along, and round again.
func step() -> void:
	pick(_options[(_options.find_custom(func(o: Array): return o[0] == value) + 1) % _options.size()][0])


func _paint() -> void:
	var i := 0
	for b: Node in get_children():
		if b is Button:
			Glass.paint(b, _options[i][0] == value)
			i += 1
