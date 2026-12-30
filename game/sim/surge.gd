class_name Surge
extends RefCounted
## What rewards keeping at it. Break enough with the chain full and there's a
## surge: everything pays and moves faster for a while. Now and then Dot rings
## with a rush job, so many of something against the clock, which pays a bonus
## and starts a surge as well. Nothing here is saved, like the chain, and none
## of it goes on while you're away.

signal changed
signal job_offered(job: Dictionary)
signal job_over(job: Dictionary, won: bool)

var left := 0.0            ## Seconds of surge to go.
var lasts := 1.0           ## And how many it had.
var filled := 0            ## Breaks made with a full chain since the last one.
## {"id", "count", "done", "left", "seconds", "made"} and "material" if it matters.
var job := {}
var wait := 0.0            ## Seconds of work until Dot rings.
var wants_job := false     ## Set when she does. Session thinks of the job.
var _awake := 0.0          ## Seconds until you count as having stopped.


func on() -> bool:
	return left > 0.0


## How full the meter is, 0 to 1.
func fill() -> float:
	return float(filled) / float(Catalog.data().surge.breaks)


func begin(seconds: float) -> void:
	left = maxf(left, seconds)
	lasts = left
	filled = 0
	changed.emit()


## You broke something. Returns whether the meter's now full.
func count(row: Dictionary, paid: float, chain_full: bool) -> bool:
	_awake = float(Catalog.data().jobs.awake)
	if not job.is_empty() and _wants(row):
		job.done += 1
		job.made += paid
		if job.done >= job.count:
			var was := job
			job = {}
			job_over.emit(was, true)
	if on() or not chain_full or row.building:
		return false
	filled += 1
	changed.emit()
	return filled >= int(Catalog.data().surge.breaks)


func _wants(row: Dictionary) -> bool:
	match job.id:
		"building":
			return row.building
		"material":
			return not row.building and row.material == job.material
	return not row.building


func offer(p_job: Dictionary) -> void:
	job = p_job
	job.merge({"done": 0, "made": 0.0, "left": float(job.seconds)})
	job_offered.emit(job)


func stop() -> void:
	left = 0.0
	filled = 0
	job = {}
	_awake = 0.0
	changed.emit()


## Seconds until something here happens by itself.
func soonest() -> float:
	var out := left if on() else INF
	if not job.is_empty():
		out = minf(out, job.left)
	elif _awake > 0.0:
		out = minf(out, minf(_awake, wait) if wait > 0.0 else _awake)
	return out


## Never longer than soonest(): Session sees to that.
func tick(delta: float) -> void:
	if on():
		left -= delta
		if left <= 1e-9:
			left = 0.0
			changed.emit()
	if not job.is_empty():
		job.left -= delta
		if job.left <= 1e-9:
			var was := job
			job = {}
			job_over.emit(was, false)
	elif _awake > 0.0:
		_awake -= delta
		wait -= delta
		if wait <= 1e-9:
			wait = 0.0
			wants_job = true
		if _awake <= 1e-9:
			_awake = 0.0


## "Break 8 glass things".
static func title(j: Dictionary) -> String:
	match j.id:
		"building":
			return "Bring down a building"
		"material":
			return "Break %d %s things" % [j.count, j.material]
	return "Break %d things" % j.count
