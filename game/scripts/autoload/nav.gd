extends Node
## Switches between screens with a short fade. Every screen draws into three layers: the world, at the window's full
## resolution; the pictures, painted art made for a 480 by 270 view, scaled up by a whole number that fills the window;
## and the interface, pixel art one scale step finer than what fits the window, so it has more room than 480 by 270.

signal screen_changed(screen: String)
signal resized

const BASE := Vector2(480, 270)
## The interface scale starts from what fits this width, so it is one step finer than the pictures on a 16:9 window.
const UI_FIT_WIDTH := 400.0
## Windows this tall or shorter, such as 720p and the Steam Deck's 1280 by 800, draw the interface at what fits rather
## than a step finer, since a step finer there is too small to read.
const SMALL_HEIGHT := 800.0
## The most of the pictures' 480 by 270 view a scale may cut off each side to fill the window.
const MOST_CROP := 0.12
## The most picture pixels a phone, or the workshop anywhere, may cut off the top and the bottom: the workshop's table and the
## dog's basket stop 4 short of the bottom, and its board and scroll rack hang just under the top bar.
const PHONE_MOST_CUT := 4.0
const SCREENS := {
	"title": "res://scripts/screens/title.gd",
	"workshop": "res://scripts/screens/workshop.gd",
	"job_board": "res://scripts/screens/job_board.gd",
	"client_visit": "res://scripts/screens/client_visit.gd",
	"design_table": "res://scripts/screens/design_table.gd",
	"floor": "res://scripts/floor/floor_screen.gd",
	"reveal": "res://scripts/screens/reveal.gd",
	"day_end": "res://scripts/screens/day_end.gd",
	"town_map": "res://scripts/screens/town_map.gd",
	"library": "res://scripts/screens/library_screen.gd",
}

var world: Node2D
var pictures_layer: CanvasLayer
## Where screens put their painted pictures, in picture pixels: (0, 0) to BASE is the view kept in the middle.
var pictures: Control
var ui_layer: CanvasLayer
var ui: Control
var current: Node
var current_name := ""
var _args := {}
var _fade: ColorRect
var _busy := false
var _fitted := Vector2.ZERO
## A fixed interface scale, for recordings that frame the interface as it was laid out for them; 0 picks it as usual.
var ui_scale_override := 0
## On a phone or tablet the game fills the screen and is played by touch; `--phone` previews that on a computer.
var phone := OS.has_feature("mobile") or "--phone" in OS.get_cmdline_user_args()
## True for `--phone` on a computer, which feels a click as a touch.
var phone_preview := phone and not OS.has_feature("mobile")
## How far the interface sits in from the screen's top left and bottom right, in interface pixels, clear of a phone's
## camera and rounded corners; zero on a computer.
var safe_top_left := Vector2.ZERO
var safe_bottom_right := Vector2.ZERO
## When the last back gesture was answered, in milliseconds since the game started.
var _back_at := -1000
## The fingers on the screen by touch index, and whether they make a gesture of the phone's own, such as three fingers
## swiping down for a screenshot, which presses nothing until every finger has lifted.
var _fingers := {}
var phone_gesture := false
## Worker tasks whose screen closed before they finished, each waited for once done, since a task never waited for is never freed.
var _left_tasks: Array[int] = []
## Set once the game starts quitting, so a screen change still fading stops instead of opening a new screen.
var _closed := false


func _ready() -> void:
	world = Node2D.new()
	world.name = "World"
	add_child(world)
	pictures_layer = CanvasLayer.new()
	pictures_layer.layer = 4
	add_child(pictures_layer)
	pictures = Control.new()
	pictures.name = "Pictures"
	pictures.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pictures.theme = UiTheme.build()
	pictures_layer.add_child(pictures)
	ui_layer = CanvasLayer.new()
	ui_layer.layer = 5
	add_child(ui_layer)
	ui = Control.new()
	ui.name = "UI"
	ui.theme = UiTheme.build()
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_layer.add_child(ui)
	var top := CanvasLayer.new()
	top.layer = 50
	add_child(top)
	_fade = ColorRect.new()
	_fade.color = Color(0.08, 0.06, 0.05, 0.0)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(_fade)
	get_viewport().size_changed.connect(_fit)
	get_tree().node_added.connect(_on_node_added)
	FullGame.finished.connect(StoreCard.answer)
	# The preview feels a click as a touch, so lists scroll by dragging as they do on a phone.
	if phone_preview:
		Input.emulate_touch_from_mouse = true
	_fit()


## Screen pixels per interface pixel.
func scale_factor() -> int:
	if ui_scale_override > 0:
		return ui_scale_override
	var window := get_viewport().get_visible_rect().size
	if phone:
		return phone_ui_scale(window, Settings.ui_scale_step)
	# A window smaller than the screen keeps the interface as large as the whole screen would draw it, as far as 480 by
	# 270 still fits, so shrinking the window, or a window on a dense screen such as a Mac's, never shrinks the words;
	# the player's interface size then steps from there.
	var most := maxi(1, int(minf(window.x / BASE.x, window.y / BASE.y)))
	var k := ui_scale_for(window)
	var screen := Vector2(DisplayServer.screen_get_size(get_window().current_screen))
	if screen.x > 0.0:
		k = maxi(k, mini(ui_scale_for(screen), most))
	return clampi(k + Settings.ui_scale_step, 1, most)


## A phone is held close but its screen is small, so the interface is drawn as large as 480 by 270 still fits; the
## player's size setting can only make it smaller.
static func phone_ui_scale(window: Vector2, step: int) -> int:
	var most := maxi(1, int(minf(window.x / BASE.x, window.y / BASE.y)))
	return clampi(most + mini(step, 0), 1, most)


## The interface's insets from the top left and the bottom right, in interface pixels: the screen's safe area, which
## leaves out the camera, and at each side enough to clear the rounded corners, which then barely reach the top and bottom.
static func phone_insets(window: Vector2, safe: Rect2, ui: int) -> Array:
	var corner := ceilf(minf(window.x, window.y) * 0.035)
	var top_left := Vector2(maxf(safe.position.x, corner), safe.position.y)
	var bottom_right := Vector2(maxf(window.x - safe.end.x, corner), window.y - safe.end.y)
	return [(top_left / ui).ceil(), (bottom_right / ui).ceil()]


## The part of the screen clear of the camera, in screen pixels; the preview takes it from `--phone-insets=L,T,R,B`.
func _safe_area(window: Vector2) -> Rect2:
	if not phone_preview:
		return Rect2(DisplayServer.get_display_safe_area())
	var cut := [0.0, 0.0, 0.0, 0.0]
	var parts := Dev.get_arg("phone-insets").split(",", false)
	for i in mini(4, parts.size()):
		cut[i] = float(parts[i])
	return Rect2(cut[0], cut[1], window.x - cut[0] - cut[2], window.y - cut[1] - cut[3])


## The screen's pixels per inch, which the preview takes as a phone's or a tablet's by the window's shape.
func phone_dpi() -> float:
	if phone_preview:
		return preview_dpi(get_viewport().get_visible_rect().size, scale_factor())
	return float(DisplayServer.screen_get_dpi())


## A wide window previews a Pixel 9a, at 420 pixels an inch on a four-times interface; a squarer one a tablet, whose
## interface pixels come out larger on the glass.
static func preview_dpi(window: Vector2, ui: int) -> float:
	return (105.0 if window.x / window.y >= 1.9 else 60.0) * ui


## How many interface pixels a fingertip needs across, about 7 mm, so a target that size is easy to tap; 0 on a computer.
func touch_px() -> int:
	return touch_px_for(phone_dpi(), scale_factor()) if phone else 0


static func touch_px_for(dpi: float, ui: int, mm := 7.0) -> int:
	return ceili(mm / 25.4 * dpi / maxi(1, ui))


## How far a finger may wander, in screen pixels, while it still counts as resting in one place: about 2 mm.
func touch_slop() -> float:
	return 2.0 / 25.4 * phone_dpi()


## The whole window in the interface's own pixels, as seen from its top left corner, which a phone moves in.
func screen_rect() -> Rect2:
	return Rect2(-safe_top_left, (get_viewport().get_visible_rect().size / scale_factor()).floor())


## Every list on a phone scrolls by dragging a finger over it, even from one of its buttons.
func _on_node_added(node: Node) -> void:
	if phone and node is ScrollContainer:
		TouchScroll.attach.call_deferred(node)


## Set by a screen whose picture must show its whole height, as the workshop's does; every new screen starts without it.
var whole_height := false:
	set(value):
		if value != whole_height:
			whole_height = value
			if _fitted != Vector2.ZERO:
				_fit()


## On a computer, where a whole_height screen's top bar ends, in interface pixels, and how many of the picture's top
## rows may lie under it: the workshop keeps its board and scroll rack clear of its bar. Every new screen starts without.
var bar_bottom := 0.0:
	set(value):
		if value != bar_bottom:
			bar_bottom = value
			if _fitted != Vector2.ZERO:
				_fit()
var rows_under_bar := 0


## Screen pixels per picture pixel; a whole_height picture is drawn smaller rather than hide more than rows_under_bar
## of its rows under the top bar.
func picture_scale() -> int:
	var window := get_viewport().get_visible_rect().size
	var k := picture_scale_for(window, phone or whole_height)
	if whole_height and not phone and bar_bottom > 0.0:
		var bar := bar_bottom * scale_factor()
		while k > 1 and _origin_y(window, k) + rows_under_bar * k < bar:
			k -= 1
	return k


## One step under what fits the window, or what fits on a small window, moved by the player's interface size, but never
## so large that 480 by 270 won't fit.
static func ui_scale_for(window: Vector2, step: int = 0) -> int:
	var fit := maxi(1, int(minf(window.x / UI_FIT_WIDTH, window.y / BASE.y)))
	var most := maxi(1, int(minf(window.x / BASE.x, window.y / BASE.y)))
	var finer := 0 if window.y <= SMALL_HEIGHT else 1
	return clampi(fit - finer + step, 1, most)


## The smallest scale that covers the window when it crops only a little, else the largest that fits; with whole_height
## (a phone, or the workshop) it may cut only a few pixels off the top and bottom.
static func picture_scale_for(window: Vector2, whole_height := false) -> int:
	var fits := maxi(1, int(minf(window.x / BASE.x, window.y / BASE.y)))
	var covers := maxi(1, ceili(maxf(window.x / BASE.x, window.y / BASE.y)))
	var crop := (BASE * covers - window) * 0.5 / (BASE * covers)
	# Covering a wide window cuts the top and bottom, where the workshop's table and dog lie and its top bar sits.
	if whole_height and (BASE.y * covers - window.y) * 0.5 / covers > PHONE_MOST_CUT:
		return fits
	return covers if maxf(crop.x, crop.y) <= MOST_CROP else fits


## Where the pictures' 480 by 270 view starts in the window, in screen pixels: centred, except that on a computer a
## whole_height picture shorter than the window stands on its bottom, so the room left over goes behind the top bar.
func picture_origin() -> Vector2:
	var window := get_viewport().get_visible_rect().size
	var k := picture_scale()
	return Vector2(floorf((window.x - BASE.x * k) * 0.5), _origin_y(window, k))


func _origin_y(window: Vector2, k: int) -> float:
	if whole_height and not phone and window.y > BASE.y * k:
		return window.y - BASE.y * k
	return floorf((window.y - BASE.y * k) * 0.5)


## The part of the pictures the window shows, in picture pixels.
func picture_view() -> Rect2:
	var k := float(picture_scale())
	return Rect2(-picture_origin() / k, get_viewport().get_visible_rect().size / k)


## A point in picture pixels turned into interface pixels.
func picture_to_ui(p: Vector2) -> Vector2:
	return (picture_origin() + p * picture_scale()) / scale_factor() - safe_top_left


## A rectangle in picture pixels turned into interface pixels.
func picture_rect_to_ui(r: Rect2) -> Rect2:
	return Rect2(picture_to_ui(r.position), r.size * picture_scale() / scale_factor())


## The interface's size in its own pixels. Wider windows get more room at the sides, never stretched pixels.
func ui_size() -> Vector2:
	return (get_viewport().get_visible_rect().size / scale_factor()).floor() - safe_top_left - safe_bottom_right


## A point in the window turned into interface pixels.
func to_ui(screen: Vector2) -> Vector2:
	return screen / scale_factor() - safe_top_left


func go(screen: String, args: Dictionary = {}) -> void:
	if _busy or _closed or not SCREENS.has(screen):
		return
	_busy = true
	if current:
		var out := create_tween()
		out.tween_property(_fade, "color:a", 1.0, 0.14)
		await out.finished
		if _closed:
			return
		current.queue_free()
		current = null
	for c in world.get_children():
		c.queue_free()
	for c in ui.get_children():
		c.queue_free()
	for c in pictures.get_children():
		c.queue_free()
	_forget_screen_listeners()
	whole_height = false
	bar_bottom = 0.0
	rows_under_bar = 0
	await get_tree().process_frame
	if _closed:
		return
	var s: Node = load(SCREENS[screen]).new()
	s.name = screen
	add_child(s)
	current = s
	current_name = screen
	_args = args
	if s.has_method("enter"):
		s.enter(args)
	screen_changed.emit(screen)
	var back := create_tween()
	back.tween_property(_fade, "color:a", 0.0, 0.2)
	await back.finished
	_busy = false


## Builds the current screen again, as after a change of language, with its settings open where they were.
func reopen() -> void:
	await go(current_name, _args)
	if current and current.has_method("open_settings"):
		current.open_settings()


## Drops the last screen's listeners, keeping the autoloads', since a leftover one pointing at a freed panel crashes.
func _forget_screen_listeners() -> void:
	for sig in [resized, Game.changed, FullGame.changed]:
		for c in sig.get_connections():
			var owner: Object = (c["callable"] as Callable).get_object()
			if not (owner is Node and (owner as Node).get_parent() == get_tree().root):
				sig.disconnect(c["callable"])


## Refits whenever the window's size differs from the last fit, in case the window changed without saying so.
func _process(_delta: float) -> void:
	if get_viewport().get_visible_rect().size != _fitted:
		_fit()
	for task in _left_tasks.duplicate():
		if WorkerThreadPool.is_task_completed(task):
			WorkerThreadPool.wait_for_task_completion(task)
			_left_tasks.erase(task)


## Takes over a worker task a closing screen started, so it is finished off without making the next screen wait.
func leave_task(task: int) -> void:
	if task >= 0:
		_left_tasks.append(task)


## Closes the screen and waits for every worker task, as the game quits, since a task still running at exit crashes it.
func close() -> void:
	_closed = true
	if current:
		current.queue_free()
		current = null
	for layer in [world, ui, pictures]:
		for c in layer.get_children():
			c.queue_free()
	_forget_screen_listeners()
	await get_tree().process_frame
	for task in _left_tasks:
		WorkerThreadPool.wait_for_task_completion(task)
	_left_tasks.clear()


## Lays every layer out again, as after the interface scale is changed.
func refit() -> void:
	_fit()


func _fit() -> void:
	_fitted = get_viewport().get_visible_rect().size
	var k := scale_factor()
	var insets := phone_insets(_fitted, _safe_area(_fitted), k) if phone else [Vector2.ZERO, Vector2.ZERO]
	safe_top_left = insets[0]
	safe_bottom_right = insets[1]
	ui_layer.transform = Transform2D(0.0, Vector2(k, k), 0.0, Vector2.ZERO)
	ui.position = safe_top_left
	ui.size = ui_size()
	UiTheme.fit_touch()
	var p := picture_scale()
	pictures_layer.transform = Transform2D(0.0, Vector2(p, p), 0.0, picture_origin())
	pictures.size = BASE
	_fade.size = get_viewport().get_visible_rect().size
	resized.emit()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F11 and not phone:
		Settings.toggle_fullscreen()


func _notification(what: int) -> void:
	# Android reports each back gesture twice, so a second report straight after the first is ignored.
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and phone and Time.get_ticks_msec() - _back_at > 300:
		_back_at = Time.get_ticks_msec()
		back_gesture()


## A phone's back gesture closes the newest window or card, then steps back out of the screen one place at a time, and
## on the title asks whether to quit.
func back_gesture() -> void:
	if _busy or close_top() or Awards.dismiss():
		return
	if current and current.has_method("go_back") and current.go_back():
		return
	match Touch.back_from(current_name):
		"ask_quit":
			if current and current.has_method("ask_quit"):
				current.ask_quit()
		"job_board":
			go("job_board")
		"carry_on":
			if current and current.has_method("carry_on"):
				current.carry_on()
		"title":
			Saves.save()
			go("title")


## Escape, which the pad's B sends too, closes the topmost window, or else steps back out of the screen, even while typing.
func _input(event: InputEvent) -> void:
	if _in_phone_gesture(event):
		get_viewport().set_input_as_handled()
		return
	if not (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE) or _busy:
		return
	if close_top() or (current and current.has_method("go_back") and current.go_back()):
		get_viewport().set_input_as_handled()


## Whether `event` is the first finger's made-up mouse click within a gesture of the phone's own: three fingers at once,
## or a touch Android takes over and cancels. The fingers' touches still reach the screens, which count fingers themselves.
func _in_phone_gesture(event: InputEvent) -> bool:
	if event is InputEventScreenTouch:
		if event.pressed:
			_fingers[event.index] = true
		else:
			_fingers.erase(event.index)
		if (event.pressed and _fingers.size() >= 3) or event.is_canceled():
			_let_go_of_press()
			phone_gesture = true
		if _fingers.is_empty():
			phone_gesture = false
		return false
	if event is InputEventMouseButton and event.is_canceled():
		_let_go_of_press()
		return true
	return phone_gesture and event is InputEventMouse and event.device == InputEvent.DEVICE_ID_EMULATION


## Whatever the first finger pressed lets go without being clicked: a button forgets its press, and the rest feel a
## release far off the screen.
func _let_go_of_press() -> void:
	Touch.cancel_press(get_viewport().gui_get_hovered_control())
	var away := InputEventMouseButton.new()
	away.button_index = MOUSE_BUTTON_LEFT
	away.pressed = false
	away.position = Vector2(-10000, -10000)
	Input.parse_input_event(away)


## Whether a window marked by `Ui.closes_with` is open, leaving out the guide's notes, which lie beside what they point at.
func window_open() -> bool:
	if ui == null:
		return false
	for c in ui.find_children("*", "Control", true, false):
		if c.has_meta("close") and not c is Guide and c.is_visible_in_tree() and not c.is_queued_for_deletion():
			return true
	return false


## Closes the newest window open of those marked by `Ui.closes_with`; false when none is open.
func close_top() -> bool:
	var top: Control = null
	for c in ui.find_children("*", "Control", true, false):
		if c.has_meta("close") and c.is_visible_in_tree() and not c.is_queued_for_deletion():
			if top == null or int(c.get_meta("opened", 0)) >= int(top.get_meta("opened", 0)):
				top = c
	if top == null:
		return false
	Audio.play("click")
	(top.get_meta("close") as Callable).call()
	return true
