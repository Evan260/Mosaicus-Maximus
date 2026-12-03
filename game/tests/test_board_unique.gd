extends "res://tests/test_case.gd"
## Two notices on the same board must never show the same person.

var game: Node = Game


func test_nobody_appears_twice_on_the_board() -> void:
	var clashes := []
	for run in 6:
		game.new_game("Unique %d" % run)
		game.state["chapter"] = 1 + run % 4
		for _day in 40:
			Story.morning(game.state)
			var seen := {}
			for j in (game.state["board"] as Array):
				var who := str(j.get("client_name", ""))
				if who != "" and seen.has(who):
					clashes.append("day %d: %s twice" % [int(game.state["day"]), who])
				seen[who] = true
			for j in (game.state["board"] as Array).duplicate():
				Story.refuse(game.state, j)
			Story.end_day(game.state)
	for c in clashes.slice(0, 6):
		print("   ", c)
	check(clashes.is_empty(), "no board shows the same person twice (%d clashes)" % clashes.size())
