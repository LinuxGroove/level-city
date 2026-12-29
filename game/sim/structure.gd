class_name Structure
extends RefCounted
## What holds a house up: its street level outer walls. Take enough of them
## and it comes down, leaning towards the side that lost the most.

## The share of the supports that has to go.
const GIVES_AT := 0.6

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
			v += lot.get_plan().panels[i].xform.basis.z
	return v.normalized() if v.length() > 0.5 else Vector3.ZERO
