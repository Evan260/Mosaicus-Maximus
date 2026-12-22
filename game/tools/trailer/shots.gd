extends Node
## The trailer's scripted shots: each starts a fresh workshop that is never saved, opens its screens and plays them with
## a drawn pointer that moves onto what it clicks and sets it off, so tools/trailer/make_trailer.py records it the same
## way every time. Started by main.gd.

const INK := Color(0.29, 0.18, 0.14)
## The doves' and the flower's sizes in tiles on her floor, which together earn all five stars.
const DOVE_SIZE := 13.0
const DOVE_FLOWER := 15.0
const CREAM := Color(0.99, 0.95, 0.86)
const DevlogPlan := preload("res://tools/trailer/devlog_plan.gd")
## The grey an empty Godot project shows.
const EMPTY := Color(0.3, 0.3, 0.3)
## The food scraps on the rich client's dining room floor: each motif, where it lies in tiles, its size and its turn.
const SCRAPS := [
	["fish", 16, 14, 17, 0, false], ["lobster", 36, 13, 19, 1, false], ["grapes", 55, 14, 14, 0, false],
	["loaves", 19, 34, 15, 0, false], ["fish", 38, 30, 14, 2, true], ["amphora", 54, 33, 16, 1, false],
	["shell", 37, 42, 9, 0, false], ["shell", 58, 43, 7, 1, false],
]
## Letters for words laid in stone, in the blocky capitals of the CAVE CANEM motif, five rows each.
const GLYPHS := {
	"S": [".###", "#...", ".##.", "...#", "###."],
	"A": [".##.", "#..#", "####", "#..#", "#..#"],
	"L": ["#..", "#..", "#..", "#..", "###"],
	"V": ["#...#", "#...#", ".#.#.", ".#.#.", "..#.."],
	"E": ["###", "#..", "###", "#..", "###"],
	"C": [".##.", "#..#", "#...", "#..#", ".##."],
	"R": ["###.", "#..#", "###.", "#.#.", "#..#"],
}
## The left half of a Roman face in a laurel wreath, mirrored for the right, one letter for each colour.
const FACE := [
	"......hhhh", "....hhhhhh", "...hhhhhhh", "..ghhhhhhh", ".gghhhhhhh", ".ghhhhhhhh", ".gghsshshs", "..hsssssss",
	"..hkkkksss", ".sssssssss", ".sswkwssss", ".sssssssss", "..ssssssss", "..ssssssks", "..ssssssss", "...ssssssr",
	"....ssssrr", "....ssssss", ".....sssss", ".......sss",
]
## The colours a motif's picture marks its areas with, in the order of their numbers.
const ROLE_COLOURS := [Color(1, 0, 0), Color(0, 1, 0), Color(0, 0, 1), Color(1, 1, 0), Color(1, 0, 1), Color(0, 1, 1)]
## How far the AAA short's shots zoom the interface for a client's room to fill the tall frame's height.
const AAA_ROOM_ZOOM := 8.0

var shot := ""
var _pointer: Sprite2D
var _ring: Sprite2D
var _scale := 4.0
var _job := {}
## A phone has no mouse pointer, so a recording with the phone's interface shows each touch as a fingertip on the glass.
var _touch := Nav.phone and Engine.get_write_movie_path() != ""
## The ring spreading from a touch on a phone, one picture for each whole pixel it grows.
var _ripples: Array[Texture2D] = []
var _fade: Tween
## A dev log's narration, which a dev log's shot acts on, and the floor whose laid stones it counts for the edit.
var _plan: DevlogPlan
var _counted: FloorView


func _ready() -> void:
	shot = Dev.get_arg("trailer-shot")
	Saves.enabled = false
	Library.enabled = false
	Audio.music_on = false
	Tips.process_mode = Node.PROCESS_MODE_DISABLED
	# A shot that opens a later chapter at once would otherwise earn its achievement on screen.
	Awards.process_mode = Node.PROCESS_MODE_DISABLED
	# The shots were framed for an interface as large as the pictures, the largest whole scale that fits.
	var frame := get_viewport().get_visible_rect().size
	Nav.ui_scale_override = maxi(1, int(minf(frame.x / Nav.BASE.x, frame.y / Nav.BASE.y)))
	Nav.refit()
	_scale = float(Nav.scale_factor())
	var layer := CanvasLayer.new()
	layer.layer = 128
	add_child(layer)
	_pointer = Sprite2D.new()
	_pointer.texture = _fingertip() if _touch else _arrow()
	_pointer.centered = _touch
	_pointer.scale = Vector2.ONE * _scale
	_pointer.visible = false
	layer.add_child(_pointer)
	_ring = Sprite2D.new()
	_ring.texture = _ring_texture()
	_ring.modulate.a = 0.0
	layer.add_child(_ring)
	for radius in range(6, 12):
		_ripples.append(_ripple_texture(radius))
	if _touch:
		_pointer.modulate.a = 0.0
	# A store picture is a still of the phone's own screen, which shows no hand, pointer or floor hints.
	if shot.begins_with("store_"):
		_pointer.self_modulate.a = 0.0
		_ring.visible = false
		Settings.hints = false
	# The real mouse plays no part: wherever it rests would light up what it is over.
	get_tree().root.set_disable_input(true)
	_new_workshop()
	call("_shot_" + shot)


## A new workshop on its first morning, its guide notes and letters already read. For the first job's shots it is
## already in its second chapter, so Livia the bride-to-be is first on the board.
func _new_workshop() -> void:
	Game.new_game("Marcus")
	Game.state["story_seen"].append("intro")
	Game.state["guide_off"] = true
	if shot in ["client", "design", "floor", "dev_aaa_lay", "dev_aaa_reveal"] or shot.begins_with("react_"):
		Story.unlock(Game.state, 2)
	# The same seed every time, so every shot shows the same board and the same clients.
	Game.state["seed"] = 72
	Story.morning(Game.state)
	Game.state["pending_events"] = []
	var board: Array = Game.state["board"]
	var hers := board.filter(func(j: Dictionary) -> bool: return str(j.get("client", "")) == "livia")
	if hers.is_empty():
		var rng := RandomNumberGenerator.new()
		rng.seed = 72
		hers = [JobFactory._named("livia", Game.state, rng)]
		board.pop_back()
	board.erase(hers[0])
	board.push_front(hers[0])
	_job = hers[0]


## Her job as agreed: the asking price shaken on, and her bedroom floor on the table with its border chosen.
func _agreed_job() -> Dictionary:
	var job := _job.duplicate(true)
	job["asked"] = job["budget"]
	job["expected"] = 0.5
	var start := FloorDesign.for_room(job["room"])
	_frame(start)
	job["design"] = start.to_dict()
	Game.state["active_job"] = job
	return job


## Two doves facing each other across a flower in the middle of her bedroom, the way she asked for them.
func _first_floor() -> FloorDesign:
	var design := FloorDesign.for_room(_job["room"])
	_frame(design)
	design.add("flower", design.w * 0.5, design.h * 0.5, DOVE_FLOWER)
	design.add("dove", snappedf(design.w * 0.2, 0.5), design.h * 0.5, DOVE_SIZE, 0, true)
	design.add("dove", snappedf(design.w * 0.8, 0.5), design.h * 0.5, DOVE_SIZE)
	_no_black(design)
	return design


## A plain band in the green marble she loves.
func _frame(design: FloorDesign) -> void:
	design.set_border("plain")
	design.border["stones"] = ["white_marble", "green_marble", "green_marble", "green_marble"]


## She will have no black stone, so the doves' dark eyes and edges are laid in brown, and the rest in stone the
## workshop has.
func _no_black(design: FloorDesign) -> void:
	for p in design.placements:
		for k in p["stones"]:
			p["stones"][k] = "brown_stone" if p["stones"][k] == "black_stone" else Stones.nearest(p["stones"][k], Game.state["unlocked_stones"])
		if str(p.get("outline", "")) != "":
			p["outline"] = "brown_stone"


# Shots -------------------------------------------------------------------

## The workshop as the uncle left it, at first light, the dog still asleep in its basket.
func _shot_dawn() -> void:
	Game.state["hour"] = 6.3
	Dev.args["hour"] = "6.3"
	Nav.go("workshop")


## The first client: the job board is opened, Livia is chosen, and the price is agreed with a handshake.
func _shot_client() -> void:
	Dev.args["hour"] = "8.5"
	Nav.go("workshop")
	await _wait(1.2)
	var workshop: Node = Nav.current
	_pointer.position = Vector2(1700, 980)
	_pointer.visible = true
	await _click_spot(workshop._layers["board"])
	await _wait(1.3)
	await _press(_button_near(Nav.ui, "See her", str(_job.get("client_name", ""))))
	await _wait(1.6)
	var visit: Node = Nav.current
	var slider: HSlider = visit._price
	await _slide(slider, minf(slider.max_value, slider.value + (slider.max_value - slider.min_value) * 0.05))
	await _wait(0.6)
	await _press(visit._shake)


## The first design: a dove dragged onto her bedroom, made smaller and paired with a mirror image that faces it, then a
## flower dragged in between them.
func _shot_design() -> void:
	# --stocked fills the shelves first, so the store pictures show a floor ready to lay rather than stone still to buy.
	if Dev.has("stocked"):
		for id in Game.state["unlocked_stones"]:
			Game.add_stock(id, 2000)
	Nav.go("design_table", {"job": _agreed_job()})
	await _wait(1.2)
	var table: Node = Nav.current
	_pointer.position = Vector2(1500, 900)
	_pointer.visible = true
	await _press(table._tab_buttons["pictures"])
	await _wait(0.4)
	await _drag_motif(table, "dove", Vector2(0.8, 0.5))
	_tidy(table)
	await _shrink_to(table, DOVE_SIZE)
	await _wait(0.3)
	await _press(_button_near(Nav.ui, "Pair", ""))
	_tidy(table)
	await _wait(0.6)
	await _press(table._tab_buttons["patterns"])
	await _wait(0.4)
	await _drag_motif(table, "flower", Vector2(0.5, 0.5))
	_tidy(table)
	await _shrink_to(table, DOVE_FLOWER)
	await _wait(0.8)
	_pointer.visible = false


## Keeps the table's design in the stones she allows, and draws it again.
func _tidy(table: Node) -> void:
	_no_black(table.design)
	table._dirty = true
	table._cost_dirty = true
	table._refresh_chips()


## Turns the scroll wheel over the picked motif until it is the size wanted, or on a phone taps its size buttons.
func _shrink_to(table: Node, size: float) -> void:
	var p: Dictionary = table.design.placements[table.selected]
	for k in 12:
		var now := float(p["size"])
		if absf(now - size) < 0.5:
			return
		if _touch:
			_touch_down(_centre(table._resize_buttons[1 if now > size else 0]))
			await _wait(0.08)
		table._resize(-1 if now > size else 1)
		table._plan.selection = table._rect_of(p)
		await _wait(0.2 if _touch else 0.12)


## The first floor laid close up, a stone at a time: white is picked in the tray and swept over the dove, where it
## glows, then red over the flower. The rest is poured in, grouted and polished, then shown in her bedroom.
func _shot_floor() -> void:
	var design := _first_floor()
	var job := _agreed_job()
	job["design"] = design.to_dict()
	job["stone_paid"] = true
	job["stone_taken"] = Composer.stone_counts(design).duplicate()
	# The recording's own sweep never starts; the shot moves the brush itself, and the floor finishes on its own.
	Dev.args.merge({"auto-lay": "", "auto-lay-start": "99999", "fill-at": "8.0", "fill-seconds": "2.6", "finish-auto-lay": "", "finish-seconds": "3.0"}, true)
	Nav.go("floor", {"design": design, "job": job})
	while Nav.current_name != "floor" or Nav.current == null or Nav.current.cursor == null:
		await get_tree().process_frame
	var screen: Node = Nav.current
	var view: FloorView = screen.floor_view
	var cam: Camera2D = screen.cam
	var fit := cam.zoom
	var tw := view.tile_world()
	var dove := _tiles_rect(design.placements[2])
	var flower := _tiles_rect(design.placements[0])
	# The tall frame of a short is filled by the dove alone, then turns to the flower; the wide one shows both.
	if _tall():
		cam.zoom = Vector2.ONE * get_viewport().get_visible_rect().size.x / (dove.size.x * 1.25 * tw)
		cam.position = dove.get_center() * tw
	else:
		cam.zoom = fit * 1.55
		cam.position = Vector2(design.w * 0.66, design.h * 0.5) * tw
	screen.cursor.visible = false
	_pointer.position = (get_viewport().get_visible_rect().size * Vector2(0.62, 0.96)).round()
	await _wait(0.6)
	await _lay_stone(screen, "white_marble", dove.grow(1.0), 2.4)
	if _tall():
		var turn := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		turn.tween_property(cam, "position", flower.get_center() * tw, 0.7)
	await _lay_stone(screen, "red_marble", flower.grow(1.0), 2.0)
	await _wait(0.5)
	var back := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	back.tween_property(cam, "zoom", fit, 1.6)
	back.parallel().tween_property(cam, "position", view.size_world() * 0.5, 1.6)
	while view.phase == FloorView.Phase.LAY:
		await get_tree().process_frame
	# The sponge and cloth sweep the floor for a few seconds; the last specks a sweep misses are finished off.
	await _wait(3.4)
	view._finish_channel(0)
	await _wait(0.5)
	view._finish_channel(1)


## Where a motif lies on the floor, in tiles.
func _tiles_rect(p: Dictionary) -> Rect2:
	var t := MotifLibrary.tiles(str(p["motif"]), float(p["size"]))
	return Rect2(Vector2(float(p["x"]), float(p["y"])) - t * 0.5, t)


## Picks a stone in the tray, as a player would, then sweeps the brush row by row over the places it glows in, inside
## an area of the floor given in tiles.
func _lay_stone(screen: Node, stone_id: String, area: Rect2, seconds: float) -> void:
	var st := Stones.index(stone_id)
	_pointer.visible = true
	await _press_with(screen._hud._buttons[st], func() -> void: screen.select_stone(st))
	await _wait(0.3)
	_pointer.visible = false
	var view: FloorView = screen.floor_view
	var tw := view.tile_world()
	var path := _sweep(view, st, Rect2(area.position * tw, area.size * tw), screen.brush_radius())
	if path.size() >= 2:
		await _drag_brush(screen, [path], seconds)


## Moves the brush through each line in turn at a steady pace, as a hand would, lifting it between lines.
func _drag_brush(screen: Node, lines: Array, seconds: float) -> void:
	var length := 0.0
	for n in lines.size():
		var line: PackedVector2Array = lines[n]
		if n > 0:
			length += (lines[n - 1][-1] as Vector2).distance_to(line[0])
		for k in range(1, line.size()):
			length += line[k - 1].distance_to(line[k])
	if length <= 0.0:
		return
	# Each frame the brush covers the same distance, working along a line or, lifted, moving on to the next one.
	var pace := length / (seconds * 30.0)
	screen.cursor.visible = true
	var at: Vector2 = lines[0][0]
	screen._demo_prev = at
	for line in lines:
		var points := PackedVector2Array([line[0]])
		points.append_array(line)
		var leg := 1
		while leg < points.size():
			await get_tree().process_frame
			var step := pace
			while step > 0.0 and leg < points.size():
				var target: Vector2 = points[leg]
				var dist := at.distance_to(target)
				var next := target
				if dist <= step:
					step -= dist
				else:
					next = at.move_toward(target, step)
					step = 0.0
				# The first leg only carries the lifted brush to where the line begins.
				if leg > 1:
					screen._stroke(at, next)
				at = next
				if next == target:
					leg += 1
			screen._demo_prev = at
			# A finger sweeps the floor along each line and is lifted on its way to the next.
			if _touch and leg >= 2 and leg < points.size():
				if _pointer.modulate.a < 1.0:
					_touch_down(_on_screen(screen, at), true)
				_pointer.position = _on_screen(screen, at)
		if _touch:
			_lift()
	screen.cursor.visible = false
	screen._demo_prev = Vector2.INF


## A back-and-forth path through the rows of a stone's unlaid tiles inside an area of the floor, in world pixels.
func _sweep(view: FloorView, st: int, area: Rect2, radius: float) -> PackedVector2Array:
	var pts: Array[Vector2] = []
	for i in view.layout.tile_count():
		var p := view.layout.pos[i] * FloorView.WORLD
		if view.layout.stone[i] == st and view._start[i] >= FloorView.UNSET and area.has_point(p):
			pts.append(p)
	var path := PackedVector2Array()
	if pts.is_empty():
		return path
	var top := pts.map(func(p: Vector2) -> float: return p.y).min() as float
	var bottom := pts.map(func(p: Vector2) -> float: return p.y).max() as float
	var band := radius * 1.3
	var row := 0
	var y := top + band * 0.4
	while y <= bottom + band * 0.5:
		var xs := pts.filter(func(p: Vector2) -> bool: return absf(p.y - y) <= band * 0.6).map(func(p: Vector2) -> float: return p.x)
		if not xs.is_empty():
			var a := Vector2(float(xs.min()), y)
			var b := Vector2(float(xs.max()), y)
			path.append(b if row % 2 == 1 else a)
			path.append(a if row % 2 == 1 else b)
			row += 1
		y += band
	return path


## Bigger floors as the workshop's name spreads, each poured in tile by tile.
func _shot_sea() -> void:
	_pour("sea")


func _shot_villa() -> void:
	_pour("villa")


func _shot_apse() -> void:
	_pour("apse")


func _pour(sample: String) -> void:
	Dev.args.merge({"sample": sample, "no-hud": "", "fill-at": "0.5", "fill-seconds": "3.4"}, true)
	Nav.go("floor", {})
	await _hide_brush()


## Whether this is being recorded for a short, whose frame is taller than it is wide.
func _tall() -> bool:
	var size := get_viewport().get_visible_rect().size
	return size.y > size.x


## Brings the floor closer in a short's tall frame, which would otherwise show it as a thin band across the middle.
func _fill_tall(closer: float, lower := 0.0) -> void:
	while Nav.current_name != "floor" or Nav.current == null or Nav.current.cam == null:
		await get_tree().process_frame
	await get_tree().process_frame
	var screen: Node = Nav.current
	screen.cam.zoom *= closer
	# Lowered by a share of the frame's height, to keep the floor clear of the captions at the top.
	screen.cam.position = screen.floor_view.size_world() * 0.5 - Vector2(0, get_viewport().get_visible_rect().size.y * lower) / screen.cam.zoom


## With no hand on the brush, the floor screen's brush ring would follow wherever the real mouse rests.
func _hide_brush() -> void:
	while Nav.current_name != "floor" or Nav.current == null or Nav.current.cursor == null:
		await get_tree().process_frame
	Nav.current.cursor.visible = false


## A floor found under an old house: the trowel scrapes the dirt away, then the gaps are mended.
func _shot_dig() -> void:
	Dev.args.merge({"sample": "cave", "restore": "0.3", "finish-auto-lay": "", "finish-seconds": "4.0"}, true)
	Nav.go("floor", {})
	if _tall():
		await _fill_tall(1.2, 0.07)
	_brush_only_while_working()


## Shows the brush ring only while the floor's own hand is working; between passes it would sit where the real mouse rests.
func _brush_only_while_working() -> void:
	while Nav.current_name != "floor" or Nav.current == null or Nav.current.cursor == null:
		await get_tree().process_frame
	var screen: Node = Nav.current
	while is_instance_valid(screen) and Nav.current == screen:
		var working: bool = screen._demo_prev != Vector2.INF
		screen.cursor.visible = working
		if _touch and working:
			if _pointer.modulate.a < 1.0:
				_touch_down(_on_screen(screen, screen._demo_prev), true)
			_pointer.position = _on_screen(screen, screen._demo_prev)
		elif _touch and _pointer.modulate.a >= 1.0:
			_lift()
		await get_tree().process_frame


## The dog is woken with a pat, and stands up wagging.
func _shot_dog() -> void:
	Dev.args["hour"] = "11"
	Nav.go("workshop")
	await _wait(1.2)
	var workshop: Node = Nav.current
	_pointer.position = Vector2(1500, 1000)
	_pointer.visible = true
	await _click_spot(workshop._layers["bed"])
	await _wait(0.5)
	if not _touch:
		await _glide(_pointer.position + Vector2(140, 90), 0.6)


## The workshop grown and lamplit at night, its plants, wine jars and lamps bought with the floors it has laid.
func _shot_night() -> void:
	for id in ["plants", "amphorae", "lamps", "big_brush", "cutting_bench"]:
		if not id in Game.state["upgrades"]:
			Game.state["upgrades"].append(id)
	Dev.args["hour"] = "21.5"
	Nav.go("workshop")


## The finished sea floor behind the logo at the end.
func _shot_endcard() -> void:
	Dev.args.merge({"sample": "sea", "no-hud": ""}, true)
	Nav.go("floor", {})
	await _hide_brush()
	Nav.current.floor_view.show_finished()
	if _tall():
		await _fill_tall(2.2)


# Store pictures ------------------------------------------------------------------

## Two peacocks facing a flower, as wide as the frame, laid from left to right a strip at a time with the white ground
## last in each strip. The picture is taken as the first stone flies into the last strip, with the right tail still bare.
func _shot_store_lay() -> void:
	var design := FloorDesign.for_room("changing_room")
	design.ground = "white_marble"
	design.set_border("wave")
	design.add("peacock", design.w * 0.27, design.h * 0.49, 20, 0, true)
	design.add("peacock", design.w * 0.73, design.h * 0.49, 20)
	design.add("flower", design.w * 0.5, design.h * 0.53, 10)
	for p in design.placements:
		p["fine"] = true
	Dev.args.merge({"auto-lay": "", "auto-lay-start": "99999"}, true)
	Nav.go("floor", {"design": design})
	var screen := await _floor_ready()
	screen.cursor.modulate.a = 0.0
	var view: FloorView = screen.floor_view
	var cam: Camera2D = screen.cam
	var vp := get_viewport().get_visible_rect().size
	cam.zoom = Vector2.ONE * vp.x / view.size_world().x
	cam.position = view.size_world() * 0.5
	var seen := Rect2(cam.position - vp * 0.5 / cam.zoom, vp / cam.zoom).grow(view.tile_world())
	await _wait(0.4)
	var order: Array = view.stones_used().filter(func(st: int) -> bool: return Stones.id_of(st) != design.ground)
	order.append(Stones.index(design.ground))
	var strips := 5
	var laid := seen.size.x * STORE_LAID
	for k in strips:
		var strip := Rect2(seen.position + Vector2(laid * k / strips, 0.0), Vector2(laid / strips, seen.size.y))
		for st in order:
			screen.select_stone(st)
			var path := _sweep(view, st, strip, screen.brush_radius())
			if path.size() >= 2:
				await _drag_brush(screen, [path], 1.2 if Stones.id_of(st) == design.ground else 0.3)
	await _wait(1.0)
	var rest := Rect2(seen.position + Vector2(laid, 0.0), Vector2(seen.size.x - laid, seen.size.y))
	screen.select_stone(order[0])
	_drag_brush(screen, [_sweep(view, order[0], rest, screen.brush_radius())], 1.6)
	await _wait(0.5)
	Dev.shoot_now()


## How far across the frame the laying picture's floor is finished.
const STORE_LAID := 0.78


## The floor screen once its floor is set out and its brush exists.
func _floor_ready() -> Node:
	while Nav.current_name != "floor" or Nav.current == null or Nav.current.cursor == null or Nav.current.floor_view == null:
		await get_tree().process_frame
	await get_tree().process_frame
	return Nav.current


## A guard dog floor found under an old house, as wide as the frame, while the trowel scrapes the dirt off it row by row
## from the top. The picture is taken once the dog is clean, as the trowel starts on the dirt below it.
func _shot_store_dig() -> void:
	var design := FloorDesign.for_room("changing_room")
	design.set_border("double")
	design.add("dog", design.w * 0.5, design.h * 0.46, 26)
	design.placements[0]["fine"] = true
	Dev.args.merge({"restore": "0.05", "auto-lay": "", "auto-lay-start": "99999"}, true)
	# The job's name picks where the floor is broken: under "cave" the gaps miss the dog.
	Nav.go("floor", {"design": design, "job": {"id": "cave"}})
	var screen := await _floor_ready()
	screen.cursor.modulate.a = 0.0
	var view: FloorView = screen.floor_view
	var cam: Camera2D = screen.cam
	var vp := get_viewport().get_visible_rect().size
	cam.zoom = Vector2.ONE * vp.x / view.size_world().x
	cam.position = view.size_world() * 0.5
	await _wait(0.4)
	screen.select_tool("trowel")
	var radius: float = screen.brush_radius()
	var seen := Rect2(cam.position - vp / cam.zoom * 0.5, vp / cam.zoom).intersection(Rect2(Vector2.ZERO, view.size_world()))
	var rows: Array[PackedVector2Array] = []
	var y := seen.position.y + radius * 0.6
	while y < seen.end.y:
		var line := PackedVector2Array([Vector2(seen.position.x, y), Vector2(seen.end.x, y)])
		if rows.size() % 2 == 1:
			line.reverse()
		rows.append(line)
		y += radius * 0.7
	var clean := int(rows.size() * STORE_DUG)
	await _drag_brush(screen, rows.slice(0, clean), 6.0)
	await _wait(1.2)
	_drag_brush(screen, rows.slice(clean), 4.0)
	await _wait(0.4)
	Dev.shoot_now()


## How far down the frame the dig picture's dirt is scraped off before it is taken.
const STORE_DUG := 0.7


## The dog woken with a pat in a furnished workshop on a sunny afternoon, with no pointer or lit outline in the picture.
func _shot_store_dog() -> void:
	for id in ["plants", "amphorae", "lamps"]:
		if not id in Game.state["upgrades"]:
			Game.state["upgrades"].append(id)
	Dev.args["hour"] = "16.5"
	Nav.go("workshop")
	await _screen_open("workshop")
	await _wait(0.8)
	var spot := _spot_at(_centre(Nav.current._layers["bed"]))
	if spot:
		spot.clicked.emit()


# Shorts -------------------------------------------------------------------------

## The dog of each breed in its basket, woken with a pat; the shorts frame the basket close up.
func _shot_pet_hound() -> void:
	await _pet({"breed": "hound", "coat": "golden", "name": "Rufus"})


func _shot_pet_molossian() -> void:
	await _pet({"breed": "molossian", "coat": "natural", "name": "Brutus"})


func _shot_pet_sighthound() -> void:
	await _pet({"breed": "sighthound", "coat": "natural", "name": "Celer"})


func _shot_pet_lapdog() -> void:
	await _pet({"breed": "lapdog", "coat": "natural", "name": "Pupa"})


func _shot_pet_sheepdog() -> void:
	await _pet({"breed": "sheepdog", "coat": "natural", "name": "Lupus"})


func _pet(dog: Dictionary) -> void:
	Game.state["dog"] = dog
	Dev.args["hour"] = "11"
	Nav.go("workshop")
	await _screen_open("workshop")
	var workshop: Node = Nav.current
	var bed: Control = workshop._layers["bed"]
	# The room's painting is just tall enough for the frame, so it is centred up and down, and on the basket across.
	await _zoom_ui(7.0, Vector2(bed.get_global_rect().get_center().x, (workshop._scene as Control).get_global_rect().get_center().y))
	_pointer.position = (get_viewport().get_visible_rect().size * Vector2(0.85, 0.95)).round()
	await _wait(0.6)
	await _click_spot(bed)
	await _wait(0.4)
	if not _touch:
		await _glide(_pointer.position + Vector2(220, 160), 0.6)


## An old floor under a house, close on its picture: the trowel is picked and the dirt scraped from all round the
## picture first, the words CAVE CANEM coming up as a clue, and from the guard dog itself last.
func _shot_guess_dig() -> void:
	Dev.args.merge({"sample": "cave", "restore": "0.3", "auto-lay": "", "auto-lay-start": "99999"}, true)
	Nav.go("floor", {})
	await _hide_brush()
	var screen: Node = Nav.current
	var view: FloorView = screen.floor_view
	var dog: Dictionary = (screen.design.placements as Array).filter(func(p: Dictionary) -> bool: return p["motif"] == "dog")[0]
	var tw := view.tile_world()
	var r := _tiles_rect(dog)
	var cam: Camera2D = screen.cam
	var frame := get_viewport().get_visible_rect().size
	cam.zoom = Vector2.ONE * frame.x / (r.size.x * 1.35 * tw)
	cam.position = r.get_center() * tw
	_pointer.position = (frame * Vector2(0.7, 0.97)).round()
	await _wait(0.5)
	_pointer.visible = true
	await _press_with(screen._hud._buttons["trowel"], func() -> void: screen.select_tool("trowel"))
	await _wait(0.3)
	_pointer.visible = false
	# A small trowel, so all of it is on the floor and each pass clears a narrow band, the way a careful hand works.
	screen.brush_tiles = 2.0
	var radius: float = screen.brush_radius()
	var seen := Rect2(cam.position - frame / cam.zoom * 0.5, frame / cam.zoom).intersection(Rect2(Vector2.ZERO, view.size_world()))
	var hidden := Rect2(r.position * tw, r.size * tw).grow(radius * 0.4)
	# Back and forth, row by row, lifting the trowel over the picture so it stays buried until the end.
	var around: Array[PackedVector2Array] = []
	var left := seen.position.x + radius * 0.6
	var right := seen.end.x - radius * 0.6
	var y := seen.position.y + radius
	var row := 0
	while y < seen.end.y - radius:
		var parts: Array[PackedVector2Array] = []
		if y > hidden.position.y and y < hidden.end.y:
			parts = [PackedVector2Array([Vector2(left, y), Vector2(hidden.position.x, y)]), PackedVector2Array([Vector2(hidden.end.x, y), Vector2(right, y)])]
		else:
			parts = [PackedVector2Array([Vector2(left, y), Vector2(right, y)])]
		if row % 2 == 1:
			parts.reverse()
			for k in parts.size():
				var back := parts[k]
				back.reverse()
				parts[k] = back
		around.append_array(parts)
		row += 1
		y += radius * 1.2
	await _drag_brush(screen, around, 7.0)
	await _wait(0.6)
	var last: Array[PackedVector2Array] = []
	row = 0
	y = hidden.position.y + radius * 0.4
	while y < hidden.end.y:
		last.append(PackedVector2Array([Vector2(hidden.end.x if row % 2 else hidden.position.x, y), Vector2(hidden.position.x if row % 2 else hidden.end.x, y)]))
		row += 1
		y += radius * 1.2
	await _drag_brush(screen, last, 3.0)
	await _wait(0.8)
	view._finish_channel(2)


## The first floor a new workshop lays: one black and white rosette in an entrance hall, poured in and finished.
func _shot_first_pour() -> void:
	var d := FloorDesign.for_room("vestibule")
	d.set_border("plain")
	d.add("rosette", d.w * 0.5, d.h * 0.5, 14)
	await _pour_design(d, 3.0)


## A floor from late in the game: a villa dining room's, with its peacocks and coloured marble, poured in and finished.
func _shot_last_pour() -> void:
	await _pour_design(Samples.make("villa"), 4.0)


func _pour_design(design: FloorDesign, seconds: float) -> void:
	Dev.args.merge({"no-hud": "", "fill-at": "0.4", "fill-seconds": str(seconds)}, true)
	Nav.go("floor", {"design": design})
	await _hide_brush()
	await _wait(seconds + 1.0)
	Nav.current.floor_view.show_finished()


## The town's forum, its floor poured in from close on one corner while the view pulls back to show all of it.
func _shot_forum_pour() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	Dev.args.merge({"no-hud": "", "fill-at": "0.5", "fill-seconds": "6.5"}, true)
	Nav.go("floor", {"design": RandomDesign.make("forum", 4, rng)})
	await _hide_brush()
	var screen: Node = Nav.current
	var cam: Camera2D = screen.cam
	var fit := cam.zoom
	var world: Vector2 = screen.floor_view.size_world()
	cam.zoom = fit * 6.0
	cam.position = Vector2(world.x * 0.05, world.y * 0.16)
	# A floor this big takes a moment to set out, so the view pulls back only once its first tiles are landing.
	while screen.floor_view.laid == 0:
		await get_tree().process_frame
	await _wait(1.4)
	var out := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	out.tween_property(cam, "zoom", fit, 5.5)
	out.parallel().tween_property(cam, "position", world * 0.5, 5.5)


## A client's floor shown in their own room, close on the room; the short's caption carries their verdict.
func _shot_react_cornelia() -> void:
	var d := FloorDesign.for_room("vestibule")
	d.set_border("plain")
	d.add("dog", d.w * 0.5, d.h * 0.5, roundf(minf(d.w, d.h) * 0.6))
	_in_workshop_stones(d)
	await _react("cornelia", d)


func _shot_react_gaius() -> void:
	await _react("gaius", Samples.make("sea"))


func _shot_react_trimalchio() -> void:
	var d := FloorDesign.for_room("dining_room")
	d.set_border("dentil")
	d.add("loaves", d.w * 0.5, d.h * 0.5, roundf(minf(d.w, d.h) * 0.42))
	d.add("amphora", d.w * 0.22, d.h * 0.5, roundf(minf(d.w, d.h) * 0.4))
	d.add("amphora", d.w * 0.78, d.h * 0.5, roundf(minf(d.w, d.h) * 0.4), 0, true)
	await _react("trimalchio", d)


func _shot_react_livia() -> void:
	await _react("livia", _first_floor())


func _react(id: String, design: FloorDesign) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 72
	var job := JobFactory._named(id, Game.state, rng)
	job["asked"] = job["budget"]
	job["expected"] = 0.5
	if id == "livia":
		_job = job
	Nav.go("reveal", {"design": design, "job": job})
	await _screen_open("reveal")
	for k in 120:
		if Nav.current._room != null:
			break
		await get_tree().process_frame
	var room: Control = Nav.current._room
	var painted := _painted_rect("res://assets/art/rooms/%s.png" % design.room)
	# The room's picture is painted right of its middle, leaving room for the client's card; the painted part is
	# centred across the frame and set low, under the caption.
	await _zoom_ui(3.0, room.get_global_rect().position + painted.get_center() - Vector2(0, 50))
	# The short's caption carries the client's words, so their card, half out of the frame, is put away.
	Nav.current._card.visible = false


## The motifs in the stones the workshop has, so a floor from the first chapter is laid as the player could lay it.
func _in_workshop_stones(design: FloorDesign) -> void:
	for p in design.placements:
		for k in p["stones"]:
			p["stones"][k] = Stones.nearest(p["stones"][k], Game.state["unlocked_stones"])


## The part of a room's picture that is painted, rather than the dark ground around the room, in its own pixels.
func _painted_rect(path: String) -> Rect2:
	var img: Image = load(path).get_image()
	var ground := img.get_pixel(2, 2)
	var found := Rect2()
	for y in range(0, img.get_height(), 2):
		for x in range(0, img.get_width(), 2):
			var c := img.get_pixel(x, y)
			if absf(c.r - ground.r) + absf(c.g - ground.g) + absf(c.b - ground.b) > 0.16:
				found = Rect2(x, y, 1, 1) if found.size == Vector2.ZERO else found.expand(Vector2(x, y))
	return found


func _screen_open(name: String) -> void:
	while Nav.current_name != name or Nav.current == null:
		await get_tree().process_frame
	await get_tree().process_frame


## Shows the interface a whole number of times larger, with a point of it, in interface pixels, in the middle of the
## frame; the pointer grows with it.
func _zoom_ui(k: float, at: Vector2) -> void:
	await get_tree().process_frame
	var size := get_viewport().get_visible_rect().size
	var shift := (size * 0.5 - at * k).round()
	Nav.ui_layer.transform = Transform2D(0.0, Vector2(k, k), 0.0, shift)
	var p := float(Nav.picture_scale()) / Nav.scale_factor()
	Nav.pictures_layer.transform = Transform2D(0.0, Vector2(k * p, k * p), 0.0, shift + Nav.picture_origin() / Nav.scale_factor() * k)
	_scale = k
	_pointer.scale = Vector2.ONE * k


# Dev logs ---------------------------------------------------------------------

## Starts a dev log's shot: reads when each word is said, and ends the recording once the edit has all it uses.
func _dev_begin() -> void:
	_plan = DevlogPlan.new(Dev.get_arg("episode"), Dev.get_arg("voice"))
	_end_recording(int(ceil(_plan.shot_length(shot) * 30.0)))


## Quits just after the edit's last frame, writing the frame count and each frame's laid stones for make_devlog.py.
func _end_recording(frames: int) -> void:
	var laid := []
	while Engine.get_frames_drawn() < frames + 6:
		while laid.size() <= Engine.get_frames_drawn():
			laid.append(_counted.laid if is_instance_valid(_counted) else 0)
		await get_tree().process_frame
	var dir := Engine.get_write_movie_path().get_base_dir()
	if dir != "":
		FileAccess.open(dir.path_join("frames.txt"), FileAccess.WRITE).store_string(str(frames))
		if is_instance_valid(_counted):
			var counts := {"total": _counted.layout.tile_count(), "laid": laid}
			FileAccess.open(dir.path_join("counts.json"), FileAccess.WRITE).store_string(JSON.stringify(counts))
	get_tree().quit()


## Seconds into the video this frame shows; the movie writer draws one frame per step, so frames are the clock.
func _video_now() -> float:
	return _plan.video_time(shot, Engine.get_frames_drawn() / 30.0)


## Waits until the narrator says a cue's word, or the given seconds after it.
func _until(cue: String, after := 0.0) -> void:
	while _video_now() < _plan.cue(cue) + after:
		await get_tree().process_frame


## A floor to act on as the narrator speaks: no tray or buttons, and a brush that lays every stone under it.
func _dev_floor(design: FloorDesign) -> Node:
	Dev.args.merge({"no-hud": "", "auto-lay": "", "auto-lay-start": "99999"}, true)
	Nav.go("floor", {"design": design})
	await _hide_brush()
	_counted = Nav.current.floor_view
	return Nav.current


## A doorstep or shop front of the given size in tiles, edged with a plain band.
func _doorstep(w: int, h: int) -> FloorDesign:
	var d := FloorDesign.for_room("vestibule")
	d.w = w
	d.h = h
	d.ground = "white_marble"
	d.set_border("plain")
	return d


## Points the camera at a floor spot in tiles, that many tiles across, low enough to clear the captions.
func _aim(screen: Node, at: Vector2, across: float, y: float, seconds := 0.0) -> void:
	var tw: float = screen.floor_view.tile_world()
	var frame := get_viewport().get_visible_rect().size
	var zoom := frame.x / (across * tw)
	var pos := at * tw - Vector2(0, y - frame.y / 2.0) / zoom
	if seconds <= 0.0:
		screen.cam.zoom = Vector2.ONE * zoom
		screen.cam.position = pos
		return
	var glide := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	glide.tween_property(screen.cam, "zoom", Vector2.ONE * zoom, seconds)
	glide.parallel().tween_property(screen.cam, "position", pos, seconds)


## Moves the brush along a path at a steady pace, laying the given stone, or every stone, under it as it goes.
func _brush_along(screen: Node, path: PackedVector2Array, seconds: float, stone := -1) -> void:
	var view: FloorView = screen.floor_view
	var length := 0.0
	for k in range(1, path.size()):
		length += path[k - 1].distance_to(path[k])
	var pace := length / maxf(seconds * 30.0, 1.0)
	var at := path[0]
	var leg := 1
	screen.cursor.visible = true
	screen._demo_prev = at
	while leg < path.size():
		await get_tree().process_frame
		var step := pace
		while step > 0.0 and leg < path.size():
			var next: Vector2 = path[leg]
			var dist := at.distance_to(next)
			if dist <= step:
				step -= dist
				leg += 1
			else:
				next = at.move_toward(next, step)
				step = 0.0
			view.brush(at, next, screen.brush_radius(), stone)
			at = next
		screen._demo_prev = at
	screen.cursor.visible = false
	screen._demo_prev = Vector2.INF


## A thicker ring round the brush, so it still shows when the floor is seen whole and the brush's own thin ring is lost.
func _bold_ring(screen: Node) -> void:
	var ring := Node2D.new()
	ring.draw.connect(func() -> void:
		if screen._demo_prev != Vector2.INF:
			ring.draw_arc(screen._demo_prev, screen.brush_radius(), 0.0, TAU, 96, Color(1.0, 0.96, 0.85, 0.9), 6.0 / screen.cam.zoom.x))
	Nav.world.add_child(ring)
	while is_instance_valid(ring) and is_instance_valid(screen):
		ring.queue_redraw()
		await get_tree().process_frame


## A back-and-forth path over a tile area, in world pixels, with rows close enough for the brush to miss nothing.
func _zigzag(screen: Node, area: Rect2, radius: float) -> PackedVector2Array:
	var tw: float = screen.floor_view.tile_world()
	var path := PackedVector2Array()
	var rows := maxi(1, int(ceil(area.size.y * tw / (radius * 1.5))))
	for row in rows:
		var y := (area.position.y + area.size.y * (row + 0.5) / rows) * tw
		var a := Vector2(area.position.x * tw, y)
		var b := Vector2(area.end.x * tw, y)
		path.append(b if row % 2 == 1 else a)
		path.append(a if row % 2 == 1 else b)
	return path


## Adds a motif drawn here as rows of letters, each of `keys` laid in the stone at the same place in `stones`.
func _add_motif(id: String, rows: Array, keys: String, stones: Array, outline := "") -> void:
	var img := Image.create((rows[0] as String).length() * 4, rows.size() * 4, false, Image.FORMAT_RGBA8)
	for y in rows.size():
		for x in (rows[y] as String).length():
			var role := keys.find(rows[y][x])
			if role >= 0:
				img.fill_rect(Rect2i(x * 4, y * 4, 4, 4), ROLE_COLOURS[role])
	var by_role := {}
	for k in stones.size():
		by_role[str(k + 1)] = stones[k]
	MotifLibrary._cache[id] = img
	Data.motifs[id] = {"id": id, "name": id, "kind": "picture", "file": "", "tier": 1, "tags": [], "stones": by_role,
		"cost": 1.2, "aspect": float(img.get_width()) / img.get_height(), "min": 6, "max": 80, "outline": outline,
		"lower": id, "a": id}


## The words SALVE LVCRV, as on a real doorstep in Pompeii, in one line of the CAVE CANEM letters.
func _add_salve_lucru() -> void:
	var rows := ["", "", "", "", ""]
	for c in "SALVE LVCRV":
		for y in 5:
			rows[y] += "...." if c == " " else GLYPHS[c][y] + ".."
	for y in 5:
		rows[y] = (rows[y] as String).left(-2)
	_add_motif("salve_lucru", rows, "#", ["black_stone"])


## Day 1: the grey of a new project, then the floor, a few tiles, the brush, the chalk food scraps and one sweep.
func _shot_dev_unswept() -> void:
	_dev_begin()
	var d := FloorDesign.for_room("dining_room")
	d.ground = "white_marble"
	d.set_border("dentil")
	for s in SCRAPS:
		d.add(s[0], s[1], s[2], s[3], s[4], s[5])
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	var grey := ColorRect.new()
	grey.color = EMPTY
	grey.size = get_viewport().get_visible_rect().size
	layer.add_child(grey)
	var screen: Node = await _dev_floor(d)
	var view: FloorView = screen.floor_view
	var tw := view.tile_world()
	view.chalk_visible = false
	_bold_ring(screen)
	# Close on the middle of the bare floor, so the first few tiles can be seen landing.
	_aim(screen, Vector2(d.w, d.h) * 0.5, 24.0, 1200.0)
	await _until("0:floor")
	grey.visible = false
	await _until("0:Tiles")
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for k in 9:
		var p := (Vector2(d.w, d.h) * 0.5 + Vector2(rng.randf_range(-7.0, 7.0), rng.randf_range(-5.0, 5.0))) * tw
		view.brush(p, p, tw * 0.6)
	await _until("0:brush", -0.3)
	_aim(screen, Vector2(d.w, d.h) * 0.5, d.w + 10.0, 1200.0, 0.6)
	screen.brush_tiles = 2.5
	var ring := PackedVector2Array([Vector2(3, 3), Vector2(d.w - 3, 3), Vector2(d.w - 3, d.h - 3), Vector2(3, d.h - 3), Vector2(3, 3.5)])
	for k in ring.size():
		ring[k] *= tw
	await _brush_along(screen, ring, 2.7)
	await _until("0:food")
	view.chalk_visible = true
	# The chalk is drawn faint for a player; here it is shown at full strength, and closer, so the scraps' outlines read.
	view._chalk.modulate = Color(1.2, 1.2, 1.2, 2.0)
	_aim(screen, Vector2(d.w, d.h) * 0.5, 54.0, 1200.0, 0.8)
	await _until("0:sweep", -0.75)
	_aim(screen, Vector2(d.w, d.h) * 0.5, d.w + 10.0, 1200.0, 0.5)
	await _until("0:sweep", -0.15)
	screen.brush_tiles = 9.0
	await _brush_along(screen, _zigzag(screen, Rect2(5, 5, d.w - 10, d.h - 10), screen.brush_radius()), 1.8)
	view.lay_rest(0.4)
	await _until("gap:0", 0.8)
	_aim(screen, Vector2(d.w * 0.5, d.h * 0.45), 50.0, 1200.0, 1.4)


## Day 2: a doorstep whose CAVE CANEM glows and is laid as the narrator says it, then its plain ground.
func _shot_dev_cave() -> void:
	_dev_begin()
	var d := _doorstep(44, 26)
	d.add("cave_canem", d.w * 0.5, d.h * 0.5, 34)
	var screen: Node = await _dev_floor(d)
	var view: FloorView = screen.floor_view
	_aim(screen, Vector2(d.w, d.h) * 0.5, d.w + 8.0, 1170.0)
	var st := Stones.index("black_stone")
	await _until("0:words")
	screen.select_stone(st)
	await _until("0:kah-vay", -0.15)
	screen.brush_tiles = 2.0
	await _brush_along(screen, _sweep(view, st, Rect2(Vector2.ZERO, view.size_world()), screen.brush_radius()), 1.6, st)
	screen.select_stone(-1)
	await _until("0:Beware", 0.1)
	view.lay_rest(1.0)


## Day 2: the real doorstep's SALVE LVCRV laid left to right as the narrator reads it, then its ground on "profit".
func _shot_dev_profit() -> void:
	_dev_begin()
	_add_salve_lucru()
	var d := _doorstep(68, 13)
	d.add("salve_lucru", d.w * 0.5, d.h * 0.5, 58)
	var screen: Node = await _dev_floor(d)
	var view: FloorView = screen.floor_view
	var tw := view.tile_world()
	_aim(screen, Vector2(d.w, d.h) * 0.5, d.w + 4.0, 1170.0)
	var st := Stones.index("black_stone")
	await _until("0:It")
	screen.select_stone(st)
	await _until("0:sal-vay", -0.1)
	screen.brush_tiles = 3.2
	var y := d.h * 0.5 * tw
	await _brush_along(screen, PackedVector2Array([Vector2(6 * tw, y), Vector2((d.w - 6) * tw, y)]), 1.3, st)
	screen.select_stone(-1)
	await _until("0:Hello", -0.05)
	view.lay_rest(0.8)


## Day 2: the baker's shop front with SALVE LVCRV three times over, laid at once.
func _shot_dev_baker() -> void:
	_dev_begin()
	_add_salve_lucru()
	var d := _doorstep(68, 29)
	d.ground = "limestone"
	d.set_border("dentil")
	for k in 3:
		d.add("salve_lucru", d.w * 0.5, 8.5 + k * 6.0, 54)
	var screen: Node = await _dev_floor(d)
	_aim(screen, Vector2(d.w, d.h) * 0.5, d.w + 4.0, 1170.0)
	await _until("1:The", 0.15)
	screen.floor_view.lay_rest(1.2)


## Day 3: a small Roman face in ordinary tiles, too coarse to make out, then the same face in half-size tiles.
func _shot_dev_worms() -> void:
	_dev_begin()
	var rows := []
	for half in FACE:
		rows.append(half + (half as String).reverse())
	_add_motif("roman_face", rows, "shkwrg", ["pink_marble", "brown_stone", "black_stone", "white_marble", "red_marble", "green_marble"], "black_stone")
	var d := FloorDesign.for_room("study")
	d.w = 36
	d.h = 19
	d.ground = "white_marble"
	d.set_border("plain")
	d.add("roman_face", 9, 9.5, 11)
	var fine := d.add("roman_face", 27, 9.5, 11)
	fine["fine"] = true
	var screen: Node = await _dev_floor(d)
	var view: FloorView = screen.floor_view
	var tw := view.tile_world()
	# The ordinary face is down before the video starts.
	view.brush(Vector2(9, 9.5) * tw, Vector2(9, 9.5) * tw, 8.5 * tw)
	_aim(screen, Vector2(9, 9.5), 22.0, 1250.0)
	await _until("0:half", -0.2)
	_aim(screen, Vector2(27, 9.5), 22.0, 1250.0, 0.7)
	await _until("0:size", -0.1)
	screen.brush_tiles = 1.6
	await _brush_along(screen, _zigzag(screen, Rect2(21, 3.5, 12, 12), screen.brush_radius()), 1.2)
	await _until("0:Romans")
	_aim(screen, Vector2(27, 9.0), 12.0, 1180.0, 3.5)
	await _until("1:So", -0.4)
	_aim(screen, Vector2(18, 9.5), d.w + 4.0, 1180.0, 1.0)
	view.lay_rest(1.0)


## Day 4: the dog in its basket, patted as the narrator mentions him and each time the edit comes back to him.
func _shot_dev_good_boy() -> void:
	_dev_begin()
	Game.state["dog"] = {"breed": "hound", "coat": "golden", "name": "Rufus"}
	Dev.args["hour"] = "11"
	Nav.go("workshop")
	await _screen_open("workshop")
	await get_tree().process_frame
	var workshop: Node = Nav.current
	var bed: Control = workshop._layers["bed"]
	# The room is drawn eight times its size with the basket below the captions, and the workshop's bar is hidden.
	var frame := get_viewport().get_visible_rect().size
	var at := bed.get_global_rect().get_center()
	Nav.pictures_layer.transform = Transform2D(0.0, Vector2(8, 8), 0.0, (Vector2(frame.x * 0.5, 1290.0) - at * 8.0).round())
	Nav.ui_layer.visible = false
	# The wall behind the title and captions is pale, so the top of the frame is shaded for them to read.
	var shade := CanvasLayer.new()
	shade.layer = Nav.pictures_layer.layer + 1
	var tint := GradientTexture2D.new()
	tint.gradient = Gradient.new()
	tint.gradient.set_color(0, Color(0.1, 0.07, 0.06, 0.6))
	tint.gradient.set_color(1, Color(0.1, 0.07, 0.06, 0.0))
	tint.gradient.add_point(0.7, Color(0.1, 0.07, 0.06, 0.4))
	tint.fill_to = Vector2(0, 1)
	var fade := TextureRect.new()
	fade.texture = tint
	fade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fade.stretch_mode = TextureRect.STRETCH_SCALE
	fade.size = Vector2(frame.x, frame.y * 0.55)
	shade.add_child(fade)
	add_child(shade)
	_scale = 6.0
	_pointer.scale = Vector2.ONE * _scale
	_pointer.position = (frame * Vector2(0.85, 0.8)).round()
	_pointer.visible = true
	for word in ["0:dog", "0:Good", "1:So"]:
		await _until(word, -0.75)
		await _glide(_centre(bed) + Vector2(40, -40), 0.6)
		await _wait(0.15)
		_tap()
		workshop._pet()
		_glide(_pointer.position + Vector2(200, 150), 0.6)


## Day 4: an old floor next door, its dirt scraped away with the trowel to show the dog mosaic under it.
func _shot_dev_dig() -> void:
	_dev_begin()
	Dev.args.merge({"sample": "cave", "restore": "0.3", "no-hud": "", "auto-lay": "", "auto-lay-start": "99999"}, true)
	Nav.go("floor", {})
	await _hide_brush()
	var screen: Node = Nav.current
	var view: FloorView = screen.floor_view
	var size := view.size_world() / view.tile_world()
	_aim(screen, size * 0.5, size.x + 6.0, 1170.0)
	screen.select_tool("trowel")
	screen.brush_tiles = 4.0
	await _until("0:digs")
	await _drag_brush(screen, [_zigzag(screen, Rect2(Vector2.ZERO, size), screen.brush_radius())], 1.4)
	view._finish_channel(2)


## Day 5: the forum floor laid with the small brush as the view pulls back, then a huge brush sweeps the rest.
func _shot_dev_forum() -> void:
	_dev_begin()
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var d := RandomDesign.make("forum", 4, rng)
	var screen: Node = await _dev_floor(d)
	var view: FloorView = screen.floor_view
	var tw := view.tile_world()
	_bold_ring(screen)
	_aim(screen, Vector2(14, 12), 40.0, 1170.0)
	screen.brush_tiles = 4.0
	# The small brush works along the top rows until the big one takes over, and never gets far.
	var rows := _zigzag(screen, Rect2(3, 3, 40, 24), screen.brush_radius())
	_brush_along(screen, rows, _plan.cue("1:So") - 0.2 - _video_now())
	await _until("0:forum")
	_aim(screen, Vector2(d.w, d.h) * 0.5, d.w + 10.0, 1170.0, 1.6)
	await _until("1:So", -0.1)
	var grow := create_tween()
	grow.tween_property(screen, "brush_tiles", 45.0, 0.9).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	screen._demo_prev = Vector2(0, d.h * 0.5) * tw
	screen.cursor.visible = true
	await _until("1:brush")
	await _brush_along(screen, PackedVector2Array([Vector2(-20, 26) * tw, Vector2(d.w + 20, 26) * tw, Vector2(d.w + 20, 74) * tw, Vector2(-20, 74) * tw]), 1.0)
	view.lay_rest(0.3)


# The AAA short --------------------------------------------------------------

## The calm before the time bomb: the sea floor finished in the baths' changing room, filling the frame as it drifts closer.
func _shot_dev_aaa_room() -> void:
	_dev_begin()
	await _react("gaius", Samples.make("sea"))
	var at := _room_middle("changing_room")
	var from := _video_now()
	var shone := false
	while true:
		if not shone and _video_now() >= _plan.cue("1:the#2") - 0.3:
			shone = true
			Nav.current._floor.shine(0.0, 1.8)
		var u := clampf((_video_now() - from) / (_plan.cue("1:and") - from), 0.0, 1.0)
		await _zoom_ui(lerpf(AAA_ROOM_ZOOM, AAA_ROOM_ZOOM * 1.08, u), at)


## The forum's floor of nearly eighteen thousand stones rained in from its middle out, the view drawing back over it.
func _shot_dev_aaa_forum() -> void:
	_dev_begin()
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var d := RandomDesign.make("forum", 4, rng)
	var screen: Node = await _dev_floor(d)
	var view: FloorView = screen.floor_view
	var middle := Vector2(d.w, d.h) * 0.5
	var tall := d.h * get_viewport().get_visible_rect().size.x / get_viewport().get_visible_rect().size.y
	_aim(screen, middle, tall * 0.55, 960.0)
	await _until("1:ticking", -0.3)
	_aim(screen, middle, tall, 960.0, _plan.cue("1:stones") - _video_now())
	_rain(view, middle, _plan.cue("1:stones") - 0.2 - _video_now())


## Lays every stone of a floor over the given seconds, from a point in tiles outwards, each ring a moment after the last.
func _rain(view: FloorView, tiles: Vector2, seconds: float) -> void:
	var from := tiles * view.layout.px
	var far := 0.0
	for i in view.layout.tile_count():
		far = maxf(far, view.layout.pos[i].distance_to(from))
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in view.layout.tile_count():
		if view._start[i] >= FloorView.UNSET:
			view._schedule(i, view.now + view.layout.pos[i].distance_to(from) / far * seconds + rng.randf() * 0.12)


## Medusa's head on a villa floor, rained in as the narrator calls on her, and gleaming at the sting.
func _shot_dev_aaa_medusa() -> void:
	_dev_begin()
	var d := FloorDesign.for_room("villa_dining")
	d.w = 44
	# As tall as the frame, so the floor fills it from top to bottom.
	d.h = 60
	d.ground = "white_marble"
	d.set_border("braid")
	d.add("roundel", d.w * 0.5, d.h * 0.5, 32)
	var face := d.add("medusa", d.w * 0.5, d.h * 0.5, 26)
	face["fine"] = true
	var screen: Node = await _dev_floor(d)
	var view: FloorView = screen.floor_view
	_aim(screen, Vector2(d.w, d.h) * 0.5, 34.0, 960.0)
	await _until("2:Medusa", -0.1)
	_rain(view, Vector2(d.w, d.h) * 0.5, _plan.cue("2:potato") - 0.15 - _video_now())
	_aim(screen, Vector2(d.w, d.h) * 0.5, 30.0, 960.0, _plan.cue("2:potato") - _video_now())
	await _until("2:potato")
	view.wash(0.25)
	view.shine(0.0, 0.7)


## The workshop as the game shows it, framed as the edit frames PixelLab's paintings of it, the dog woken with a pat.
func _shot_dev_aaa_workshop() -> void:
	_dev_begin()
	Game.state["dog"] = {"breed": "hound", "coat": "golden", "name": "Rufus"}
	Dev.args["hour"] = "11"
	Nav.go("workshop")
	await _screen_open("workshop")
	await get_tree().process_frame
	var workshop: Node = Nav.current
	Nav.ui_layer.visible = false
	# Six screen pixels to the game's, which paints the room at twice PixelLab's pixels: the edit's twelve to theirs.
	Nav.pictures_layer.transform = Transform2D(0.0, Vector2(6, 6), 0.0, Vector2(540 - 318 * 6, 1700 - 272 * 6))
	await _until("gap:3", -0.2)
	workshop._pet()


## The first job's doves laid by hand: the white stone picked, glowing where it goes, and swept in, then the rest at once.
func _shot_dev_aaa_lay() -> void:
	_dev_begin()
	var design := _first_floor()
	var screen: Node = await _dev_floor(design)
	var view: FloorView = screen.floor_view
	var dove := _tiles_rect(design.placements[2])
	_aim(screen, dove.get_center(), dove.size.x * 1.3, 900.0)
	var st := Stones.index("white_marble")
	await _until("4:and", -0.4)
	screen.select_stone(st)
	await _until("4:voila", 0.1)
	screen.brush_tiles = 2.2
	var tw := view.tile_world()
	await _brush_along(screen, _sweep(view, st, Rect2(dove.grow(1.0).position * tw, dove.grow(1.0).size * tw), screen.brush_radius()), _plan.cue("4:But") - 0.2 - _video_now(), st)
	screen.select_stone(-1)
	await _until("4:But")
	view.lay_rest(0.9)
	# Framed by the floor's height, so the room fills the tall frame with no dark edge above or below.
	_aim(screen, Vector2(design.w, design.h) * 0.5, design.h * 0.75, 930.0, 1.4)


## A client come to the workshop to ask for a floor: his portrait and what he says, close.
func _shot_dev_aaa_visit() -> void:
	_dev_begin()
	var rng := RandomNumberGenerator.new()
	rng.seed = 72
	var job := JobFactory._named("gaius", Game.state, rng)
	Nav.go("client_visit", {"job": job})
	await _screen_open("client_visit")
	await get_tree().process_frame
	var r: Rect2 = (Nav.current._card as Control).get_global_rect()
	await _zoom_ui(get_viewport().get_visible_rect().size.x / r.size.x * 0.96, r.get_center())


## Her bedroom floor revealed to the bride-to-be with the light running over it, then her card with her verdict.
func _shot_dev_aaa_reveal() -> void:
	_dev_begin()
	var rng := RandomNumberGenerator.new()
	rng.seed = 72
	var job := JobFactory._named("livia", Game.state, rng)
	job["asked"] = job["budget"]
	job["expected"] = 0.5
	_job = job
	Nav.go("reveal", {"design": _first_floor(), "job": job})
	await _screen_open("reveal")
	for k in 120:
		if Nav.current._room != null:
			break
		await get_tree().process_frame
	await _zoom_ui(AAA_ROOM_ZOOM, _room_middle(job["room"]))
	Nav.current._card.visible = false
	await _until("5:just", -0.3)
	Nav.current._floor.shine(0.0, 1.8)
	await _until("5:So#2", -0.05)
	Nav.current._card.visible = true
	var r: Rect2 = (Nav.current._card as Control).get_global_rect()
	await _zoom_ui(get_viewport().get_visible_rect().size.x / r.size.x * 0.96, r.get_center())


## The middle of the painted part of the screen's room in interface pixels, which start at the pictures' own origin.
func _room_middle(room: String) -> Vector2:
	var at: Vector2 = (Nav.current._room as Control).get_global_rect().position
	return at + _painted_rect("res://assets/art/rooms/%s.png" % room).get_center() + Nav.picture_origin() / Nav.scale_factor()


## A Cave Canem floor grouted with the sponge and polished with the cloth, close, as the card says there is still a lot to make.
func _shot_dev_aaa_polish() -> void:
	_dev_begin()
	var d := FloorDesign.for_room("vestibule")
	d.w = 44
	d.h = 60
	d.ground = "white_marble"
	d.set_border("double")
	var dog := d.add("dog", d.w * 0.5, 20.0, 32)
	# A black dog like the one at Pompeii, so the white card over it reads.
	dog["stones"] = {"1": "black_stone", "2": "black_stone", "3": "white_marble", "4": "red_marble", "5": "red_marble"}
	dog["fine"] = true
	d.add("cave_canem", d.w * 0.5, 45.5, 34)
	var screen: Node = await _dev_floor(d)
	var view: FloorView = screen.floor_view
	view.lay_rest(0.01)
	_aim(screen, Vector2(d.w * 0.5, 19.0), 36.0, 600.0)
	while view.phase != FloorView.Phase.GROUT:
		await get_tree().process_frame
	_bold_ring(screen)
	await _until("6:Huh", 0.2)
	screen.select_tool("sponge")
	screen.brush_tiles = 7.0
	var gap: float = screen.brush_radius() * 1.6
	await _drag_brush(screen, [_zigzag(screen, Rect2(4.0, 0, d.w - 8.0, d.h), gap)], _plan.cue("6:not") - _video_now())
	view._finish_channel(0)
	screen.select_tool("cloth")
	# The dog is polished first, so it is dark by the time the card goes over it.
	await _drag_brush(screen, [_zigzag(screen, Rect2(4.0, 0, d.w - 8.0, 33.0), gap)], _plan.cue("6:to") - _video_now())
	await _drag_brush(screen, [_zigzag(screen, Rect2(4.0, 33.0, d.w - 8.0, d.h - 33.0), gap)], _plan.cue("7:Nevertheless") - 0.1 - _video_now())


## A big old floor dug out from under the dirt with the trowel, a glimpse of the later game under the closing ideas.
func _shot_dev_aaa_tease() -> void:
	_dev_begin()
	Dev.args.merge({"sample": "villa", "restore": "0.3", "no-hud": "", "auto-lay": "", "auto-lay-start": "99999"}, true)
	Nav.go("floor", {})
	await _hide_brush()
	var screen: Node = Nav.current
	var view: FloorView = screen.floor_view
	var size := view.size_world() / view.tile_world()
	_aim(screen, size * 0.5, size.y * 0.6, 960.0)
	screen.select_tool("trowel")
	screen.brush_tiles = 6.0
	await _until("7:Nevertheless")
	await _drag_brush(screen, [_zigzag(screen, Rect2(Vector2(size.x * 0.2, 0), Vector2(size.x * 0.6, size.y)), screen.brush_radius())], 3.2)


# The pointer ------------------------------------------------------------------

func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


## The middle of a control, in screen pixels.
func _centre(c: Control) -> Vector2:
	return (c.get_global_transform_with_canvas() * (c.size * 0.5)).round()


func _slider_point(s: HSlider, value: float) -> Vector2:
	var u := (value - s.min_value) / maxf(0.001, s.max_value - s.min_value)
	return (s.get_global_transform_with_canvas() * Vector2(u * s.size.x, s.size.y * 0.5)).round()


## The button with this text, taking the one in the same card as the given words when there are several.
func _button_near(root: Node, text: String, near: String) -> Button:
	var found: Button = null
	for b in root.find_children("*", "Button", true, false):
		if not (b is Button and (b as Button).text == text and b.is_visible_in_tree()):
			continue
		if near == "":
			return b
		var card: Node = b.get_parent()
		while card and not card is PanelContainer:
			card = card.get_parent()
		if card and card.find_children("*", "Label", true, false).any(func(l: Label) -> bool: return near in l.text):
			return b
		if found == null:
			found = b
	return found


func _glide(to: Vector2, seconds := 0.5) -> void:
	var from := _pointer.position
	var tw := create_tween()
	tw.tween_method(func(u: float) -> void: _pointer.position = from.lerp(to, u * u * (3.0 - 2.0 * u)).round(), 0.0, 1.0, seconds)
	await tw.finished


## Moves the pointer onto a button and presses it, as a player would, or on a phone taps it.
func _press(button: BaseButton) -> void:
	if button == null:
		return
	await _move_to(_centre(button))
	await _wait(0.15)
	_tap()
	if button.toggle_mode:
		button.button_pressed = true
	button.pressed.emit()


## Moves the pointer onto a control and clicks it, running the given action.
func _press_with(c: Control, action: Callable) -> void:
	await _move_to(_centre(c))
	await _wait(0.15)
	_tap()
	action.call()


## Moves onto a piece of the workshop, which lights up as under the mouse, and clicks it; on a phone it lights while held.
func _click_spot(piece: Control) -> void:
	var at := _centre(piece)
	var spot := _spot_at(at)
	if _touch:
		await _wait(0.4)
		_touch_down(at, true)
		if spot:
			spot._fade(1.0)
		await _wait(0.3)
		_lift()
		if spot:
			spot._fade(0.0)
			spot.clicked.emit()
		return
	await _glide(at, 0.6)
	if spot:
		spot._fade(1.0)
	await _wait(0.35)
	_tap()
	if spot:
		spot.clicked.emit()


## The workshop's clickable piece under a point on screen, the one drawn last when they overlap.
func _spot_at(at: Vector2) -> Hotspot:
	var found: Hotspot = null
	# The room's pieces are painted pictures, so they sit in Nav.pictures rather than in the interface.
	for h in Nav.pictures.find_children("*", "Control", true, false) + Nav.ui.find_children("*", "Control", true, false):
		if h is Hotspot and (h as Hotspot)._has_point(h.get_global_transform_with_canvas().affine_inverse() * at):
			found = h
	return found


## Takes hold of the slider's knob and slides it to a new price.
func _slide(slider: HSlider, value: float) -> void:
	await _move_to(_slider_point(slider, slider.value))
	await _wait(0.15)
	if _touch:
		_touch_down(_pointer.position, true)
	else:
		_tap()
	var from := slider.value
	var tw := create_tween()
	tw.tween_method(func(u: float) -> void:
		slider.value = lerpf(from, value, u)
		_pointer.position = _slider_point(slider, slider.value), 0.0, 1.0, 0.8)
	await tw.finished
	if _touch:
		_lift()


## Picks a motif up from the book and carries it onto the floor plan, at a share of its width and height.
func _drag_motif(table: Node, motif_id: String, where: Vector2) -> void:
	var ids: Array = Data.motif_order.filter(func(id: String) -> bool: return (Data.motif(id).get("kind", "") == "picture") == (table.tab == "pictures"))
	var slot: Control = table._book_grid.get_child(ids.find(motif_id))
	await _move_to(_centre(slot))
	await _wait(0.15)
	if _touch:
		_touch_down(_pointer.position, true)
	else:
		_tap()
	var holder := Control.new()
	holder.scale = Vector2.ONE * _scale
	_pointer.get_parent().add_child(holder)
	_pointer.get_parent().move_child(holder, 0)
	holder.add_child(table._drag_preview(motif_id))
	var plan: PlanView = table._plan
	var r := plan.plan_rect()
	var target: Vector2 = (plan.get_global_transform_with_canvas() * (r.position + r.size * where)).round()
	var from := _pointer.position
	var tw := create_tween()
	tw.tween_method(func(u: float) -> void:
		_pointer.position = from.lerp(target, u * u * (3.0 - 2.0 * u)).round()
		holder.position = _pointer.position, 0.0, 1.0, 1.0)
	await tw.finished
	holder.queue_free()
	if _touch:
		_lift()
	table._add_motif(motif_id, Vector2(table.design.w, table.design.h) * where)


## Glides the pointer to a point on screen; a finger is off the glass between touches, so it is not seen travelling.
func _move_to(to: Vector2) -> void:
	if _touch:
		_pointer.position = to
		await _wait(0.25)
	else:
		await _glide(to)


## A point on the floor, in its world pixels, on screen.
func _on_screen(screen: Node, world: Vector2) -> Vector2:
	var cam: Camera2D = screen.cam
	return ((world - cam.position) * cam.zoom + get_viewport().get_visible_rect().size * 0.5).round()


## The pointer dips a pixel and a small ring spreads from its tip, so a click reads on screen.
func _tap() -> void:
	if _touch:
		_touch_down(_pointer.position)
		return
	_ring.position = _pointer.position
	_ring.scale = Vector2.ONE * _scale * 0.5
	_ring.modulate.a = 1.0
	var t := create_tween().set_parallel()
	t.tween_property(_ring, "scale", Vector2.ONE * _scale * 1.2, 0.3)
	t.tween_property(_ring, "modulate:a", 0.0, 0.3)


## The familiar arrow pointer, drawn in the interface's ink and parchment.
static func _arrow() -> Texture2D:
	var rows := [
		"X.........",
		"XX........",
		"XoX.......",
		"XooX......",
		"XoooX.....",
		"XooooX....",
		"XoooooX...",
		"XooooooX..",
		"XoooooooX.",
		"XooooooooX",
		"XoooooXXXX",
		"XooXooX...",
		"XoX.XooX..",
		"XX..XooX..",
		"X....XooX.",
		".....XooX.",
		"......XX..",
	]
	var img := Image.create(10, rows.size(), false, Image.FORMAT_RGBA8)
	for y in rows.size():
		for x in 10:
			var c: String = rows[y][x]
			if c == "X":
				img.set_pixel(x, y, INK)
			elif c == "o":
				img.set_pixel(x, y, CREAM)
	return ImageTexture.create_from_image(img)


## A fingertip where the screen is touched, a ring spreading from it a pixel at a time; a held one stays until `_lift`.
func _touch_down(at: Vector2, held := false) -> void:
	if _fade:
		_fade.kill()
	_pointer.position = at
	_pointer.visible = true
	_pointer.modulate.a = 1.0
	_ring.position = at
	_ring.scale = _pointer.scale
	var spread := create_tween()
	for k in _ripples.size():
		spread.tween_callback(func() -> void:
			_ring.texture = _ripples[k]
			_ring.modulate.a = 1.0 - float(k) / _ripples.size())
		spread.tween_interval(0.05)
	spread.tween_callback(func() -> void: _ring.modulate.a = 0.0)
	if not held:
		_lift(0.15)


func _lift(after := 0.0) -> void:
	if _fade:
		_fade.kill()
	_fade = create_tween()
	_fade.tween_property(_pointer, "modulate:a", 0.0, 0.2).set_delay(after)


## A fingertip pressed on the glass: a pale disc ringed in cream and then ink, so it shows on light and dark alike.
static func _fingertip() -> Texture2D:
	var img := Image.create(11, 11, false, Image.FORMAT_RGBA8)
	for y in 11:
		for x in 11:
			var d := Vector2(x - 5, y - 5).length()
			if d < 3.5:
				img.set_pixel(x, y, Color(CREAM, 0.45))
			elif d < 4.5:
				img.set_pixel(x, y, Color(CREAM, 0.95))
			elif d < 5.5:
				img.set_pixel(x, y, Color(INK, 0.6))
	return ImageTexture.create_from_image(img)


static func _ripple_texture(radius: int) -> Texture2D:
	var side := radius * 2 + 3
	var img := Image.create(side, side, false, Image.FORMAT_RGBA8)
	var middle := float(radius + 1)
	for y in side:
		for x in side:
			var d := Vector2(x - middle, y - middle).length()
			if absf(d - radius) < 0.5:
				img.set_pixel(x, y, Color(CREAM, 0.9))
			elif absf(d - radius - 1.0) < 0.5:
				img.set_pixel(x, y, Color(INK, 0.45))
	return ImageTexture.create_from_image(img)


static func _ring_texture() -> Texture2D:
	var img := Image.create(11, 11, false, Image.FORMAT_RGBA8)
	for y in 11:
		for x in 11:
			var d := Vector2(x - 5, y - 5).length()
			if d > 3.6 and d < 4.8:
				img.set_pixel(x, y, Color(CREAM, 0.9))
	return ImageTexture.create_from_image(img)


