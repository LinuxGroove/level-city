class_name PerkTree
extends VBoxContainer
## The three branches your reputation is spent on. Each perk hangs from the one
## it needs. `card` makes the card for a perk, so buying is the sheet's business.

const BRANCHES := ["Hands", "Trade", "Firm"]
const STEP := 18

var _card: Callable


static func make(card: Callable) -> PerkTree:
	var t := PerkTree.new()
	t._card = card
	t.size_flags_horizontal = SIZE_EXPAND_FILL
	t.add_theme_constant_override("separation", 0)
	for branch: String in BRANCHES:
		t.add_child(SiteTheme.label(branch, 18, SiteTheme.YELLOW))
		for p: Dictionary in Catalog.perks():
			if p.branch == branch and p.needs == "":
				t._grow(p, 0)
	return t


## A perk, and then everything that hangs from it.
func _grow(p: Dictionary, deep: int) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 0)
	add_child(row)
	if deep > 0:
		row.add_child(_line(deep, p.id))
	var holder := MarginContainer.new()
	holder.size_flags_horizontal = SIZE_EXPAND_FILL
	for side: String in ["margin_top", "margin_bottom"]:
		holder.add_theme_constant_override(side, 3)
	holder.add_child(_card.call(p))
	row.add_child(holder)
	for next: Dictionary in Catalog.perks():
		if next.needs == p.id:
			_grow(next, deep + 1)


func _line(deep: int, id: String) -> Control:
	var l := Control.new()
	l.custom_minimum_size.x = STEP * deep
	l.mouse_filter = MOUSE_FILTER_IGNORE
	l.draw.connect(func():
		var ink := SiteTheme.YELLOW if Game.session.career.perk_open(id) else Color(SiteTheme.DIM, 0.6)
		var x := STEP * deep - 10.0
		l.draw_line(Vector2(x, 0), Vector2(x, l.size.y / 2), ink, 2)
		l.draw_line(Vector2(x - 1, l.size.y / 2), Vector2(STEP * deep, l.size.y / 2), ink, 2))
	return l
