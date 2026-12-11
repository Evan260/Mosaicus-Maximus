extends "res://tests/test_case.gd"
## Google Play's rating card: the workshop asks at chapter 2's opening and at the tenth floor, once each, only when no letter
## or window is open, and a computer asks nothing.

const TEST_PATH := "user://test_review.cfg"


class FakePhone:
	var asked := 0

	func ask_for_review() -> void:
		asked += 1


func _enter(phone: FakePhone) -> void:
	PhoneReview.phone = phone
	PhoneReview.path = TEST_PATH
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PATH))


func _leave(was: Object, was_path: String) -> void:
	PhoneReview.phone = was
	PhoneReview.path = was_path
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PATH))


func _workshop() -> void:
	Nav.go("workshop")
	while Nav.current_name != "workshop" or Nav._busy:
		await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame


func _fresh(chapter: int, floors: int) -> void:
	Game.new_game("Rating")
	Game.state["guide_off"] = true
	Game.state["story_seen"].append("intro")
	for n in range(2, chapter + 1):
		Story.unlock(Game.state, n)
	for _i in floors:
		(Game.state["floors"] as Array).append({"stars": 3})


func test_the_moments_follow_the_story() -> void:
	check(Story.review_moment({"chapter": 1, "floors": [{}, {}, {}]}) == "", "nothing is asked in chapter 1 with a few floors done")
	check(Story.review_moment({"chapter": 2, "floors": [{}]}) == "chapter_2", "chapter 2 is the early moment")
	check(Story.review_moment({"chapter": 2, "floors": range(10)}) == "floors_10", "the tenth floor is the later one")


func test_chapter_2_asks_once() -> void:
	var was := PhoneReview.phone
	var was_path := PhoneReview.path
	var phone := FakePhone.new()
	_enter(phone)
	_fresh(1, 3)
	await _workshop()
	check(phone.asked == 0, "nothing is asked before chapter 2")
	_fresh(2, 4)
	await _workshop()
	check(phone.asked == 1, "the workshop asks once with chapter 2 open (%d)" % phone.asked)
	await _workshop()
	check(phone.asked == 1, "coming back to the workshop does not ask again (%d)" % phone.asked)
	_leave(was, was_path)
	Game.new_game("Test")


func test_the_tenth_floor_asks_once() -> void:
	var was := PhoneReview.phone
	var was_path := PhoneReview.path
	var phone := FakePhone.new()
	_enter(phone)
	_fresh(2, 9)
	PhoneReview.ask("chapter_2")
	phone.asked = 0
	await _workshop()
	check(phone.asked == 0, "nine floors ask nothing more")
	_fresh(2, 10)
	await _workshop()
	check(phone.asked == 1, "the tenth floor asks once (%d)" % phone.asked)
	await _workshop()
	check(phone.asked == 1, "and not again (%d)" % phone.asked)
	_leave(was, was_path)
	Game.new_game("Test")


func test_a_waiting_letter_holds_the_card_back() -> void:
	var was := PhoneReview.phone
	var was_path := PhoneReview.path
	var phone := FakePhone.new()
	_enter(phone)
	_fresh(1, 4)
	Game.state["reputation"] = int(Data.chapter(2)["reputation"])
	await _workshop()
	check(phone.asked == 0, "the chapter's letter is on screen, so nothing is asked yet")
	Nav.close_top()
	await get_tree().process_frame
	await get_tree().process_frame
	check(phone.asked == 1, "closing the letter brings the calm workshop, and the ask (%d)" % phone.asked)
	_leave(was, was_path)
	Game.new_game("Test")


func test_a_computer_asks_nothing() -> void:
	var was := PhoneReview.phone
	var was_path := PhoneReview.path
	PhoneReview.phone = null
	PhoneReview.path = TEST_PATH
	check(not PhoneReview.ask("chapter_2"), "ask is false with no phone")
	check(not FileAccess.file_exists(TEST_PATH), "and keeps nothing")
	_leave(was, was_path)
