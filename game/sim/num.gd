class_name Num
extends RefCounted
## Every number on the screen is written here, so they all read alike and all
## follow the player's choice: short names ($1.25M) or scientific ($1.25e6).
## What you have is rounded down and what things cost is rounded up, so a price
## never looks like something you can afford when you can't.

const SHORT := "short"
const SCIENTIFIC := "scientific"
const NAMES := ["K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc", "No", "Dc"]
## Up to here numbers are written out in full.
const FULL := 100_000.0
const MOST := 1e300

## How the player wants them. Game sets it from the settings.
static var style := SHORT


## "$1,234", "$12.3M", rounded down.
static func money(v: float) -> String:
	return "$" + _write(v, false)


## The same rounded up, for prices.
static func price(v: float) -> String:
	return "$" + _write(v, true)


## A count of anything: "4,307", "1.25M".
static func count(v: float) -> String:
	return _write(v, false)


## A small number as short as it goes: "1.8", "24", "9,000".
static func plain(v: float) -> String:
	return _write(v, false) if v >= 1000.0 or v == floorf(v) else str(snappedf(v, 0.01))


## A share as a percentage: "+12%".
static func percent(share: float) -> String:
	return "%+d%%" % roundi(share * 100.0)


static func clock(seconds: float) -> String:
	var s := ceili(maxf(0.0, seconds))
	@warning_ignore("integer_division")
	return "%d:%02d" % [s / 60, s % 60]


static func _write(v: float, up: bool) -> String:
	# Out of range should never get here, but must never read as free if it does.
	v = clampf(v, 0.0, MOST) if not is_nan(v) else MOST if up else 0.0
	v = ceilf(v) if up else floorf(v)
	if v < FULL:
		var s := str(int(v))
		return s.left(-3) + "," + s.right(3) if s.length() > 3 else s
	var power := floori(log(v) / log(10.0) + 1e-9)
	if v < pow(10.0, power):
		power -= 1    # The logarithm can land a hair too high.
	# The number in steps of the last digit shown. Divided in one go: two
	# roundings could take a whole step off.
	var unit := _unit(power)
	var places := 2 - (power - unit)
	var steps := v / pow(10.0, power - 2)
	var near := roundf(steps)
	if absf(steps - near) > 1e-9 * near:
		near = ceilf(steps) if up else floorf(steps)
	if near >= 1000.0:    # Rounded up into the next digit: 9.999 is 10.0.
		near = 100.0
		power += 1
		unit = _unit(power)
		places = 2 - (power - unit)
	return "%.*f" % [places, near / pow(10.0, places)] + _name(unit)


## The power of ten a number of this size is written in.
static func _unit(power: int) -> int:
	@warning_ignore("integer_division")
	var thousands := power / 3
	return power if style == SCIENTIFIC or thousands > NAMES.size() else thousands * 3


static func _name(unit: int) -> String:
	@warning_ignore("integer_division")
	var thousands := unit / 3
	return "e%d" % unit if style == SCIENTIFIC or thousands > NAMES.size() else NAMES[thousands - 1]
