extends Node
## Opens the title screen, or the screen named with --screen= for checking it on its own, or a trailer shot. After an
## update's restart it opens where the player was instead, skipping the title unless the player was on it.


func _ready() -> void:
	if Dev.has("run-tests"):
		add_child(load("res://tests/run_tests.gd").new())
		return
	if Dev.has("flow"):
		add_child(load("res://tests/flow_bot.gd").new())
		return
	if Dev.has("bench"):
		add_child(load("res://tests/bench.gd").new())
		return
	if Dev.has("trailer-shot"):
		add_child(load("res://tools/trailer/shots.gd").new())
		return
	if Dev.has("store-caption"):
		add_child(load("res://tools/store/caption.gd").new())
		return
	if Dev.made_up():
		Dev.make_state()
	# A player's launch fades into the title from the loading screen; checks with flags start on the screen unless --boot asks.
	if Dev.args.is_empty() or Dev.has("boot"):
		add_child(load("res://scripts/ui/boot_cover.gd").new())
	Updater.resume_state = _where_now
	# The game quits through Audio, which lets its sounds and work finish first, after an update's restart too.
	Updater.quit_game = Audio.quit
	var back := Updater.take_resume()
	if not back.is_empty():
		_return_to(back)
		return
	var screen := Dev.get_arg("screen", "workshop" if Dev.made_up() or Dev.has("slot") else "title")
	var args := {}
	# --slot=N opens saved workshop N first, as Continue on the title does, and the floor then lays the job on its table.
	if Dev.has("slot") and Saves.load_slot(int(Dev.get_arg("slot"))) and screen == "floor":
		args["job"] = Game.state["active_job"]
	Nav.go.call_deferred(screen, args)


## Where the player is, kept across an update's restart: the screen, the workshop being played, and on the floor its
## view. A window is never open then, since the update's card cannot be pressed while one is.
func _where_now() -> Dictionary:
	var at := {"screen": Nav.current_name, "slot": Saves.slot}
	if Nav.current and Nav.current.has_method("where"):
		at["view"] = Nav.current.where()
	return at


## Opens the screen an update's restart left: the title, or the workshop or the floor of its job from the save it was
## playing. Any other screen opens as its workshop, which the save keeps; a workshop the copy cannot open goes to the title.
func _return_to(back: Dictionary) -> void:
	var screen := str(back.get("screen", ""))
	var view: Dictionary = back["view"] if back.get("view") is Dictionary else {}
	if screen == "title" or not Saves.load_slot(int(back.get("slot", 0))) or Game.in_full_game(int(Game.state["chapter"])):
		Nav.go.call_deferred("title", {})
		return
	var job: Dictionary = Game.state["active_job"]
	if screen == "floor" and not view.is_empty() and not job.is_empty():
		Nav.go.call_deferred("floor", {"job": job, "view": view})
	else:
		Nav.go.call_deferred("workshop", {})
