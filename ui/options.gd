extends RefCounted

# Stored separately from pilot progress so that changing a setting can never overwrite a loadout.
const DEFAULTS = {
	"fullscreen":false, "auto_fire":true, "mouse":true, "reduced_motion":false,
	"sound":true, "music":true, "effects_level":8, "music_level":7,
	"damage_numbers":true, "difficulty":1, "stick_deadzone":4, "low_flash":false,
	"vibration":5
}
var values = DEFAULTS.duplicate()
var bindings = preload("res://ui/bindings.gd").new()
var path = ""
var last_error = OK

func load_settings(file_path):
	path = file_path
	var config = ConfigFile.new()
	if config.load(path)!=OK:
		return
	bindings.restore(config.get_value("controls","keys",[]))
	for key in DEFAULTS:
		var value = config.get_value("flight", key, DEFAULTS[key])
		if typeof(value)==typeof(DEFAULTS[key]):
			values[key] = clampi(value,0,3 if key=="difficulty" else 10) if value is int else value

func update(key, value):
	if not DEFAULTS.has(key) or typeof(value)!=typeof(DEFAULTS[key]):
		return
	values[key] = clampi(value,0,3 if key=="difficulty" else 10) if value is int else value
	save()

func save():
	if path!="":
		var config = ConfigFile.new()
		for name in values:
			config.set_value("flight", name, values[name])
		config.set_value("controls","keys",bindings.codes)
		last_error = config.save(path)

func apply_display():
	if DisplayServer.get_name()=="headless":
		return
	var mode = DisplayServer.window_get_mode()
	if values.fullscreen and mode!=DisplayServer.WINDOW_MODE_FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	elif not values.fullscreen and mode==DisplayServer.WINDOW_MODE_FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
