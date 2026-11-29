extends "res://tests/test_case.gd"
## Achievements on phones: each one earned goes to Google Play Games by its Play id and to Game Center by the game's own
## id, a launch signs in to each once, and the ones already earned are sent again as they are to Steam.

const PLAY := PhoneAchievements.PLAY_GAMES
const CENTER := PhoneAchievements.GAME_CENTER


func _fakes() -> Dictionary:
	return {PLAY: FakeService.new(), CENTER: FakeService.new()}


func test_play_games_gets_the_play_id_and_game_center_the_games_own() -> void:
	var services := _fakes()
	PhoneAchievements.unlock("first_floor", {"first_floor": "CgkIexample"}, services)
	check(services[PLAY].calls == [["unlock_achievement", "CgkIexample"]], "Play Games unlocks the achievement by its Play id (%s)" % [services[PLAY].calls])
	check(services[CENTER].calls == [["unlock_achievement", "first_floor"]], "Game Center by the game's own id (%s)" % [services[CENTER].calls])
	PhoneAchievements.unlock("floors_10", {"floors_10": ""}, services)
	check(services[PLAY].calls.size() == 1, "Play Games skips one whose Play id is still blank")
	check(services[CENTER].calls.back() == ["unlock_achievement", "floors_10"], "while Game Center still gets it")
	PhoneAchievements.unlock("floors_50", {}, {})
	check(PhoneAchievements.found().is_empty(), "a computer reaches neither service, so nothing is sent")


func test_a_launch_signs_in_to_each_service_once() -> void:
	var services := _fakes()
	PhoneAchievements.start(services)
	check(services[PLAY].calls == [["sign_in"]] and services[CENTER].calls == [["sign_in"]], "start signs in to each service once")
	var awards: Node = load("res://scripts/autoload/awards.gd").new()
	var fresh := _fakes()
	awards.phone = fresh
	add_child(awards)
	Game.new_game("Signing in")
	Game.state["achievements"] = ["first_floor"]
	awards.send("first_floor")
	awards._sync()
	var signed := func(s: FakeService) -> int: return s.calls.count(["sign_in"])
	check(signed.call(fresh[PLAY]) == 1 and signed.call(fresh[CENTER]) == 1, "the game signs in once as it starts, not again as it sends")
	awards.free()


func test_the_games_unlock_path_reaches_the_phone() -> void:
	var was: Dictionary = Awards.phone
	var services := _fakes()
	Awards.phone = services
	var play: Dictionary = Data.balance["play_games"]["achievements"]
	var kept: String = play["first_floor"]
	play["first_floor"] = "CgkIexample"
	Game.new_game("Phone laurels")
	check(Awards.may_send(), "a real workshop sends its achievements")
	Awards.send("first_floor")
	check(services[PLAY].calls == [["unlock_achievement", "CgkIexample"]], "an achievement earned reaches Play Games by the Play id in balance.json")
	check(services[CENTER].calls == [["unlock_achievement", "first_floor"]], "and Game Center by its own id")
	Game.state["achievements"] = ["first_floor", "five_stars"]
	services[CENTER].calls.clear()
	Awards._sync()
	check(services[CENTER].calls == [["unlock_achievement", "first_floor"], ["unlock_achievement", "five_stars"]], "every one already earned is sent again, as it is to Steam")
	services[CENTER].calls.clear()
	Game.state["_dev"] = true
	Awards.send("first_floor")
	check(services[CENTER].calls.is_empty(), "a workshop made up by a dev option sends nothing")
	play["first_floor"] = kept
	Awards.phone = was
	Game.new_game("Test")


func test_every_achievement_has_a_play_games_entry() -> void:
	var ids: Array = Achievements.all().map(func(a: Dictionary) -> String: return str(a["id"]))
	var play: Dictionary = Data.value("play_games.achievements", {})
	check(not play.is_empty() and ids.all(func(id: String) -> bool: return play.has(id)), "every achievement has an entry for its Play Games id in balance.json")
	check(play.keys().all(func(id: String) -> bool: return id in ids), "and nothing else does")
	check(play.values().all(func(v: Variant) -> bool: return v is String), "each id is text, blank until the Play Console gives it")


## A phone service that keeps the calls it was given.
class FakeService:
	var calls: Array = []

	func sign_in() -> void:
		calls.append(["sign_in"])

	func unlock_achievement(id: String) -> void:
		calls.append(["unlock_achievement", id])
