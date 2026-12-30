class_name FirmPages
extends RefCounted
## The two pages of the clipboard for the firm: the machines that work by
## themselves, and the plans that are bought once. They fill a Clipboard's list
## and leave the buying to it.


# --- Machines ------------------------------------------------------------------

static func machines(c: Clipboard) -> void:
	c._list.add_child(c._card("at_work", _at_work, Callable(), Callable(), false))
	for m: Dictionary in Catalog.machines():
		if Game.progress.machine_open(m.id):
			c._list.add_child(c._card(m.id, _machine_offer.bind(c, m), func(): c._buy(m.id, func(): return Game.progress.buy_machine(m.id, c._said(m.id))),
				func(): return Tips.machine(m.id, c.amount)))
	var next := Catalog.machines().filter(func(m: Dictionary) -> bool: return not Game.progress.machine_open(m.id))
	if not next.is_empty():
		c._note("Next: the %s, once you've bought %s." % [str(next[0].name).to_lower(), Catalog.plan(next[0].plan).name], SiteTheme.DIM.lightened(0.2))


## What they're on now, and what they make.
static func _at_work() -> Dictionary:
	var p := Game.progress
	if p.machines_owned() == 0:
		return {"title": "Nobody at work yet", "text": "Machines bring buildings down on their own, and go on doing it while you get on with yours."}
	var out := {"title": "%s a minute" % Num.money(p.machine_pay() * 60.0)}
	var lot := Game.session.working_on()
	if lot == null:
		out.text = "Nothing for them to do. They leave the building you're at, and any with a card you haven't answered."
	else:
		out.text = "Working on: %s %d, %s" % [lot.building.name, lot.number + 1, Catalog.district(lot.district()).name]
		out.mark = "%d%% of the way through" % floori(Game.session.work_share() * 100.0)
		out.along = Game.session.work_share()
	return out


static func _machine_offer(c: Clipboard, m: Dictionary) -> Dictionary:
	var p := Game.progress
	var had := p.machine(m.id)
	var rules: Dictionary = Catalog.data().machine
	var every := int(rules.mark)
	var out := {"title": m.name, "level": str(had) if had else "", "text": m.text, "button": "Yard's full", "able": false}
	if had:
		out.text = "%s a minute between them" % Num.money(p.machine_pay(p.work_of(m.id)) * 60.0)
	if had >= int(rules.most):
		return out
	@warning_ignore("integer_division")
	out.mark = "At %d: every one of them twice as fast" % ((had / every + 1) * every)
	out.along = float(had % every) / every
	var deal := p.machine_deal(m.id, c.amount)
	c._count[m.id] = deal.count
	out.button = Clipboard._tag(deal.count, Num.price(deal.price))
	out.able = deal.able
	return out


# --- Plans -----------------------------------------------------------------------

static func plans(c: Clipboard) -> void:
	var p := Game.progress
	c._note("%d of %d bought. Each is yours till you leave this city, and most lead to another." % [p.plans.size(), Catalog.plans().size()])
	var open: Array = Catalog.plans().filter(func(k: Dictionary) -> bool: return p.plan_open(k.id) and not p.plans.has(k.id))
	open.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.price < b.price)
	for k: Dictionary in open:
		c._list.add_child(c._card(k.id, _plan_offer.bind(k), _buy_plan.bind(c, k.id), func(): return Tips.plan(k.id)))
	# What the ones above lead to, or the next district brings.
	var soon: Array = Catalog.plans().filter(func(k: Dictionary) -> bool:
		return not p.plan_open(k.id) and int(k.district) <= p.district + 1 and (k.needs == "" or p.plans.has(k.needs) or p.plan_open(k.needs)))
	if not soon.is_empty():
		c._note("Coming up", SiteTheme.YELLOW, 18)
	for k: Dictionary in soon:
		c._list.add_child(c._card(k.id, _plan_offer.bind(k), _buy_plan.bind(c, k.id)))
	if p.plans.is_empty():
		return
	c._note("Bought", SiteTheme.YELLOW, 18)
	for k: Dictionary in Catalog.plans():
		if p.plans.has(k.id):
			c._note("%s: %s" % [k.name, str(k.text).left(1).to_lower() + str(k.text).substr(1)], SiteTheme.DIM.lightened(0.25), 15)


static func _plan_offer(k: Dictionary) -> Dictionary:
	var p := Game.progress
	var out := {"title": k.name, "text": k.text, "level": k.about, "button": Num.price(p.plan_price(k.id)), "able": false}
	if p.plans.has(k.id):
		out.button = "Yours"
	elif p.plan_open(k.id):
		out.able = p.money >= p.plan_price(k.id)
	else:
		out.dim = true
		out.mark = "In " + Catalog.district(k.district).name if int(k.district) > p.district else "After " + Catalog.plan(k.needs).name
	return out


## The list changes when a plan's bought, so every card rests: the second half
## of a double click mustn't buy whatever has moved up into its place.
static func _buy_plan(c: Clipboard, id: String) -> void:
	c._buy(id, Game.session.buy_plan.bind(id))
	if not Game.progress.plans.has(id):
		return
	var at := c._scroll.scroll_vertical
	c._build()
	c._scroll.set_deferred("scroll_vertical", at)
	for card in c._cards:
		card.rest()
