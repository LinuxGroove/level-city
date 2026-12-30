class_name Hud
extends CanvasLayer
## What's on the screen while you work: money, how far down the district is,
## the city still standing, your tools, and a tag on what you're looking at.

const HINTS := [
	["move", "forward", "Walk with WASD or the left stick. Any house will do."],
	["swing", "swing", "Hold to keep swinging. Start with the crockery."],
	["clipboard", "clipboard", "Spend it: Strength breaks bigger things."],
	["van", "use", "The van sells tools. Gloves first."],
	["plans", "page_plans", "Plans are bought once, and lead to more."],
	["machines", "page_machines", "Hire a labourer. They'll work while you do."],
	["heavy", "heavy", "Hold to wind up a heavy swing, then let go. It'll break this."],
	["lift", "use", "Pick it up. It breaks what it hits."],
	["throw", "heavy", "Hold to aim, let go to throw."],
	["set_off", "heavy", "Step back, then set them off."],
	["keepsake", "use", "Take it with you, then break this."],
]

## How many of your tools the bar shows at once.
const RACK := 7

var site: Site
var _root: Control
var _money: Label
var _strength: Label
var _bar: ProgressBar
var _percent: Label
var _standing: Label
var _machines: Label
var _machines_bar: ProgressBar
var _tools: HBoxContainer
var _tag: PanelContainer
var _tag_name: Label
var _tag_line: Label
var _tag_bar: ProgressBar
var _tag_edge: ColorRect
var _chain: Label
var _dot: PanelContainer
var _dot_text: Label
var _prompt: ActionPrompt
var _hint: ActionPrompt
var _count: Label
var _card: PanelContainer
var _card_col: VBoxContainer
var _survey_tag: Label
var _survey_plate: PanelContainer
var _shown_money := 0.0
var _target: Node3D:
	get:
		return _target if is_instance_valid(_target) else null
var _bounce_for := 0.0
var _dot_for := 0.0
var _rack_key := ""
var _count_left := 0.0
var _wind_bar: ProgressBar
var _rounds: Label
var _surge: SurgePanel
var rails: Rails
## Everything round the middle of the screen, put away while a page is open.
var _centre: Control
var _low: VBoxContainer
var _rack_plate: Control
var _scope := Scope.new()


func _ready() -> void:
	layer = 5
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scope.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(_scope)
	add_child(_root)
	_centre = Control.new()
	_centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_centre)
	_top()
	_tag_box()
	_middle()
	_bottom()
	rails = Rails.new()
	_root.add_child(rails)
	_shown_money = Game.progress.money
	Game.progress_changed.connect(_refresh)
	refresh_hands.call_deferred()
	Game.chain_changed.connect(_on_chain)
	Game.earned.connect(func(amount: float, _w): _pop(_money, 1.04 + 0.05 * clampf(log(1.0 + amount) / 12.0, 0.0, 1.0) * 4.0))
	_refresh()
	_district()


func _place(c: Control, preset: Control.LayoutPreset, offset: Vector2, on: Control = _root) -> void:
	on.add_child(c)
	c.set_anchors_and_offsets_preset(preset, Control.PRESET_MODE_MINSIZE)
	c.grow_horizontal = Control.GROW_DIRECTION_BOTH if preset in [Control.PRESET_CENTER_TOP, Control.PRESET_CENTER, Control.PRESET_CENTER_BOTTOM] \
			else Control.GROW_DIRECTION_BEGIN if preset in [Control.PRESET_TOP_RIGHT, Control.PRESET_BOTTOM_RIGHT] else Control.GROW_DIRECTION_END
	c.position += offset


func _top() -> void:
	var left := SiteTheme.plate()
	left.custom_minimum_size.x = 164
	var a := VBoxContainer.new()
	a.add_theme_constant_override("separation", 0)
	left.add_child(a)
	_money = SiteTheme.label("$0", 30, SiteTheme.YELLOW)
	a.add_child(_money)
	_strength = SiteTheme.label("", 14, SiteTheme.DIM)
	a.add_child(_strength)
	_place(left, Control.PRESET_TOP_LEFT, Vector2(22, 20))

	_surge = SurgePanel.new()
	_place(_surge, Control.PRESET_TOP_LEFT, Vector2(22, 124))

	var mid := SiteTheme.plate()
	var b := VBoxContainer.new()
	b.add_theme_constant_override("separation", 8)
	mid.add_child(b)
	var row := HBoxContainer.new()
	b.add_child(row)
	var where := SiteTheme.label(Catalog.district(Game.progress.place).name, 18)
	where.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(where)
	_percent = SiteTheme.label("", 18, SiteTheme.YELLOW)
	row.add_child(_percent)
	_bar = SiteTheme.bar(350)
	b.add_child(_bar)
	_place(mid, Control.PRESET_CENTER_TOP, Vector2(0, 20))

	var right := SiteTheme.plate()
	var c := VBoxContainer.new()
	c.add_theme_constant_override("separation", 0)
	right.add_child(c)
	var t := SiteTheme.label(Career.city_name(Game.session.career.city), 14, SiteTheme.DIM)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	c.add_child(t)
	_standing = SiteTheme.label("", 20)
	c.add_child(_standing)
	_machines = SiteTheme.label("", 14, SiteTheme.YELLOW)
	_machines.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	c.add_child(_machines)
	_machines_bar = SiteTheme.bar(60, 4)
	c.add_child(_machines_bar)
	_at_work()
	_place(right, Control.PRESET_TOP_RIGHT, Vector2(-22, 20))


func _tag_box() -> void:
	_tag = SiteTheme.plate(10)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_tag.add_child(row)
	_tag_edge = ColorRect.new()
	_tag_edge.custom_minimum_size.x = 5
	row.add_child(_tag_edge)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	row.add_child(col)
	_tag_name = SiteTheme.label("", 17)
	col.add_child(_tag_name)
	_tag_line = SiteTheme.label("", 16, SiteTheme.DIM, false)
	col.add_child(_tag_line)
	_tag_bar = SiteTheme.bar(150, 6)
	col.add_child(_tag_bar)
	_centre.add_child(_tag)
	_tag.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	_tag.offset_left = 54
	_tag.offset_top = 22
	_tag.visible = false


func _middle() -> void:
	var dot := Panel.new()
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var s := SiteTheme.box(Color(1, 1, 1, 0.85), 0)
	s.set_corner_radius_all(4)
	s.border_color = Color(0, 0, 0, 0.5)
	s.set_border_width_all(1)
	dot.add_theme_stylebox_override("panel", s)
	dot.custom_minimum_size = Vector2(6, 6)
	_place(dot, Control.PRESET_CENTER, Vector2.ZERO, _centre)
	_wind_bar = SiteTheme.bar(90, 6)
	_wind_bar.visible = false
	_place(_wind_bar, Control.PRESET_CENTER, Vector2(0, 26), _centre)
	_rounds = SiteTheme.label("", 20)
	_rounds.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_rounds.add_theme_constant_override("outline_size", 8)
	_rounds.add_theme_color_override("font_outline_color", Color(0.1, 0.12, 0.18, 0.9))
	_place(_rounds, Control.PRESET_BOTTOM_RIGHT, Vector2(-26, -26), _centre)
	_chain = SiteTheme.label("", 22)
	_chain.add_theme_constant_override("outline_size", 6)
	_chain.add_theme_color_override("font_outline_color", Color(0.1, 0.12, 0.18, 0.8))
	_place(_chain, Control.PRESET_CENTER, Vector2(0, 120), _centre)
	_count = SiteTheme.label("", 54, SiteTheme.YELLOW)
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_count.add_theme_constant_override("outline_size", 12)
	_count.add_theme_color_override("font_outline_color", Color(0.1, 0.12, 0.18, 0.9))
	_place(_count, Control.PRESET_CENTER, Vector2(0, -170))
	_survey_tag = SiteTheme.label("", 17, SiteTheme.YELLOW, false)
	_survey_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_survey_plate = SiteTheme.plate(10)
	_survey_plate.visible = false
	_survey_plate.add_child(_survey_tag)
	_place(_survey_plate, Control.PRESET_CENTER_TOP, Vector2(0, 104), _centre)
	_card = SiteTheme.plate(20)
	_card_col = VBoxContainer.new()
	_card.add_child(_card_col)
	_card.visible = false
	_place(_card, Control.PRESET_TOP_RIGHT, Vector2(-22, 142))


func _bottom() -> void:
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_END
	col.add_theme_constant_override("separation", 12)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_low = col
	_root.add_child(col)
	col.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	col.offset_top = -300
	col.offset_bottom = -20
	_prompt = ActionPrompt.make("use", "Tools for sale", 32)
	_hint = ActionPrompt.make("swing", "", 30)
	for a: ActionPrompt in [_prompt, _hint]:
		var p := SiteTheme.plate(8)
		p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		p.visible = false
		p.add_child(a)
		col.add_child(p)
	_dot = SiteTheme.plate(12)
	_dot.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_dot_text = SiteTheme.label("", 19, SiteTheme.TEXT, false)
	_dot_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dot_text.custom_minimum_size.x = 620
	_dot_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_dot.add_child(_dot_text)
	_dot.visible = false
	col.add_child(_dot)
	var holder := SiteTheme.plate(10)
	holder.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_tools = HBoxContainer.new()
	_tools.add_theme_constant_override("separation", 6)
	_rack_plate = holder
	holder.add_child(_tools)
	col.add_child(holder)


## Makes room for a page of the clipboard: "" when there's none open.
func make_room(page: String) -> void:
	var side := "" if page == "" else Clipboard.side_of(page)
	rails.mark(page)
	_centre.visible = page == ""
	_rack_plate.visible = page == ""
	_surge.visible = side != "left"
	_card.modulate.a = 0.0 if side == "right" else 1.0
	var taken := Rails.EDGE + Rails.WIDTH + Clipboard.WIDTH + 20.0
	_low.offset_left = taken if side == "left" else 0.0
	_low.offset_right = -taken if side == "right" else 0.0


# --- Keeping it up to date ------------------------------------------------------

func _refresh() -> void:
	_strength.text = "Strength %d" % Game.progress.strength()
	var key := "%s|%s|%d" % [Game.progress.rack(), Game.progress.held, Game.progress.district]
	if key != _rack_key:
		_rack_key = key
		_rack()
	refresh_hands()
	if _target:
		_tag_text()


## The tools either side of the one you're holding, and the next to buy.
func _rack() -> void:
	for c in _tools.get_children():
		c.queue_free()
	var own := Game.progress.rack()
	var from := clampi(own.find(Game.progress.held) - RACK / 2, 0, maxi(0, own.size() - RACK))
	var show: Array = own.slice(from, from + RACK)
	for t: Dictionary in Catalog.tools():
		if Game.progress.on_sale(t.id):
			show.append(t.id)
			break
	for id: String in show:
		var t := Catalog.tool(id)
		var owned: bool = id in own
		var held: bool = id == Game.progress.held
		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", SiteTheme.box(SiteTheme.YELLOW if held else SiteTheme.PLATE_LIGHT if owned else Color(SiteTheme.PLATE_LIGHT, 0.4), 8, 14))
		p.custom_minimum_size = Vector2(108, 0)
		var l := SiteTheme.label(t.name if owned else "%s\n%s" % [t.name, Num.price(Game.progress.tool_price(t.id))], 13, SiteTheme.NAVY if held else SiteTheme.TEXT if owned else SiteTheme.DIM)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		p.add_child(l)
		_tools.add_child(p)


## What the machines make, and how far through a building they are.
func _at_work() -> void:
	var some := Game.progress.machines_owned() > 0
	_machines.visible = some
	_machines_bar.visible = some
	if some:
		_machines.text = "Machines %s a minute" % Num.money(Game.progress.machine_pay() * 60.0)
		_machines_bar.value = Game.session.work_share()


func _district() -> void:
	var done := Game.city.district_done(Game.progress.place)
	if is_inside_tree() and done > _bar.value:
		create_tween().tween_property(_bar, "value", done, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	else:
		_bar.value = done
	_percent.text = ("%.1f%% down" if done < 0.1 else "%.0f%% down") % (done * 100.0)
	_standing.text = "%d / %d standing" % [Game.city.standing(), Game.city.lots.size()]


var _since := 0.0

func _process(delta: float) -> void:
	_shown_money = lerpf(_shown_money, Game.progress.money, minf(1.0, delta * 10.0))
	if absf(_shown_money - Game.progress.money) < 0.6:
		_shown_money = Game.progress.money
	_money.text = Num.money(_shown_money)
	_bounce_for -= delta
	if _dot_for > 0.0:
		_dot_for -= delta
		_dot.visible = _dot_for > 0.0
	if _count_left > 0.0:
		_count_left -= delta
		_count.text = "Get clear!\n%d" % ceili(_count_left) if _count_left > 0.0 else ""
	if site and site.player:
		_scope.visible = site.player.scoped()
		_wind_bar.visible = site.player.wound > Player.HARDLY
		_wind_bar.value = site.player.wound
	if _tag.visible and _target == null:    # It went while you were looking at it.
		show_target(null)
	_since += delta
	if _since > 0.5:
		_since = 0.0
		_district()
		_at_work()
		_hints()


func _hints() -> void:
	var p := Game.progress
	(_prompt.get_parent() as Control).visible = site != null and site.at_van() and _centre.visible
	_prompt.set_action("use", "Hand in what they asked for" if p.letters.values().has("pocket") else "Tools for sale")
	var show := ""
	if p.broken.is_empty() and Game.session.career.city == 1:
		show = "swing" if site.nearest_house(site.player.global_position) and site.distance_to(site.nearest_house(site.player.global_position), site.player.global_position) < 0.5 else "move"
	elif p.level("strength") == 0 and p.money >= p.upgrade_price("strength"):
		show = "clipboard"
	elif p.tools.size() == 1 and p.money >= p.tool_price("work_gloves"):
		show = "van"
	elif _wanted():
		show = "keepsake"
	elif p.plans.is_empty() and p.money >= p.plan_price("proper_boots") * 2.0:
		show = "plans"
	elif p.machines.is_empty() and p.money >= p.machine_price("labourer"):
		show = "machines"
	elif not site.player.charges.placed.is_empty():
		show = "set_off"
	elif site.player.carry.full():
		show = "throw" if int(p.notes.get("threw", 0)) < 3 else ""
	elif Carry.can_take(_target):
		show = "lift" if int(p.notes.get("threw", 0)) < 3 else ""
	elif _needs_heavy() and int(p.notes.get("heavy", 0)) < 3:
		show = "heavy"
	(_hint.get_parent() as Control).visible = show != "" and _centre.visible and not (_prompt.get_parent() as Control).visible
	for h: Array in HINTS:
		if h[0] == show:
			_hint.set_action(h[1], h[2])


func _wanted() -> bool:
	return _target != null and _target.has_meta("thing") and (_target.get_meta("house") as House).keeping(_target.get_meta("thing"))


## Whether what you're looking at would give to a heavy swing and nothing less.
func _needs_heavy() -> bool:
	if _target == null or not _target.has_meta("house") or site.player.armed() \
			or Player.STEADY.has(Game.progress.held) or Player.BAGS.has(Game.progress.held):
		return false
	var h: House = _target.get_meta("house")
	var row := h.row_of(_target)
	return h.can_hit(_target) and Game.progress.blocked_by(row) == "strength" and Game.progress.blocked_by(row, 1.0) == ""


## Shots left, or how to put down what you're carrying.
func refresh_hands() -> void:
	if site == null or site.player == null:
		return
	var p := site.player
	_rounds.text = "" if not p.armed() else "%d / %d" % [p.rounds_left(), Player.MAGS[Game.progress.held]] if p._reloading <= 0.0 else "Reloading"
	if Player.BAGS.has(Game.progress.held):
		_rounds.text = "%d placed    %d / %d" % [p.charges.placed.size(), p.charges_left(), p.bag_size()]
	_rounds.reset_size()
	_rounds.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 26)
	_rounds.position.y -= 56    # Clear of a full rack.


func show_target(body: Node3D) -> void:
	_target = body
	_bounce_for = 0.0
	_tag.visible = body != null
	if body:
		_read(body)
		_tag_text()


## The first time you look at something with a card on it, you read the card.
func _read(body: Node3D) -> void:
	var k: int = (body.get_meta("house") as House).letter_at(body) if body.has_meta("house") else -1
	if k >= 0 and Game.progress.state_of(k) == "":
		Game.progress.mark(k, "read")
		say(Letters.ALL[k][1], Letters.ALL[k][2])
		LGPlaytest.event("letter", {"which": k})


func _tag_text() -> void:
	if _target.has_meta("person"):
		_tag.visible = true
		_set_tag(_target.get_meta("person"), "On the job", SiteTheme.DIM, -1.0)
		return
	if _target.has_meta("protected"):
		_tag.visible = true
		var why_not: Variant = _target.get_meta("protected")
		_set_tag("Stays", why_not if why_not is String else "The trees and the fence round the site stay", SiteTheme.DIM, -1.0)
		return
	var house: House = _target.get_meta("house")
	var row := house.row_of(_target)
	if _wanted():
		_tag.visible = true
		_set_tag(house.name_of(_target), "Somebody wants this first:  %s" % Letters.keepsake(house.lot.letter), SiteTheme.YELLOW, -1.0)
		return
	if not house.can_hit(_target):
		_tag.visible = false
		return
	_tag.visible = true
	var why := Game.progress.blocked_by(row)
	var name := house.name_of(_target)
	var health := house.health(_target)
	if why == "":
		var worth: String = "" if row.value == 0 or row.building else Num.money(Game.progress.worth(row.value, 1.0, false, Game.progress.tool().gun)) + "  "
		_set_tag(name, worth + str(row.material).capitalize(), SiteTheme.GREEN, health if health < 1.0 else -1.0)
	else:
		var need := "Needs Strength %d" % int(row.strength)
		if str(row["class"]) != "any":
			need += ", " + str(row["class"])
		var other := Game.progress.owned_tool_for(row)
		if other != "":
			need = "Try the " + str(Catalog.tool(other).name).to_lower()
		if other == "" and _needs_heavy():
			need = "Needs a heavy swing"
		_set_tag(name, need, SiteTheme.RED, -1.0)


func _set_tag(title: String, line: String, colour: Color, health: float) -> void:
	_tag_name.text = title
	_tag_line.text = line
	_tag_line.add_theme_color_override("font_color", colour if colour != SiteTheme.GREEN else SiteTheme.YELLOW)
	_tag_edge.color = colour
	_tag_bar.visible = health >= 0.0
	_tag_bar.value = maxf(0.0, health)
	_tag.reset_size()


## A hit that did nothing: nudge the tag, which says why.
func show_bounce(_row: Dictionary, _why: String) -> void:
	if _bounce_for > 0.0 or not _tag.visible:
		return
	_bounce_for = 0.3
	var home := _tag.position
	var t := create_tween()
	for x: float in [7.0, -5.0, 3.0, 0.0]:
		t.tween_property(_tag, "position:x", home.x + x, 0.04)


## A quick swell. One at a time for each thing, so a run of them can't pile up.
func _pop(what: Control, to: float) -> void:
	if what.has_meta("pop"):
		(what.get_meta("pop") as Tween).kill()
	what.pivot_offset = Vector2(0.0 if what == _money else what.size.x / 2, what.size.y / 2)
	what.scale = Vector2.ONE * to
	var t := what.create_tween()
	t.tween_property(what, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	what.set_meta("pop", t)


func _on_chain(chain: float) -> void:
	_chain.text = "Chain x%.2f" % chain if chain > 1.04 else ""
	if chain > 1.04:
		_pop(_chain, 1.0 + 0.16 * chain)


func say(who: String, text: String) -> void:
	_dot_text.text = "%s:  %s" % [who, text]
	_dot.visible = true
	_dot_for = 3.0 + text.length() * 0.055


func countdown(seconds: float) -> void:
	_count_left = seconds


func show_survey(on: bool) -> void:
	_survey_tag.text = ""
	if on and site:
		var h := site.nearest_house(site.player.global_position)
		if h and h.is_open:
			_survey_tag.text = "%s   %s left inside\nTake %d more of the yellow supports to bring it down" % [h.lot.building.name,
				Num.money(Game.progress.worth(h.lot.inside_left())), h.structure.needed() - h.structure.lost()]
	_survey_plate.visible = _survey_tag.text != ""
	_survey_plate.reset_size()


func show_collapse(h: House, r: Dictionary) -> void:
	for c in _card_col.get_children():
		c.queue_free()
	_card_col.add_child(SiteTheme.label("%s %d is down" % [h.lot.building.name, h.lot.number + 1], 20, SiteTheme.YELLOW))
	for line: Array in [["The building", Num.money(r.shell) + ("  tidy, +%d%%" % roundi(float(Game.progress.boosts().tidy) * 100.0) if r.tidy else "")], ["Broken by hand", "%s things" % Num.count(r.stripped)],
			["Buried with it", "%s things, %s" % [Num.count(r.buried), Num.money(r.buried_pay)]]]:
		var row := HBoxContainer.new()
		var a := SiteTheme.label(line[0], 17, SiteTheme.DIM, false)
		a.custom_minimum_size.x = 150
		row.add_child(a)
		row.add_child(SiteTheme.label(line[1], 17, SiteTheme.TEXT, false))
		_card_col.add_child(row)
	_card.visible = true
	_card.modulate.a = 1.0
	var t := create_tween()
	t.tween_interval(9.0)
	t.tween_property(_card, "modulate:a", 0.0, 0.6)
	t.tween_callback(_card.hide)
	_district()
