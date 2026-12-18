extends "res://tests/test_case.gd"
## The full game sold on slowsundaygames.com: WebStore against a fake server that answers as the real one's contract
## says, the unlock button while the payment is finished in the browser, Restore purchase by an emailed code, Redeem a
## code for a creator's giveaway code, and the Steam build, which has no web_store feature and stays open.

const CACHE := "user://test_web_store.cfg"
const PRICE := "CA$4.99"
const CHECKOUT := "https://checkout.stripe.com/c/pay/cs_test_example"
const EMAIL := "buyer@example.com"

var _clock := 1000.0
var _opened: Array[String] = []
var _heard: Array[String] = []


func _full() -> Node:
	return get_tree().root.get_node_or_null("FullGame")


## FullGame selling through a WebStore whose calls go to `server`, with a cache of its own.
func _shop(server: FakeServer) -> WebStore:
	_forget()
	_opened.clear()
	_heard.clear()
	var web := WebStore.new()
	web.cache_path = CACHE
	web.send = server.answer
	web.open_url = func(url: String) -> void: _opened.append(url)
	web.clock = func() -> float: return _clock
	add_child(web)
	_full().cache_path = CACHE
	_full().use_store(web, web.game)
	if not _full().finished.is_connected(_on_finished):
		_full().finished.connect(_on_finished)
	return web


func _on_finished(result: String) -> void:
	_heard.append(result)


func _forget() -> void:
	if FileAccess.file_exists(CACHE):
		DirAccess.remove_absolute(CACHE)


func _done(web: WebStore) -> void:
	var full := _full()
	if full.finished.is_connected(_on_finished):
		full.finished.disconnect(_on_finished)
	full.use_store(null)
	full.cache_path = "user://store.cfg"
	web.queue_free()
	_forget()
	for card in Nav.ui.find_children("*", "StoreCard", true, false):
		card.queue_free()
	for box in Nav.ui.find_children("*", "RestoreBox", true, false):
		box.queue_free()
	for box in Nav.ui.find_children("*", "RedeemBox", true, false):
		box.queue_free()
	Game.new_game("Test")


func test_the_game_is_sold_under_its_own_id_from_the_project_settings() -> void:
	var web := WebStore.new()
	check(web.game == "mosaicus", "the server knows this game as mosaicus (%s)" % web.game)
	check(WebStore.store_url() == "https://slowsundaygames.com/api/slowsunday/", "and is reached at slowsundaygames.com unless --store-url says otherwise (%s)" % WebStore.store_url())
	web.free()


func test_a_steam_build_has_no_website_store() -> void:
	check(not OS.has_feature("web_store") and not _full().website(), "a build without the web_store feature has no website store")
	check(not _full().sold_here() and not _full().locked() and not Game.is_demo(), "so the Steam build plays the whole game, as before")


func test_the_install_id_is_made_once_and_kept() -> void:
	var server := FakeServer.new()
	var web := _shop(server)
	var id := web.install_id()
	check(id.length() == 64 and id == id.to_lower() and id.is_valid_hex_number(), "the install id is 64 lower-case hex characters (%s)" % id)
	check(server.calls[0] == ["status", {"game": "mosaicus", "install": id}], "and goes with the status asked at start (%s)" % str(server.calls[0]))
	server.reply("status", 200, {"owned": true})
	_full().use_store(web, web.game)
	var cfg := ConfigFile.new()
	cfg.load(CACHE)
	check(web.install_id() == id and str(cfg.get_value("store", "install", "")) == id, "it stays the same, and in store.cfg, once the full game is owned")
	_done(web)


func test_the_price_comes_from_the_server() -> void:
	var server := FakeServer.new()
	server.reply("price", 200, {"price": PRICE})
	var web := _shop(server)
	check(server.calls.has(["price", {"game": "mosaicus"}]), "once the server answers, the price is asked for")
	var holder := Control.new()
	var b := DemoEnd.unlock_button(holder)
	check(b != null and b.text == tr("Unlock the full game: %s") % PRICE, "and shown on the unlock button (%s)" % (b.text if b else "none"))
	check(_label(Nav.ui, "Demo") == null and DemoEnd.full_game_button(holder) != null, "which takes the wishlist's place where the demo stops")
	await get_tree().process_frame
	holder.free()
	_done(web)


func test_buying_opens_the_checkout_and_unlocks_once_it_is_paid() -> void:
	var server := FakeServer.new()
	server.reply("price", 200, {"price": PRICE})
	server.reply("checkout", 200, {"url": CHECKOUT})
	var web := _shop(server)
	check(_full().locked() and Game.is_demo(), "a copy that has not bought the full game plays as the demo")
	var holder := Control.new()
	DemoEnd.unlock_button(holder).pressed.emit()
	check(server.calls.has(["checkout", {"game": "mosaicus", "install": web.install_id()}]), "the unlock asks the server for a checkout")
	check(_opened == [CHECKOUT], "and opens its page in the browser (%s)" % str(_opened))
	var b := DemoEnd.unlock_button(holder)
	check(_full().buying() and b.text == tr("Finishing the payment in your browser...") and not b.disabled, "the button says the payment is being finished in the browser (%s)" % b.text)
	b.pressed.emit()
	check(_opened == [CHECKOUT, CHECKOUT] and server.count("checkout") == 1, "and a click on it opens the same page again")
	web.poll()
	web.poll()
	check(_full().locked() and _full().buying(), "the game stays locked while the server says it is not paid yet")
	server.reply("status", 200, {"owned": true})
	_clock += 6.0
	web.poll()
	check(_full().owned() and not _full().locked() and not Game.is_demo(), "once paid, the game opens at once")
	check(_heard == ["purchased"] and _cards_saying("Thank you for buying the full game!") == 1, "with the thank-you (%s)" % str(_heard))
	var asked := server.count("status")
	web.poll()
	check(server.count("status") == asked and not web.waiting(), "and asks no more")
	await get_tree().process_frame
	holder.free()
	_done(web)


func test_a_checkout_left_unpaid_for_30_minutes_is_given_up() -> void:
	var server := FakeServer.new()
	server.reply("checkout", 200, {"url": CHECKOUT})
	var web := _shop(server)
	_full().buy()
	_clock += 29.0 * 60.0
	web.poll()
	check(_full().buying() and _heard.is_empty(), "a checkout is still waited for after 29 minutes")
	_clock += 60.0
	web.poll()
	check(not _full().buying() and _full().locked() and _heard == ["cancelled"], "after 30 the purchase counts as cancelled (%s)" % str(_heard))
	check(_cards_saying("The payment wasn't finished, so the full game is still locked. If you did pay, it unlocks the next time you start the game.") == 1, "which says the game is still locked")
	Nav.close_top()
	var holder := Control.new()
	var b := DemoEnd.unlock_button(holder)
	check(b.text == tr("Unlock the full game") and not b.disabled, "and the button is back (%s)" % b.text)
	var asked := server.count("status")
	web.poll()
	check(server.count("status") == asked, "with nothing more asked of the server")
	await get_tree().process_frame
	holder.free()
	_done(web)


func test_a_checkout_that_cannot_start_says_so() -> void:
	var server := FakeServer.new()
	var web := _shop(server)
	for answer in [[0, {}, "unavailable"], [503, {"error": "STORE_UNAVAILABLE"}, "unavailable"], [429, {"error": "RATE_LIMITED"}, "busy"], [400, {"error": "UNKNOWN_GAME"}, "error"]]:
		_heard.clear()
		server.reply("checkout", answer[0], answer[1])
		_full().buy()
		check(_heard == [answer[2]] and not _full().buying() and _opened.is_empty(), "a checkout answered %d ends %s with no page opened (%s)" % [answer[0], answer[2], str(_heard)])
	_done(web)


func test_a_refund_locks_a_cached_copy_again() -> void:
	var server := FakeServer.new()
	server.reply("status", 200, {"owned": true})
	var web := _shop(server)
	check(_full().owned() and not _full().locked(), "a copy the server says is owned opens the full game")
	var later := WebStore.new()
	later.cache_path = CACHE
	var refunded := FakeServer.new()
	later.send = refunded.answer
	add_child(later)
	_full().use_store(later, later.game)
	check(_full().locked() and Game.is_demo(), "at the next start, after a refund, the server says not owned and it locks again")
	var cfg := ConfigFile.new()
	cfg.load(CACHE)
	check(not bool(cfg.get_value("store", "full_game", true)), "and store.cfg says so")
	later.queue_free()
	_done(web)


func test_an_offline_start_keeps_the_cache() -> void:
	var server := FakeServer.new()
	server.reply("status", 200, {"owned": true})
	var web := _shop(server)
	var offline := WebStore.new()
	offline.cache_path = CACHE
	var nobody := FakeServer.new()
	nobody.reply("status", 0, {})
	offline.send = nobody.answer
	add_child(offline)
	_full().use_store(offline, offline.game)
	check(_full().owned() and not _full().locked(), "a start without a connection keeps the full game store.cfg remembers")
	check(nobody.count("price") == 0, "and asks no price of a server it cannot reach")
	offline.queue_free()
	_done(web)


func test_the_reviewer_code_opens_nothing_on_the_website() -> void:
	var web := _shop(FakeServer.new())
	_full().review_hash = (_full().package_name + ":QX7P29HDMM4F").sha256_text()
	var opened := false
	for i in 5:
		opened = _full().review_tap(10.0 + i * 0.1) or opened
	check(not opened, "five quick taps on the version open no code box")
	check(not _full().redeem("QX7P-29HD-MM4F") and _full().locked(), "and Google Play's reviewer code opens nothing")
	_full().review_hash = str(ProjectSettings.get_setting("slowsunday/review_code_sha256", ""))
	_done(web)


func test_restoring_by_an_emailed_code() -> void:
	var server := FakeServer.new()
	server.reply("restore-code", 200, {"sent": true})
	server.reply("restore", 200, {"owned": true})
	var web := _shop(server)
	var box := await _restore_box()
	check(box != null and server.count("status") == 1, "Restore purchase opens the box instead of asking the server again")
	if box == null:
		_done(web)
		return
	var send := _button(box, "Send code")
	var unlock := _button(box, "Unlock")
	check(send.disabled and unlock.disabled, "nothing can be sent until an email address is typed")
	_type(box, "RestoreEmail", "  " + EMAIL)
	check(not send.disabled and unlock.disabled, "an address lets the code be sent")
	send.pressed.emit()
	check(server.calls.has(["restore-code", {"email": EMAIL}]), "which asks the server to email the code (%s)" % str(server.calls))
	check(_label(box, "If that address bought the full game, a code is on its way to it. It works for 15 minutes.") != null, "and the box says it is on its way")
	check(_shown(Nav.ui, "StoreCard") == null, "with no card over it")
	_type(box, "RestoreCode", "12345")
	check(unlock.disabled, "five digits are not a code")
	_type(box, "RestoreCode", "123456")
	unlock.pressed.emit()
	check(server.calls.has(["restore", {"email": EMAIL, "code": "123456", "game": "mosaicus", "install": web.install_id()}]), "Unlock sends the email, code, game and install")
	await get_tree().process_frame
	check(not _full().locked() and not Game.is_demo(), "and the right code opens the full game")
	check(_cards_saying("The full game is unlocked again. Welcome back!") == 1 and not is_instance_valid(box), "with the box closed and a card saying so")
	_done(web)


func test_a_wrong_code_or_an_email_that_never_bought_it_says_so() -> void:
	var server := FakeServer.new()
	server.reply("restore-code", 200, {"sent": true})
	var web := _shop(server)
	var box := await _restore_box()
	if box == null:
		check(false, "the box opens")
		_done(web)
		return
	_type(box, "RestoreEmail", EMAIL)
	_type(box, "RestoreCode", "654321")
	var said := {
		"WRONG_CODE": [400, "That code isn't right, or it has run out. Please check it, or send a new one."],
		"NOT_OWNED": [404, "That email address hasn't bought the full game. Please use the address you paid with."],
		"RATE_LIMITED": [429, "That was a lot of tries in a short time. Please wait a few minutes and try again."],
		"STORE_UNAVAILABLE": [503, "The store cannot be reached right now. Please try again later."],
	}
	for error in said:
		server.reply("restore", said[error][0], {"error": error, "message": "test"})
		_button(box, "Unlock").pressed.emit()
		await get_tree().process_frame
		check(_cards_saying(said[error][1]) == 1, "%s shows its own line on a card" % error)
		check(_full().locked() and is_instance_valid(box) and not _button(box, "Unlock").disabled, "and leaves the box open to try again (%s)" % error)
		Nav.close_top()
		await get_tree().process_frame
	server.reply("restore-code", 0, {})
	_button(box, "Send code").pressed.emit()
	await get_tree().process_frame
	check(_cards_saying(said["STORE_UNAVAILABLE"][1]) == 1, "and a code that cannot be sent says the store cannot be reached")
	_done(web)


func test_a_giveaway_code_is_read_in_any_case_with_or_without_dashes() -> void:
	var web := _shop(FakeServer.new())
	var box := await _redeem_box()
	if box == null:
		check(false, "the box opens")
		_done(web)
		return
	for typed in ["ABCD-EFGH-JKLM", "abcd-efgh-jklm", " Abcd efgh JKLM ", "abcdefghjklm", "ABCD - EFGH - JKLM"]:
		_type(box, "RedeemCode", typed)
		check(not _button(box, "Redeem").disabled and FullGame.normalize(typed) == "ABCDEFGHJKLM", "'%s' is the code ABCDEFGHJKLM" % typed)
	for typed in ["", "ABCD-EFGH-JKL", "ABCD-EFGH-JKLMN", "ABCD_EFGH_JKLM", "ABCD.EFGH.JKLM"]:
		_type(box, "RedeemCode", typed)
		check(_button(box, "Redeem").disabled, "'%s' is not a code" % typed)
	_done(web)


func test_redeeming_a_giveaway_code() -> void:
	var server := FakeServer.new()
	server.reply("redeem", 200, {"owned": true})
	var web := _shop(server)
	var box := await _redeem_box()
	check(box != null and server.count("status") == 1, "Redeem a code opens its box beside Restore purchase, asking the server nothing")
	if box == null:
		_done(web)
		return
	var redeem := _button(box, "Redeem")
	check(redeem.disabled, "nothing can be redeemed until a code is typed")
	_type(box, "RedeemCode", "abcd-efgh-jkl")
	check(redeem.disabled, "eleven letters are not a code")
	_type(box, "RedeemCode", "abcd efgh-jklm")
	check(not redeem.disabled, "twelve are, in any case and with dashes or spaces between them")
	redeem.pressed.emit()
	check(server.calls.has(["redeem", {"game": "mosaicus", "code": "ABCDEFGHJKLM", "install": web.install_id()}]), "Redeem sends the game, the code as twelve capitals and the install (%s)" % str(server.calls.back()))
	await get_tree().process_frame
	check(not _full().locked() and not Game.is_demo() and _heard == ["redeemed"], "and the server's yes opens the full game (%s)" % str(_heard))
	check(_cards_saying("Your code worked, and the full game is unlocked. Enjoy!") == 1 and not is_instance_valid(box), "with the box closed and a card saying so")
	var cfg := ConfigFile.new()
	cfg.load(CACHE)
	check(bool(cfg.get_value("store", "full_game", false)), "store.cfg keeps it, as after a restore")
	var stats := PlayStats.new()
	stats.cache_path = "user://test_web_store_play.cfg"
	var sent: Array[Dictionary] = []
	stats.send = func(body: Dictionary, _answered: Callable) -> void: sent.append(body)
	stats.allowed = func() -> bool: return true
	Awards.track_play(stats)
	stats.report()
	check(not sent.is_empty() and "bought" in sent[0]["milestones"], "and the play stats hear it was bought")
	stats.free()
	if FileAccess.file_exists("user://test_web_store_play.cfg"):
		DirAccess.remove_absolute("user://test_web_store_play.cfg")
	_done(web)


func test_a_giveaway_code_the_server_turns_down_shows_its_words() -> void:
	var server := FakeServer.new()
	var web := _shop(server)
	var box := await _redeem_box()
	if box == null:
		check(false, "the box opens")
		_done(web)
		return
	_type(box, "RedeemCode", "ABCD-EFGH-JKLM")
	var said := {
		"WRONG_CODE": [400, "That code isn't right, or it has been used on 3 computers already."],
		"OTHER_GAME": [400, "That code is for Farmus Maximus."],
		"BAD_REQUEST": [400, "That isn't a code."],
		"RATE_LIMITED": [429, "Too many tries. Please wait a few minutes."],
		"STORE_UNAVAILABLE": [503, "The store is resting. Please try again later."],
	}
	for error in said:
		_heard.clear()
		server.reply("redeem", said[error][0], {"error": error, "message": said[error][1]})
		_button(box, "Redeem").pressed.emit()
		await get_tree().process_frame
		check(_heard == ["refused"] and _cards_saying(said[error][1]) == 1, "%s shows the server's own words on a card (%s)" % [error, str(_heard)])
		check(_full().locked() and is_instance_valid(box) and not _button(box, "Redeem").disabled, "and leaves the box open to try again (%s)" % error)
		Nav.close_top()
		await get_tree().process_frame
	server.reply("redeem", 0, {})
	_button(box, "Redeem").pressed.emit()
	await get_tree().process_frame
	check(_cards_saying("The store cannot be reached right now. Please try again later.") == 1, "and without a connection it says the store cannot be reached")
	_done(web)


func test_only_the_website_offers_a_giveaway_code() -> void:
	var web := _shop(FakeServer.new())
	var restore: bool = await _settings_offer("Restore purchase")
	var redeem: bool = await _settings_offer("Redeem a code")
	check(restore and redeem, "the website's copy offers both while it is locked")
	_done(web)
	_full().cache_path = CACHE
	_full().use_store(preload("res://scripts/autoload/full_game.gd").PreviewStore.new(false))
	restore = await _settings_offer("Restore purchase")
	redeem = await _settings_offer("Redeem a code")
	check(_full().locked() and restore and not redeem, "a phone's store offers Restore purchase alone")
	_full().use_store(null)
	_full().cache_path = "user://store.cfg"
	_forget()
	restore = await _settings_offer("Restore purchase")
	redeem = await _settings_offer("Redeem a code")
	check(not restore and not redeem, "and the Steam build, which sells nothing, offers neither")


## Whether Settings' Gameplay tab has a button reading `text`.
func _settings_offer(text: String) -> bool:
	var was: String = SettingsPanel.tab
	SettingsPanel.tab = "Gameplay"
	var panel := SettingsPanel.open(Nav.ui)
	await get_tree().process_frame
	var found := _button(panel, text) != null
	SettingsPanel.tab = was
	panel.queue_free()
	await get_tree().process_frame
	return found


## Opens Settings at Gameplay and presses Restore purchase; returns the box it opens.
func _restore_box() -> RestoreBox:
	var was: String = SettingsPanel.tab
	SettingsPanel.tab = "Gameplay"
	var panel := SettingsPanel.open(Nav.ui)
	await get_tree().process_frame
	var restore := _button(panel, "Restore purchase")
	if restore:
		restore.pressed.emit()
	SettingsPanel.tab = was
	panel.queue_free()
	await get_tree().process_frame
	return _shown(Nav.ui, "RestoreBox") as RestoreBox


## Opens Settings at Gameplay and presses Redeem a code; returns the box it opens.
func _redeem_box() -> RedeemBox:
	var was: String = SettingsPanel.tab
	SettingsPanel.tab = "Gameplay"
	var panel := SettingsPanel.open(Nav.ui)
	await get_tree().process_frame
	var redeem := _button(panel, "Redeem a code")
	if redeem:
		redeem.pressed.emit()
	SettingsPanel.tab = was
	panel.queue_free()
	await get_tree().process_frame
	return _shown(Nav.ui, "RedeemBox") as RedeemBox


func _type(box: Node, field: String, text: String) -> void:
	var edit: LineEdit = box.find_child(field, true, false)
	edit.text = text
	edit.text_changed.emit(text)


func _button(node: Node, text: String) -> Button:
	for b: Button in node.find_children("*", "Button", true, false):
		if not b.is_queued_for_deletion() and (b.text == text or b.text == tr(text)):
			return b
	return null


func _label(node: Node, text: String) -> Label:
	for l: Label in node.find_children("*", "Label", true, false):
		if not l.is_queued_for_deletion() and l.is_visible_in_tree() and (l.text == text or l.text == tr(text)):
			return l
	return null


func _shown(node: Node, type: String) -> Node:
	for c in node.find_children("*", type, true, false):
		if not c.is_queued_for_deletion():
			return c
	return null


func _cards_saying(text: String) -> int:
	return Nav.ui.find_children("*", "StoreCard", true, false).filter(func(c: Node) -> bool:
		return not c.is_queued_for_deletion() and _label(c, text) != null).size()


## The store's server as the contract describes it, answering each call at once; a call it has no answer for finds no
## server, as without a connection, except status, which says not owned.
class FakeServer:
	var calls: Array = []
	var replies := {"status": [200, {"owned": false}]}

	func reply(endpoint: String, code: int, answer: Dictionary) -> void:
		replies[endpoint] = [code, answer]

	func count(endpoint: String) -> int:
		return calls.filter(func(c: Array) -> bool: return c[0] == endpoint).size()

	func answer(endpoint: String, body: Dictionary, done: Callable) -> void:
		calls.append([endpoint, body])
		var r: Array = replies.get(endpoint, [0, {}])
		done.call(r[0], r[1])
