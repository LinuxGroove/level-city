extends SceneTree
## Saves the clips the game uses from Quaternius' Universal Animation
## Libraries as one resource, so the 30 MB of source files stay out of the game:
##   godot --headless --path . --script res://tools/make_anims.gd -- <quaternius-assets>

const SOURCES := ["Universal Animation Library[Source]/Unreal-Godot/UAL1.glb",
	"Universal Animation Library 2[Standard]/Unreal-Godot/UAL2_Standard.glb"]
const CLIPS := ["Punch_Jab", "Punch_Cross", "Melee_Hook", "TreeChopping_Loop", "Sword_Attack", "Sword_Regular_A",
	"OverhandThrow", "Idle_Loop", "Walk_Loop", "Idle_FoldArms_Loop", "Idle_TalkingPhone_Loop", "Celebration",
	"Walk_Carry_Loop", "PickUp_Kneeling", "Interact", "Yes"]


func _initialize() -> void:
	var library := AnimationLibrary.new()
	for path: String in SOURCES:
		var state := GLTFState.new()
		state.handle_binary_image = GLTFState.HANDLE_BINARY_DISCARD_TEXTURES
		var doc := GLTFDocument.new()
		if doc.append_from_file(OS.get_cmdline_user_args()[0].path_join(path), state) != OK:
			push_error("Can't read " + path)
			continue
		var scene := doc.generate_scene(state)
		var player: AnimationPlayer = scene.find_children("*", "AnimationPlayer", true, false)[0]
		for full in player.get_animation_list():
			var clip := full.get_file()
			if clip not in CLIPS or library.has_animation(clip):
				continue
			var a: Animation = player.get_animation(full).duplicate(true)
			for t in range(a.get_track_count() - 1, -1, -1):
				a.track_set_path(t, NodePath("Skeleton3D:" + str(a.track_get_path(t)).get_slice(":", 1)))
			a.loop_mode = Animation.LOOP_LINEAR if clip.ends_with("_Loop") else Animation.LOOP_NONE
			a.compress()
			library.add_animation(clip, a)
		scene.free()
	for clip: String in CLIPS:
		if not library.has_animation(clip):
			push_error("Missing clip " + clip)
	print(library.get_animation_list())
	ResourceSaver.save(library, "res://assets/people/clips.res", ResourceSaver.FLAG_COMPRESS)
	quit()
