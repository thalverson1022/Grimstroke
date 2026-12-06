extends "res://tests/p7_explicit_suspend_test.gd"

func run() -> void:
	var game = load("res://scenes/game_root.tscn").instantiate()
	root.add_child(game)
	await screen_settled(game)
	var state = root.get_node("BuildState")
	for dimensions in [Vector2i(1280, 720), Vector2i(960, 540)]:
		await size_to(dimensions)
		var town = await fresh_town(game)
		await click(town.find_child("BlacksmithDestination", true, false))
		var cadence: Tween = town._forge_anvil_cadence
		check(cadence != null and town._forge_anvil_players.size() == 2, "Forge visits schedule a double strike")
		if cadence != null: cadence.pause()
		for beat in 3:
			check(state.blacksmith_intro_beat == beat and town._blacksmith_story.visible and not town._main_panel.visible and not town.shared_drawers.inventory.is_open, "dwarf story precedes Forge")
			check(town._blacksmith_story._story_label.text == town.BLACKSMITH_STORIES[beat], "exact dwarf story at Blacksmith")
			await shot("forge_story_%d_%d" % [beat, dimensions.x])
			town._blacksmith_story.proceed_pressed.emit()
			town._blacksmith_story.proceed_pressed.emit()
			check(state.blacksmith_intro_beat == beat + 1, "duplicate Proceed guarded")
			await settle()
			check(SaveSystem.suspend_run(state) and SaveSystem.resume_run_result(state).status == "loaded" and state.blacksmith_intro_beat == beat + 1, "Blacksmith story persists")
			await settle()
		check(not town._blacksmith_story.visible and town.find_child("ForgeInterface", true, false) != null and town.shared_drawers.inventory.is_open, "Forge and Inventory revealed")
		check(town._forge_anvil_cadence == cadence, "Forge introduction does not restart the strike schedule")
		await shot("forge_after_story_%d" % dimensions.x)
		await click(town._back)
		check(town._forge_anvil_cadence == null and town._forge_anvil_players.all(func(player): return not player.playing),
			"leaving Forge cancels its strikes and tails")
		await click(town.find_child("BlacksmithDestination", true, false))
		check(not town._blacksmith_story.visible and state.alchemist_intro_beat == 0, "independent introductions do not replay")
		_check_forge_double_strike(town)
		await settle()
	print("Blacksmith story: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	game.queue_free()
	await process_frame
	quit(1 if failed else 0)


func _check_forge_double_strike(town) -> void:
	var players: Array = town._forge_anvil_players
	var cadence: Tween = town._forge_anvil_cadence
	if players.size() != 2 or cadence == null: return
	var first: AudioStreamPlayer = players[0]
	var second: AudioStreamPlayer = players[1]
	check(first.stream != null and second.stream == first.stream and first.bus == &"Effects"
		and second.bus == &"Effects" and second.volume_db < first.volume_db and first.volume_db <= -20.0,
		"both quiet strikes share the mixed cue and use Sound Effects")
	cadence.pause()
	cadence.custom_step(town.FORGE_ANVIL_FIRST_DELAY - cadence.get_total_elapsed_time() + 0.04)
	check(first.playing and not second.playing, "first strike plays separately")
	cadence.custom_step(town.FORGE_ANVIL_HIT_SPACING)
	check(first.playing and second.playing and town._forge_anvil_cadence != cadence,
		"second strike overlaps the first and schedules the next pair")
	town.navigate_destination("")
	check(town._forge_anvil_cadence == null and not first.playing and not second.playing,
		"leaving during the double strike stops both voices immediately")
