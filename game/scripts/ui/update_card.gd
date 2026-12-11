class_name UpdateCard
extends PanelContainer
## The website copy's card for a new version: "Version 1.0.1 is ready" with Update & restart once the updater has it
## unpacked, or "Version 1.0.1 is out" with Download where this copy cannot update itself. It is put only on screens the
## game opens again exactly as they were after the restart: as one line of the title's menu, and in a corner of the
## workshop and of the floor of the job on the table, where it steps aside while a window is open, as the achievement
## cards wait, so it never lies half under one. Closing it keeps it away until a newer version comes, and a downloaded
## one then installs when the game closes.
## --update-card shows it with a pretend update, and --update-card=out as a link.

## How often, in seconds, the card looks for an open window to step aside for.
const LOOK_EVERY := 0.25

## The version whose card the player closed, kept across screens, so only a newer one brings the card back.
static var _closed_for := ""

var _text: Label
var _button: Button
## The version the card offers now, and whether it is waiting to be seen, window or not.
var _version := ""
var _offered := false
var _look := 0.0
## Gives the card's top left corner in its parent from the card's size, for a card over the screen.
var _where: Callable


## Adds the card to `parent` and shows it whenever there is a version to offer: over the screen, under anything added
## after it, at the corner `where` gives, or without `where` as a single line of a container such as the title's menu.
static func add(parent: Control, where: Callable = Callable()) -> UpdateCard:
	var over := where.is_valid()
	var card := UpdateCard.new()
	card.theme_type_variation = "PagePanel" if over else "CardPanel"
	card._where = where
	# The card may be made before its screen takes the game's theme, which then makes its text smaller.
	if over:
		card.minimum_size_changed.connect(card.reset_size)
	parent.add_child(card)
	var col := Ui.vbox(card, 3)
	var top := Ui.hbox(col, 4)
	card._text = Ui.label(top, "")
	card._text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card._text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	card._button = Ui.button(col if over else top, "", card._on_pressed)
	# The corner X of a window, without making the card a window that Escape or a click beside it would close.
	var close := Ui.icon_button(top, "cross_small", "Close", card._close)
	close.custom_minimum_size = Ui.finger(Vector2(16, 16))
	close.size_flags_vertical = Control.SIZE_SHRINK_BEGIN if over else Control.SIZE_SHRINK_CENTER
	Updater.update_ready.connect(card._on_ready)
	Updater.update_available.connect(card._on_available)
	card._refresh()
	return card


func _on_ready(_version_ready: String) -> void:
	_refresh()


func _on_available(_version_out: String, _page: String) -> void:
	_refresh()


func _refresh() -> void:
	_version = Updater.ready_version
	var out := _version == ""
	if out:
		_version = Updater.available_version
	if Dev.has("update-card"):
		out = Dev.get_arg("update-card") == "out"
		_version = "1.0.1"
	_offered = _version != "" and _version != _closed_for and not Dev.has("no-hud")
	visible = _offered and not (_where.is_valid() and Nav.window_open())
	if not _offered:
		return
	_text.text = tr("Version %s is out") % _version if out else tr("Version %s is ready") % _version
	Ui.relabel(_button, tr("Download") if out else tr("Update & restart"))
	_button.disabled = false
	if _where.is_valid():
		reset_size()


func _process(delta: float) -> void:
	if not _offered or not _where.is_valid():
		return
	_look -= delta
	if _look <= 0.0:
		_look = LOOK_EVERY
		visible = not Nav.window_open()
	if visible:
		position = (_where.call(size) as Vector2).floor()


func _on_pressed() -> void:
	if Updater.ready_version == "":
		if Updater.available_page != "":
			OS.shell_open(Updater.available_page)
		_close()
		return
	_button.disabled = true
	if not Updater.install_and_restart():
		_close()
		StoreCard.open("", tr("The update will try again when you close the game"))


func _close() -> void:
	_closed_for = _version
	_offered = false
	visible = false
