extends TestSuite
## Saves: every version, damaged ones, and where they're kept.


func _test_saves() -> void:
	# Two without a card, since one on what's gone is answered: see below.
	var plain := Game.city.lots.filter(func(l: Lot) -> bool: return l.letter < 0)
	var lot: Lot = plain[0]
	var gone: Lot = plain[1]
	Game.progress.money = 1234.56
	Game.progress.levels["strength"] = 7
	Game.session.tick(100.0)
	Game.session.break_thing(lot, 4)
	lot.walls_gone[2] = true
	gone.down = true
	gone.cleared_at = 12.0
	var text := SaveCodec.to_text(Game.session, 50.0)
	var got := SaveCodec.from_text(text)
	check(got.has("session") and got.saved_at == 50.0, "a save loads")
	var s: Session = got.session
	check(SaveCodec.to_text(s, 50.0) == text, "and is the same afterwards, to the letter")
	check(s.city.lots[lot.index].gone.has(4) and s.city.lots[gone.index].down and s.progress.level("strength") == 7, "with everything in it")
	var code := SaveCodec.to_code(Game.session, 50.0)
	got = SaveCodec.from_code("  " + code.insert(40, "\r\n") + "\n")
	check(got.has("session") and SaveCodec.to_text(got.session, 50.0) == text, "a copied string is the same save, folded lines and all")
	for bad: String in ["", "hello", code.left(-6), code.replace("-", "+"), code.left(60) + "A" + code.substr(61) + "AAAA", "LEVELBEST-00000000-AAAA", "LEVELBEST-x-!!!!"]:
		check(SaveCodec.from_code(bad).get("error") == SaveCodec.BROKEN, "a damaged string is refused")
	check(SaveCodec.from_text('{"version": 99}').error == SaveCodec.NEWER, "a save from the future is refused as that")
	var p := Game.progress
	p.letters = {"0": "read", "1": "pocket", "4": "done"}
	p.rubble = 77.5
	p.mopping = 12.25
	s = SaveCodec.from_text(SaveCodec.to_text(Game.session, 1.0)).session
	check(s.progress.letters == p.letters and s.progress.rubble == 77.5 and s.progress.mopping == 12.25, "cards, rubble and the crew's work with it")


## Version 3 had no cards. Whatever they'd have been on may be gone already.
func _test_version_three_saves() -> void:
	var s := Session.new()
	var wish: Lot = s.city.lots.filter(func(l: Lot) -> bool: return l.letter >= 0 and Letters.keepsake(l.letter) == "")[0]
	var keep: Lot = s.city.lots.filter(func(l: Lot) -> bool: return l.letter >= 0 and Letters.keepsake(l.letter) != "")[0]
	wish.gone[wish.letter_on()] = true
	keep.down = true
	var d := s.to_dict()
	d.version = 3
	for id: String in ["letters", "rubble", "mopping"]:
		d.progress.erase(id)
	var got: Session = SaveCodec.from_text(JSON.stringify(d)).session
	check(got.progress.state_of(wish.letter) == "done" and got.progress.state_of(keep.letter) == "done", "cards on what's gone are answered, so none is missed")
	var money := got.progress.money
	got = SaveCodec.from_text(SaveCodec.to_text(got, 1.0)).session
	check(got.progress.money == money, "once")


## The first builds with all six districts had their own way to another city.
func _test_saves_from_the_six_district_branch() -> void:
	var d := {"version": 1, "number": 1.0, "progress": {"money": 500.0, "played": 900.0, "district": 3.0, "place": 3.0, "tools": {"bare_hands": 0.0, "axe": 5.0},
		"held": "axe", "reputation": 7.0, "perks": {"tune": true, "gloves": true}, "letters": {"0": "done", "3": "eaten", "99": "done"}, "past": [{}], "kept": 4.0}, "city": {}}
	var s: Session = SaveCodec.from_text(JSON.stringify(d)).session
	check(s.career.city == 2 and s.career.points == 16 and s.city.lots[0].seed == City.SEED + 1, "you're in the same city, with your reputation back to spend")
	check(s.progress.district == 3 and s.progress.money == 500.0 and s.progress.letters == {"0": "done"} and s.progress.tools["axe"] == 4, "and what you had")


## Saves from the first builds, which had no clock.
func _test_old_saves() -> void:
	var old := {"version": 1, "progress": {"money": 45.0000001, "earned": 60.0, "played": 500.0, "levels": {"strength": 3.0}, "tools": {"bare_hands": 0.0, "axe": 1.0},
		"held": "axe", "district": 0.0, "place": 0.0, "broken": {"mug": 4.0}, "best_chain": 1.5, "notes": {"opening": true, "threw": 2.0}},
		"city": {"3": {"gone": [1.0, 4.0], "walls": [2.0], "glass": [], "down": false, "cleared": -1.0}, "5": {"gone": [], "walls": [], "glass": [], "down": true, "cleared": 200.0}}}
	var got := SaveCodec.from_text(JSON.stringify(old))
	check(got.has("session") and got.saved_at == 0.0, "a version 1 save loads")
	var s: Session = got.session
	check(s.clock == 500.0 and s.city.lots[5].cleared_at == 200.0, "gardens keep their age")
	check(s.progress.money == 45.0 and s.progress.held == "axe" and s.progress.tools["axe"] == 1 and s.progress.notes == {"opening": true, "threw": 2}, "and you keep what you had")


## Edited and damaged saves: whatever is in one, the game that comes out is sound.
func _test_saves_full_of_nonsense() -> void:
	var s := Session.from_dict({"clock": -5, "progress": {"money": 1e300, "levels": {"strength": 9999, "crew": -3, "flying": 2}, "tools": {"axe": 77, "lightsabre": 1},
		"held": "lightsabre", "district": 40, "place": 9, "best_chain": 1e9, "broken": [], "notes": {"x": []}},
		"city": {"0": {"gone": [0, -1, 1e9, "a", null], "walls": 5, "down": "yes"}, "9999": {"down": true}, "x": 3, "1": {"down": true, "cleared": 1e11}, "300": {"down": true}}})
	var p := s.progress
	check(s.clock == 0.0 and p.money == Progress.MOST and p.levels == {"strength": 40} and p.tools == {"bare_hands": 0, "axe": 4} and p.held == "bare_hands", "numbers are kept in range and unknown things dropped")
	check(p.district == Catalog.BUILT - 1 and p.place == p.district and p.best_chain == Rules.CHAIN_MAX, "and so are places")
	check(s.city.lots[0].gone == {0: true} and s.city.lots[0].walls_gone.is_empty() and not s.city.lots[0].down, "and what's broken")
	check(s.city.lots[1].cleared_at == 0.0 and s.city.lots[300].down and s.city.lots.size() == City.new().lots.size(), "nothing is down in the future, or outside the city")
	var good := SaveCodec.to_text(Game.session, 9.0)
	var r := RandomNumberGenerator.new()
	r.seed = 1
	var sound := true
	for i in 300:
		var at := r.randi() % good.length()
		var got := SaveCodec.from_text(good.left(at) + "0123456789{}[],:\"-e"[r.randi() % 19] + good.substr(at + 1 + r.randi() % 3))
		sound = sound and (got.has("error") or is_finite(got.session.progress.money))
	check(sound, "300 saves with a slip of the pen are read or refused")


func _test_the_shelf() -> void:
	var st := _store("shelf")
	var s := Session.new()
	check(st.load().found == SaveStore.NOTHING, "an empty shelf has nothing on it")
	s.progress.money = 1.0
	st.save(s, 100.0, 0.0)
	s.progress.money = 2.0
	st.save(s, 200.0, 10.0)
	check(st.load().session.progress.money == 2.0 and st.load().found == SaveStore.FINE, "the newest save is the one that loads")
	s.progress.money = 3.0
	for i in 5:
		st.save(s, 300.0 + i, 20.0 + i)
	check(SaveCodec.from_text(st.shelf.read(SaveStore.OLDER[0])).session.progress.money == 1.0, "quick autosaves don't push the older copies out")
	st.shelf.write(SaveStore.SAVE, "{\"half a sa")
	var got := st.load()
	check(got.found == SaveStore.OLDER_COPY and got.session.progress.money == 1.0, "a broken save falls back to a copy")
	check(st.shelf.read("save.json.broken") == "{\"half a sa", "and is kept")
	st.save(s, 400.0, 1000.0)
	check(SaveCodec.from_text(st.shelf.read(SaveStore.OLDER[0])).has("session"), "a broken save never replaces a good copy")
	st.shelf.write(SaveStore.SAVE, '{"version": 99, "progress": {"money": 7}}')
	check(st.load().found == SaveCodec.NEWER and st.shelf.read("save.json.newer") != "", "a newer game's save is kept, and not passed over")
	check(not SaveStore.new(SaveShelf.new("user://no/such/place")).save(s, 1.0, 1.0), "a save that can't be written says so")


## Loading, starting again and going back, through Game.
func _test_changing_cities() -> void:
	Game.store = _store("game")
	Game.saving = true
	var heard := [0]
	Game.progress_changed.connect(func(): heard[0] += 1)
	Game.progress.money = 50.0
	Game.save_game()
	var code := Game.export_code()
	Game.start_again()
	Game.save_game()
	check(Game.progress.money == 0.0 and Game.can_go_back(), "starting again starts from nothing")
	check(Game.go_back() and Game.progress.money == 50.0, "and can be taken back")
	Game.start_again()
	check(Game.import_code("junk") != "" and Game.progress.money == 0.0, "a bad string changes nothing")
	check(Game.import_code(code) == "" and Game.progress.money == 50.0 and Game.load_game() == SaveStore.FINE and Game.progress.money == 50.0, "a good one loads, and is saved")
	heard[0] = 0
	Game.progress.pay(5.0)
	check(heard[0] == 1, "screens that were listening still are")
	Game.saving = false
	Game.store = null


## A save made while a house was creaking brings it down when it loads.
func _test_saved_while_falling() -> void:
	var lot := Game.city.lots[0]
	var props := Structure.new(lot)
	Game.session.tick(1000.0)
	for i in props.needed():
		Game.session.break_panel(lot, props.supports[i])
	var s: Session = SaveCodec.from_text(SaveCodec.to_text(Game.session, 1.0)).session
	check(s.city.lots[0].down and s.progress.money > 0.0 and s.city.lots[0].cleared_at == 1000.0, "it's down, paid for, and rubble")
	check(Garden.stage(s.clock - s.city.lots[0].cleared_at) == 0.0, "with nothing growing yet")


func _test_careers_full_of_nonsense() -> void:
	var c := Career.new()
	c.from_dict({"city": 1e99, "points": -4, "perks": {"seasoned": 5, "own_gloves": 77, "wings": 1}, "awards": ["one_down", 4, "moon"], "stats": {"things": INF, "earned": "x", "jobs": 3, "luck": 7}})
	check(c.city == Career.CITIES_MOST and c.points == 0 and c.perks == {"own_gloves": 3} and c.awards == {"one_down": true} and c.stats == {"jobs": 3.0}, "a career is put right as well")


func _test_version_two_saves() -> void:
	var old := {"version": 2, "saved_at": 5.0, "clock": 900.0, "progress": {"money": 10.0, "earned": 200000.0, "levels": {"swing_speed": 3.0, "footwork": 12.0, "good_eye": 2.0, "strength": 9.0},
		"tools": {"bare_hands": 0.0}, "best_chain": 2.0, "broken": {"mug": 300.0, "rowhouse": 2.0}}, "city": {}}
	var s: Session = SaveCodec.from_text(JSON.stringify(old)).session
	check(s.progress.levels == {"strength": 9, "swing_speed": 6, "footwork": 24, "good_eye": 4}, "split upgrades keep what they were worth")
	check(near(Rules.swings_per_second(Catalog.tool("bare_hands"), 6), 1.6 * 1.12), "to the same speed")
	check(s.career.stat("things") == 300.0 and s.career.stat("buildings") == 2.0 and s.career.awards.has("one_down") and s.career.awards.has("six_figures"), "and what you'd done counts")
	check(s.career.city == 1 and s.career.points == 0, "in the first city")


func _test_import_check() -> void:
	var c: GDScript = load("res://game/import_check.gd")
	check(c.missing().is_empty(), "everything is imported")
	var dir := "user://import_check"
	DirAccess.make_dir_recursive_absolute(dir)
	var f := FileAccess.open(dir + "/wall.gltf.import", FileAccess.WRITE)
	f.store_string("[deps]\n\ndest_files=[\"res://.godot/imported/nothing.scn\"]\n")
	f.close()
	check(c.missing(dir) == PackedStringArray([dir + "/wall.gltf"]), "a model with no imported copy is found")
	DirAccess.remove_absolute(dir + "/wall.gltf.import")
	DirAccess.remove_absolute(dir)
