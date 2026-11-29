extends "res://tests/test_case.gd"
## The title's More games: the button shows only while another game is on this copy's store, its window holds a card
## for each, a card opens that game's page on the right store, and it all fits a phone and every language.

const SHEET := "res://translations/strings.csv"
## Four games as data/more_games.json lists them, with Steam app ids of the tests' own.
const GAMES := [
	{"id": "farmus", "name": "Farmus Maximus", "pitch": "Restore a ruined Roman farm into a grand estate.", "icon": "res://assets/more_games/farmus.png",
		"google_play": "com.slowsunday.farmusmaximus", "app_store": "6840202491", "steam": 1001},
	{"id": "fishus", "name": "Fishus Maximus", "pitch": "Fish the Bay of Naples in AD 72.", "icon": "res://assets/more_games/fishus.png",
		"google_play": "com.slowsunday.fishusmaximus", "app_store": "", "steam": 0},
	{"id": "mosaicus", "name": "Mosaicus Maximus", "pitch": "Design Roman mosaic floors and lay every stone yourself.", "icon": "res://assets/more_games/mosaicus.png",
		"google_play": "com.slowsunday.mosaicusmaximus", "app_store": "6840202871", "steam": 1003},
	{"id": "legionus", "name": "Legionus Maximus", "pitch": "Steer a Roman legion through barbarian hordes.", "icon": "res://assets/more_games/legionus.png",
		"google_play": "com.slowsunday.legionusmaximus", "app_store": "6840203028", "steam": 0},
]

## Pages the cards opened, in place of a browser.
var _opened: Array = []
var _was_listed: Callable
var _was_open: Callable


## Lists the given games as the others on this store, and keeps the pages cards open instead of opening them.
func _listing(games: Array) -> void:
	if not _was_listed.is_valid():
		_was_listed = MoreGamesPanel.listed
		_was_open = MoreGamesPanel.open_url
	MoreGamesPanel.listed = func() -> Array: return games
	_opened.clear()
	MoreGamesPanel.open_url = func(url: String) -> void: _opened.append(url)


func _done() -> void:
	MoreGamesPanel.listed = _was_listed
	MoreGamesPanel.open_url = _was_open
	_was_listed = Callable()
	_was_open = Callable()
	for p in Nav.ui.find_children("*", "MoreGamesPanel", true, false):
		p.free()
	TranslationServer.set_locale("en")
	UiTheme.use_language()


func _the_others() -> Array:
	return MoreGames.others("mosaicus", "google_play", GAMES)


func test_the_game_leaves_itself_out() -> void:
	var ids := _the_others().map(func(g: Dictionary) -> String: return g["id"])
	check(ids == ["farmus", "fishus", "legionus"], "on Google Play the other three are listed and Mosaicus is not (%s)" % [ids])
	ids = MoreGames.others("mosaicus", "app_store", GAMES).map(func(g: Dictionary) -> String: return g["id"])
	check(ids == ["farmus", "legionus"], "a game without its App Store id is left out there (%s)" % [ids])
	ids = MoreGames.others("mosaicus", "steam", GAMES).map(func(g: Dictionary) -> String: return g["id"])
	check(ids == ["farmus"], "and one whose Steam app id is 0 is left out on Steam (%s)" % [ids])
	var real := MoreGames.load_games().map(func(g: Dictionary) -> String: return g["id"])
	check(real.size() == 4 and "mosaicus" in real and MoreGamesPanel.SELF == "mosaicus", "the list holds all four games and this game knows its own id")
	check(MoreGames.others(MoreGamesPanel.SELF, "google_play").all(func(g: Dictionary) -> bool: return g["id"] != "mosaicus"), "the real list leaves Mosaicus out")


func test_each_store_has_its_own_link() -> void:
	var game: Dictionary = GAMES[0]
	check(MoreGames.url_for(game, "google_play") == "https://play.google.com/store/apps/details?id=com.slowsunday.farmusmaximus", "Google Play links to its package's page")
	check(MoreGames.url_for(game, "app_store") == "https://apps.apple.com/app/id6840202491", "the App Store links to its app id's page")
	check(MoreGames.url_for(game, "steam") == "https://store.steampowered.com/app/1001/", "Steam links to its app's store page")
	var blank := {"id": "blank", "google_play": "", "app_store": "", "steam": 0}
	for on in ["google_play", "app_store", "steam"]:
		check(MoreGames.url_for(blank, on) == "", "a game not yet on %s has no link there" % on)
	check(MoreGames.url_for(game, "elsewhere") == "", "nor anywhere unknown")


func test_a_card_opens_the_steam_client_while_steam_runs() -> void:
	var game: Dictionary = MoreGames.others("mosaicus", "steam", GAMES)[0]
	check(MoreGamesPanel.page_for(game, "steam", true) == "steam://store/1001", "on Steam with the client running the card opens the page in it")
	check(MoreGamesPanel.page_for(game, "steam", false) == "https://store.steampowered.com/app/1001/", "without it, the store page in the browser")
	var play: Dictionary = _the_others()[0]
	check(MoreGamesPanel.page_for(play, "google_play", true) == play["url"], "a phone opens the store's own link")


func test_the_title_offers_more_games_only_when_another_game_is_on_this_store() -> void:
	_listing([])
	await _go("title")
	check(_button(Nav.ui, "More games") == null, "with no other game on this store the title has no More games")
	_listing(_the_others())
	await _go("title")
	var more := _button(Nav.ui, "More games")
	var settings := _button(Nav.ui, "Settings")
	check(more != null, "with other games the title offers More games")
	if more and settings:
		check(more.get_parent() == settings.get_parent() and more.get_index() == settings.get_index() + 1, "beside Settings")
		more.pressed.emit()
		check(_panel() != null, "and it opens the window of games")
	_done()


func test_the_window_has_a_card_for_each_other_game() -> void:
	_listing(_the_others())
	var panel := MoreGamesPanel.open(Nav.ui)
	await get_tree().process_frame
	var cards := panel.find_children("Card_*", "MarginContainer", true, false)
	check(cards.size() == 3, "one card for each of the other three games (%d)" % cards.size())
	check(_label(panel, "More from Slow Sunday Games") != null, "under its heading")
	var names := []
	for card in cards:
		for l: Label in card.find_children("*", "Label", true, false):
			names.append(l.text)
	check("Farmus Maximus" in names and "Legionus Maximus" in names and not "Mosaicus Maximus" in names, "each named, leaving this game out (%s)" % [names])
	check(tr("Fish the Bay of Naples in AD 72.") in names, "with its pitch")
	var widths := cards.map(func(c: Control) -> float: return c.size.x)
	check(widths.all(func(w: float) -> bool: return w == widths[0]), "the cards are as wide as each other (%s)" % [widths])
	var buttons := cards[1].find_children("*", "Button", true, false)
	check(buttons.size() == 1, "a card is a single button")
	if buttons.size() == 1:
		buttons[0].pressed.emit()
	check(_opened == ["https://play.google.com/store/apps/details?id=com.slowsunday.fishusmaximus"], "pressing it opens that game's page (%s)" % [_opened])
	check(Nav.close_top() and panel.is_queued_for_deletion(), "Escape, the pad's B and a phone's back gesture close it")
	_done()


func test_the_icons_keep_their_pixels_crisp() -> void:
	for k in range(1, 11):
		var screen := MoreGamesPanel.icon_size(k) * k
		var crisp := [64.0, 128.0, 256.0, 512.0, 768.0, 1024.0].any(func(s: float) -> bool: return absf(screen - s) < 0.001)
		check(crisp, "at %d times the 256 pixel icon is drawn %.2f pixels across, a whole multiple or fraction of it" % [k, screen])


func test_the_window_and_the_title_fit_the_smallest_interface_in_every_language() -> void:
	_listing(_the_others())
	var was := [get_window().size, Settings.ui_scale_step, Nav.phone, Nav.phone_preview]
	await _go("title")
	var bad := []
	for phone in [false, true]:
		Nav.phone = phone
		Nav.phone_preview = phone
		get_window().size = Vector2i(1212, 540) if phone else Vector2i(1920, 1080)
		Settings.ui_scale_step = 0 if phone else 2
		Nav.refit()
		UiTheme.fit_touch()
		for loc in TranslationServer.get_loaded_locales():
			TranslationServer.set_locale(loc)
			UiTheme.use_language()
			Nav.current._show_menu()
			var panel := MoreGamesPanel.open(Nav.ui)
			for k in 2:
				await get_tree().process_frame
			var room := Nav.ui_size()
			var where := "%s %s" % ["phone" if phone else "480 by 270", loc]
			if Nav.current._menu.size.x > room.x:
				bad.append("%s title %d wide" % [where, Nav.current._menu.size.x])
			if panel.size.x > room.x or panel.size.y > room.y:
				bad.append("%s window %s" % [where, panel.size])
			if phone:
				var finger := float(Nav.touch_px())
				for b: Button in panel.find_children("*", "Button", true, false):
					if b.size.x < finger or b.size.y < finger:
						bad.append("%s button %s" % [where, b.size])
			panel.free()
	check(bad.is_empty(), "the title and the window of games fit the smallest interface and a phone in every language, with fingertip buttons on the phone (%s)" % ["; ".join(bad.slice(0, 4))])
	get_window().size = was[0]
	Settings.ui_scale_step = was[1]
	Nav.phone = was[2]
	Nav.phone_preview = was[3]
	Nav.refit()
	UiTheme.fit_touch()
	_done()
	await _go("title")


func test_every_pitch_is_translated_and_the_names_are_not() -> void:
	var f := FileAccess.open(SHEET, FileAccess.READ)
	var header := f.get_csv_line()
	var rows := {}
	while not f.eof_reached():
		var line := f.get_csv_line()
		if line.size() == header.size():
			rows[line[0]] = line
	for game in MoreGames.load_games():
		var row: PackedStringArray = rows.get(str(game["pitch"]), PackedStringArray())
		check(row.size() == header.size() and not Array(row).any(func(t: String) -> bool: return t.strip_edges() == ""), "%s's pitch is in the strings sheet in every language" % game["name"])
		check(not rows.has(str(game["name"])), "%s's name is not translated" % game["name"])
	for key in ["More games", "More from Slow Sunday Games"]:
		check(rows.has(key), "%s is in the strings sheet" % key)


func _panel() -> MoreGamesPanel:
	for p: MoreGamesPanel in Nav.ui.find_children("*", "MoreGamesPanel", true, false):
		if not p.is_queued_for_deletion():
			return p
	return null


func _go(screen: String) -> void:
	Nav.go(screen)
	while Nav.current_name != screen or Nav._busy:
		await get_tree().process_frame
	for k in 2:
		await get_tree().process_frame


func _button(node: Node, text: String) -> Button:
	for b: Button in node.find_children("*", "Button", true, false):
		if not b.is_queued_for_deletion() and b.is_visible_in_tree() and (b.text == text or b.text == tr(text)):
			return b
	return null


func _label(node: Node, text: String) -> Label:
	for l: Label in node.find_children("*", "Label", true, false):
		if not l.is_queued_for_deletion() and (l.text == text or l.text == tr(text)):
			return l
	return null
