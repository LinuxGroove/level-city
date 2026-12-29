class_name PerkTree
extends HBoxContainer
## The three branches your reputation is spent on. Each perk hangs from the one
## it needs. It only asks: `bought` says what was pressed.

signal bought(id: String)

const BRANCHES := ["Hands", "Trade", "Firm"]
const GAP := 12


static func make(width: float) -> PerkTree:
	var t := PerkTree.new()
	t.add_theme_constant_override("separation", GAP)
	for branch: String in BRANCHES:
		var col := VBoxContainer.new()
		col.custom_minimum_size.x = (width - GAP * (BRANCHES.size() - 1)) / BRANCHES.size()
		col.add_theme_constant_override("separation", 0)
		t.add_child(col)
		var head := SiteTheme.label(branch, 20, SiteTheme.YELLOW)
		head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(head)
		for p: Dictionary in Catalog.perks():
			if p.branch == branch and p.needs == "":
				t._grow(col, p, 0)
	return t


## A perk, and then everything that hangs from it.
func _grow(col: VBoxContainer, p: Dictionary, deep: int) -> void:
	var c := Game.session.career
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 0)
	col.add_child(row)
	if deep > 0:
		row.add_child(_line(deep, c.perk_open(p.id)))
	row.add_child(_node(p))
	for next: Dictionary in Catalog.perks():
		if next.needs == p.id:
			_grow(col, next, deep + 1)


func _line(deep: int, lit: bool) -> Control:
	var l := Control.new()
	l.custom_minimum_size.x = 16 * deep
	l.draw.connect(func():
		var ink := SiteTheme.YELLOW if lit else Color(SiteTheme.DIM, 0.5)
		var x := 16.0 * deep - 9.0
		l.draw_line(Vector2(x, 0), Vector2(x, l.size.y / 2), ink, 3)
		l.draw_line(Vector2(x - 1.5, l.size.y / 2), Vector2(16.0 * deep, l.size.y / 2), ink, 3))
	return l


func _node(p: Dictionary) -> Control:
	var c := Game.session.career
	var have := c.perk(p.id)
	var holder := MarginContainer.new()
	holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side: String in ["margin_top", "margin_bottom"]:
		holder.add_theme_constant_override(side, 4)
	var plate := PanelContainer.new()
	var look := SiteTheme.box(Color("262d43") if have == 0 else Color("33405f"), 10, 12)
	if have > 0:
		look.border_color = SiteTheme.YELLOW
		look.border_width_left = 4
	plate.add_theme_stylebox_override("panel", look)
	holder.add_child(plate)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	plate.add_child(col)
	var open := c.perk_open(p.id)
	var level := "" if int(p.levels) == 1 else "  %d" % have if int(p.levels) > 100 else "  %d/%d" % [have, int(p.levels)]
	for line: Array in [[p.name + level, 16, SiteTheme.TEXT if open else SiteTheme.DIM, true], [p.text, 15, SiteTheme.DIM, false]]:
		var l := SiteTheme.label(line[0], line[1], line[2], line[3])
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(l)
	var b := LGUi.button("Yours" if c.perk_maxed(p.id) else "%d reputation" % c.perk_cost(p.id) if open else "Needs %s" % Catalog.perk(p.needs).name, bought.emit.bind(p.id), 0)
	b.name = p.id
	b.disabled = not c.can_buy_perk(p.id)
	b.add_theme_font_size_override("font_size", 14)
	col.add_child(b)
	return holder
