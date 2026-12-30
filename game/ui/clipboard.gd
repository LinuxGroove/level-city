class_name Clipboard
extends CanvasLayer
## Your clipboard: a sheet of glass that slides in from the side of the screen,
## with one page on it. The middle stays clear, and the game carries on behind,
## since nothing out there can hurt you. Tools are only sold at the van.

signal opened(page: String)
signal closed

## In the order the shoulder buttons go through them. Each opens with the
## action "page_" and its id.
const PAGES: Array[Dictionary] = [
	{"id": "me", "name": "Upgrades", "side": "left", "tip": "Make yourself better at it"},
	{"id": "tools", "name": "Tools", "side": "left", "tip": "New tools, and tune-ups for the ones you have"},
	{"id": "machines", "name": "Machines", "side": "left", "tip": "They wreck the city by themselves"},
	{"id": "notes", "name": "Notes", "side": "left", "tip": "Cards the residents left, and what they wanted"},
	{"id": "map", "name": "Map", "side": "left", "tip": "The lots, the districts and their permits"},
	{"id": "plans", "name": "Plans", "side": "right", "tip": "Bought once: new ways to work, and new things to buy"},
	{"id": "name", "name": "Reputation", "side": "right", "tip": "Sign for another city, and what your name gets you"},
	{"id": "awards", "name": "Awards", "side": "right", "tip": "What you've done, and what it's worth for good"},
	{"id": "settings", "name": "Settings", "side": "right", "tip": "Sound, graphics and your saves"},
]
const AMOUNTS := [[1, "1x"], [10, "10x"], [100, "100x"], [Deal.MOST, "Max"]]
## Pages where you can buy more than one at a time.
const BY_THE_LOT := ["me", "tools", "machines", "name"]
const WIDTH := 420
const INSIDE := 382
const TOP := 120
const BOTTOM := 20
const SLIDE := 0.18
const FRESH := 0.2         ## Seconds between looks at what you can afford.

var site: Site
var page := "me"
var is_open := false
## How many to buy at once. It stays as you left it while you play.
var amount := 1
var _root: Control
var _sheet: Glass
var _title: Label
var _purse: Label
var _picker: Picker
var _list: VBoxContainer
var _scroll: ScrollContainer
var _tip: TipCard
var _tip_for := []
var _cards: Array[BuyCard] = []
var _stale := false
var _count := {}           ## Card id: how many its button says you'll get.
var _since := 0.0
var _slide: Tween
var _was_at_van := false


func _ready() -> void:
	layer = 20
	visible = false
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_sheet = Glass.make(18)
	_sheet.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(_sheet)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	_sheet.add_child(col)
	var top := HBoxContainer.new()
	col.add_child(top)
	_title = SiteTheme.label("", 24, SiteTheme.YELLOW)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_title)
	_purse = SiteTheme.label("", 17)
	top.add_child(_purse)
	var shut := Glass.button("X", close, 38, false, 38)
	shut.name = "shut"
	shut.focus_mode = Control.FOCUS_NONE
	shut.tooltip_text = "Back to work"
	top.add_child(shut)
	_picker = Picker.make("", AMOUNTS, amount, _on_amount, INSIDE)
	for b in _picker.get_children():
		(b as Button).tooltip_text = "How many levels to buy at once"
	col.add_child(_picker)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	col.add_child(_scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 8)
	_scroll.add_child(_list)
	_tip = TipCard.new()
	_root.add_child(_tip)
	Game.progress_changed.connect(func(): _stale = true)


static func side_of(id: String) -> String:
	for p in PAGES:
		if p.id == id:
			return p.side
	return "right"    # "sign" is a page of Reputation.


func open(which: String) -> void:
	var from := side_of(page) if is_open else ""
	page = which
	is_open = true
	visible = true
	_build()
	var side := side_of(page)
	if side != from:
		_slide_in(side)
	opened.emit("name" if page == "sign" else page)


func close() -> void:
	if not is_open:
		return
	is_open = false
	_tip.visible = false
	if page == "sign":
		page = "name"
	var held := get_viewport().gui_get_focus_owner()
	if held and _sheet.is_ancestor_of(held):
		held.release_focus()
	_go(_away(side_of(page)), 0.0)
	_slide.tween_callback(func(): visible = false)
	closed.emit()


func _slide_in(side: String) -> void:
	var left := side == "left"
	_sheet.anchor_left = 0.0 if left else 1.0
	_sheet.anchor_right = _sheet.anchor_left
	_sheet.anchor_bottom = 1.0
	_sheet.offset_top = TOP
	_sheet.offset_bottom = -BOTTOM
	_shift(_away(side))
	_sheet.modulate.a = 0.0
	_go(0.0, 1.0)


## How far over the sheet sits when it's put away.
func _away(side: String) -> float:
	return -60.0 if side == "left" else 60.0


var _over := 0.0

func _shift(over: float) -> void:
	_over = over
	var beside := Rails.EDGE + Rails.WIDTH + 10.0
	_sheet.offset_left = (beside if _sheet.anchor_left == 0.0 else -beside - WIDTH) + over
	_sheet.offset_right = _sheet.offset_left + WIDTH


func _go(over: float, alpha: float) -> void:
	if _slide:
		_slide.kill()
	_slide = create_tween()
	_slide.tween_method(_shift, _over, over, SLIDE).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_slide.parallel().tween_property(_sheet, "modulate:a", alpha, SLIDE)


# --- Keys ---------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if not is_open or get_tree().paused:
		return
	var typing := event is InputEventKey and get_viewport().gui_get_focus_owner() is TextEdit
	if event.is_action_pressed("clipboard") or event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel") and not typing:
		get_viewport().set_input_as_handled()
		close()
	elif event is InputEventJoypadButton and event.pressed and event.button_index in [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER]:
		get_viewport().set_input_as_handled()
		var i := PAGES.find_custom(func(p: Dictionary): return p.id == page)
		open(PAGES[posmod(i + (1 if event.button_index == JOY_BUTTON_RIGHT_SHOULDER else -1), PAGES.size())].id)
	elif event.is_action_pressed("buy_amount") and not typing and page in BY_THE_LOT:
		get_viewport().set_input_as_handled()
		_picker.step()


func _unhandled_input(event: InputEvent) -> void:
	if not is_open or get_tree().paused:
		return
	# A click on the city is a click to go back to it. On letting go, so it
	# doesn't swing as well.
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		get_viewport().set_input_as_handled()
		close()
		return
	for p in PAGES:
		if event.is_action_pressed("page_" + p.id):
			get_viewport().set_input_as_handled()
			toggle(p.id)
			return


## Opens a page, or puts it away if it's the one that's up.
func toggle(which: String) -> void:
	if is_open and (page == which or page == "sign" and which == "name"):
		close()
	else:
		open(which)


# --- Keeping it fresh -----------------------------------------------------------

func _process(delta: float) -> void:
	if not is_open:
		return
	_since += delta
	if _since >= FRESH:
		_since = 0.0
		var van := site != null and site.at_van()
		if _stale or van != _was_at_van:
			_stale = false
			_was_at_van = van
			refresh()
	_point()


func refresh() -> void:
	_purse.text = Num.money(Game.progress.money) if page in ["plans"] else "%d to spend" % Game.session.career.points if page == "name" else ""
	for c in _cards:
		c.refresh()


## Shows the tooltip for the card under the pointer or, without a mouse, the
## one that has the focus.
func _point() -> void:
	var on := get_viewport().gui_get_hovered_control()
	if LGInput.is_gamepad() or on == null or not _list.is_ancestor_of(on):
		on = get_viewport().gui_get_focus_owner()
	while on and not on is BuyCard and on != _root:
		on = on.get_parent() as Control
	var card := on as BuyCard
	if card == null or card not in _cards or not card.tip.is_valid():
		_tip.visible = false
		_tip_for = []
		return
	var key := [card.id, card.button.text, card._level.text, amount]
	if key != _tip_for:
		_tip_for = key
		_tip.show_for(card, card.tip.call(), _sheet.get_rect(), side_of(page) == "left")
	else:
		_tip.show_for(card, _tip._shown, _sheet.get_rect(), side_of(page) == "left")


func _on_amount(n: int) -> void:
	amount = n
	refresh()


# --- Pages -----------------------------------------------------------------------

func _build() -> void:
	_cards.clear()
	_tip_for = []
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	_scroll.scroll_vertical = 0
	_picker.visible = page in BY_THE_LOT
	var i := PAGES.find_custom(func(p: Dictionary): return p.id == page)
	_title.text = PAGES[i].name if i >= 0 else "Sign for " + Career.city_name(Game.session.career.city + 1)
	match page:
		"me":
			_me()
		"tools":
			_tools()
		"machines":
			FirmPages.machines(self)
		"plans":
			FirmPages.plans(self)
		"notes":
			_notes()
		"map":
			_map()
		"name":
			_name()
		"awards":
			_awards()
		"settings":
			var s := SettingsPage.make(INSIDE - 12)
			s.loaded.connect(site.start_over)
			_list.add_child(s)
		"sign":
			_sign()
	refresh()
	LGUi.focus_first(_list)


## `sells` is off for a card that only tells you something.
func _card(id: String, offer: Callable, buy: Callable, tip := Callable(), sells := true) -> BuyCard:
	var c := BuyCard.make(id, offer, buy, tip)
	c.button.visible = sells
	_cards.append(c)
	return c


## `how` does the buying and says whether it did. `turns` is for a button that
## does something else once you have.
func _buy(id: String, how: Callable, turns := false) -> void:
	if not how.call():
		return
	Fx.at.play("buy", site.player.global_position, -8.0)
	Game.bought.emit(id)
	LGPlaytest.event("bought", {"what": id})
	_stale = false
	refresh()
	for c in _cards:
		if c.id == id:
			c.shine()
			if turns:
				c.rest()
	for c in _list.find_children("*", "Control", true, false):
		(c as Control).queue_redraw()    # A perk lights the lines to the next.


func _note(text: String, ink := SiteTheme.YELLOW, size := 16) -> Label:
	var l := SiteTheme.label(text, size, ink, false)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = INSIDE - 12
	_list.add_child(l)
	return l


## How many a card said it would buy. Never "as many as I can afford" at the
## moment of the click: money may have come in since you read the price.
func _said(id: String) -> int:
	return _count.get(id, 1)


## "10x" over a price, or just the price for one.
static func _tag(count: int, price: String) -> String:
	return price if count == 1 else "%dx\n%s" % [count, price]


func _me() -> void:
	for u: Dictionary in Catalog.upgrades():
		if not Game.progress.upgrade_open(u.id):
			continue    # The crew and the depot turn up with Market Row.
		_list.add_child(_card(u.id, _upgrade_offer.bind(u), func(): _buy(u.id, func(): return Game.progress.buy_upgrade(u.id, _said(u.id))),
			func(): return Tips.upgrade(u.id, amount)))


func _upgrade_offer(u: Dictionary) -> Dictionary:
	var p := Game.progress
	var had := p.level(u.id)
	var out := {"title": u.name, "level": str(had), "text": str(u.text).left(1).to_upper() + str(u.text).substr(1), "button": "Done", "able": false}
	if p.maxed(u.id):
		return out
	var every := int(u.every)
	@warning_ignore("integer_division")
	var next := (had / every + 1) * every
	if next <= int(u.levels):
		out.mark = "Level %d: %s" % [next, u.mark_text]
		out.along = float(had % every) / every
	var deal := p.upgrade_deal(u.id, amount)
	_count[u.id] = deal.count
	out.button = _tag(deal.count, Num.price(deal.price))
	out.able = deal.able
	return out


func _tools() -> void:
	var where := _note("")
	where.name = "where"
	for t: Dictionary in Catalog.tools():
		if int(t.district) > Game.progress.district or t.id in Catalog.NOT_YET or not Game.progress.usable(t):
			continue
		_list.add_child(_card(t.id, _tool_offer.bind(t, where), _buy_tool.bind(t.id), func(): return Tips.tool(t.id, amount)))


func _buy_tool(id: String) -> void:
	var p := Game.progress
	if not site.at_van():
		return
	if p.tools.has(id):
		_buy(id, p.buy_tune_up.bind(id, _said(id)))
	else:
		_buy(id, p.buy_tool.bind(id), true)


func _tool_offer(t: Dictionary, where: Label) -> Dictionary:
	var p := Game.progress
	var here := site != null and site.at_van()
	where.text = "The van's open. Take your pick." if here else "Tools are sold at the van. It parks near where you're working."
	var kinds: Array = t.classes.filter(func(c): return c != "any")
	var text := "Force %d,  %s swings a second%s" % [int(t.force), Num.plain(t.speed), "" if kinds.is_empty() else ",  " + " and ".join(kinds)]
	var out := {"title": t.name, "text": text, "button": "Yours", "able": false, "dim": not p.tools.has(t.id)}
	if not p.tools.has(t.id):
		out.button = Num.price(p.tool_price(t.id))
		out.able = here and p.money >= p.tool_price(t.id)
	elif t.id != "bare_hands":
		var fitted := int(p.tools[t.id])
		out.level = "+%d" % fitted if fitted else ""
		if p.can_tune(t.id):
			var deal := p.tune_deal(t.id, amount)
			_count[t.id] = deal.count
			out.text = "Tune it up: %d%% more damage each time" % roundi((float(Catalog.data().tune) - 1.0) * 100.0)
			out.button = _tag(deal.count, Num.price(deal.price))
			out.able = here and deal.able
	return out


## The cards you've found, what's come back, and how many there are.
func _notes() -> void:
	var p := Game.progress
	_note("%d of %d cards found.  %d of %d keepsakes sent up the hill." % [p.letters.size(), Letters.ALL.size(), p.sent(), Letters.keepsakes()])
	if p.letters.is_empty():
		_note("People left cards on some of the things. Look out for them.", SiteTheme.DIM.lightened(0.2))
	for k in Letters.ALL.size():
		var state := p.state_of(k)
		if state == "":
			continue
		var l: Array = Letters.ALL[k]
		var plate := PanelContainer.new()
		plate.focus_mode = Control.FOCUS_ALL    # So a controller can scroll the list.
		plate.add_theme_stylebox_override("panel", Glass.pane(12, 0.05 if state == "done" else 0.13))
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 2)
		plate.add_child(col)
		col.add_child(SiteTheme.label(l[1], 17))
		var then: String = l[3] if state == "done" else "%s: take it to the van" % Letters.keepsake(k) if state == "pocket" else Catalog.thing(l[0]).name
		for line: Array in [[l[2], SiteTheme.TEXT], [then, SiteTheme.YELLOW if state == "done" else SiteTheme.DIM.lightened(0.2)]]:
			var t := SiteTheme.label(line[0], 15, line[1], false)
			t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			t.custom_minimum_size.x = INSIDE - 40
			col.add_child(t)
		_list.add_child(plate)


func _map() -> void:
	var m := LotMap.new()
	m.site = site
	m.custom_minimum_size = Vector2(INSIDE - 12, 250)
	_list.add_child(m)
	_list.add_child(Glass.button("See it from above", func():
		close()
		site.look_from_above(), INSIDE - 12))
	for d in Catalog.BUILT:
		var place := Catalog.district(d)
		_list.add_child(_card(place.id, _place_offer.bind(d), func():
			if d <= Game.progress.district:
				site.travel(d)
			else:
				_buy(place.id, Game.session.buy_permit, true)))
	if Game.city.standing() == 0:
		_list.add_child(_card("ending", func(): return {"title": "The hill road", "text": "It's all down. Look back over it", "button": "Go", "able": true}, site.end))


func _place_offer(d: int) -> Dictionary:
	var p := Game.progress
	var out := {"title": Catalog.district(d).name, "text": "%.0f%% down" % (Game.city.district_done(d) * 100.0), "button": "You're here", "able": false}
	if d <= p.district:
		if d != p.place:
			out.button = "Drive there"
			out.able = true
		return out
	var ready := d == p.district + 1 and Game.session.permit_open()
	out.text = "The next district" if ready else "Bring %d%% of %s down first" % [roundi(float(p.boosts().clearance) * 100.0), Catalog.district(d - 1).name]
	var price := Game.session.permit_price() if ready else p.permit_price(d)
	out.button = Num.price(price) if price > 0.0 else "Free"
	out.able = ready and p.money >= price
	out.dim = not ready
	return out


func _name() -> void:
	var c := Game.session.career
	_note("Your name goes with you when you sign for another city. Leave one behind and it pays reputation, to spend here for good."
		if c.city == 1 and c.points == 0 else "What your reputation buys is yours in every city.")
	_list.add_child(_card("sign", _sign_offer, open.bind("sign")))
	_list.add_child(PerkTree.make(func(k: Dictionary) -> BuyCard:
		return _card(k.id, _perk_offer.bind(k), func(): _buy(k.id, func(): return Game.session.buy_perk(k.id, _said(k.id))), func(): return Tips.perk(k.id, amount))))


func _sign_offer() -> Dictionary:
	var s := Game.session
	if s.can_sign():
		return {"title": "Sign for " + Career.city_name(s.career.city + 1), "text": "Leaving now is worth %d reputation" % s.points_now(), "button": "Look it over", "able": true}
	if s.career.city >= Career.CITIES_MOST:
		return {"title": "The last city", "text": "There's nowhere further down the coast to sign for", "button": "Stay", "able": false}
	var last := Catalog.BUILT - 1
	return {"title": "Sign for another city", "text": "When half of %s is down" % Catalog.district(last).name, "button": "Not yet", "able": false,
		"mark": "%.0f%% down so far" % (Game.city.district_done(last) * 100.0), "along": Game.city.district_done(last) / Session.SIGN_AT}


func _perk_offer(k: Dictionary) -> Dictionary:
	var c := Game.session.career
	var have := c.perk(k.id)
	var out := {"title": k.name, "level": "" if have == 0 else str(have) if int(k.levels) > 100 else "%d/%d" % [have, int(k.levels)], "text": k.text, "button": "Yours", "able": false}
	if not c.perk_open(k.id):
		out.button = "Locked"
		out.dim = true
	elif not c.perk_maxed(k.id):
		var deal := c.perk_deal(k.id, amount)
		_count[k.id] = deal.count
		out.button = _tag(deal.count, "%s rep" % Num.count(deal.price))
		out.able = deal.able
	return out


func _awards() -> void:
	var c := Game.session.career
	_note("%d of %d. Each one is yours for good, in every city." % [c.awards.size(), Catalog.awards().size()])
	for a: Dictionary in Catalog.awards():
		var got := c.awards.has(a.id)
		var plate := PanelContainer.new()
		plate.focus_mode = Control.FOCUS_ALL    # So a controller can scroll the list.
		plate.add_theme_stylebox_override("panel", Glass.pane(12, 0.13 if got else 0.05))
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 1)
		plate.add_child(col)
		var head := HBoxContainer.new()
		col.add_child(head)
		var name := SiteTheme.label(a.name, 17, SiteTheme.YELLOW if got else SiteTheme.TEXT)
		name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.add_child(name)
		head.add_child(SiteTheme.label(Boosts.words(a.gives), 15, SiteTheme.GREEN if got else SiteTheme.DIM.lightened(0.2), false))
		col.add_child(SiteTheme.label(a.text if got else "%s:  %s of %s" % [a.text, Num.count(minf(c.stat(a.stat), a.at)), Num.count(a.at)], 15, SiteTheme.DIM.lightened(0.2), false))
		if not got:
			var bar := SiteTheme.bar(60, 4)
			bar.value = c.stat(a.stat) / float(a.at)
			col.add_child(bar)
		_list.add_child(plate)


func _sign() -> void:
	var s := Game.session
	if not s.can_sign():
		open.call_deferred("name")
		return
	var now := s.points_now()
	var most := s.career.points_for(range(Catalog.BUILT).map(func(_d: int) -> float: return 1.0))
	for line: String in [
			"You get %d reputation." % now + (" With all of this city down it would be %d." % most if most > now else ""),
			"You leave behind your money, upgrades, tools, machines and plans, and whatever's still standing here.",
			"You keep your reputation, perks and awards.",
			"The next city is whole. It pays and charges %s times as much, and its walls are a little tougher." % Num.plain(Catalog.data().city.money)]:
		_note(line, SiteTheme.TEXT, 18)
	_list.add_child(Glass.button("Not yet", open.bind("name"), INSIDE - 12))
	_list.add_child(Glass.button("Sign, and leave this city", site.sign_contract, INSIDE - 12, true))
