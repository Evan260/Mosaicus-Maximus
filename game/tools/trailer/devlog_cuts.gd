extends Node
## The edit of a dev log cut from many shots and graphics, which devlog.gd hands an episode with `cuts` over to.

const DevlogPlan := preload("res://tools/trailer/devlog_plan.gd")
const FPS := 30.0
const SIZE := Vector2(1080, 1920)
const MUSIC := "res://assets/audio/music/solitary_expedition.ogg"
## The short opens on the music already under way, as it is when the short loops back to its start.
const MUSIC_FROM := 27.0
const MUSIC_DB := -18.0
const VOICE_DB := 0.0
const SHOT_DB := -14.0
const POP_DB := -16.0
const TICK_DB := -18.0
## How much further a cut zooms in as it lands, and how fast.
const PUNCH := 0.05
const PUNCH_TIME := 0.15
## A card pops in from this size over this long.
const POP_FROM := 1.35
const POP_TIME := 0.12
## The editor still starts whole across the frame and is pushed in until its scene dock and menus can be read.
const EDITOR_FROM := 0.45
const EDITOR_TO := 0.9
const EDITOR_FOCUS := Vector2(620, 700)
## Where pictures shown on the grain are centred, above the bottom of the frame that YouTube covers.
const MIDDLE := Vector2(540, 900)
## The code frame's top left, its height, and how fast it scrolls once it has been held still for a moment.
const CODE_AT := Vector2(40, 300)
const CODE_HEIGHT := 1180.0
const CODE_SCROLL := 300.0
const CODE_HOLD := 0.35
## The workshop's paintings in screen pixels to theirs: close with its floor clear of YouTube's buttons, then whole.
const ROOM_CLOSE := 12.0
const ROOM_CLOSE_AT := Vector2(211, 76)
const ROOM_FLOOR_Y := 1700.0
const ROOM_WHOLE := 6.0
const ROOM_WHOLE_AT := Vector2(203.5, 76)
## How much of the first piece is painted by hand, pixel by pixel, before PixelLab paints the rest at once.
const BY_HAND := 0.6
## The town map zooms from filling the frame's height to close on the harbour, in screen pixels to the map's.
const MAP_FAR := 7.12
const MAP_NEAR := 10.0
const HARBOUR := Vector2(200, 172)
const COUNTER_TO := 15000
const COUNTER_RED := Color(1.0, 0.16, 0.14)
const TICK_EVERY := 0.09
const FLASH_TIME := 0.35
const SHAKE_TIME := 0.4
const SHAKE_PIXELS := 14.0

const GRAIN_SHADER := """
shader_type canvas_item;
uniform float seed = 0.0;
void fragment() {
	vec2 p = UV * vec2(1.0, 1.78);
	float d = distance(p, vec2(0.5, 0.83));
	vec3 c = vec3(0.075, 0.052, 0.04) + vec3(0.055, 0.032, 0.018) * (1.0 - smoothstep(0.0, 0.85, d));
	c *= mix(0.45, 1.0, smoothstep(1.15, 0.4, d));
	float n = fract(sin(dot(floor(FRAGCOORD.xy / 2.0) + vec2(seed * 17.13, seed * 91.7), vec2(12.9898, 78.233))) * 43758.5453);
	COLOR = vec4(c + (n - 0.5) * 0.07, 1.0);
}
"""
const VIEW_SHADER := """
shader_type canvas_item;
uniform float blur = 0.0;
void fragment() {
	if (blur <= 0.0) {
		COLOR = texture(TEXTURE, UV);
	} else {
		vec2 step = TEXTURE_PIXEL_SIZE * 4.0 * blur;
		vec4 sum = vec4(0.0);
		float weight = 0.0;
		for (int x = -5; x <= 5; x++) {
			for (int y = -5; y <= 5; y++) {
				float k = exp(-float(x * x + y * y) / 14.0);
				sum += texture(TEXTURE, UV + vec2(float(x), float(y)) * step) * k;
				weight += k;
			}
		}
		COLOR = vec4((sum / weight).rgb * mix(1.0, 0.7, blur), 1.0);
	}
}
"""

var _plan: DevlogPlan
var _ep: Dictionary
var _shots_dir := ""
var _work := ""
var _music_on := true
var _frame := 0
var _takes: Array[AudioStreamPlayer] = []
var _shot_sound := {}
var _sound_shot := ""
var _cuts: Array = []
var _cards: Array = []
var _layers := {}
var _counts: Array = []
var _rng := RandomNumberGenerator.new()

var _stage: SubViewport
var _grain: ColorRect
var _shot: TextureRect
var _shot_texture: ImageTexture
var _editor: TextureRect
var _code: Control
var _code_bar: TextureRect
var _code_body: TextureRect
var _room: Control
var _pieces: Array[TextureRect] = []
var _sketch: TextureRect
var _sketch_image: Image
var _sketch_order: Array[Vector2i] = []
var _sketch_drawn := 0
var _map: TextureRect
var _view: TextureRect
var _overlay: Control
var _counter_label: TextureRect
var _counter: TextureRect
var _count_textures := {}
var _flash: ColorRect
var _played := {}


func _init(plan: DevlogPlan, shots_dir: String, work: String, music_on: bool) -> void:
	_plan = plan
	_ep = plan.ep
	_shots_dir = shots_dir
	_work = work
	_music_on = music_on


func _ready() -> void:
	_rng.seed = 11
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(_work.path_join("cards/cards.json")))
	_layers = manifest.layers
	_counts = manifest.counts
	_build_stage(manifest.pieces)
	_build_overlay()
	_cuts = _plan.cuts
	for i in _plan.words.size():
		var p := AudioStreamPlayer.new()
		p.stream = AudioStreamWAV.load_from_file(_work.path_join("take_%d.wav" % i))
		p.volume_db = VOICE_DB
		add_child(p)
		_takes.append(p)
	for seg in _plan.segments:
		var wav := _shots_dir.path_join(String(seg["shot"])).path_join("f.wav")
		if FileAccess.file_exists(wav):
			var p := AudioStreamPlayer.new()
			p.stream = AudioStreamWAV.load_from_file(wav)
			p.volume_db = SHOT_DB
			add_child(p)
			_shot_sound[seg["shot"]] = p
	if _music_on:
		var music := AudioStreamPlayer.new()
		music.stream = load(MUSIC)
		music.volume_db = MUSIC_DB
		add_child(music)
		music.play(MUSIC_FROM)


static func _picture(path: String, mipmaps := false) -> ImageTexture:
	var img := Image.load_from_file(path)
	if mipmaps:
		img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _rect(parent: Node, texture: Texture2D, smooth := true) -> TextureRect:
	var r := TextureRect.new()
	r.texture = texture
	r.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if smooth else CanvasItem.TEXTURE_FILTER_NEAREST
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(r)
	return r


# Building --------------------------------------------------------------------

## The picture is drawn into its own view, so each cut's punch-in zooms the whole of it, smoothly, under the cards.
func _build_stage(pieces: Array) -> void:
	_stage = SubViewport.new()
	_stage.size = Vector2i(SIZE)
	_stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_stage)
	_grain = ColorRect.new()
	_grain.size = SIZE
	var grain := ShaderMaterial.new()
	grain.shader = Shader.new()
	grain.shader.code = GRAIN_SHADER
	_grain.material = grain
	_stage.add_child(_grain)
	_shot_texture = ImageTexture.create_from_image(Image.create(int(SIZE.x), int(SIZE.y), false, Image.FORMAT_RGB8))
	_shot = _rect(_stage, _shot_texture, false)
	_shot.size = SIZE
	_editor = _rect(_stage, _picture(_work.path_join("editor.png"), true))
	_code = Control.new()
	_code.position = CODE_AT
	_stage.add_child(_code)
	_code_bar = _rect(_code, null)
	var clip := Control.new()
	clip.clip_contents = true
	clip.position = Vector2(0, 64)
	clip.size = Vector2(1000, CODE_HEIGHT - 64)
	_code.add_child(clip)
	_code_body = _rect(clip, null)
	_build_room(pieces)
	_map = _rect(_stage, load("res://assets/art/town/map.png"), false)
	_view = _rect(self, _stage.get_texture())
	_view.size = SIZE
	_view.pivot_offset = SIZE / 2.0
	var view := ShaderMaterial.new()
	view.shader = Shader.new()
	view.shader.code = VIEW_SHADER
	_view.material = view


## The empty workshop with each piece of furniture over it, and the first piece again, to be painted pixel by pixel.
func _build_room(pieces: Array) -> void:
	_room = Control.new()
	_stage.add_child(_room)
	_rect(_room, _picture(_work.path_join("cards/step_0.png")), false)
	for k in pieces.size():
		var r := _rect(_room, _picture(_work.path_join("cards/piece_%d.png" % (k + 1))), false)
		r.position = Vector2(pieces[k][0], pieces[k][1])
		r.pivot_offset = r.texture.get_size() / 2.0
		_pieces.append(r)
	var first := Image.load_from_file(_work.path_join("cards/piece_1.png"))
	first.convert(Image.FORMAT_RGBA8)
	_sketch_image = Image.create(first.get_width(), first.get_height(), false, Image.FORMAT_RGBA8)
	for y in first.get_height():
		for x in first.get_width():
			if first.get_pixel(x, y).a > 0.0:
				_sketch_order.append(Vector2i(x, y))
	_sketch = _rect(_room, ImageTexture.create_from_image(_sketch_image), false)
	_sketch.position = _pieces[0].position
	_sketch.set_meta("source", first)


func _build_overlay() -> void:
	_overlay = Control.new()
	_overlay.size = SIZE
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_overlay)
	for c in _ep["cards"]:
		var r := _layer(String(c["layer"]))
		var until := String(c["until"])
		_cards.append({"node": r, "at": _plan.cue(String(c["at"])) + float(c.get("after", 0.0)),
			"until": _plan.total + 1.0 if until == "end" else _plan.cue(until), "popped": false})
	_counter_label = _layer("counter_label")
	_counter = _rect(_overlay, null)
	for value in _counts:
		_count_textures[int(value)] = _picture(_work.path_join("cards/count_%d.png" % int(value)))
	_flash = ColorRect.new()
	_flash.size = SIZE
	_flash.color = Color(1, 1, 1, 0)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_flash)


func _layer(name: String) -> TextureRect:
	var r := _rect(_overlay, _picture(_work.path_join("cards/%s.png" % name)))
	var at: Array = _layers[name]
	r.position = Vector2(at[0], at[1])
	r.pivot_offset = r.texture.get_size() / 2.0
	r.visible = false
	return r


# Each frame ------------------------------------------------------------------

func _process(_delta: float) -> void:
	var t := float(_frame) / FPS
	if t >= _plan.total:
		get_tree().quit()
		return
	for i in _takes.size():
		var at := _plan.take_start[i]
		if t >= at and t - 1.0 / FPS < at:
			_takes[i].play()
	var i := 0
	while i + 1 < _cuts.size() and t >= float(_cuts[i + 1]["at"]):
		i += 1
	_draw_cut(_cuts[i], t)
	_draw_cards(t)
	_draw_counter(t)
	_draw_sting(t)
	for s in _ep.get("sounds", []):
		if t >= _plan.cue(String(s["at"])) and _once("sound:%s:%s" % [s["at"], s["name"]]):
			_effect(String(s["name"]), float(s["db"]), float(s.get("pitch", 1.0)))
	(_grain.material as ShaderMaterial).set_shader_parameter("seed", float(_frame % 97))
	_frame += 1


func _once(key: String) -> bool:
	if _played.has(key):
		return false
	_played[key] = true
	return true


static func _ease(u: float) -> float:
	u = clampf(u, 0.0, 1.0)
	return 1.0 - pow(1.0 - u, 3.0)


func _draw_cut(entry: Dictionary, t: float) -> void:
	var cut: Dictionary = entry["cut"]
	var start := float(entry["at"])
	var end := float(entry["end"])
	var kind := String(cut["kind"])
	_shot.visible = kind == "shot"
	_editor.visible = kind == "editor"
	_code.visible = kind == "code"
	_room.visible = kind in ["room", "steps"]
	_map.visible = kind == "map"
	var zoom := 1.0 + PUNCH * _ease((t - start) / PUNCH_TIME)
	for p in cut.get("punches", []):
		zoom += PUNCH * _ease((t - _plan.cue(String(p))) / PUNCH_TIME)
	_view.scale = Vector2.ONE * zoom
	(_view.material as ShaderMaterial).set_shader_parameter("blur", float(cut.get("blur", 0.0)))
	var shot := String(cut.get("shot", ""))
	if shot != _sound_shot:
		for s in _shot_sound:
			_shot_sound[s].stop()
		if _shot_sound.has(shot):
			_shot_sound[shot].play(_plan.shot_time(shot, t))
		_sound_shot = shot
	match kind:
		"shot":
			_draw_shot(shot, t)
		"editor":
			var u := _ease((t - start) / (end - start))
			var scale := lerpf(EDITOR_FROM, EDITOR_TO, u)
			var focus := (_editor.texture.get_size() / 2.0).lerp(EDITOR_FOCUS, u)
			_editor.scale = Vector2.ONE * scale
			_editor.position = (MIDDLE - focus * scale).round()
		"code":
			var name := String(cut["code"])
			if _code_bar.texture == null or _code_bar.texture.resource_name != name:
				_code_bar.texture = _picture(_work.path_join("cards/%s_bar.png" % name))
				_code_bar.texture.resource_name = name
				_code_body.texture = _picture(_work.path_join("cards/%s.png" % name))
			var room := _code_body.texture.get_height() - (CODE_HEIGHT - 64.0)
			_code_body.position.y = -roundf(clampf((t - start - CODE_HOLD) * CODE_SCROLL, 0.0, maxf(room, 0.0)))
		"room":
			# Close on the bare wall, the room's floor set just above the bottom of the frame that YouTube covers.
			_room.scale = Vector2.ONE * ROOM_CLOSE
			_room.position = Vector2(SIZE.x / 2.0 - ROOM_CLOSE_AT.x * ROOM_CLOSE, ROOM_FLOOR_Y - 152.0 * ROOM_CLOSE).round()
			for r in _pieces:
				r.visible = false
			_sketch.visible = false
		"steps":
			_draw_steps(cut, t)
		"map":
			var zoom_at: Array = cut["zoom"]
			var u := clampf((t - _plan.cue(String(zoom_at[0]))) / (_plan.cue(String(zoom_at[1])) - _plan.cue(String(zoom_at[0]))), 0.0, 1.0)
			u = u * u * (3.0 - 2.0 * u)
			var size := _map.texture.get_size()
			# An even zoom: each frame moves the same share closer, rather than the same number of pixels.
			var scale := MAP_FAR * pow(MAP_NEAR / MAP_FAR, u)
			var focus := (size / 2.0).lerp(HARBOUR, u)
			_map.scale = Vector2.ONE * scale
			_map.position = (SIZE / 2.0 - focus * scale).round()


func _draw_shot(shot: String, t: float) -> void:
	var dir := _shots_dir.path_join(shot)
	var index := int(round(_plan.shot_time(shot, t) * FPS))
	# A shot shorter than the edit holds on its last frame.
	while index > 0 and not FileAccess.file_exists(dir.path_join("f%08d.png" % index)):
		index -= 1
	var img := Image.load_from_file(dir.path_join("f%08d.png" % index))
	if img:
		img.convert(Image.FORMAT_RGB8)
		_shot_texture.update(img)


## The whole workshop on the grain: the first piece painted slowly by hand, then PixelLab's pieces popping in one by one.
func _draw_steps(cut: Dictionary, t: float) -> void:
	_room.scale = Vector2.ONE * ROOM_WHOLE
	_room.position = (MIDDLE - ROOM_WHOLE_AT * ROOM_WHOLE).round()
	var draw: Array = cut["draw"]
	var pops: Array = cut["pops"]
	var from := _plan.cue(String(draw[0]))
	var drawn := int(_sketch_order.size() * BY_HAND * clampf((t - from) / (_plan.cue(String(draw[1])) - from), 0.0, 1.0))
	if drawn > _sketch_drawn:
		var source: Image = _sketch.get_meta("source")
		for k in range(_sketch_drawn, drawn):
			_sketch_image.set_pixelv(_sketch_order[k], source.get_pixelv(_sketch_order[k]))
		_sketch_drawn = drawn
		(_sketch.texture as ImageTexture).update(_sketch_image)
	var first := _plan.cue(String(pops[0]))
	var last := _plan.cue(String(pops[1]))
	_sketch.visible = t < first
	for k in _pieces.size():
		var r := _pieces[k]
		var at := lerpf(first, last, float(k) / (_pieces.size() - 1))
		r.visible = t >= at
		if r.visible:
			r.scale = Vector2.ONE * lerpf(POP_FROM, 1.0, _ease((t - at) / POP_TIME))
			if _once("piece:%d" % k):
				_effect("ui/click_%d" % (1 + k % 3), POP_DB)


func _draw_cards(t: float) -> void:
	for k in _cards.size():
		var c: Dictionary = _cards[k]
		var r: TextureRect = c["node"]
		r.visible = t >= float(c["at"]) and t < float(c["until"])
		if not r.visible:
			continue
		var local := t - float(c["at"])
		r.scale = Vector2.ONE * lerpf(POP_FROM, 1.0, _ease(local / POP_TIME))
		r.modulate.a = clampf(local / 0.05, 0.0, 1.0)
		if not c["popped"]:
			c["popped"] = true
			_effect("ui/click_%d" % (1 + k % 3), POP_DB)


## The stones counted up as the narrator asks for them, ticking like the time bomb, red from the moment he names how many.
func _draw_counter(t: float) -> void:
	var c: Dictionary = _ep.get("counter", {})
	if c.is_empty():
		return
	var at := _plan.cue(String(c["at"]))
	var shown := t >= at and t < _plan.cue(String(c["until"]))
	_counter_label.visible = shown
	_counter.visible = shown
	if not shown:
		return
	var from := _plan.cue(String(c["from"]))
	var u := clampf((t - from) / (_plan.cue(String(c["to"])) - from), 0.0, 1.0)
	var value := int(COUNTER_TO * u * u * (3.0 - 2.0 * u))
	var pick := 0
	for v in _counts:
		if int(v) <= value:
			pick = int(v)
	_counter.texture = _count_textures[pick]
	var spot: Array = _layers["count_%d" % pick]
	var red := clampf((t - _plan.cue(String(c["red"]))) / 0.3, 0.0, 1.0)
	_counter.modulate = Color.WHITE.lerp(COUNTER_RED, red)
	var jitter := Vector2(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1)) * 4.0 * red
	_counter.position = Vector2(spot[0], spot[1]) + jitter.round()
	var pop := _ease((t - at) / POP_TIME)
	_counter_label.pivot_offset = _counter_label.texture.get_size() / 2.0
	_counter_label.scale = Vector2.ONE * lerpf(POP_FROM, 1.0, pop)
	_counter.pivot_offset = _counter.texture.get_size() / 2.0
	_counter.scale = Vector2.ONE * lerpf(POP_FROM, 1.0, pop)
	if u > 0.0 and u < 1.0 and _once("tick:%d" % int((t - from) / TICK_EVERY)):
		_effect("ui/click_2", TICK_DB, 1.0 + 0.6 * u)


## The white flash and shake of the sting.
func _draw_sting(t: float) -> void:
	if not _ep.has("flash"):
		return
	var since := t - _plan.cue(String(_ep["flash"]))
	_flash.color.a = 0.55 * (1.0 - clampf(since / FLASH_TIME, 0.0, 1.0)) if since >= 0.0 else 0.0
	var shake := 1.0 - clampf(since / SHAKE_TIME, 0.0, 1.0) if since >= 0.0 else 0.0
	_view.position = (Vector2(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1)) * SHAKE_PIXELS * shake).round()


## Plays one of the game's sounds, named by its folder in assets/audio and its file.
func _effect(name: String, db: float, pitch := 1.0) -> void:
	var path := "res://assets/audio/%s.ogg" % name
	if not ResourceLoader.exists(path):
		path = "res://assets/audio/%s.wav" % name
	var p := AudioStreamPlayer.new()
	p.stream = load(path)
	p.volume_db = db
	p.pitch_scale = pitch
	add_child(p)
	p.play()
	p.finished.connect(p.queue_free)
