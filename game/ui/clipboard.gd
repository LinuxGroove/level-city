class_name Clipboard
extends CanvasLayer
## Your clipboard: upgrades for you, the tools, and a map of the lots. The
## game carries on behind it, since nothing out there can hurt you. Tools are
## only sold at the van.

signal closed

const PAGES := [["me", "Me"], ["tools", "Tools"], ["map", "Map"]]
const WIDTH := 760

var site: Site
var page := "me"
var _panel: PanelContainer
var _tabs: HBoxContainer
var _money: Label
var _list: VBoxContainer
var _scroll: ScrollContainer


func _ready() -> void:
	layer = 20
	visible = false
	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(centre)
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", SiteTheme.box(Color(SiteTheme.NAVY, 0.97), 22))
	centre.add_child(_panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	_panel.add_child(col)
	var top := HBoxContainer.new()
	col.add_child(top)
	_tabs = HBoxContainer.new()
	_tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_tabs)
	_money = SiteTheme.label("", 30, SiteTheme.YELLOW)
	top.add_child(_money)
	_scroll = ScrollContainer.new()
	_scroll.custom_minimum_size = Vector2(WIDTH, 500)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	col.add_child(_scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 8)
	_scroll.add_child(_list)
	col.add_child(LGUi.button("Back to work", close, WIDTH))
	LGScreenFit.center(_panel)
	Game.progress_changed.connect(func(): if visible: _money.text = Rules.money(Game.progress.money))


func open(which: String) -> void:
	page = which
	visible = true
	_build()


func close() -> void:
	if visible:
		visible = false
		closed.emit()


func _input(event: InputEvent) -> void:
	if not visible or get_tree().paused:
		return
	if event.is_action_pressed("clipboard") or event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()
	elif event is InputEventJoypadButton and event.pressed and event.button_index in [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER]:
		get_viewport().set_input_as_handled()
		var i := PAGES.find_custom(func(p: Array): return p[0] == page)
		open(PAGES[posmod(i + (1 if event.button_index == JOY_BUTTON_RIGHT_SHOULDER else -1), PAGES.size())][0])


## `focus` is the button to land on again after buying something.
func _build(focus := "") -> void:
	_money.text = Rules.money(Game.progress.money)
	for box: Node in [_tabs, _list]:
		for c in box.get_children():
			box.remove_child(c)
			c.queue_free()
	for p: Array in PAGES:
		var b := LGUi.button(p[1], open.bind(p[0]), 130)
		if p[0] == page:
			b.add_theme_stylebox_override("normal", SiteTheme.box(SiteTheme.YELLOW, 12, 20))
			b.add_theme_color_override("font_color", SiteTheme.NAVY)
		_tabs.add_child(b)
	match page:
		"me":
			_me()
		"tools":
			_tools()
		"map":
			_map()
	for b: Node in _list.find_children("*", "Button", true, false):
		if b.name == focus and not b.disabled:
			(func(): if is_instance_valid(b) and b.is_inside_tree(): b.grab_focus()).call_deferred()
			return
	var first := LGUi.first_focusable(_list)
	if first == null:
		first = _tabs.get_child(PAGES.map(func(p: Array) -> String: return p[0]).find(page))
	(func(): if is_instance_valid(first) and first.is_inside_tree(): first.grab_focus()).call_deferred()


func _row(id: String, title: String, text: String, button: String, able: bool, action: Callable) -> void:
	var plate := PanelContainer.new()
	plate.add_theme_stylebox_override("panel", SiteTheme.box(Color("262d43"), 10, 16))
	var row := HBoxContainer.new()
	plate.add_child(row)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 0)
	row.add_child(col)
	col.add_child(SiteTheme.label(title, 18))
	col.add_child(SiteTheme.label(text, 17, SiteTheme.DIM, false))
	var b := LGUi.button(button, action, 170)
	b.name = id
	b.disabled = not able
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(b)
	_list.add_child(plate)


func _me() -> void:
	var p := Game.progress
	for u: Dictionary in Catalog.upgrades():
		if u.id == "crew" and p.district < 1:
			continue    # The crew turn up with Market Row.
		var text: String = str(u.text).left(1).to_upper() + str(u.text).substr(1)
		if p.maxed(u.id):
			_row(u.id, "%s  %d" % [u.name, p.level(u.id)], text, "Done", false, func(): pass)
		else:
			var price := p.upgrade_price(u.id)
			_row(u.id, "%s  %d" % [u.name, p.level(u.id)], text, Rules.price(price), p.money >= price, _buy.bind(u.id, p.buy_upgrade.bind(u.id)))


func _tools() -> void:
	var p := Game.progress
	var here := site != null and site.at_van()
	if not here:
		_list.add_child(SiteTheme.label("Tools are sold at the van. It parks near where you're working.", 17, SiteTheme.YELLOW, false))
	for t: Dictionary in Catalog.tools():
		if int(t.district) > p.district or t.id in Catalog.NOT_YET or not p.usable(t):
			continue
		var kinds: Array = t.classes.filter(func(c): return c != "any")
		var text := "Force %d,  damage %s,  %s swings a second%s" % [int(t.force), str(t.damage), str(t.speed), "" if kinds.is_empty() else ",  " + " and ".join(kinds)]
		if not p.tools.has(t.id):
			_row(t.id, t.name, text, Rules.price(t.price), here and p.money >= t.price, _buy.bind(t.id, p.buy_tool.bind(t.id)))
		elif p.can_tune(t.id):
			var fitted := int(p.tools[t.id])
			var price := Rules.tune_price(t, fitted)
			_row(t.id, "%s  +%d" % [t.name, fitted] if fitted else t.name, "Tune-up %d: 18%% more damage" % (fitted + 1), Rules.price(price),
				here and p.money >= price, _buy.bind(t.id, p.buy_tune_up.bind(t.id)))
		else:
			_row(t.id, t.name, text, "Yours", false, func(): pass)


func _buy(id: String, how: Callable) -> void:
	if how.call():
		Fx.at.play("buy", site.player.global_position, -8.0)
		Game.bought.emit(id)
		LGPlaytest.event("bought", {"what": id})
		_build(id)


func _above() -> void:
	visible = false
	site.look_from_above()


func _map() -> void:
	var m := LotMap.new()
	m.site = site
	m.custom_minimum_size = Vector2(WIDTH - 10, 330)
	_list.add_child(m)
	_list.add_child(LGUi.button("See it from above", _above, WIDTH - 10))
	var p := Game.progress
	for d in Catalog.BUILT:
		var place := Catalog.district(d)
		var done := "%.0f%% down" % (Game.city.district_done(d) * 100.0)
		if d <= p.district:
			_row(place.id, place.name, done, "You're here" if d == p.place else "Drive there", d != p.place, func(): site.travel(d))
		elif d == p.district + 1:
			var open := Game.session.permit_open()
			_row(place.id, place.name, "The next district" if open else "Bring half of %s down first" % Catalog.district(p.district).name,
				Rules.price(place.permit), open and p.money >= float(place.permit), _buy.bind(place.id, Game.session.buy_permit))
