class_name RestoreBox
extends PanelContainer
## The website build's Restore purchase, opened from Settings: the email address the full game was bought with, Send
## code, the code the server emails to it, and Unlock. What comes of it shows on a StoreCard, and the box closes once the
## full game is open.

const WIDTH := 220.0
const CODE_LENGTH := 6

var _email: LineEdit
var _code: LineEdit
var _send: Button
var _unlock: Button
var _sent: Label
var _asking := false


static func open(parent: Control) -> RestoreBox:
	var box := RestoreBox.new()
	box.theme_type_variation = "PagePanel"
	parent.add_child(box)
	box._build()
	return box


func _build() -> void:
	var col := Ui.vbox(self, 5)
	var head := Ui.hbox(col, 4)
	Ui.label(head, "Restore purchase", "Heading").size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# A click beside the box would throw away what was typed, so only the X and Escape close it.
	var close := Ui.closes_with(self, Callable(), false)
	var x := Ui.icon_button(head, "cross_small", "Close", close)
	x.custom_minimum_size = Ui.finger(Vector2(16, 16))
	x.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	Ui.label(col, "Type the email address you bought the full game with, and we will send a code to it.", "", WIDTH)
	var row := Ui.hbox(col, 4)
	_email = _field(row, "RestoreEmail", "Email address", 254)
	_send = Ui.button(row, "Send code", _send_code)
	_sent = Ui.label(col, "If that address bought the full game, a code is on its way to it. It works for 15 minutes.", "MutedLabel", WIDTH)
	_sent.visible = false
	var code_row := Ui.hbox(col, 4)
	_code = _field(code_row, "RestoreCode", "6-digit code", CODE_LENGTH)
	_unlock = Ui.button(code_row, "Unlock", _restore, "star", true)
	_email.text_changed.connect(func(_t: String) -> void: _refresh())
	_code.text_changed.connect(func(_t: String) -> void: _refresh())
	_email.text_submitted.connect(func(_t: String) -> void: _send_code())
	_code.text_submitted.connect(func(_t: String) -> void: _restore())
	FullGame.finished.connect(_on_finished)
	Nav.resized.connect(_place)
	resized.connect(_place)
	_refresh()
	_place.call_deferred()
	_email.grab_focus.call_deferred()


func _field(parent: Node, id: String, hint: String, longest: int) -> LineEdit:
	var field := LineEdit.new()
	field.name = id
	field.placeholder_text = hint
	field.max_length = longest
	field.custom_minimum_size = Vector2(120, 20)
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(field)
	return field


func _email_ok() -> bool:
	var email := _email.text.strip_edges()
	var at := email.find("@")
	return at > 0 and email.find(".", at) > at + 1 and not email.ends_with(".") and not email.contains(" ")


func _code_ok() -> bool:
	var code := _code.text.strip_edges()
	return code.length() == CODE_LENGTH and code.is_valid_int()


func _refresh() -> void:
	_send.disabled = _asking or not _email_ok()
	_unlock.disabled = _asking or not _email_ok() or not _code_ok()


func _send_code() -> void:
	if _asking or not _email_ok():
		return
	_asking = true
	_refresh()
	FullGame.send_code(_email.text)


func _restore() -> void:
	if _asking or not _email_ok() or not _code_ok():
		return
	_asking = true
	_refresh()
	FullGame.restore_with_code(_email.text, _code.text)


func _on_finished(result: String) -> void:
	_asking = false
	if result == "restored":
		queue_free()
		return
	if result == "code_sent":
		_sent.visible = true
		_code.grab_focus()
	_refresh()


func _place() -> void:
	if not is_inside_tree():
		return
	reset_size()
	position = ((Nav.ui_size() - size) * 0.5).floor()
