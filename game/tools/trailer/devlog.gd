extends Node
## A narrated dev log short: shots cut on the narrator's words, captions lit word by word, pop-up pictures and the end card.

const DevlogPlan := preload("res://tools/trailer/devlog_plan.gd")

const FPS := 30.0
const SIZE := Vector2(1080, 1920)
## Screen pixels to each pixel of the captions, pictures and end card, which are drawn small and scaled up like the game.
const PIXEL := 3
const CREAM := Color(0.99, 0.95, 0.86)
const INK := Color(0.29, 0.18, 0.14)
const GOLD := Color(1.0, 0.8, 0.35)
const STRIKE := Color(0.8, 0.16, 0.14)
const MUSIC := "res://assets/audio/music/solitary_expedition.ogg"
const VOICE_DB := 0.0
const MUSIC_DB := -17.0
## The shots keep the game's own volume, so their tile clicks are lowered, and lowered further while the narrator talks.
const SOUND_DB := -6.0
const DUCK_DB := -6.0
const POP_DB := -8.0
## How far the picture darkens behind the end card's logo.
const END_DIM := 0.5
## The middle of the pop-up pictures, and where the end card's logo and scroll sit, in overlay pixels.
const POP_Y := 168.0
const LOGO_Y := 118.0
const SCROLL_Y := 226.0
## The address sits on the end card as well, since most viewers never open the description.
const WEB_LINES := ["Free to try at", "slowsundaygames.com"]
## The thin brown rule inside the scroll's edge, which the address's plate repeats.
const RULE := Color8(170, 120, 76)

var _plan: DevlogPlan
var _ep: Dictionary
var _shots_dir := ""
var _music_on := true
var _frame := 0
var _takes: Array[AudioStreamPlayer] = []
var _chunks: Array = []
var _segments: Array = []
var _pops: Array = []
var _current := -1
## How far the shots' sound is lowered under the narrator, eased in and out.
var _duck := 0.0
## The episode's sounds still to play, each with when it falls.
var _due: Array = []
## Each shot's count of laid stones at each of its frames, for the pictures that count them.
var _counts := {}

var _picture: TextureRect
var _texture: ImageTexture
var _overlay: SubViewport
var _shade: ColorRect
var _title: Label
var _caption: RichTextLabel
var _title_back: Control
var _caption_back: Control
var _logo: TextureRect
var _scroll: TextureRect
var _line: Label
var _web: Control
var _music: AudioStreamPlayer
var _sound: AudioStreamPlayer


func _ready() -> void:
	Saves.enabled = false
	Audio.music_on = false
	RenderingServer.set_default_clear_color(Color.BLACK)
	for bus in ["Music", "Effects"]:
		AudioServer.set_bus_mute(AudioServer.get_bus_index(bus), true)
	var voice_dir := ""
	var episode := "day_1"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			_shots_dir = arg.trim_prefix("--shots=")
		elif arg.begins_with("--voice="):
			voice_dir = arg.trim_prefix("--voice=")
		elif arg.begins_with("--episode="):
			episode = arg.trim_prefix("--episode=")
		elif arg == "--no-music":
			_music_on = false
	_plan = DevlogPlan.new(episode, voice_dir)
	_ep = _plan.ep
	if _ep.has("cuts"):
		_write_cover(voice_dir)
		add_child(load("res://tools/trailer/devlog_cuts.gd").new(_plan, _shots_dir, voice_dir, _music_on))
		set_process(false)
		return
	for i in _plan.words.size():
		var p := AudioStreamPlayer.new()
		p.stream = AudioStreamWAV.load_from_file(voice_dir.path_join("take_%d.wav" % i))
		p.volume_db = VOICE_DB
		add_child(p)
		_takes.append(p)
	_build()
	_lay_out()
	_music = AudioStreamPlayer.new()
	_music.stream = load(MUSIC)
	_music.volume_db = MUSIC_DB
	add_child(_music)
	if _music_on:
		_music.play()
	_sound = AudioStreamPlayer.new()
	add_child(_sound)
	_write_cover(voice_dir)


## The thumbnail is taken where the episode marks it, so make_devlog.py is told when that is.
func _write_cover(voice_dir: String) -> void:
	var cover := FileAccess.open(voice_dir.path_join("cover.txt"), FileAccess.WRITE)
	cover.store_string(str(_plan.cue(String(_ep["cover"])) + float(_ep.get("cover_after", 0.0))))


## Turns the cues into times and the words into caption lines of a few words each.
func _lay_out() -> void:
	_segments = _plan.segments
	for pop in _ep["pops"]:
		var p: Dictionary = pop.duplicate()
		p["time"] = _plan.cue(String(pop["at"]))
		p["end"] = _plan.cue(String(pop["until"]))
		p["node"] = _pop_node(p)
		p["played"] = false
		_pops.append(p)
	for sound in _ep.get("sounds", []):
		_due.append({"time": _plan.cue(String(sound["at"])) + float(sound.get("after", 0.0)), "sound": sound["sound"],
			"db": float(sound.get("db", 0.0)), "pitch": float(sound.get("pitch", 1.0))})
	var spell: Dictionary = _ep.get("spell", {})
	for take in _plan.words.size():
		var chunk: Array = []
		for w in _plan.words[take]:
			var text := String(w["text"])
			var said := DevlogPlan.bare(text).to_lower()
			if spell.has(said):
				text = String(spell[said]) + text.substr(DevlogPlan.bare(text).length())
			chunk.append({"text": text, "start": _plan.take_start[take] + float(w["start"]),
				"end": _plan.take_start[take] + float(w["end"])})
			var length := 0
			for c in chunk:
				length += String(c["text"]).length() + 1
			if text.ends_with(".") or text.ends_with(",") or text.ends_with("...") or chunk.size() == 3 or length >= 14:
				_chunks.append(chunk)
				chunk = []
		if not chunk.is_empty():
			_chunks.append(chunk)
	# A line stays up until the next begins, through the narrator's pauses.
	for k in _chunks.size():
		var until := float(_chunks[k][-1]["end"]) + 0.5
		if k + 1 < _chunks.size():
			until = float(_chunks[k + 1][0]["start"])
		_chunks[k] = {"words": _chunks[k], "start": float(_chunks[k][0]["start"]), "end": until}


# Building --------------------------------------------------------------------

func _build() -> void:
	_texture = ImageTexture.create_from_image(Image.create(int(SIZE.x), int(SIZE.y), false, Image.FORMAT_RGB8))
	_picture = TextureRect.new()
	_picture.texture = _texture
	_picture.size = SIZE
	_picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_picture)
	var area := SIZE / PIXEL
	_overlay = SubViewport.new()
	_overlay.size = Vector2i(area)
	_overlay.transparent_bg = true
	_overlay.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	add_child(_overlay)
	var shown := TextureRect.new()
	shown.texture = _overlay.get_texture()
	shown.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	shown.size = SIZE
	shown.stretch_mode = TextureRect.STRETCH_SCALE
	add_child(shown)
	_shade = ColorRect.new()
	_shade.color = Color(0.07, 0.05, 0.04, 0.0)
	_shade.size = area
	_overlay.add_child(_shade)
	# An ad's shots fill the frame with pale stones, so its title and captions sit on ink plates to stay readable.
	if _ep.get("plates", false):
		_title_back = _back()
		_caption_back = _back()
	_title = _label(String(_ep["title"]) if _ep.has("title") else "DAY %d" % int(_ep["day"]), 32, Vector2(0, 74), area.x)
	_caption = RichTextLabel.new()
	_caption.bbcode_enabled = true
	_caption.fit_content = true
	_caption.scroll_active = false
	_caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_caption.add_theme_font_override("normal_font", UiTheme.title_font())
	_caption.add_theme_font_size_override("normal_font_size", 24)
	_caption.add_theme_color_override("default_color", CREAM)
	_caption.add_theme_color_override("font_outline_color", INK)
	_caption.add_theme_constant_override("outline_size", 4)
	_caption.add_theme_constant_override("line_separation", -4)
	_caption.position = Vector2(14, 236)
	_caption.size = Vector2(area.x - 28, 80)
	_overlay.add_child(_caption)
	if _title_back:
		_title_back.size = Vector2(_width(_title.text, 32) + 28.0, 48.0)
		_title_back.position = Vector2(roundf((area.x - _title_back.size.x) / 2.0), 70.0)
	_logo = TextureRect.new()
	_logo.texture = load("res://tools/trailer/logo.png")
	_logo.position = Vector2(roundf((area.x - _logo.texture.get_width()) / 2.0), LOGO_Y)
	_overlay.add_child(_logo)
	_scroll = TextureRect.new()
	_scroll.texture = load("res://tools/trailer/scroll.png")
	_scroll.position = Vector2(roundf((area.x - _scroll.texture.get_width()) / 2.0), SCROLL_Y)
	_overlay.add_child(_scroll)
	_line = _label(String(_ep.get("follow", "")), 20, _scroll.position + Vector2(0, -1), _scroll.texture.get_width(), 54)
	_line.add_theme_font_override("font", UiTheme.body_font())
	_line.add_theme_color_override("font_color", INK)
	_line.add_theme_constant_override("outline_size", 0)
	# An ad has no next day to follow, so its end card is the logo and the address alone.
	_web = _plate(_ep.get("web", WEB_LINES), SCROLL_Y + _scroll.texture.get_height() + 4.0 if _ep.has("follow") else SCROLL_Y)


## Cream letters outlined in ink, in the game's blocky heading font.
func _label(text: String, size: int, at: Vector2, width: float, height := 0.0, parent: Node = null) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", UiTheme.title_font())
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", CREAM)
	l.add_theme_color_override("font_outline_color", INK)
	l.add_theme_constant_override("outline_size", 4)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.position = at
	l.size = Vector2(width, height if height > 0.0 else size + 8)
	(parent if parent else _overlay).add_child(l)
	return l


## Cream lines on an ink plate edged like the scroll, centred across the frame below a given height.
func _plate(lines: Array, top: float) -> Control:
	# The lines are as big as the follow line, the smallest size the body font stays crisp at that still reads on a phone.
	var size := 20
	var width := 0.0
	for text in lines:
		width = maxf(width, UiTheme.body_font().get_string_size(String(text), HORIZONTAL_ALIGNMENT_LEFT, -1, size).x)
	var plate := Control.new()
	plate.size = Vector2(width + 24.0, 18.0 + lines.size() * 26.0)
	plate.position = Vector2(roundf((SIZE.x / PIXEL - plate.size.x) / 2.0), top)
	plate.draw.connect(func() -> void:
		var edge := Rect2(Vector2.ZERO, plate.size)
		plate.draw_rect(Rect2(Vector2(0, plate.size.y), Vector2(plate.size.x, 1)), Color8(40, 24, 18, 90))
		plate.draw_rect(Rect2(Vector2(0, plate.size.y + 1), Vector2(plate.size.x, 1)), Color8(40, 24, 18, 40))
		plate.draw_rect(edge, INK.darkened(0.2))
		plate.draw_rect(edge.grow(-1), INK)
		plate.draw_rect(edge.grow(-4), RULE)
		plate.draw_rect(edge.grow(-5), INK))
	_overlay.add_child(plate)
	for i in lines.size():
		var l := _label(String(lines[i]), size, Vector2(0, 7.0 + i * 26.0), plate.size.x, 28, plate)
		l.add_theme_font_override("font", UiTheme.body_font())
		l.add_theme_constant_override("outline_size", 0)
	return plate


## An ink plate with a thin copper rule, put behind words that cross a busy picture.
func _back() -> Control:
	var back := Control.new()
	back.visible = false
	back.draw.connect(func() -> void:
		var edge := Rect2(Vector2.ZERO, back.size)
		back.draw_rect(edge, INK.darkened(0.2))
		back.draw_rect(edge.grow(-1), INK)
		back.draw_rect(edge.grow(-4), RULE)
		back.draw_rect(edge.grow(-5), INK))
	_overlay.add_child(back)
	return back


## Ink letters with no outline, for words printed on a card.
func _ink(l: Label) -> Label:
	l.add_theme_color_override("font_color", INK)
	l.add_theme_constant_override("outline_size", 0)
	return l


func _width(text: String, size: int) -> float:
	return UiTheme.title_font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x


static func _commas(n: int) -> String:
	var s := str(n)
	var out := ""
	while s.length() > 3:
		out = "," + s.right(3) + out
		s = s.left(s.length() - 3)
	return s + out


## The picture each pop shows, built hidden in the middle of the space between the title and the captions.
func _pop_node(p: Dictionary) -> Control:
	var area := SIZE / PIXEL
	var node := Control.new()
	match String(p["kind"]):
		"portrait":
			# The client's own portrait from the game, framed in ink like their card, with their name beneath.
			node.size = Vector2(180, 92)
			var frame := Rect2(Vector2(56, 0), Vector2(68, 68))
			node.draw.connect(func() -> void:
				node.draw_rect(frame, INK)
				node.draw_rect(frame.grow(-1), CREAM))
			var face := TextureRect.new()
			face.texture = load("res://assets/art/portraits/%s.png" % p["face"])
			face.position = Vector2(58, 2)
			node.add_child(face)
			_label(String(p["label"]), 16, Vector2(0, 72), 180, 0, node)
		"icon":
			var tex := TextureRect.new()
			tex.texture = load("res://assets/ui/icons/%s.png" % p["icon"])
			tex.scale = Vector2(4, 4)
			var width := maxf(_width(String(p["label"]), 16), _width(String(p.get("sub", "")), 16)) + 16.0
			node.size = Vector2(maxf(width, 72), 88 + (22 if p.has("sub") else 0))
			tex.position = Vector2(roundf(node.size.x / 2.0 - 32), 0)
			node.add_child(tex)
			_label(String(p["label"]), 16, Vector2(0, 66), node.size.x, 0, node)
			if p.has("sub"):
				_label(String(p["sub"]), 16, Vector2(0, 88), node.size.x, 0, node)
		"card":
			# A museum label: the name large, then a line or two on what and where it is.
			var lines: Array = p["lines"]
			var title_size := 24 if _width(String(p["title"]), 24) <= 320.0 else 16
			var width := _width(String(p["title"]), title_size)
			for l in lines:
				width = maxf(width, _width(String(l), 16))
			node.size = Vector2(minf(width + 24.0, 352.0), 14.0 + title_size + 6.0 + lines.size() * 20.0 + 8.0)
			node.draw.connect(func() -> void:
				node.draw_rect(Rect2(Vector2.ZERO, node.size), INK)
				node.draw_rect(Rect2(Vector2(2, 2), node.size - Vector2(4, 4)), CREAM)
				node.draw_rect(Rect2(Vector2(5, 5), node.size - Vector2(10, 10)), INK, false, 1.0))
			_ink(_label(String(p["title"]), title_size, Vector2(0, 9), node.size.x, 0, node))
			for i in lines.size():
				_ink(_label(String(lines[i]), 16, Vector2(0, 14 + title_size + 4 + i * 20), node.size.x, 0, node))
		"coins":
			node.size = Vector2(160, 88)
			var tex := TextureRect.new()
			tex.texture = load("res://assets/ui/icons/coin.png")
			tex.scale = Vector2(4, 4)
			tex.position = Vector2(48, 0)
			node.add_child(tex)
			_label("PROFIT", 24, Vector2(0, 64), 160, 0, node).add_theme_color_override("font_color", GOLD)
		"count", "tally":
			node.size = Vector2(300, 72)
			_label("", 32, Vector2(0, 0), 300, 0, node).name = "Value"
			_label(String(p["label"]), 16, Vector2(0, 46), 300, 0, node).name = "Unit"
		"worm":
			node.size = Vector2(340, 90)
			var x := (340.0 - _width("WORM WORK", 40)) / 2.0
			for c in "WORM WORK":
				if c != " ":
					var l := _label(c, 40, Vector2(x, 0), _width(c, 40) + 8.0, 0, node)
					l.name = "W%d" % node.get_child_count()
					l.set_meta("home", l.position)
				x += _width(c, 40)
			_label("VERMICULUS = LITTLE WORM", 16, Vector2(0, 62), 340, 0, node)
		"rename":
			# The game's own name for the fine tiles, struck out, with the Romans' underneath.
			node.size = Vector2(260, 92)
			var old := _ink(_label(String(p["old"]), 24, Vector2(0, 10), 260, 0, node))
			var strike := _width(String(p["old"]), 24) + 12.0
			node.draw.connect(func() -> void:
				node.draw_rect(Rect2(Vector2.ZERO, node.size), INK)
				node.draw_rect(Rect2(Vector2(2, 2), node.size - Vector2(4, 4)), CREAM)
				var y := old.position.y + old.size.y / 2.0 - 1.0
				var s := float(node.get_meta("strike", 0.0))
				node.draw_rect(Rect2(Vector2((260.0 - strike) / 2.0, y), Vector2(strike * s, 3)), STRIKE))
			var renamed := _label(String(p["new"]), 24, Vector2(0, 50), 260, 0, node)
			renamed.add_theme_color_override("font_color", GOLD)
			renamed.name = "New"
		"canal":
			node.size = Vector2(340, 100)
			node.draw.connect(_draw_canal.bind(node))
			_label("POMPEII, A ROMAN TOWN", 16, Vector2(0, 0), 340, 0, node)
			_label("BURIED BY A VOLCANO", 16, Vector2(0, 17), 340, 0, node)
			var canal := _label("CANAL, 1592-1600", 16, Vector2(0, 76), 340, 0, node)
			canal.add_theme_color_override("font_color", Color(0.62, 0.84, 1.0))
		"arrow":
			# A label with an arrow beneath it, pointing down at one thing in the shot.
			var reach := float(p.get("reach", 60.0))
			node.size = Vector2(maxf(_width(String(p["label"]), 24) + 16.0, 60.0), 36.0 + reach)
			_label(String(p["label"]), 24, Vector2(0, 0), node.size.x, 0, node)
			node.draw.connect(_draw_arrow.bind(node, reach))
	node.pivot_offset = node.size / 2.0
	node.position = (Vector2(area.x / 2.0, float(p.get("y", POP_Y))) - node.size / 2.0).round()
	node.visible = false
	_overlay.add_child(node)
	return node


## A slice through the ground under Pompeii: the 1590s fields on top, the town buried in ash, and the canal through it.
func _draw_canal(node: Control) -> void:
	var top := 46.0
	var earth := Rect2(Vector2(10, top), Vector2(320, 28))
	node.draw_rect(earth.grow(2), INK)
	node.draw_rect(earth, Color(0.55, 0.43, 0.32))
	node.draw_rect(Rect2(earth.position, Vector2(earth.size.x, 3)), Color(0.42, 0.6, 0.3))
	# The buried houses, walls and roofs in the pale stone of the town.
	for i in 6:
		var x := 22.0 + i * 52.0
		var house := Rect2(Vector2(x, top + 9), Vector2(34, 16))
		node.draw_rect(house, Color(0.86, 0.78, 0.62))
		node.draw_rect(Rect2(Vector2(x - 2, top + 6), Vector2(38, 4)), Color(0.72, 0.36, 0.26))
		node.draw_rect(Rect2(Vector2(x + 13, top + 17), Vector2(8, 8)), Color(0.4, 0.3, 0.24))
	var flow := float(node.get_meta("flow", 0.0))
	var canal := Rect2(Vector2(10, top + 20), Vector2(320, 6))
	node.draw_rect(canal, Color(0.28, 0.5, 0.78))
	for k in 12:
		var x := fposmod(k * 30.0 + flow * 40.0, 320.0)
		node.draw_rect(Rect2(Vector2(10 + x, top + 22), Vector2(8, 2)), Color(0.62, 0.84, 1.0))


## A cream arrow outlined in ink, from under an arrow pop's label down to the bottom of the pop.
func _draw_arrow(node: Control, reach: float) -> void:
	var x := roundf(node.size.x / 2.0)
	var top := 38.0
	var tip := top + reach - 2.0
	if _ep.get("plates", false):
		var edge := Rect2(Vector2(-6, -3), Vector2(node.size.x + 12.0, 38.0))
		node.draw_rect(edge, INK.darkened(0.2))
		node.draw_rect(edge.grow(-1), INK)
		node.draw_rect(edge.grow(-4), RULE)
		node.draw_rect(edge.grow(-5), INK)
	for outline in [true, false]:
		var c := INK if outline else CREAM
		var grow := 2.0 if outline else 0.0
		node.draw_rect(Rect2(x - 3.0 - grow, top - grow, 6.0 + grow * 2.0, reach - 14.0 + grow), c)
		node.draw_colored_polygon(PackedVector2Array([Vector2(x - 12.0 - grow * 1.5, tip - 16.0 - grow), Vector2(x + 12.0 + grow * 1.5, tip - 16.0 - grow), Vector2(x, tip + grow)]), c)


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
	var k := _segments.size() - 1
	while k > 0 and float(_segments[k]["time"]) > t + 0.0001:
		k -= 1
	var seg: Dictionary = _segments[k]
	if k != _current:
		_current = k
		_start_segment(seg, t)
	var local := t - float(seg["time"])
	_draw_shot(seg, local)
	_draw_overlay(t)
	_play_due(t)
	_mix(t)
	_frame += 1


func _start_segment(seg: Dictionary, t: float) -> void:
	_sound.stop()
	var wav := _shots_dir.path_join(String(seg["shot"])).path_join("f.wav")
	if FileAccess.file_exists(wav):
		_sound.stream = AudioStreamWAV.load_from_file(wav)
		_sound.play(float(seg["from"]) + t - float(seg["time"]))


## The frame of a segment's shot shown at a moment of it.
func _shot_frame(seg: Dictionary, local: float) -> int:
	return int(round((float(seg["from"]) + local) * FPS))


func _draw_shot(seg: Dictionary, local: float) -> void:
	var dir := _shots_dir.path_join(String(seg["shot"]))
	var index := _shot_frame(seg, local)
	# A shot shorter than its part of the edit holds on its last frame.
	while index > 0 and not FileAccess.file_exists(dir.path_join("f%08d.png" % index)):
		index -= 1
	var img := Image.load_from_file(dir.path_join("f%08d.png" % index))
	if img:
		img.convert(Image.FORMAT_RGB8)
		_texture.update(img)
	var t := float(_frame) / FPS
	var dim: Array = _ep.get("dim", [])
	var dark := not dim.is_empty() and t >= _plan.cue(String(dim[0])) and t < _plan.cue(String(dim[1]))
	_picture.modulate = Color(0.4, 0.4, 0.44) if dark else Color.WHITE


func _draw_overlay(t: float) -> void:
	var end_at := _plan.cue(String(_ep["end"]))
	var ending := t >= end_at
	_title.visible = not ending
	var chunk := {}
	for c in _chunks:
		if t >= float(c["start"]) and t < float(c["end"]):
			chunk = c
	_caption.visible = not ending and not chunk.is_empty()
	if _caption.visible:
		var parts: Array[String] = []
		var lit := -1
		for i in chunk["words"].size():
			if t >= float(chunk["words"][i]["start"]):
				lit = i
		for i in chunk["words"].size():
			var text := String(chunk["words"][i]["text"])
			if not text.ends_with("..."):
				text = text.rstrip(".,")
			parts.append("[color=#%s]%s[/color]" % [(GOLD if i == lit else CREAM).to_html(false), text.to_upper()])
		_caption.text = "[center]%s[/center]" % " ".join(parts)
		var since := t - float(chunk["start"])
		_caption.pivot_offset = _caption.size / 2.0
		_caption.scale = Vector2.ONE * (1.0 + 0.12 * clampf(1.0 - since / 0.1, 0.0, 1.0))
	if _title_back:
		_title_back.visible = _title.visible
		_caption_back.visible = _caption.visible
		if _caption.visible:
			var middle := _caption.position + Vector2(_caption.size.x, _caption.get_content_height()) / 2.0
			_caption_back.size = Vector2(_caption.get_content_width() + 28.0, _caption.get_content_height() + 10.0).round()
			_caption_back.position = (middle - _caption_back.size / 2.0).round()
			_caption_back.pivot_offset = _caption.position + _caption.pivot_offset - _caption_back.position
			_caption_back.scale = _caption.scale
			_caption_back.queue_redraw()
	for p in _pops:
		_draw_pop(p, t)
	_logo.visible = ending
	_scroll.visible = ending and _ep.has("follow")
	_line.visible = _scroll.visible
	_web.visible = ending
	var local := t - end_at
	_shade.color.a = clampf(local / 0.6, 0.0, 1.0) * END_DIM if ending else 0.0
	if ending:
		_logo.modulate.a = clampf(local / 0.6, 0.0, 1.0)
		_logo.position.y = LOGO_Y + roundf(4.0 * (1.0 - _logo.modulate.a))
		var s := clampf((local - 0.5) / 0.5, 0.0, 1.0)
		_scroll.modulate.a = s
		_line.modulate.a = s
		_web.modulate.a = s


func _draw_pop(p: Dictionary, t: float) -> void:
	var node: Control = p["node"]
	var start := float(p["time"])
	var stop := float(p["end"])
	node.visible = t >= start and t < stop
	if not node.visible:
		return
	var local := t - start
	var kind := String(p["kind"])
	if not p["played"]:
		p["played"] = true
		match kind:
			"coins":
				_play_effect("ui/coins_1", POP_DB, 1.0)
			"rename":
				_play_effect("ui/page_turn", POP_DB, 1.0)
			"worm", "count", "tally":
				pass
			"arrow":
				_play_effect("ui/click_2", POP_DB, 1.0)
			_:
				_play_effect("ui/tab_1", POP_DB, 1.0)
	# Everything pops up past its size and settles.
	var grow := clampf(local / 0.16, 0.0, 1.0)
	var settle := clampf((local - 0.16) / 0.1, 0.0, 1.0)
	node.scale = Vector2.ONE * (lerpf(0.0, 1.15, grow) if grow < 1.0 else lerpf(1.15, 1.0, settle))
	node.modulate.a = clampf((stop - t) / 0.15, 0.0, 1.0)
	match kind:
		"coins":
			if local >= 0.45 and not p.get("rang", false):
				p["rang"] = true
				_play_effect("ui/coins_2", POP_DB, 1.0)
		"count":
			var counts := _counts_for(String(p["shot"]))
			var value := int(counts["total"])
			if not p.get("total", false):
				var seg: Dictionary = _segments[_current]
				var laid: Array = counts["laid"]
				var i := clampi(_shot_frame(seg, t - float(seg["time"])), 0, laid.size() - 1) if seg["shot"] == p["shot"] else laid.size() - 1
				value = int(laid[i]) if not laid.is_empty() else 0
			(node.get_node("Value") as Label).text = _commas(value)
		"tally":
			var u := clampf((local - 0.3) / maxf(stop - start - 1.2, 0.5), 0.0, 1.0)
			var year := int(lerpf(float(p["from_value"]), float(p["to_value"]), u * u * (3.0 - 2.0 * u)))
			(node.get_node("Value") as Label).text = "AD %d" % year
			(node.get_node("Unit") as Label).text = String(p["label"]) if u < 1.0 else "DIGGING BEGINS"
			if u >= 1.0 and not p.get("rang", false):
				p["rang"] = true
				_play_effect("harp/chord", POP_DB - 4.0, 1.0)
		"worm":
			# The letters wriggle, a wave running along the word.
			for c in node.get_children():
				if c.has_meta("home"):
					var k := float(String(c.name).trim_prefix("W"))
					c.position = c.get_meta("home") + Vector2(0, roundf(4.0 * sin(local * 7.0 - k * 0.9)))
		"rename":
			node.set_meta("strike", clampf((local - 0.35) / 0.2, 0.0, 1.0))
			node.get_node("New").visible = local >= 0.75
			if local >= 0.75 and not p.get("rang", false):
				p["rang"] = true
				_play_effect("ui/tab_1", POP_DB, 1.0)
			node.queue_redraw()
		"canal":
			node.set_meta("flow", local)
			node.queue_redraw()


## A shot's count of laid stones at each of its frames, written by the shot as it was recorded.
func _counts_for(shot: String) -> Dictionary:
	if not _counts.has(shot):
		var path := _shots_dir.path_join(shot).path_join("counts.json")
		_counts[shot] = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else {"total": 0, "laid": []}
	return _counts[shot]


## Plays one of the game's sounds, named by its folder in assets/audio and its file.
func _play_effect(name: String, db: float, pitch: float) -> AudioStreamPlayer:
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
	return p


## Plays the episode's sounds as their moments come, each `db` louder or quieter than a pop.
func _play_due(t: float) -> void:
	for d in _due.duplicate():
		if t >= float(d["time"]):
			_due.erase(d)
			_play_effect(String(d["sound"]), POP_DB + float(d["db"]), float(d["pitch"]))


## The music fades out over the end, and each shot's own sound fades in at its cut so the cut never clicks.
func _mix(t: float) -> void:
	var fade_out := clampf((_plan.total - t) / 2.5, 0.0001, 1.0)
	_music.volume_db = MUSIC_DB + linear_to_db(fade_out)
	_duck = move_toward(_duck, DUCK_DB if _speaking(t + 0.1) else 0.0, absf(DUCK_DB) / (0.2 * FPS))
	if _sound.playing:
		var seg: Dictionary = _segments[_current]
		var local := t - float(seg["time"])
		_sound.volume_db = SOUND_DB + _duck + float(seg.get("db", 0.0)) + linear_to_db(clampf(local / 0.08, 0.0001, 1.0) * fade_out)


## Whether the narrator is talking at a moment of the video.
func _speaking(time: float) -> bool:
	for i in _takes.size():
		if time >= _plan.take_start[i] and time < _plan.take_start[i] + _takes[i].stream.get_length():
			return true
	return false
