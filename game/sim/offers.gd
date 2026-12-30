class_name Offers
extends RefCounted
## How many things you could buy this minute, for the badges at the sides of
## the screen.


static func count(s: Session, page: String) -> int:
	var p := s.progress
	var n := 0
	match page:
		"me":
			for u: Dictionary in Catalog.upgrades():
				n += int(p.upgrade_open(u.id) and p.upgrade_deal(u.id).able)
		"tools":
			for t: Dictionary in Catalog.tools():
				n += int(p.on_sale(t.id) and p.money >= p.tool_price(t.id) or p.usable(t) and p.can_tune(t.id) and p.tune_deal(t.id).able)
		"machines":
			for m: Dictionary in Catalog.machines():
				n += int(p.machine_open(m.id) and p.machine_deal(m.id).able)
		"plans":
			for k: Dictionary in Catalog.plans():
				n += int(not p.plans.has(k.id) and p.plan_open(k.id) and p.money >= p.plan_price(k.id))
		"map":
			n += int(s.permit_open() and p.money >= s.permit_price())
		"name":
			for k: Dictionary in Catalog.perks():
				n += int(s.career.can_buy_perk(k.id))
			n += int(s.can_sign())
	return n
