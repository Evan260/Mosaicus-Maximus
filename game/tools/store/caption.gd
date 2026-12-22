extends Node
## A store screenshot's caption band, drawn by the game in its own font and paper panel: --store-caption=TEXT with
## --caption-scale=K, the screen pixels to one interface pixel, and --window and --shot. --caption-size=N draws the
## words at N times the text's size, so each font pixel is N*K screen pixels. tools/phone/make_store_art.py sets it over a screenshot.


func _ready() -> void:
	var k := int(Dev.num("caption-scale", 3.0))
	var size := (get_viewport().get_visible_rect().size / k).floor()
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	var root := Control.new()
	root.theme = UiTheme.build()
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	root.scale = Vector2.ONE * k
	root.size = size
	layer.add_child(root)
	var band := PanelContainer.new()
	var paper := UiTheme.panel("page", 8, 9)
	# Tiled rather than stretched, so the paper's grain keeps whole pixels across the band's width.
	paper.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	paper.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	band.add_theme_stylebox_override("panel", paper)
	band.size = size
	root.add_child(band)
	var words := Label.new()
	words.text = Dev.get_arg("store-caption")
	words.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	words.add_theme_font_override("font", UiTheme.body_font("en"))
	words.add_theme_font_size_override("font_size", UiTheme.text_size("en") * int(Dev.num("caption-size", 2.0)))
	words.add_theme_color_override("font_color", UiTheme.INK)
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	band.add_child(words)
