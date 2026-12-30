class_name SaveShelf
extends RefCounted
## Where saves are kept, by name. This one keeps them as files in a folder;
## BrowserShelf keeps them in the browser's localStorage.

var folder: String


func _init(p_folder := "user://") -> void:
	folder = p_folder


## localStorage in a browser that allows it, and files everywhere else.
static func best() -> SaveShelf:
	return BrowserShelf.new() if BrowserShelf.works() else SaveShelf.new()


func has(name: String) -> bool:
	return FileAccess.file_exists(folder.path_join(name))


func read(name: String) -> String:
	return FileAccess.get_file_as_string(folder.path_join(name)) if has(name) else ""


## Writes beside the old one and then swaps, so a crash or a full disk leaves
## the old one as it was.
func write(name: String, text: String) -> bool:
	var path := folder.path_join(name)
	var f := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if f == null:
		return false
	var ok := f.store_string(text)
	f.flush()
	ok = ok and f.get_error() == OK
	f.close()
	return ok and DirAccess.rename_absolute(path + ".tmp", path) == OK


func erase(name: String) -> void:
	if has(name):
		DirAccess.remove_absolute(folder.path_join(name))
