extends Node
## Headless tests: runs every test in each test_*.gd here.
##   godot --headless --path . tests/run_tests.tscn
##   godot --headless --path . tests/run_tests.tscn -- --only=_test_rules
##   godot --headless --path . tests/run_tests.tscn -- --suite=saves

const SUITES := ["rules", "saves", "career", "places", "play", "screens", "attacks", "firm"]


func _ready() -> void:
	Game.saving = false
	var only := ""
	var suites := SUITES.duplicate()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.trim_prefix("--only=")
		elif a.begins_with("--suite="):
			suites = [a.trim_prefix("--suite=")]
	var passed := 0
	var failed := 0
	for name: String in suites:
		var suite: TestSuite = (load("res://tests/test_%s.gd" % name) as GDScript).new()
		add_child(suite)
		for m in suite.get_method_list():
			if m.name.begins_with("_test_") and (only == "" or m.name == only):
				var before := suite.failed
				Game.new_game()
				await suite.call(m.name)
				print("%s %s" % ["ok  " if suite.failed == before else "FAIL", m.name])
		passed += suite.passed
		failed += suite.failed
		suite.queue_free()
	print("%d checks passed, %d failed" % [passed, failed])
	get_tree().quit(1 if failed or passed == 0 else 0)
