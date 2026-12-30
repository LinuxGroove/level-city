class_name BrowserShelf
extends SaveShelf
## Saves in the browser's localStorage. A write is finished when it returns, so
## one made as the tab is hidden or closed is kept, which Godot's own user://
## (IndexedDB, copied later) doesn't promise.

const PREFIX := "level-best/"

static var _leaving: JavaScriptObject    # Kept, or the browser's calls go nowhere.


static func works() -> bool:
	return OS.has_feature("web") and _run("var k='level-best/test';localStorage.setItem(k,'1');localStorage.removeItem(k);return 'yes'") == "yes"


## Calls `what` as the tab is hidden, left or closed, while there's still time
## to write. Godot's focus notices don't reach a page that's going away.
static func on_leaving(what: Callable) -> void:
	_leaving = JavaScriptBridge.create_callback(func(_args): what.call())
	JavaScriptBridge.get_interface("document").addEventListener("visibilitychange", _leaving)
	JavaScriptBridge.get_interface("window").addEventListener("pagehide", _leaving)


func has(name: String) -> bool:
	return _run("return localStorage.getItem(%s)===null?'no':'yes'" % _key(name)) == "yes"


func read(name: String) -> String:
	var v: Variant = _run("return localStorage.getItem(%s)" % _key(name))
	return v if v is String else ""


## False if the browser says no: storage is full, or turned off.
func write(name: String, text: String) -> bool:
	return _run("localStorage.setItem(%s,%s);return 'yes'" % [_key(name), JSON.stringify(text)]) == "yes"


func erase(name: String) -> void:
	_run("localStorage.removeItem(%s)" % _key(name))


static func _key(name: String) -> String:
	return JSON.stringify(PREFIX + name)


## Answers in strings: a true from JavaScript arrives as the number 1.
static func _run(body: String) -> Variant:
	return JavaScriptBridge.eval("(function(){try{%s}catch(e){return null}})()" % body, true)
