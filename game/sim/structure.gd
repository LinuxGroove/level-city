class_name Structure
extends RefCounted
## What holds a building up: its street level outer walls, or its columns. Take
## enough of them and it comes down, leaning towards the side that lost the most.

## The share of the supports that has to go.
const GIVES_AT := 0.6
## How far off centre, on average, the ones you took can be for a tidy collapse.
const TIDY := 0.12

var lot: Lot
var supports: Array[int] = []


func _init(p_lot: Lot) -> void:
	lot = p_lot
	var panels := lot.get_plan().panels
	for i in panels.size():
		if panels[i].support:
			supports.append(i)


func needed() -> int:
	return maxi(1, ceili(supports.size() * GIVES_AT * lot.props))


func lost() -> int:
	return supports.filter(func(i: int): return lot.walls_gone.has(i)).size()


## 1 for a sound house, 0 when it goes.
func stability() -> float:
	return clampf(1.0 - float(lost()) / needed(), 0.0, 1.0)


func falls() -> bool:
	return lost() >= needed()


## The damage each support takes: the shell's integrity shared between the
## ones that would have to go without any perks: those take fewer walls, not
## tougher ones.
func panel_integrity() -> float:
	return float(lot.building.integrity) / ceili(supports.size() * GIVES_AT)


## Which way it leans, flat and in the house's own space; zero if evenly.
func lean() -> Vector3:
	var v := Vector3.ZERO
	for i in supports:
		if lot.walls_gone.has(i):
			var p: Dictionary = lot.get_plan().panels[i]
			# A column has no outside, so it leans the way the column stood.
			v += p.xform.basis.z if p.kind != "mass" else Vector3(p.xform.origin.x, 0, p.xform.origin.z).normalized()
	return v.normalized() if v.length() > 0.5 else Vector3.ZERO


## Whether it's coming straight down into its own footprint: columns taken from
## all round, so nothing pulls it over.
func tidy() -> bool:
	if not lot.get_plan() is BigPlan or (lot.plan as BigPlan).topples:
		return false
	var pull := Vector3.ZERO
	for i in supports:
		if lot.walls_gone.has(i):
			var at: Vector3 = lot.plan.panels[i].xform.origin
			pull += Vector3(at.x / lot.plan.half.x, 0, at.z / lot.plan.half.y)
	return pull.length() <= TIDY * lost()
