class_name Letters
extends RefCounted
## The cards the residents left on things: most ask you to break one thing,
## and twelve ask for something to be sent on. None can be missed: whatever a
## building takes with it, the crew find in the rubble.

## What a wish pays in each district, and how many times that a keepsake does.
const PAY := [60.0, 2000.0, 25_000.0, 200_000.0, 1_500_000.0, 15_000_000.0]
const KEEP_PAYS := 5.0

## The thing it's on, who wrote it, what it says, and what they write back.
## A fifth entry is a keepsake: what to take to the van.
const ALL := [
	["vase", "Mrs Pell, number 3", "Please smash this vase. It was from my mother-in-law.", "I heard it from up here. Thank you."],
	["row_of_books", "Tomas", "There's a photograph in one of these. Could you send it on?", "It's on the new shelf. Gran's the one laughing.", "The photograph in the book"],
	["old_television", "Everyone at 14", "It only ever got one channel. Give it a good one from us.", "We've two channels now."],
	["interior_door", "Ines", "My height's marked on this door frame, every birthday. Could you send it on?", "Dad's screwed it up by the kitchen. I've grown 2 cm.", "Ines's height marks"],
	["toaster", "Gil", "It burnt every slice for eleven years. Finish it.", "Justice."],
	["radio", "The Adeyemis", "The knob comes off. We'd like the knob.", "It fits the new one, more or less.", "The radio's knob"],
	["bathtub", "Joan", "I've always wanted to know what it'd sound like.", "Was it a bong? Tell me it was a bong."],
	["garden_gnome", "Next door", "He's been staring into our kitchen since 1998. Please.", "We've drawn the curtains back at last."],
	["bed", "Oskar, 6", "My bear is under here. He's called Mister.", "Mister says the van was bumpy.", "Mister, a bear"],
	["bathroom_mirror", "Fen", "Seven years' bad luck, they say. You're from out of town, aren't you?", "Any bad luck yet?"],
	["garden_fence", "Mr Okafor", "I painted this every spring. I'm not painting it again.", "I've planted a hedge."],
	["dead_tree", "Kit and Sam", "We carved our names on this. It's all right, we've got a new tree.", "Same names. Bigger heart."],
	["shop_sign", "Carmine", "Thirty years I looked up at this sign. Send me the C.", "It's over the new door. It stands for Coffee now.", "The C off Carmine's"],
	["claw_machine", "The Tuesday lads", "It took all our money. Every week. You know what to do.", "The fish toy. Did you see the fish toy?"],
	["cash_register", "Old Lin", "The first coin we ever took is stuck under the drawer. It's yours to shake out, but post it up, would you?", "Framed. By the till. The new one's a tablet.", "Lin's first coin"],
	["chest_freezer", "The deli", "We didn't have time to empty it. We're so sorry.", "We can smell it from here. Sorry again."],
	["parasol", "Bea at the cafe", "It never once stayed up. Show it who's boss.", "The new one's bolted down."],
	["pinball_table", "Dee, high score 4,120,300", "Nobody's beating that now.", "Undefeated. Retired."],
	["shopping_trolley", "The manager", "This one has the bad wheel. It's always been this one.", "It was personal by the end."],
	["market_stall", "Nell", "My gran sold plums from here, and her gran. Swing hard, it's sturdier than it looks.", "I've a pitch by the bandstand. Plums again."],
	["family_car", "The Marches", "It never started on a Monday.", "We walk now. It's lovely."],
	["wardrobe", "Mrs Teller", "My wedding coat's at the back. Everything else can go.", "It still does up. Nearly.", "A wedding coat"],
	["washing_machine", "Flat 6", "It walks across the kitchen when it spins. Catch it if you can.", "The neighbours below send flowers."],
	["fire_escape", "Jo and Ravi", "This is where we got engaged. There's a tin tied to the rail.", "The ring pull still fits. Thank you.", "The tin off the fire escape"],
	["traffic_light", "Everybody", "It was red. It was always red.", "The whole street's cheering up here."],
	["sofa", "Marek", "There's a remote control down the back. I've been looking since spring. Look harder than I did.", "Nothing up here it works on, but I feel better."],
	["brick_wall", "Flat 2", "He plays the trombone. I just want to see the hole.", "He lives next door again. The walls are thicker."],
	["machine_press", "Shift B", "Forty years of that noise. Make it stop.", "First lie-in since I was nineteen."],
	["giant_cog", "Ada, toolroom", "I cut this one myself. There's a brass plate on it with my name.", "It's by the front door. People ask about it.", "Ada's brass plate"],
	["control_screen", "The night desk", "It says ERROR 9. It's always said ERROR 9.", "What was error 9?"],
	["packing_crate", "Dispatch", "Return to sender. We're the sender. Nobody wanted it.", "What was in it?"],
	["conveyor", "Pat", "I dropped my lunch on this in 2009 and it's still going round.", "Cheese and pickle, if you find it."],
	["office_chair", "Accounts", "It goes down by itself, slowly, all day. We all pretended it didn't.", "I stand now."],
	["computer", "Yusuf", "There's half a novel on here. Send me the disc?", "Chapter twelve. The city's in it now.", "Half a novel"],
	["coffee_machine", "Floor 5", "It isn't coffee. It never was.", "We've a kettle. It's a good kettle."],
	["lift_door", "The 8.55 crowd", "We've spent about a year of our lives waiting at this.", "It's all bungalows up here."],
	["office_desk", "Miss Vane, retired", "Third drawer, at the back. The bell from the old school. They'll want it.", "It rang this morning. Everyone was late.", "The school bell"],
	["sculpture", "The council", "Nobody ever knew what this was. Please don't tell the artist.", "The artist lives up here. We haven't told them."],
	["boardroom_table", "The cleaners", "They argued round this for thirty years and never once used a coaster.", "We've got the good table now."],
	["plaza_planter", "A gardener", "There's a rose in this that's older than the tower. A cutting would do.", "It's taken. Come and see it in June.", "A cutting of the old rose"],
]


## Shares the cards out: which lot has which, one to a lot at most.
static func share_out(lots: Array[Lot], seed: int) -> void:
	var rnd := RandomNumberGenerator.new()
	for k in ALL.size():
		rnd.seed = hash([seed, "letter", k])
		var can := lots.filter(func(l: Lot): return l.letter < 0 and l.counts.has(ALL[k][0]))
		# The first one's by where you start.
		var lot: Lot = can[0 if k == 0 else rnd.randi() % can.size()]
		lot.letter = k


static func keepsake(k: int) -> String:
	return ALL[k][4] if ALL[k].size() > 4 else ""


static func keepsakes() -> int:
	return ALL.filter(func(l: Array): return l.size() > 4).size()


static func pay(k: int, district: int) -> float:
	return PAY[district] * (KEEP_PAYS if keepsake(k) != "" else 1.0)
