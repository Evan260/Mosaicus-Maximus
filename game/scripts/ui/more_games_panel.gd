class_name MoreGamesPanel
extends PanelContainer
## The other Slow Sunday games, opened from the title's More games: a card for each, with its icon, name and pitch,
## that opens the game's page on the store this copy came from.

## This game's id in data/more_games.json, which leaves it out of its own list.
const SELF := "mosaicus"
## The narrowest a card's words are, in interface pixels, so a pitch wraps to a few short lines.
const CARD_W := 100.0
## Room between a card's edge and its words.
const PAD := 6
## The studio's news signup, tagged with where the player came from.
const NEWS := "https://slowsundaygames.com/news/?from=mosaicus-game"

## The games shown: the others on this copy's store. The tests replace it with lists of their own.
static var listed := func() -> Array: return MoreGames.others(SELF)
## Opens a store page; the tests replace it so no browser or store starts.
static var open_url := func(url: String) -> void: OS.shell_open(url)

var _cards: Array[Control] = []
var _icons: Array[TextureRect] = []


static func open(parent: Control) -> MoreGamesPanel:
	var p := MoreGamesPanel.new()
	p.theme_type_variation = "PagePanel"
	parent.add_child(p)
	p._build()
	return p


## The title's More games button, or nothing while no other game is on this store, as on Steam before their app ids.
static func menu_button(parent: Node) -> Button:
	if listed.call().is_empty():
		return null
	var b := Ui.button(parent, "More games", func() -> void: open(Nav.ui))
	b.name = "MoreGames"
	return b


## A game's page to open: in the Steam client when it is running, as the demo's wishlist does, else the store's link.
static func page_for(game: Dictionary, on := MoreGames.store(), steam_running := Awards.steam_running()) -> String:
	return MoreGames.steam_client_url(game) if on == "steam" and steam_running else str(game.get("url", ""))


## The icons' size in interface pixels: 64, 128, 256 or a whole multiple of 256 screen pixels, whichever is nearest a
## quarter of the picture in interface pixels, since any other size would show some of its pixels wider than others.
static func icon_size(k: int) -> float:
	var best := 256.0
	for screen in [64.0, 128.0, 256.0, 512.0, 768.0, 1024.0]:
		if absf(log(screen / k / 64.0)) < absf(log(best / k / 64.0)):
			best = screen
	return best / k


func _build() -> void:
	var col := Ui.vbox(self, 6)
	Ui.window_head(col, self, "More from Slow Sunday Games")
	var row := Ui.hbox(col, 6)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	for game in listed.call():
		_cards.append(_card(row, game))
	var news := Ui.button(col, "Get an email when a new game comes out", func() -> void: open_url.call(NEWS))
	news.name = "News"
	news.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	Nav.resized.connect(_place)
	_place.call_deferred()


## One game as a single button holding its icon, its name and its pitch, which opens its page.
func _card(parent: Node, game: Dictionary) -> Control:
	var card := MarginContainer.new()
	card.name = "Card_" + str(game.get("id", ""))
	parent.add_child(card)
	var b := Button.new()
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.pressed.connect(func() -> void:
		Audio.play("click")
		open_url.call(page_for(game)))
	card.add_child(b)
	var inside := MarginContainer.new()
	inside.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		inside.add_theme_constant_override(side, PAD)
	card.add_child(inside)
	var col := Ui.vbox(inside, 4)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var icon := TextureRect.new()
	var path := str(game.get("icon", ""))
	icon.texture = load(path) if ResourceLoader.exists(path) else null
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_SCALE
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(icon)
	_icons.append(icon)
	var title := Ui.label(col, str(game.get("name", "")), "Heading")
	# A game's name is Latin in every language, so it keeps Silkscreen's capitals, as the title's own name does.
	title.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	title.add_theme_font_override("font", UiTheme.title_font("en"))
	title.add_theme_font_size_override("font_size", 8)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var pitch := Ui.label(col, tr(str(game.get("pitch", ""))), "", CARD_W)
	pitch.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	pitch.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for c: Control in [title, pitch]:
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return card


## Sizes the icons for the interface's scale, gives every card the widest one's width, and centres the window.
func _place() -> void:
	if not is_inside_tree():
		return
	var side := icon_size(Nav.scale_factor())
	for icon in _icons:
		icon.custom_minimum_size = Vector2(side, side)
	var widest := 0.0
	for card in _cards:
		card.custom_minimum_size.x = 0.0
		widest = maxf(widest, card.get_combined_minimum_size().x)
	for card in _cards:
		card.custom_minimum_size.x = widest
	reset_size()
	position = ((Nav.ui_size() - size) * 0.5).floor()
