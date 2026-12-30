class_name BuyCard
extends PanelContainer
## One thing you can buy: its name and level, what it does, how far off the
## next mark is, and its price. It asks `offer` how things stand whenever it's
## refreshed, so it never has to be built again.
##
## An offer is {"title", "text", "button", "able"}, and may have "level",
## "along" (0 to 1, towards the next mark), "mark" and "dim". A card that only
## tells you something has no "button" or "able".

const BUTTON := 108
## Long enough that a double click is over.
const REST := 0.4

var id := ""
var offer: Callable
## For the tooltip: () -> what TipCard shows, or {} for nothing.
var tip := Callable()
var button: Button
var _title: Label
var _level: Label
var _text: Label
var _mark: Label
var _bar: ProgressBar
var _gold := false
var _resting := false


static func make(p_id: String, p_offer: Callable, buy: Callable, p_tip := Callable()) -> BuyCard:
	var c := BuyCard.new()
	c.id = p_id
	c.offer = p_offer
	c.tip = p_tip
	c._build(buy)
	c.refresh()
	return c


func _build(buy: Callable) -> void:
	size_flags_horizontal = SIZE_EXPAND_FILL
	mouse_filter = MOUSE_FILTER_PASS
	add_theme_stylebox_override("panel", Glass.pane())
	mouse_entered.connect(func(): add_theme_stylebox_override("panel", Glass.pane(12, 0.12)))
	mouse_exited.connect(func(): add_theme_stylebox_override("panel", Glass.pane()))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(row)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = SIZE_EXPAND_FILL
	col.size_flags_vertical = SIZE_SHRINK_CENTER
	col.add_theme_constant_override("separation", 1)
	col.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_child(col)
	var head := HBoxContainer.new()
	head.mouse_filter = MOUSE_FILTER_IGNORE
	col.add_child(head)
	_title = SiteTheme.label("", 17)
	head.add_child(_title)
	_level = SiteTheme.label("", 15, SiteTheme.YELLOW)
	head.add_child(_level)
	_text = SiteTheme.label("", 16, SiteTheme.DIM.lightened(0.25), false)
	_mark = SiteTheme.label("", 14, SiteTheme.DIM.lightened(0.15), false)
	_bar = SiteTheme.bar(60, 4)
	_bar.mouse_filter = MOUSE_FILTER_IGNORE
	for l: Label in [_text, _mark]:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_text)
	col.add_child(_bar)
	col.add_child(_mark)
	button = Glass.button("", buy if buy.is_valid() else func(): pass, BUTTON, false, 50)
	button.name = id
	button.mouse_filter = MOUSE_FILTER_PASS
	button.size_flags_vertical = SIZE_SHRINK_CENTER
	row.add_child(button)


func refresh() -> void:
	var o: Dictionary = offer.call()
	_title.text = o.title
	_level.text = o.get("level", "")
	_text.text = o.text
	_text.visible = o.text != ""
	_mark.text = o.get("mark", "")
	_mark.visible = _mark.text != ""
	_bar.visible = _mark.visible
	_bar.value = o.get("along", 0.0)
	button.text = o.get("button", "")
	button.disabled = not o.get("able", false) or _resting
	_title.add_theme_color_override("font_color", SiteTheme.DIM if o.get("dim", false) else SiteTheme.TEXT)
	if o.get("able", false) != _gold:
		_gold = not _gold
		Glass.paint(button, _gold)


## Its button does something else now. The second half of a double click on what
## it did before mustn't set that off.
func rest() -> void:
	_resting = true
	button.disabled = true
	get_tree().create_timer(REST).timeout.connect(_rested)


func _rested() -> void:
	_resting = false
	refresh()


## Bought: a quick warm wash over the card.
func shine() -> void:
	modulate = Color(1.5, 1.4, 1.1)
	create_tween().tween_property(self, "modulate", Color.WHITE, 0.35)
