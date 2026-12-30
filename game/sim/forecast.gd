class_name Forecast
extends RefCounted
## What buying something would do, worked out by trying it on a copy of you
## (Progress.imagine). Nothing here changes anything.

enum { WHOLE, NUMBER, TIMES, SHARE, SECONDS, MONEY }

## Seconds from one thing to the next with no Footwork, as the balance script
## has it. Only ever used to compare one set of upgrades with another.
const WALK := 1.8
const GUN_WALK := 0.35


## Everything about you that a purchase can change: [name, value, how to write it].
static func stats(p: Progress) -> Array[Array]:
	var up := p.boosts()
	# Something you're only just strong enough for, that your tool isn't special against.
	var plain := {"class": "any", "strength": p.strength(), "material": ""}
	return [
		["Strength", p.strength(), WHOLE],
		["Damage", p.damage_to(plain), NUMBER],
		["Swings a second", p.swings_per_second(), NUMBER],
		["Things hit by a swing", p.hits(), WHOLE],
		["Quickness on your feet", p.pace(), TIMES],
		["Money for everything", p.pay_rate(), TIMES],
		["Chance of a clean break", p.clean_chance(), SHARE],
		["A clean break pays", float(up.clean_pay), TIMES],
		["Workers", p.crew(), WHOLE],
		["The chain goes up to", p.chain_max(), TIMES],
		["The chain waits", float(up.chain_time), SECONDS],
		["A surge lasts", float(up.surge_time), SECONDS],
		["Time between rush jobs", float(up.job_wait), SHARE],
		["Paid for what's buried", float(up.keep), SHARE],
		["Walls to bring a building down", float(up.supports), SHARE],
		["Prices", float(up.price), SHARE],
		["Down before the next permit", float(up.clearance), SHARE],
		["Tune-ups a tool takes", int(up.tune_ups), WHOLE],
		["Tools you start a city with", int(up.start_tools), WHOLE],
		["Machines make, a minute", p.machine_pay() * 60.0, MONEY],
		["Machine speed", float(up.plant), TIMES],
		["Paid for what machines wreck", p.haul(), SHARE],
		["Machine speed while you're away", float(up.night), SHARE],
		["Price of machines", float(up.machine_price), SHARE],
		["Price of plans", float(up.plan_price), SHARE],
		["A heavy swing does", float(up.heavy), TIMES],
		["What you throw does", float(up.throw), TIMES],
		["Your reach", float(up.reach), TIMES],
		["Charges in the bag", float(up.bag), TIMES],
		["Quickness reloading", float(up.reload), TIMES],
		["Shakes another thing loose", float(up.aftershock), SHARE],
		["Takes next door with it", float(up.domino), SHARE],
		["A building creaks for", float(up.fall_time), SECONDS],
		["Extra for falling straight down", float(up.tidy), SHARE],
		["A rush job's bonus", float(up.job_bonus), SHARE],
	]


## The lines that differ between two of you: [name, before, after, change], all
## ready to show. Change is "" where a percentage would say nothing.
static func changes(before: Progress, after: Progress) -> Array[Array]:
	var out: Array[Array] = []
	var a := stats(before)
	var b := stats(after)
	for i in a.size():
		if is_equal_approx(a[i][1], b[i][1]):
			continue
		var how: int = a[i][2]
		var gain := ""
		if how in [NUMBER, TIMES, MONEY] and a[i][1] > 0.0:
			gain = share(b[i][1] / a[i][1] - 1.0)
		out.append([a[i][0], write(a[i][1], how), write(b[i][1], how), gain])
	return out


static func write(v: float, how: int) -> String:
	match how:
		WHOLE:
			return Num.count(v)
		TIMES:
			return "x" + Num.plain(v)
		SHARE:
			return str(snappedf(v * 100.0, 0.1)).trim_suffix(".0") + "%"
		MONEY:
			return Num.money(v)
		SECONDS:
			return Num.plain(v) + " s"
	return Num.plain(v)


## "+9.2%", to a tenth, since many of them are small.
static func share(v: float) -> String:
	return "%+.1f%%" % (v * 100.0) if absf(v) < 10.0 else "x" + Num.plain(1.0 + v)


## How fast you earn from what's standing here, as a score: every kind of thing
## at what it pays a second with your best tool, counting how many there are,
## and nothing for what you can't break. Only the ratio of
## two scores means anything.
static func pace(p: Progress, stock: Dictionary) -> float:
	var sum := 0.0
	var pay := p.pay_rate() * (1.0 + p.clean_chance() * (float(p.boosts().clean_pay) - 1.0)) * (1.0 + (p.chain_max() - 1.0) / 2.0)
	var speed := 1.0 + 0.02 * p.level("swing_speed")
	var swift := float(p.boosts().speed) * speed
	var tools := p.rack().map(func(id: String) -> Dictionary: return Catalog.tool(id))
	for id: String in stock:
		var t := Catalog.thing(id)
		var best := 0.0
		for tool: Dictionary in tools:
			var hit := p.damage_to(t, tool.id)
			if hit > 0.0:
				var secs: float = WALK * (GUN_WALK if tool.gun else 1.0) / p.pace() + ceilf(t.integrity / hit) / (tool.speed * swift)
				best = maxf(best, sqrt(Rules.hits(tool, p.level("follow_through")) + int(p.boosts().hits)) * (1.0 + float(p.boosts().aftershock)) * (float(Catalog.data().gun_pay) if tool.gun else 1.0) / secs)
		sum += t.value * stock[id] * best
	return sum * pay


## How many of each kind of thing the buildings still up in a district came with.
static func stock(city: City, district: int) -> Dictionary:
	var out := {}
	for lot in city.in_district(district):
		if not lot.down:
			for id: String in lot.counts:
				out[id] = int(out.get(id, 0)) + int(lot.counts[id])
	return out


## The kinds of thing here that `after` could break and `before` can't.
static func opens(before: Progress, after: Progress, here: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for id: String in here:
		var t := Catalog.thing(id)
		if before.owned_tool_for(t) == "" and after.owned_tool_for(t) != "":
			out.append(t.name)
	return out


## Minutes of work until a price has paid for itself, from what you've been
## earning a minute and how much faster you'd earn. INF if it doesn't make you
## faster, or there's nothing to go by yet.
static func payback(price: float, a_minute: float, gain: float) -> float:
	return price / (a_minute * gain) if a_minute > 0.0 and gain > 1e-6 else INF
