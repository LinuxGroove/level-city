class_name Deal
extends RefCounted
## Buying several of a thing at once. It costs exactly what buying them one by
## one would, to the dollar.

## "As many as I can afford", where a number of levels is asked for.
const MOST := 0


## What `want` more would come to: {"count", "price", "able"}. `price_at` gives
## the price with so many already owned. Fewer than asked for only when that's
## all there are. With MOST it's as many as `purse` covers, or one, out of
## reach, if it covers none.
static func of(price_at: Callable, owned: int, levels: int, want: int, purse: float) -> Dictionary:
	var left := levels - owned
	var count := 0
	var total := 0.0
	while count < (left if want == MOST else mini(want, left)):
		var next: float = price_at.call(owned + count)
		if want == MOST and count > 0 and total + next > purse:
			break
		total += next
		count += 1
	return {"count": count, "price": total, "able": count > 0 and is_finite(total) and total <= purse}
