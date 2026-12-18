class_name RedeemBox
extends PanelContainer
## The website build's Redeem a code, beside Restore purchase in Settings: a creator's giveaway code and Redeem.

const WIDTH := 220.0
const CODE_LENGTH := 12
## The most the field takes, room for the code's 12 letters with dashes or spaces between its groups.
const LONGEST := 20

var _code: LineEdit
var _redeem: Button
var _asking := false


static func open(parent: Control) -> RedeemBox:
	var box := RedeemBox.new()
	box.theme_type_variation = "PagePanel"
	parent.add_child(box)
	box._build()
	return box


func _build() -> void:
	var col := Ui.vbox(self, 5)
	var head := Ui.hbox(col, 4)
	Ui.label(head, "Redeem a code", "Heading").size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# A click beside the box would throw away what was typed, so only the X and Escape close it.
	var close := Ui.closes_with(self, Callable(), false)
	var x := Ui.icon_button(head, "cross_small", "Close", close)
	x.custom_minimum_size = Ui.finger(Vector2(16, 16))
	x.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	Ui.label(col, "Type the code you were given, and the full game unlocks on this computer.", "", WIDTH)
	var row := Ui.hbox(col, 4)
	_code = LineEdit.new()
	_code.name = "RedeemCode"
	_code.placeholder_text = "XXXX-XXXX-XXXX"
	_code.max_length = LONGEST
	_code.custom_minimum_size = Vector2(120, 20)
	_code.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_code)
	_redeem = Ui.button(row, "Redeem", _send, "star", true)
	_code.text_changed.connect(func(_t: String) -> void: _refresh())
	_code.text_submitted.connect(func(_t: String) -> void: _send())
	FullGame.finished.connect(_on_finished)
	Nav.resized.connect(_place)
	resized.connect(_place)
	_refresh()
	_place.call_deferred()
	_code.grab_focus.call_deferred()


## Twelve letters and digits once the dashes and spaces are gone; which ones make a real code is the server's to say.
func _code_ok() -> bool:
	var code := FullGame.normalize(_code.text)
	for c in code:
		if not ((c >= "A" and c <= "Z") or (c >= "0" and c <= "9")):
			return false
	return code.length() == CODE_LENGTH


func _refresh() -> void:
	_redeem.disabled = _asking or not _code_ok()


func _send() -> void:
	if _asking or not _code_ok():
		return
	_asking = true
	_refresh()
	FullGame.redeem_code(_code.text)


func _on_finished(result: String) -> void:
	_asking = false
	if result == "redeemed":
		queue_free()
		return
	_refresh()


func _place() -> void:
	if not is_inside_tree():
		return
	reset_size()
	position = ((Nav.ui_size() - size) * 0.5).floor()
