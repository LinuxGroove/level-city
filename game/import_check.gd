extends RefCounted
## Finds assets Godot hasn't imported yet. Run from source with an unfinished
## import, a model loads as nothing while its collision is still built, so
## houses are there but can't be seen. Loaded by path rather than class_name,
## since a new class isn't known until an import either.

const COMMAND := "godot --headless --path . --import"


## The files under a folder whose imported copy is missing. Always empty in an
## exported build, which has no import files to read.
static func missing(root := "res://") -> PackedStringArray:
	var out := PackedStringArray()
	if OS.has_feature("template"):
		return out
	for folder in DirAccess.get_directories_at(root):
		if not folder.begins_with("."):
			out.append_array(missing(root.path_join(folder)))
	for file in DirAccess.get_files_at(root):
		if file.ends_with(".import") and not is_imported(root.path_join(file)):
			out.append(root.path_join(file).trim_suffix(".import"))
	return out


static func is_imported(import_file: String) -> bool:
	var c := ConfigFile.new()
	if c.load(import_file) != OK:
		return false
	for made: String in c.get_value("deps", "dest_files", []):
		if not FileAccess.file_exists(made):
			return false
	return true


## What to show in place of the game. It uses only Godot's own font and
## colours, since the game's may be among what's missing.
static func screen(files: PackedStringArray) -> Control:
	var l := Label.new()
	l.text = message(files)
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", 24)
	return l


static func message(files: PackedStringArray) -> String:
	return "%d of the game's files haven't been imported, so parts of the city would be invisible.\n\nClose the game, run this in its folder, then start it again:\n\n%s" % [files.size(), COMMAND]
