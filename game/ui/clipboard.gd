class_name Clipboard
extends CanvasLayer
## Your clipboard: upgrades for you, the tools, your awards, your
## reputation, and a map of the lots. The
## game carries on behind it, since nothing out there can hurt you. Tools are
## only sold at the van.

signal closed

const PAGES := [["me", "Me"], ["tools", "Tools"], ["awards", "Awards"], ["name", "Reputation"], ["map", "Map"]]
const WIDTH := 860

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
	Game.progress_changed.connect(func(): if visible: _money.text = Num.money(Game.progress.money))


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
	_money.text = Num.money(Game.progress.money)
	for box: Node in [_tabs, _list]:
		for c in box.get_children():
			box.remove_child(c)
			c.queue_free()
	for p: Array in PAGES:
		var b := LGUi.button(p[1], open.bind(p[0]), 132)
		if p[0] == page:
			b.add_theme_stylebox_override("normal", SiteTheme.box(SiteTheme.YELLOW, 12, 20))
			b.add_theme_color_override("font_color", SiteTheme.NAVY)
		_tabs.add_child(b)
	match page:
		"me":
			_me()
		"tools":
			_tools()
		"awards":
			_awards()
		"name":
			_name()
		"map":
			_map()
		"sign":
			_sign()
	for b: Node in _list.find_children("*", "Button", true, false):
		if b.name == focus and not b.disabled:
			(func(): if is_instance_valid(b) and b.is_inside_tree(): b.grab_focus()).call_deferred()
			return
	var first := LGUi.first_focusable(_list)
	if first == null:
		first = _tabs.get_child(maxi(0, PAGES.map(func(p: Array) -> String: return p[0]).find(page)))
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
		if not p.upgrade_open(u.id):
			continue    # The crew and the depot turn up with Market Row.
		var text: String = str(u.text).left(1).to_upper() + str(u.text).substr(1)
		var every := int(u.every)
		@warning_ignore("integer_division")
		var next := (p.level(u.id) / every + 1) * every
		if next <= int(u.levels):
			text += "\nAt level %d: %s" % [next, u.mark_text]
		if p.maxed(u.id):
			_row(u.id, "%s  %d" % [u.name, p.level(u.id)], text, "Done", false, func(): pass)
		else:
			var price := p.upgrade_price(u.id)
			_row(u.id, "%s  %d" % [u.name, p.level(u.id)], text, Num.price(price), p.money >= price, _buy.bind(u.id, p.buy_upgrade.bind(u.id)))


func _tools() -> void:
	var p := Game.progress
	var here := site != null and site.at_van()
	if not here:
		_list.add_child(SiteTheme.label("Tools are sold at the van. It parks near where you're working.", 17, SiteTheme.YELLOW, false))
	for t: Dictionary in Catalog.tools():
		if int(t.district) > p.district or t.id in Catalog.NOT_YET or not p.usable(t):
			continue
		var kinds: Array = t.classes.filter(func(c): return c != "any")
		var text := "Force %d,  damage %s,  %s swings a second%s" % [int(t.force), Num.plain(t.damage), Num.plain(t.speed), "" if kinds.is_empty() else ",  " + " and ".join(kinds)]
		if not p.tools.has(t.id):
			_row(t.id, t.name, text, Num.price(p.tool_price(t.id)), here and p.money >= p.tool_price(t.id), _buy.bind(t.id, p.buy_tool.bind(t.id)))
		elif p.can_tune(t.id):
			var fitted := int(p.tools[t.id])
			var price := p.tune_price(t.id)
			_row(t.id, "%s  +%d" % [t.name, fitted] if fitted else t.name, "Tune-up %d: 18%% more damage" % (fitted + 1), Num.price(price),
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


func _awards() -> void:
	var c := Game.session.career
	_list.add_child(SiteTheme.label("%d of %d. Each one is yours for good, in every city." % [c.awards.size(), Catalog.awards().size()], 17, SiteTheme.YELLOW, false))
	for a: Dictionary in Catalog.awards():
		var got := c.awards.has(a.id)
		var plate := PanelContainer.new()
		plate.focus_mode = Control.FOCUS_ALL    # So a controller can scroll the list.
		plate.add_theme_stylebox_override("panel", SiteTheme.box(Color("33405f") if got else Color("262d43"), 10, 16))
		var row := HBoxContainer.new()
		plate.add_child(row)
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation", 0)
		row.add_child(col)
		col.add_child(SiteTheme.label(a.name, 18, SiteTheme.YELLOW if got else SiteTheme.TEXT))
		col.add_child(SiteTheme.label(a.text, 17, SiteTheme.DIM, false))
		var side := VBoxContainer.new()
		side.custom_minimum_size.x = 270
		side.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(side)
		side.add_child(SiteTheme.label(Boosts.words(a.gives), 17, SiteTheme.GREEN if got else SiteTheme.DIM, false))
		if not got:
			var bar := SiteTheme.bar(260, 7)
			bar.value = c.stat(a.stat) / float(a.at)
			side.add_child(bar)
			side.add_child(SiteTheme.label("%s of %s" % [Num.count(c.stat(a.stat)), Num.count(a.at)], 14, SiteTheme.DIM, false))
		_list.add_child(plate)


func _name() -> void:
	var c := Game.session.career
	var text := "You have %d reputation to spend. What it buys is yours in every city." % c.points
	if c.city == 1 and c.points == 0:
		text = "Your name goes with you when you sign for another city. Leave one behind and it pays reputation, to spend here for good."
	var l := SiteTheme.label(text, 17, SiteTheme.YELLOW, false)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = WIDTH - 20
	_list.add_child(l)
	_next_city()
	var tree := PerkTree.make(WIDTH - 20)
	tree.bought.connect(func(id: String): _buy(id, Game.session.buy_perk.bind(id)))
	_list.add_child(tree)


## Leaving for another city, once that's possible.
func _next_city() -> void:
	var s := Game.session
	var next := Career.city_name(s.career.city + 1)
	if s.can_sign():
		_row("sign", "Sign for " + next, "Leaving now is worth %d reputation" % s.points_now(), "Look it over", true, open.bind("sign"))
	else:
		_row("sign", "Sign for another city", "When half of %s is down" % Catalog.district(Catalog.BUILT - 1).name, "Not yet", false, func(): pass)


func _sign() -> void:
	var s := Game.session
	if not s.can_sign():
		open("name")
		return
	var now := s.points_now()
	var most := s.career.points_for(range(Catalog.BUILT).map(func(_d: int) -> float: return 1.0))
	_list.add_child(SiteTheme.label("Sign for " + Career.city_name(s.career.city + 1), 26, SiteTheme.YELLOW))
	for line: String in [
			"You get %d reputation." % now + (" With all of this city down it would be %d." % most if most > now else ""),
			"You leave behind your money, upgrades and tools, and whatever's still standing here.",
			"You keep your reputation, perks and awards.",
			"The next city is whole. It pays and charges %s times as much, and its walls are a little tougher." % Num.plain(Catalog.data().city.money)]:
		var l := SiteTheme.label(line, 19, SiteTheme.TEXT, false)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = WIDTH - 20
		_list.add_child(l)
	_list.add_child(LGUi.button("Not yet", open.bind("name"), WIDTH - 20))
	_list.add_child(LGUi.button("Sign, and leave this city", site.sign_contract, WIDTH - 20))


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
			_row(place.id, place.name, "The next district" if open else "Bring %d%% of %s down first" % [roundi(float(p.boosts().clearance) * 100.0), Catalog.district(p.district).name],
				Num.price(p.permit_price(d)), open and p.money >= p.permit_price(d), _buy.bind(place.id, Game.session.buy_permit))
	_next_city()
