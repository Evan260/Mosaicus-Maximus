extends Node
## The player's settings, kept apart from the save slots so they apply to every workshop.

## Sent whenever a setting is kept, so an open settings window shows the change, such as F11 pressed while it is open.
signal changed

const PATH := "user://settings.cfg"

var master := 0.9
var music := 0.6
var effects := 0.9
var fullscreen := false
var maximized := false
var hints := true
## Whether your uncle's notes guide a new workshop; Skip the guide turns them off for one workshop only.
var guide := true
## Whether a tip shows when the pointer rests on a button.
var tooltips := true
## Twice the size for the guide's notes, tooltips and achievement cards.
var large_text := false
## Keeps the screen still: no drifting title floor, sliding cards, turning pages or flickering lamps.
var reduced_motion := false
## Whether the game sends slowsundaygames.com anonymous play stats: how long it is played and how far it gets.
var play_stats := true
## How loud the game stays while another window has the focus: "full", "quieter" or "muted".
var background_sound := "full"
## How much larger or smaller than usual the interface is drawn: Smaller -1, Normal 0, Larger 1 or Largest 2 scale steps.
var ui_scale_step := 0
## A language code such as "fr" or "zh_CN"; empty until chosen, when the computer's own language is used if the game has it.
var language := ""
## The window's mode before going full screen, so F11 brings back a maximised window as it was.
var _before := DisplayServer.WINDOW_MODE_WINDOWED
var _behind := false
## Frames a second while another window has the focus, so a game left open in the background barely uses the computer.
const BEHIND_FPS := 30
## A phone's 90 or 120 Hz screen would draw the game twice as often for no visible gain, warming the phone and draining it.
const PHONE_FPS := 60
## Off for the benchmark, which times frames whether or not its window has the focus.
var pace_behind := true


func _ready() -> void:
	if not Dev.has("no-save"):
		_bring_old_saves()
	var cfg := ConfigFile.new()
	if cfg.load(PATH) == OK:
		# A recording keeps the game's own mix rather than the player's volumes, so every video comes out equally loud.
		if Engine.get_write_movie_path() == "":
			master = cfg.get_value("sound", "master", master)
			music = cfg.get_value("sound", "music", music)
			effects = cfg.get_value("sound", "effects", effects)
		fullscreen = cfg.get_value("display", "fullscreen", fullscreen)
		maximized = cfg.get_value("display", "maximized", maximized)
		hints = cfg.get_value("play", "hints", hints)
		guide = cfg.get_value("play", "guide", guide)
		tooltips = cfg.get_value("play", "tooltips", tooltips)
		large_text = cfg.get_value("play", "large_text", large_text)
		reduced_motion = cfg.get_value("play", "reduced_motion", reduced_motion)
		play_stats = bool(cfg.get_value("play", "play_stats", play_stats))
		background_sound = str(cfg.get_value("sound", "background_sound", background_sound))
		ui_scale_step = clampi(int(cfg.get_value("display", "ui_scale_step", ui_scale_step)), -1, 2)
		language = str(cfg.get_value("play", "language", language))
	if Dev.has("ui-size"):
		ui_scale_step = clampi(int(Dev.num("ui-size", 0)), -1, 2)
	_load_translations()
	TranslationServer.set_locale(language if language in TranslationServer.get_loaded_locales() else _system_language())
	# --locale=xx shows the game in another language without keeping it.
	var trial := Dev.get_arg("locale")
	if trial != "":
		TranslationServer.set_locale(trial)
	apply.call_deferred()
	if OS.has_feature("mobile"):
		pace()
	_restore_window.call_deferred()


## Loads every translated column of the strings sheet; one without even the word "Language" is still waiting for Azure.
func _load_translations() -> void:
	for file in ResourceLoader.list_directory("res://translations/"):
		if file.get_extension() == "translation":
			var t: Translation = load("res://translations/" + file)
			if t.locale == "en" or t.get_message("Language") != "":
				TranslationServer.add_translation(t)


## The computer's own language if the game has it, matching "fr_CA" to "fr" and "zh_Hans_CN" to "zh_CN"; otherwise English.
func _system_language() -> String:
	var have := TranslationServer.get_loaded_locales()
	var os := OS.get_locale()
	if os in have:
		return os
	if os.begins_with("zh"):
		var traditional := os.contains("Hant") or os.ends_with("TW") or os.ends_with("HK") or os.ends_with("MO")
		var zh := "zh_TW" if traditional else "zh_CN"
		return zh if zh in have else "en"
	var lang := OS.get_locale_language()
	for loc in have:
		if loc.get_slice("_", 0) == lang:
			return loc
	return "en"


## Shows the game in another language and keeps the choice: the fonts change with it, and the screen is built again.
func set_language(code: String) -> void:
	language = code
	save()
	TranslationServer.set_locale(code)
	UiTheme.use_language()
	Nav.reopen()


## The first time the game starts under this name, copies the saves, settings and kept floors from its old folder.
func _bring_old_saves() -> void:
	var here := OS.get_user_data_dir()
	var old := here.get_base_dir().path_join("Roman Mosaic Workshop")
	if old == here or not DirAccess.dir_exists_absolute(old) or FileAccess.file_exists(PATH):
		return
	DirAccess.make_dir_recursive_absolute(here)
	var d := DirAccess.open(old)
	if d == null:
		return
	for f in d.get_files():
		if (f.begins_with("workshop_") or f == "settings.cfg") and not FileAccess.file_exists(here.path_join(f)):
			DirAccess.copy_absolute(old.path_join(f), here.path_join(f))
	var kept := DirAccess.open(old.path_join("library"))
	if kept:
		DirAccess.make_dir_recursive_absolute(here.path_join("library"))
		for f in kept.get_files():
			if not FileAccess.file_exists(here.path_join("library").path_join(f)):
				DirAccess.copy_absolute(old.path_join("library").path_join(f), here.path_join("library").path_join(f))


## Sets the volumes, quieter or silent while another window has the focus if so chosen; the window is left alone.
func apply() -> void:
	var whole := master
	# A recording is made while other windows have the focus, so it always keeps its sound.
	if _behind and Engine.get_write_movie_path() == "":
		# A phone game put away is silent, as phone apps are.
		whole *= 0.0 if Nav.phone else float({"quieter": 0.25, "muted": 0.0}.get(background_sound, 1.0))
	Audio.set_volumes(whole, music, effects)


## Slows the game down while it is behind other windows, except for a recording, which runs at its own fixed rate.
func pace() -> void:
	if _behind and pace_behind and Engine.get_write_movie_path() == "":
		Engine.max_fps = BEHIND_FPS
	else:
		Engine.max_fps = PHONE_FPS if OS.has_feature("mobile") else 0


func _restore_window() -> void:
	if Nav.phone or "--window" in str(OS.get_cmdline_user_args()):
		return
	if maximized:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_MAXIMIZED)
	if fullscreen:
		_before = DisplayServer.window_get_mode()
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_RESUMED]:
		_behind = what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED]
		apply()
		pace()
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		var mode := DisplayServer.window_get_mode()
		maximized = mode == DisplayServer.WINDOW_MODE_MAXIMIZED or (mode == DisplayServer.WINDOW_MODE_FULLSCREEN and _before == DisplayServer.WINDOW_MODE_MAXIMIZED)
		save()


## Changes one setting by name and keeps it.
func set_value(key: String, value: Variant) -> void:
	set(key, value)
	apply()
	save()


## How many times the usual size a message's text is drawn.
func message_scale() -> int:
	return 2 if large_text else 1


## Keeps the settings; `announce` false keeps a dragged slider from rebuilding the window under the pointer.
func save(announce: bool = true) -> void:
	if Dev.has("no-save"):
		if announce:
			changed.emit()
		return
	var cfg := ConfigFile.new()
	cfg.set_value("sound", "master", master)
	cfg.set_value("sound", "music", music)
	cfg.set_value("sound", "effects", effects)
	cfg.set_value("display", "fullscreen", fullscreen)
	cfg.set_value("display", "maximized", maximized)
	cfg.set_value("display", "ui_scale_step", ui_scale_step)
	cfg.set_value("play", "hints", hints)
	cfg.set_value("play", "guide", guide)
	cfg.set_value("play", "tooltips", tooltips)
	cfg.set_value("play", "large_text", large_text)
	cfg.set_value("play", "reduced_motion", reduced_motion)
	cfg.set_value("play", "play_stats", play_stats)
	cfg.set_value("sound", "background_sound", background_sound)
	cfg.set_value("play", "language", language)
	cfg.save(PATH)
	if announce:
		changed.emit()


## The interface size after `step`: Normal, Larger, Largest, Smaller, then Normal again; a phone, which already draws it
## as large as fits, has only Normal and Smaller.
static func next_ui_step(step: int, phone := false) -> int:
	if phone:
		return -1 if step >= 0 else 0
	return (step + 2) % 4 - 1


## Steps the interface size on to the next of Smaller, Normal, Larger and Largest, and lays the screen out again at it.
func cycle_ui_size() -> void:
	ui_scale_step = next_ui_step(ui_scale_step, Nav.phone)
	save()
	Nav.refit()
	# A phone's buttons are a fingertip at the interface's scale, so they are padded again and the screen built anew.
	if Nav.phone:
		UiTheme.fit_touch()
		Nav.reopen()


func toggle_fullscreen() -> void:
	if Nav.phone:
		return
	var mode := DisplayServer.window_get_mode()
	fullscreen = mode != DisplayServer.WINDOW_MODE_FULLSCREEN
	if fullscreen:
		_before = mode
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	else:
		DisplayServer.window_set_mode(_before)
	save()
