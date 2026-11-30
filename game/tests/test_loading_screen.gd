extends "res://tests/test_case.gd"

const Boot := preload("res://scripts/boot.gd")
const LoadBar := preload("res://scripts/ui/load_bar.gd")
const StartupFiles := preload("res://scripts/startup_files.gd")


func test_the_game_opens_on_the_loading_screen() -> void:
	check(ProjectSettings.get_setting("application/run/main_scene") == "res://scenes/boot.tscn", "the game starts on the loading screen")
	check(ResourceLoader.exists(Boot.MAIN), "which hands over to the game's own scene")


func test_the_loading_screen_loads_files_that_exist() -> void:
	check(not StartupFiles.FILES.is_empty(), "the loading screen has the title's files to load")
	for path in StartupFiles.FILES:
		check(ResourceLoader.exists(path), "%s, which the loading screen loads, exists" % path)
		check(path.get_extension() not in ["gd", "tscn"], "%s is a file, not a script or scene loading with the game" % path)


func test_the_bar_grows_a_whole_pixel_of_the_art_at_a_time() -> void:
	check(LoadBar.filled(0.0, 126) == 0, "an empty bar has no gold")
	check(LoadBar.filled(0.5, 126) == 63, "half the files fill half the bar")
	check(LoadBar.filled(0.999, 126) == 125, "the last pixel fills only when every file is in")
	check(LoadBar.filled(1.0, 126) == 126, "a full bar is all gold")
	check(LoadBar.filled(1.5, 126) == 126 and LoadBar.filled(-0.5, 126) == 0, "and never spills past either end")


func test_godot_shows_the_empty_bar_while_the_engine_starts() -> void:
	var path: String = ProjectSettings.get_setting("application/boot_splash/image")
	check(path != Boot.PICTURE.resource_path, "Godot's splash is a copy of the loading picture of its own")
	if path == Boot.PICTURE.resource_path or not ResourceLoader.exists(path):
		return
	var splash: Image = load(path).get_image()
	var plain: Image = Boot.PICTURE.get_image()
	check(splash.get_size() == plain.get_size(), "the same size as the loading picture")
	# The bar the game itself draws, with any art pixel and lift its loading screen gives it.
	var boot: Node = Boot.new()
	boot._show_picture()
	var bar: Control = boot._bar
	bar.size = plain.get_size()
	var box: Rect2 = bar.box()
	var step := int(bar.art_pixel)
	var outline: Color = bar.OUTLINE
	var shade: Color = bar.TRACK
	boot.free()
	check(splash.get_pixelv(Vector2i(box.position) + Vector2i(step, 0)).is_equal_approx(outline), "with the bar's outline where the game draws it")
	var mid := Vector2i(box.get_center())
	var track := plain.get_pixelv(mid).lerp(Color(shade, 1.0), shade.a)
	var got := splash.get_pixelv(mid)
	check(absf(got.r - track.r) < 0.01 and absf(got.g - track.g) < 0.01 and absf(got.b - track.b) < 0.01, "and its track darkening the picture as the game's does: %s %s" % [got, track])
	var around := box.grow(step)
	var same := true
	for y in range(0, plain.get_height(), 7):
		for x in range(0, plain.get_width(), 7):
			if not around.has_point(Vector2(x, y)) and not splash.get_pixel(x, y).is_equal_approx(plain.get_pixel(x, y)):
				same = false
	check(same, "and the art everywhere else just as it is")


func test_the_bar_shows_from_the_games_first_frame() -> void:
	var boot: Node = Boot.new()
	boot._show_picture()
	check(boot._bar.visible, "the game draws the bar at once, over the one in Godot's splash")
	boot.free()


func test_the_bar_stays_in_sight_on_every_screen_shape() -> void:
	for window in [Vector2(1212, 540), Vector2(1024, 768), Vector2(1440, 810), Vector2(3840, 1080), Vector2(540, 1212)]:
		var bar := LoadBar.new()
		bar.picture_size = Boot.PICTURE.get_size()
		bar.size = window
		var box: Rect2 = bar.box()
		check(Rect2(Vector2.ZERO, window).encloses(box), "the bar is inside a %dx%d window" % [window.x, window.y])
		check(box.position.y > window.y * 0.75, "and along its bottom")
		check(is_equal_approx(box.get_center().x, window.x / 2.0), "and centred")
		bar.free()
