extends "res://tests/p7_persistent_drawers_test.gd"
## Reproducible rendered timings; isolated P7 runner and synthetic saves only.
## Sync time separates main-thread work from the deliberately slower UI fades.
var timings: Array[Dictionary] = []

func sample(label: String, action: Callable, moving: Callable) -> void:
	await process_frame
	var start := Time.get_ticks_usec()
	action.call()
	var sync_ms := (Time.get_ticks_usec() - start) / 1000.0
	var previous := start
	var frames: Array[float] = []
	while true:
		await process_frame
		var now := Time.get_ticks_usec()
		frames.append((now - previous) / 1000.0)
		previous = now
		if not moving.call(): break
		if now - start > 10000000:
			check(false, label + " finishes within ten seconds")
			break
	frames.sort()
	var row := {"action": label, "sync_ms": sync_ms, "elapsed_ms": (previous - start) / 1000.0,
		"max_frame_ms": frames.back(), "p95_frame_ms": frames[mini(frames.size() - 1, int(frames.size() * 0.95))], "frames": frames.size()}
	timings.append(row)
	print("NAV_TIMING ", JSON.stringify(row))
	await settle()

func screen_moving(game) -> bool:
	return game._transition_input_blocker != null and game._transition_input_blocker.visible

func talent_moving(talents) -> bool:
	return UI_MOTION.active(talents) or UI_MOTION.active(talents._destination)

func run() -> void:
	check(DisplayServer.get_name() != "headless", "timing check uses actual renderer")
	check(SaveSystem.save_path != SaveSystem.SAVE_PATH, "navigation timing profile isolated")
	var game = load("res://scenes/game_root.tscn").instantiate()
	root.add_child(game)
	await settle()
	var state = root.get_node("BuildState")
	await sample("title_to_class", func(): game._on_new_game_pressed(445566), func(): return screen_moving(game))
	var registry := BuildContentRegistry.adventure()
	state.introduction_pending = false
	state.set_class(registry.classes["class.rogue"])
	await sample("class_to_subclass", func(): game._show_subclass_select(), func(): return screen_moving(game))
	state.select_tree(registry.trees["tree.bladedancer"])
	await sample("subclass_to_town_with_initial_save", func(): game._on_subclass_select_advanced(), func(): return screen_moving(game))
	var town = game._current_screen
	state.earned_talent_points = 5
	state.ranked_build.set_budget(5)
	await sample("town_build_edit_save", func(): state.build_changed.emit(), func(): return false)
	var gear_id: int = game._drawer_layer.gear_panel.get_instance_id()
	for cycle in 3:
		for destination in ["Shop", "", "Blacksmith", "", "Tavern", ""]:
			await sample("town_" + str(cycle) + "_to_" + ("hub" if destination == "" else destination), func(): town.navigate_destination(destination), func(): return town._navigation_busy)
		await sample("talents_open_" + str(cycle), func(): town._show_talents(), func(): return talent_moving(town._talents))
		check(town._talents.visible, "talents open")
		await sample("talents_close_" + str(cycle), func(): town._talents.close_overlay(), func(): return talent_moving(town._talents))
		check(not town._talents.visible, "talents return to town")
	check(gear_id == game._drawer_layer.gear_panel.get_instance_id(), "navigation preserves persistent drawer presenter")
	town.show_destination("Shop")
	await settle()
	await shot("navigation_shop")
	await sample("shop_talents_open", func(): town._show_talents(), func(): return talent_moving(town._talents))
	await shot("navigation_talents")
	await sample("shop_talents_close", func(): town._talents.close_overlay(), func(): return talent_moving(town._talents))
	check(town.destination == "Shop" and game._drawer_layer.inventory.fixed_open, "talent return restores fixed inventory")
	var old_path: String = SaveSystem.save_path
	SaveSystem.save_path = "res://reports/navigation_missing/path/save.json"
	state.build_changed.emit()
	check(town._save_dirty and town._retry_save.visible, "failed edit save stays retryable")
	town.navigate_destination("")
	check(town.destination == "Shop" and not town._navigation_busy, "failed save blocks leaving")
	SaveSystem.save_path = old_path
	await sample("town_failed_save_retry", func(): town._retry_pending_save(), func(): return false)
	check(not town._save_dirty, "retry commits edit")
	var report := FileAccess.open(SaveSystem.save_path.get_base_dir().path_join("navigation_timings.json"), FileAccess.WRITE)
	report.store_string(JSON.stringify(timings, "\t"))
	report.close()
	game.queue_free()
	await process_frame
	print("Phase7 navigation timing: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)
