class_name SurgePanel
extends VBoxContainer
## The surge meter, and Dot's rush job when there is one. Reads Game.session.

const WIDTH := 250
const SHOW_NEWS := 4.5

var _surge_plate: PanelContainer
var _title: Label
var _bar: ProgressBar
var _job_plate: PanelContainer
var _job: Label
var _job_line: Label
var _job_bar: ProgressBar
var _news_plate: PanelContainer
var _news_title: Label
var _news_line: Label
var _news := []
var _news_left := 0.0


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 10)
	for i in 3:
		var plate := SiteTheme.plate(12)
		plate.custom_minimum_size.x = WIDTH
		plate.visible = false
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 4)
		plate.add_child(col)
		add_child(plate)
		var a := SiteTheme.label("", 16, SiteTheme.YELLOW)
		col.add_child(a)
		var b: Label = null
		if i > 0:
			b = SiteTheme.label("", 15, SiteTheme.TEXT, false)
			b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			col.add_child(b)
		var bar: ProgressBar = null
		if i < 2:
			bar = SiteTheme.bar(WIDTH - 24, 7)
			col.add_child(bar)
		match i:
			0:
				_surge_plate = plate
				_title = a
				_bar = bar
			1:
				_job_plate = plate
				_job = a
				_job_line = b
				_job_bar = bar
			2:
				_news_plate = plate
				_news_title = a
				_news_line = b
	Game.awarded.connect(func(a: Dictionary): tell("Award: " + a.name, "%s, for good" % Boosts.words(a.gives)))
	Game.job_over.connect(_on_job_over)
	Game.surge_changed.connect(_started)


## A line of good news. They wait their turn.
func tell(title: String, line: String) -> void:
	_news.append([title, line])


func _on_job_over(job: Dictionary, won: bool) -> void:
	if won:
		tell("Rush job done", "%s bonus, and a surge" % Num.money(job.bonus))
	else:
		tell("Rush job over", "Out of time. Dot will ring again.")


var _was_on := false

func _started() -> void:
	var on := Game.session.surge.on()
	if on and not _was_on and is_inside_tree():    # It can start as you leave.
		Fx.at.play("buy", get_viewport().get_camera_3d().global_position, -6.0, 1.3)
	_was_on = on


func _process(delta: float) -> void:
	var s := Game.session.surge
	_surge_plate.visible = s.on() or s.filled > 0
	if s.on():
		_title.text = "Surge!  %s money  %d" % ["x%s" % Num.plain(1.0 + float(Catalog.data().surge.pay)), ceili(s.left)]
		_bar.value = s.left / s.lasts
	else:
		_title.text = "Next surge"
		_bar.value = s.fill()
	_job_plate.visible = not s.job.is_empty()
	if _job_plate.visible:
		_job.text = "Rush job  %s" % Num.clock(s.job.left)
		_job_line.text = Surge.title(s.job) + ("" if s.job.count == 1 else ":  %d" % s.job.done)
		_job_bar.value = s.job.left / s.job.seconds
	_news_left -= delta
	if _news_left <= 0.0:
		_news_plate.visible = not _news.is_empty()
		if _news_plate.visible:
			var n: Array = _news.pop_front()
			_news_title.text = n[0]
			_news_line.text = n[1]
			_news_left = SHOW_NEWS
