extends Node
## Command-line options for checking the game without a hand on the mouse: screenshots, bursts of frames, window size.
## --shot=PATH [--shot-at=SECONDS] saves one screenshot; --burst=PREFIX [--burst-start, --burst-gap, --burst-count]
## saves several; --quit closes the game after the last one; --window=WxH sets the window size; --no-save writes
## nothing, settings included; --demo-state and --max-state open a workshop part way through or with everything;
## --achievement[=ID] slides in an achievement's card; --ui-size=N sets the interface size for the run.

var args := {}
var time := 0.0
var _shots: Array = []


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else ""
	if args.has("window"):
		var wh: PackedStringArray = args["window"].split("x")
		DisplayServer.window_set_size(Vector2i(int(wh[0]), int(wh[1])))
	if args.has("shot"):
		_shots.append([float(args.get("shot-at", "1.0")), args["shot"]])
	if args.has("burst"):
		var start := float(args.get("burst-start", "1.0"))
		var gap := float(args.get("burst-gap", "0.05"))
		for k in int(args.get("burst-count", "8")):
			_shots.append([start + k * gap, "%s_%02d.png" % [args["burst"], k]])
	_shots.sort_custom(func(a, b) -> bool: return a[0] < b[0])
	# --hover=X,Y and --click=X,Y (interface pixels, at --hover-at and --click-at seconds) point and click for screenshots.
	for what in ["hover", "click"]:
		if args.has(what):
			var xy: PackedStringArray = args[what].split(",")
			var at := Vector2(float(xy[0]), float(xy[1]))
			get_tree().create_timer(float(args.get(what + "-at", "1.5"))).timeout.connect(_point.bind(at, what == "click"))
	# --drag=X0,Y0,X1,Y1 presses at the first point and moves to the second, still holding, at --drag-at seconds.
	if args.has("drag"):
		var d: PackedStringArray = args["drag"].split(",")
		get_tree().create_timer(float(args.get("drag-at", "1.5"))).timeout.connect(_drag.bind(Vector2(float(d[0]), float(d[1])), Vector2(float(d[2]), float(d[3]))))
	# --type=TEXT types into the focused field at --type-at seconds, each | pressing Enter and waiting --type-gap seconds.
	if args.has("type"):
		get_tree().create_timer(float(args.get("type-at", "2.0"))).timeout.connect(_type.bind(args["type"]))
	# --resize-at=SECONDS changes the window's size once, as dragging or maximising it would.
	if args.has("resize-at"):
		get_tree().create_timer(float(args["resize-at"])).timeout.connect(func() -> void:
			DisplayServer.window_set_size(DisplayServer.window_get_size() + Vector2i(96, 54)))
	# --no-mouse ignores the real mouse, so wherever it rests over the window lights nothing up in a screenshot.
	if args.has("no-mouse"):
		get_tree().root.set_disable_input(true)
	if args.has("icon"):
		_make_icon.call_deferred(args["icon"])
	if args.has("achievement"):
		get_tree().create_timer(float(args.get("achievement-at", "1.0"))).timeout.connect(_show_achievement)
	if args.has("quit") and _shots.is_empty():
		get_tree().create_timer(float(args.get("quit-at", "3.0"))).timeout.connect(func() -> void: Audio.quit())


## Whether this run made up its workshop, so it is never saved or sent to Steam.
func made_up() -> bool:
	return has("demo-state") or has("max-state")


## Sets up the workshop --demo-state or --max-state asks for: part way into chapter 3, or every chapter with everything.
func make_state() -> void:
	Game.new_game("Lucia")
	var st := Game.state
	st["_dev"] = true
	st["guide_off"] = true
	# --seed=N fixes the morning's notices and news, so a store picture shows the same board every time it is taken.
	if has("seed"):
		st["seed"] = int(get_arg("seed"))
	if has("max-state"):
		Story.unlock(st, Data.chapters.size())
		st.merge({"coins": 99999, "reputation": int(Data.chapters[-1]["reputation"]), "day": 200, "apprentices": 1}, true)
		st["upgrades"] = Data.upgrade_order.filter(func(id: String) -> bool: return id != "apprentice")
		for id in st["unlocked_stones"]:
			Game.add_stock(id, 2000)
	else:
		Story.unlock(st, 3)
		st.merge({"coins": 14250, "reputation": 174, "day": 140}, true)
	st["story_seen"].append("intro")
	st["letters"] = Story.chapter_letters(st)
	for e in st["letters"]:
		e["day"] = 1 + (int(e["n"]) - 1) * 30
	Achievements.check(st)


func has(key: String) -> bool:
	return args.has(key)


func get_arg(key: String, fallback: String = "") -> String:
	return args.get(key, fallback)


func num(key: String, fallback: float) -> float:
	return float(args[key]) if args.has(key) and args[key] != "" else fallback


func _process(delta: float) -> void:
	time += delta
	while not _shots.is_empty() and time >= _shots[0][0]:
		_take_shot(_shots.pop_front()[1], _shots.is_empty())


## Takes the --shot picture now rather than at --shot-at, for a scene that knows its own moment.
func shoot_now() -> void:
	_shots = _shots.filter(func(s: Array) -> bool: return s[1] != args.get("shot", ""))
	if args.has("shot"):
		_take_shot(args["shot"], _shots.is_empty())


func _take_shot(path: String, last: bool) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("saved ", path)
	if last and args.has("quit"):
		Audio.quit()


## Slides in the card for the achievement named by --achievement=ID, or the first one, without earning it.
func _show_achievement() -> void:
	var id := get_arg("achievement")
	for a in Achievements.all():
		if id == "" or a["id"] == id:
			Awards.show_card(a)
			return


func _point(ui_at: Vector2, click: bool) -> void:
	var at := (ui_at + Nav.safe_top_left) * Nav.scale_factor()
	get_viewport().warp_mouse(at)
	var m := InputEventMouseMotion.new()
	m.position = at
	m.global_position = at
	Input.parse_input_event(m)
	if click:
		for pressed in [true, false]:
			var b := InputEventMouseButton.new()
			b.button_index = MOUSE_BUTTON_LEFT
			b.pressed = pressed
			b.position = at
			b.global_position = at
			Input.parse_input_event(b)


func _type(text: String) -> void:
	var parts := text.split("|")
	for i in parts.size():
		for c in parts[i]:
			_key(KEY_NONE, c.unicode_at(0))
		if i < parts.size() - 1:
			_key(KEY_ENTER, 0)
			await get_tree().create_timer(float(args.get("type-gap", "1.5"))).timeout


func _key(code: Key, unicode: int) -> void:
	for pressed in [true, false]:
		var k := InputEventKey.new()
		k.keycode = code
		k.physical_keycode = code
		k.unicode = unicode
		k.pressed = pressed
		Input.parse_input_event(k)


## A job of one kind for checking a screen alone: commission, copy, contest or restoration.
func test_job(kind: String) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	Game.state["day"] = 7
	match kind:
		"copy":
			return JobFactory.copy(Game.state, rng)
		"contest":
			return JobFactory.contest(Game.state, rng)
		"restoration":
			return JobFactory.restoration(Game.state, rng)
		"free":
			return {"free": true}
		"panel":
			return {"kind": "panel", "room": "panel", "client": "", "client_name": "Your picture panel", "portrait": "", "brief": {},
				"budget": 0, "arc_step": -1, "taste": [], "id": "panel_test"}
	var job := JobFactory.commission(Game.state, rng, {}, false)
	job["asked"] = job["budget"]
	job["expected"] = 0.5
	return job


func _drag(from: Vector2, to: Vector2) -> void:
	var k := Nav.scale_factor()
	_point(from, false)
	var b := InputEventMouseButton.new()
	b.button_index = MOUSE_BUTTON_LEFT
	b.pressed = true
	b.position = (from + Nav.safe_top_left) * k
	b.global_position = b.position
	Input.parse_input_event(b)
	for i in range(1, 13):
		await get_tree().process_frame
		var at := (from.lerp(to, i / 12.0) + Nav.safe_top_left) * k
		get_viewport().warp_mouse(at)
		var m := InputEventMouseMotion.new()
		m.position = at
		m.global_position = at
		m.button_mask = MOUSE_BUTTON_MASK_LEFT
		m.relative = (to - from) * k / 12.0
		Input.parse_input_event(m)


## The game's icon: a small mosaic laid by the floor's own renderer, saved as a square picture, and then the game quits.
## The design the icon renderer lays: one from a file with --icon-design=PATH.json, or a motif built from the flags.
func _icon_design() -> FloorDesign:
	if has("icon-design"):
		return FloorDesign.from_dict(JSON.parse_string(FileAccess.get_file_as_string(get_arg("icon-design"))))
	var d := FloorDesign.for_room(get_arg("icon-room", "panel"))
	if has("icon-tiles"):
		d.w = int(num("icon-tiles", 20))
		d.h = d.w
	d.ground = get_arg("icon-ground", "white_marble")
	d.set_border(get_arg("icon-border", "plain"))
	d.border["stones"] = get_arg("icon-frame", "black_stone,black_stone,black_stone,black_stone").split(",")
	# A ring round the picture frames it as a roundel, the shape a round profile picture is cropped to.
	if has("icon-ring"):
		var ring := d.add("roundel", d.w * 0.5, d.h * 0.5, num("icon-ring", 18.0))
		var ring_stones := get_arg("icon-ring-stones", "black_stone,white_marble").split(",")
		ring["stones"] = {"1": ring_stones[0], "2": ring_stones[1]}
	var p := d.add(get_arg("icon-motif", "flower"), d.w * 0.5, d.h * 0.5, num("icon-size", 15.0))
	p["fine"] = has("icon-fine")
	if get_arg("icon-stones") == "own" and has("icon-allowed"):
		for k in p["stones"]:
			p["stones"][k] = Stones.nearest(p["stones"][k], Array(get_arg("icon-allowed").split(",")))
	elif get_arg("icon-stones") != "own":
		var colours := get_arg("icon-stones", "red_marble,ochre_marble,black_stone,red_marble").split(",")
		p["stones"] = {"1": colours[0], "2": colours[1], "3": colours[2], "4": colours[3]}
	return d


func _make_icon(path: String) -> void:
	var d := _icon_design()
	var layout := MosaicLayout.new()
	layout.build(Composer.compose(d, 6), 6, Composer.fine_mask(d, 6))
	var res_arg := get_arg("icon-res", "512").split("x")
	var res := Vector2i(int(res_arg[0]), int(res_arg[res_arg.size() - 1]))
	var vp := SubViewport.new()
	vp.size = res
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var floor_view := FloorView.new()
	floor_view.walls_visible = false
	vp.add_child(floor_view)
	floor_view.setup(layout)
	floor_view.chalk_visible = false
	floor_view.show_finished()
	var cam := Camera2D.new()
	var world := Vector2(layout.w, layout.h) * FloorView.WORLD
	cam.position = world * 0.5
	cam.zoom = Vector2.ONE * float(res.x) / world.x
	vp.add_child(cam)
	cam.make_current()
	for i in 4:
		await RenderingServer.frame_post_draw
	vp.get_texture().get_image().save_png(path)
	Audio.quit()
