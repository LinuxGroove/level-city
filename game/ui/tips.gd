class_name Tips
extends RefCounted
## Puts a Forecast into words for a TipCard: what changes, what it opens up,
## and how soon it pays for itself.

static var _stock := {}
static var _stock_for := []


static func upgrade(id: String, want: int) -> Dictionary:
	var p := Game.progress
	var u := Catalog.upgrade(id)
	if p.maxed(id):
		return {"title": u.name, "text": "As far as it goes."}
	var deal := p.upgrade_deal(id, want)
	var after := p.imagine()
	after.levels[id] = p.level(id) + int(deal.count)
	return _tip("%s  %d > %d" % [u.name, p.level(id), after.level(id)], "", after, deal.price)


static func tool(id: String, want: int) -> Dictionary:
	var p := Game.progress
	var t := Catalog.tool(id)
	var after := p.imagine()
	after.held = id
	if not p.tools.has(id):
		after.tools[id] = 0
		return _tip(t.name, "Against the %s you're holding:" % str(p.tool().name).to_lower(), after, p.tool_price(id))
	if not p.can_tune(id):
		return {"title": t.name, "text": "Yours, and tuned as far as it goes." if id != "bare_hands" else "Always with you."}
	var deal := p.tune_deal(id, want)
	after.tools[id] = int(p.tools[id]) + int(deal.count)
	var before := p.imagine()
	before.held = id
	return _tip("%s  +%d > +%d" % [t.name, p.tools[id], after.tools[id]], "", after, deal.price, before)


static func machine(id: String, want: int) -> Dictionary:
	var p := Game.progress
	var m := Catalog.machine(id)
	var had := p.machine(id)
	if had >= int(Catalog.data().machine.most):
		return {"title": m.name, "text": "There's no more room in the yard."}
	var deal := p.machine_deal(id, want)
	var after := p.imagine()
	after.machines[id] = had + int(deal.count)
	return _tip("%s  %d > %d" % [m.name, had, after.machine(id)], "Works through the city by itself.", after, deal.price)


static func plan(id: String) -> Dictionary:
	var p := Game.progress
	var k := Catalog.plan(id)
	var after := p.imagine()
	after.plans[id] = true
	var out := _tip(k.name, "", after, p.plan_price(id))
	var news := brings(id)
	if not news.is_empty():
		out.notes = [["Puts on sale: %s" % ", ".join(news), SiteTheme.YELLOW]]
	return out


## What a plan puts on sale.
static func brings(id: String) -> Array[String]:
	var out: Array[String] = []
	for row: Dictionary in Catalog.machines() + Catalog.upgrades():
		if row.plan == id:
			out.append(row.name)
	return out


static func perk(id: String, want: int) -> Dictionary:
	var c := Game.session.career
	var k := Catalog.perk(id)
	if not c.perk_open(id):
		return {"title": k.name, "text": "Buy %s first." % Catalog.perk(k.needs).name}
	if c.perk_maxed(id):
		return {"title": k.name, "text": "All yours, in every city."}
	var after := Game.progress.imagine()
	after.career.perks[id] = c.perk(id) + int(c.perk_deal(id, want).count)
	var out := _tip("%s  %d > %d" % [k.name, c.perk(id), after.career.perk(id)], "", after, -1.0)
	out.notes.append(["Yours for good, in every city.", SiteTheme.DIM.lightened(0.25)])
	return out


## `price` is below nothing for what isn't paid for in money.
static func _tip(title: String, text: String, after: Progress, price: float, before: Progress = null) -> Dictionary:
	var s := Game.session
	if before == null:
		before = s.progress.imagine()
	var notes := []
	var here := _here()
	var opens := Forecast.opens(before, after, here)
	if not opens.is_empty():
		var more := opens.size() - 3
		notes.append(["You could break: %s%s" % [", ".join(opens.slice(0, 3)).to_lower(), " and %d more" % more if more > 0 else ""], SiteTheme.YELLOW])
	var was := Forecast.pace(before, here)
	var gain := Forecast.pace(after, here) / was - 1.0 if was > 0.0 else 0.0
	if price >= 0.0:
		notes.append_array(_return(price, s.a_minute(), gain, (after.machine_pay() - before.machine_pay()) * 60.0, before.machine_pay() * 60.0))
	return {"title": title, "text": text, "rows": Forecast.changes(before, after), "notes": notes}


## `gain` is on what you make yourself; `more` is what the machines would add a
## minute to the `machines` they make now.
static func _return(price: float, a_minute: float, gain: float, more := 0.0, machines := 0.0) -> Array:
	if more > 0.0:
		more += maxf(0.0, a_minute - machines) * maxf(0.0, gain)
		return [["About %s more a minute" % Num.money(more), SiteTheme.GREEN],
			["Pays for itself in %s" % minutes(price / more), SiteTheme.GREEN]]
	if gain < 0.0005:
		return [["You wouldn't earn any faster here for it.", SiteTheme.DIM.lightened(0.25)]]
	if a_minute <= 0.0:
		return [["About %s on what you earn here. Work a little to see how soon it pays for itself." % Forecast.share(gain), SiteTheme.GREEN]]
	return [["About %s more a minute, on %s" % [Num.money(a_minute * gain), Num.money(a_minute)], SiteTheme.GREEN],
		["Pays for itself in %s" % minutes(Forecast.payback(price, a_minute, gain)), SiteTheme.GREEN]]


static func minutes(m: float) -> String:
	if m < 1.0:
		return "under a minute"
	if m < 90.0:
		return "about %d minute%s" % [roundi(m), "" if roundi(m) == 1 else "s"]
	return "about %s hours" % Num.plain(snappedf(m / 60.0, 0.1) if m < 6000.0 else roundf(m / 60.0))


static func _here() -> Dictionary:
	var key := [Game.session.get_instance_id(), Game.progress.place, Game.city.standing(), Game.session.career.city]
	if key != _stock_for:
		_stock_for = key
		_stock = Forecast.stock(Game.city, Game.progress.place)
	return _stock
