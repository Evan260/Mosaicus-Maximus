extends "res://tests/test_case.gd"
## Anonymous play stats: which copies report and under which channel, the player's code, what a report holds and how
## it is capped, the start flag, the setting turned off, milestones kept until the server takes them, time across a
## sleep, the wait for the last report when quitting, the milestones a workshop has reached, and Awards handing them over.

const CACHE := "user://test_play.cfg"
const STORE_CACHE := "user://test_play_store.cfg"

var _bodies: Array[Dictionary] = []
var _answers: Array[Callable] = []
var _now := 0
var _allowed := true


## Play stats with a cache of their own, a clock moved by hand, and a fake server that keeps each report and waits to
## be answered.
func _stats() -> PlayStats:
	_forget()
	_bodies.clear()
	_answers.clear()
	_now = 0
	_allowed = true
	return _another()


## Another run's play stats on the same cache, clock and server.
func _another() -> PlayStats:
	var play := PlayStats.new()
	play.cache_path = CACHE
	play.send = func(body: Dictionary, done: Callable) -> void:
		_bodies.append(body)
		_answers.append(done)
	play.allowed = func() -> bool: return _allowed
	play.ticks = func() -> int: return _now
	return play


func _advance(play: PlayStats, seconds: float) -> void:
	_now += int(seconds * 1_000_000.0)
	play.tick()


func _forget() -> void:
	for path in [CACHE, STORE_CACHE]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)


func _names(milestones: Array) -> String:
	return ",".join(PackedStringArray(milestones))


func _sent_in_file() -> String:
	var cfg := ConfigFile.new()
	cfg.load(CACHE)
	return _names(cfg.get_value("play", "sent", []))


func test_the_channel_follows_the_exports_features() -> void:
	_forget()
	check(PlayStats.channel_of([], false, CACHE) == "steam", "a plain desktop export is the Steam copy")
	check(PlayStats.channel_of(["demo"], false, CACHE) == "steam_demo", "the demo feature is the Steam demo")
	check(PlayStats.channel_of(["web_store"], false, CACHE) == "website", "the web_store feature is the website's copy")
	check(PlayStats.channel_of([], true, CACHE) == "steam" and PlayStats.channel_of(["demo"], true, CACHE) == "steam_demo",
		"an itch.txt beside a Steam copy changes nothing, since only a website build can be itch.io's")
	var play := _stats()
	var code := play.player()
	check(PlayStats.channel_of(["web_store"], true, CACHE) == "itch", "a website build with itch.txt beside it is the itch.io copy")
	var cfg := ConfigFile.new()
	cfg.load(CACHE)
	check(str(cfg.get_value("play", "channel", "")) == "itch" and play.player() == code, "which play.cfg remembers, keeping the player's key")
	check(PlayStats.channel_of(["web_store"], false, CACHE) == "itch", "so it stays itch.io's after an update has replaced its files")
	check(PlayStats.channel_of([], false, CACHE) == "steam", "but play.cfg alone never makes a Steam copy itch.io's")
	play.features = func() -> Array: return ["web_store"]
	check(play.channel() == "itch", "a copy's own channel follows the same rule")
	play.free()
	_forget()
	var real := _another()
	real.itch_marked = func() -> bool: return true
	check(real.channel() == "steam", "the tests, without the web_store feature, count as Steam (%s)" % real.channel())
	check(not PlayStats.itch_marker_here(), "and no itch.txt lies beside the editor")
	real.free()
	_forget()


func test_only_a_desktop_export_reports_by_itself() -> void:
	check(PlayStats.reports_on([], ""), "a desktop export reports")
	check(not PlayStats.reports_on(["android"], "http://127.0.0.1:8000/") and not PlayStats.reports_on(["ios"], "http://127.0.0.1:8000/"),
		"a phone never does, even pointed at a server")
	check(not PlayStats.reports_on(["editor", "debug"], ""), "nor the editor or a debug build")
	check(PlayStats.reports_on(["editor", "debug"], "http://127.0.0.1:8000/"), "unless --play-stats-url points them at a server")
	check(not PlayStats.active_here() and Awards.play == null, "so the tests themselves send nothing")
	check(PlayStats.url() == "https://slowsundaygames.com/api/slowsunday/", "reports go to slowsundaygames.com (%s)" % PlayStats.url())


func test_the_player_code_is_the_hash_of_a_key_kept_between_runs() -> void:
	var play := _stats()
	var code := play.player()
	var cfg := ConfigFile.new()
	cfg.load(CACHE)
	var key := str(cfg.get_value("play", "key", ""))
	check(key.length() == 64 and key == key.to_lower() and key.is_valid_hex_number(), "the key is 64 lower-case hex characters, kept in play.cfg (%s)" % key)
	check(code == ("play|" + key).sha256_text() and code.length() == 64 and code == code.to_lower(), "the code is the SHA-256 of play| and the key (%s)" % code)
	check(code != key, "so the key itself never leaves the computer")
	var next := _another()
	check(next.player() == code, "the next run gives the same code")
	next.free()
	play.free()
	_forget()


func test_a_report_holds_the_contracts_fields() -> void:
	var play := _stats()
	play.reach("ach:first_floor")
	_advance(play, 7.6)
	play.report()
	var body := _bodies[0]
	var keys := body.keys()
	keys.sort()
	check(keys == ["channel", "focused", "game", "milestones", "player", "seconds", "start", "version"], "a report holds exactly the contract's fields (%s)" % str(keys))
	check(body["game"] == "mosaicus" and body["channel"] == "steam" and body["player"] == play.player(), "the game, the channel and the player's code")
	var version := str(body["version"])
	var allowed_letters := Array(version.split("")).all(func(c: String) -> bool: return c.is_valid_int() or (c >= "a" and c <= "z") or (c >= "A" and c <= "Z") or c in [".", "+", "-"])
	check(version == str(ProjectSettings.get_setting("application/config/version")) and version.length() <= 20 and allowed_letters, "the game's version (%s)" % version)
	check(body["start"] is bool and body["seconds"] is int and body["focused"] is int and body["milestones"] is Array, "each field is of its contract's type")
	check(body["seconds"] == 7 and body["focused"] == 7 and _names(body["milestones"]) == "ach:first_floor", "the whole seconds played and the milestones waiting (%s)" % str(body))
	play.free()
	_forget()


func test_a_report_caps_its_time_and_milestones() -> void:
	var play := _stats()
	for i in 500:
		_advance(play, 9.0)
	for i in 60:
		play.reach("stage:%02d-test" % i)
	play.report()
	check(_bodies[0]["seconds"] == PlayStats.MAX_SECONDS and _bodies[0]["focused"] == PlayStats.MAX_SECONDS, "time past an hour waiting is dropped (%d)" % _bodies[0]["seconds"])
	check((_bodies[0]["milestones"] as Array).size() == PlayStats.MAX_MILESTONES, "a report carries at most 50 milestones")
	_answers[0].call(200)
	play.report()
	check((_bodies[1]["milestones"] as Array).size() == 10 and _bodies[1]["seconds"] == 0, "the rest go with the next report, with no time counted twice")
	play.free()
	_forget()


func test_start_stays_true_until_a_report_is_accepted() -> void:
	var play := _stats()
	play.report()
	check(_bodies[0]["start"] == true and _bodies[0]["seconds"] == 0, "the first report says the game started, with no time yet")
	play.report()
	check(_bodies.size() == 1, "a report waits for the last one's answer")
	_answers[0].call(0)
	play.report()
	check(_bodies[1]["start"] == true, "an unreachable server leaves start true")
	_answers[1].call(429)
	play.report()
	check(_bodies[2]["start"] == true, "and so does a refusal")
	_answers[2].call(200)
	play.report()
	check(_bodies[3]["start"] == false, "once one is accepted, the run's later reports say false")
	play.notification(NOTIFICATION_WM_CLOSE_REQUEST)
	check(_bodies.size() == 4, "closing the window sends nothing more while a report waits for its answer")
	_answers[3].call(200)
	play.notification(NOTIFICATION_WM_CLOSE_REQUEST)
	check(_bodies.size() == 5, "and otherwise sends one more report")
	play.free()
	_forget()


func test_turning_the_setting_off_sends_nothing_and_drops_what_waits() -> void:
	var play := _stats()
	play.reach("ach:first_floor")
	_advance(play, 30.0)
	_allowed = false
	play.report()
	check(_bodies.is_empty(), "nothing is sent while the setting is off")
	_advance(play, 30.0)
	play.reach("ach:floors_10")
	play.notification(NOTIFICATION_WM_CLOSE_REQUEST)
	check(_bodies.is_empty(), "not even as the window closes")
	_allowed = true
	play.report()
	check(_bodies.size() == 1 and _bodies[0]["seconds"] == 0 and (_bodies[0]["milestones"] as Array).is_empty(), "turned on again, nothing from before or while it was off goes (%s)" % str(_bodies[0]))
	play.free()
	_forget()
	var was := Settings.play_stats
	var real := PlayStats.new()
	Settings.play_stats = false
	var off: bool = real.allowed.call()
	Settings.play_stats = true
	check(not off and real.allowed.call(), "the setting is what decides")
	Settings.play_stats = was
	real.free()


func test_the_setting_shows_on_a_computer_only() -> void:
	var was := [SettingsPanel.tab, Nav.phone]
	SettingsPanel.tab = "Gameplay"
	for phone in [false, true]:
		Nav.phone = phone
		var panel := SettingsPanel.open(Nav.ui)
		var texts := panel.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)
		var shown: bool = "Share anonymous play stats" in texts and "Sends how long you play and how far you get, with nothing about who you are." in texts
		check(shown != phone, "Share anonymous play stats and its line %s on a %s" % ["show" if not phone else "are left out", "phone" if phone else "computer"])
		panel.queue_free()
		await get_tree().process_frame
	SettingsPanel.tab = was[0]
	Nav.phone = was[1]


func test_milestones_count_as_sent_only_after_a_200() -> void:
	var play := _stats()
	play.reach("ach:first_floor")
	play.report()
	_answers[0].call(429)
	check(_sent_in_file() == "", "a refused report marks nothing as sent")
	play.report()
	check(_names(_bodies[1]["milestones"]) == "ach:first_floor", "so the next report carries it again")
	_answers[1].call(200)
	check(_sent_in_file() == "ach:first_floor", "a 200 keeps it in play.cfg as sent")
	play.reach("ach:first_floor")
	play.report()
	check((_bodies[2]["milestones"] as Array).is_empty(), "and it is never queued again")
	_answers[2].call(200)
	var next := _another()
	next.reach("ach:first_floor")
	next.report()
	check((_bodies[3]["milestones"] as Array).is_empty(), "nor in the next run")
	next.free()
	play.free()
	_forget()


func test_a_sleep_is_not_counted() -> void:
	var play := _stats()
	_advance(play, 2.0)
	_advance(play, 30.0)
	_advance(play, 3.0)
	play.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	_advance(play, 4.0)
	play.notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	_advance(play, 1.0)
	play.report()
	check(_bodies[0]["seconds"] == 10, "a gap over 10 seconds, the computer asleep, is left out (%d)" % _bodies[0]["seconds"])
	check(_bodies[0]["focused"] == 6, "and time behind other windows counts as played but not focused (%d)" % _bodies[0]["focused"])
	play.free()
	_forget()


func test_quitting_waits_for_the_last_report_at_most_two_seconds() -> void:
	var play := _stats()
	add_child(play)
	_answers[0].call(200)
	var done := [false]
	var quit := func() -> void:
		await play.last_report()
		done[0] = true
	quit.call()
	await get_tree().process_frame
	check(_bodies.size() == 2 and not done[0], "quitting sends one more report and waits for its answer")
	_answers[1].call(200)
	await get_tree().process_frame
	await get_tree().process_frame
	check(done[0], "and goes on as soon as the answer comes")
	done[0] = false
	quit.call()
	_now += PlayStats.LAST_WAIT_USEC - 1000
	await get_tree().process_frame
	check(not done[0], "a server slow to answer is waited for up to two seconds")
	_now += 2000
	await get_tree().process_frame
	await get_tree().process_frame
	check(done[0], "but no longer, so a server that cannot be reached never holds the game open")
	_answers[2].call(0)
	done[0] = false
	_allowed = false
	quit.call()
	check(done[0] and _bodies.size() == 3, "with play stats off, quitting sends nothing and does not wait")
	play.queue_free()
	await get_tree().process_frame
	_forget()

func test_a_workshop_reaches_its_stages_in_order() -> void:
	check(PlayStats.STAGES.size() >= 5 and PlayStats.STAGES.size() <= 12, "there are 5 to 12 stages")
	for i in PlayStats.STAGES.size():
		var stage: String = PlayStats.STAGES[i]
		check(stage.begins_with("%02d-" % (i + 1)) and PlayStats.valid("stage:" + stage), "stage %s is numbered in order and taken by the server" % stage)
	var st := Game.defaults()
	check(PlayStats.milestones_of(st, "steam").is_empty(), "the title's empty workshop has reached nothing")
	var steps := [["name", "Test"], ["active_job", {"kind": "commission"}], ["active_job", {"kind": "commission", "stone_paid": true}],
		["floors", [{"day": 1}]], ["chapter", 2], ["chapter", 3], ["chapter", 4]]
	for i in steps.size():
		st[steps[i][0]] = steps[i][1]
		if steps[i][0] == "floors":
			st["active_job"] = {}
		var got := PlayStats.milestones_of(st, "steam")
		check(got.size() == i + 1 and got[-1] == "stage:" + PlayStats.STAGES[i], "%s %s passes stage %d (%s)" % [steps[i][0], str(steps[i][1]), i + 1, _names(got)])
	var dug := Game.defaults()
	dug["name"] = "Test"
	dug["active_job"] = {"kind": "restoration"}
	check(PlayStats.stages_passed(dug) == 3, "a restoration is on the floor as soon as it is taken")


func test_a_workshop_sends_its_achievements_and_the_end_of_the_free_part() -> void:
	var st := Game.defaults()
	st["name"] = "Test"
	st["achievements"] = ["first_floor", "Big Floor!"]
	var got := PlayStats.milestones_of(st, "steam")
	check("ach:first_floor" in got and "ach:big_floor_" in got, "achievements go in lower case, anything else made into _ (%s)" % _names(got))
	for a in Achievements.all():
		check(PlayStats.valid(PlayStats.achievement(str(a["id"]))), "achievement %s makes a milestone the server takes" % a["id"])
	st["demo_over"] = true
	check("demo_end" in PlayStats.milestones_of(st, "steam_demo") and not "trial_end" in PlayStats.milestones_of(st, "steam_demo"), "the Steam demo's end is demo_end")
	check("trial_end" in PlayStats.milestones_of(st, "website") and "trial_end" in PlayStats.milestones_of(st, "itch"), "the end of the website's and itch.io's free part is trial_end")
	var steam := PlayStats.milestones_of(st, "steam")
	check(not "demo_end" in steam and not "trial_end" in steam, "and a demo's workshop carried on in the full game on Steam sends neither")
	check(not PlayStats.valid("") and not PlayStats.valid("Ach:x") and not PlayStats.valid("-x") and not PlayStats.valid("a".repeat(61)), "the server's milestone rule is checked")
	var play := _stats()
	play.reach("Not valid")
	play.report()
	check((_bodies[0]["milestones"] as Array).is_empty(), "and a milestone it would refuse is never queued, so it cannot hold up every report after it")
	play.free()
	_forget()


func test_awards_hand_over_a_real_workshops_milestones() -> void:
	var play := _stats()
	Game.new_game("Test")
	Awards.track_play(play)
	play.report()
	check(_names(_bodies[0]["milestones"]) == "stage:01-new-workshop", "the workshop being played (%s)" % _names(_bodies[0]["milestones"]))
	_answers[0].call(200)
	Game.state["_dev"] = true
	Game.state["floors"] = [{"day": 1}]
	Awards.track_play(play)
	play.report()
	check((_bodies[1]["milestones"] as Array).is_empty(), "but nothing from a workshop made up by a dev option")
	_answers[1].call(200)
	play.free()

	var later := _stats()
	Game.new_game("Saved")
	Game.state["achievements"] = ["first_floor"]
	Game.state["floors"] = [{"day": 1}]
	check(Saves.save(1), "a workshop is saved")
	Game.new_game("Test")
	Awards.reach_saved(later)
	later.report()
	var got := _names(_bodies[0]["milestones"])
	check(got.contains("ach:first_floor") and got.contains("stage:04-first-floor-done"), "and at start, everything the saved workshops reached (%s)" % got)
	Saves.delete(1)
	later.free()

	var bought := _stats()
	var web := WebStore.new()
	web.cache_path = STORE_CACHE
	web.send = func(_endpoint: String, _body: Dictionary, done: Callable) -> void: done.call(200, {"owned": true})
	add_child(web)
	FullGame.cache_path = STORE_CACHE
	FullGame.use_store(web, web.game)
	Awards.track_play(bought)
	bought.report()
	check(FullGame.owned() and "bought" in _bodies[0]["milestones"], "the website's copy once bought or restored")
	FullGame.use_store(null)
	FullGame.cache_path = "user://store.cfg"
	web.queue_free()
	bought.free()
	_forget()
	Game.new_game("Test")
