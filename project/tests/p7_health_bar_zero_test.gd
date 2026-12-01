extends "res://tests/p7_m2_t3b_ui_test.gd"
## Last poison tick occurs exactly at the deadline with an unfinished HP tween.
func run() -> void:
	check(SaveSystem.save_path != SaveSystem.SAVE_PATH, "health bar test profile isolated")
	var combat = load("res://scenes/combat/combat_screen.tscn").instantiate()
	root.add_child(combat)
	await settle()
	var bar: ProgressBar = combat._hud_health_bar
	var label: Label = combat._hud_hp_text_label
	bar.reparent(root)
	label.reparent(root)
	combat.hide()
	bar.show()
	label.show()
	var monster: Monster = load("res://data/monsters/tavern_bouncer.tres")
	var presenter := CombatPlaybackPresenter.new()
	root.add_child(presenter)
	presenter.set_hud_widgets(label, bar, null, null, Callable(), Callable())
	for damage in [306.1, 304.5]:
		for skip in [false, true]:
			var result := CombatResolver.CombatResult.new()
			result.duration_ms = 1000
			result.total_damage = damage
			result.is_win = damage >= monster.hp
			var tick := CombatResolver.TickEvent.new()
			tick.time_ms = 1000
			tick.damage = damage
			tick.had_active_stack = true
			result.tick_events.append(tick)
			bar.max_value = monster.hp
			bar.value = monster.hp
			presenter.start(result, monster, false, false, false)
			if skip: presenter.skip()
			else:
				presenter.advance(1.0)
				check(presenter._hp_bar_tween != null, "normal final tick created a bar tween before timeline completion")
			var remaining := maxf(0.0, monster.hp - damage)
			check(is_equal_approx(presenter._hp, remaining), "deadline tick internal HP settles")
			check(is_equal_approx(bar.value, remaining), "bar equals resolved HP immediately on normal/Skip finish")
			check(label.text == "%d/%d" % [ceili(remaining), monster.hp], "label agrees with final bar including fractional surviving HP")
			await process_frame
			check(is_equal_approx(bar.value, remaining), "canceled tween cannot restore old HP next frame")
	# Capture the actual styled HUD bar at exactly zero, independent of story UI.
	bar.value = 0
	label.text = "Tavern Bouncer — 0/305"
	for dimensions in [Vector2i(1280,720),Vector2i(960,540)]:
		await size_to(dimensions)
		bar.position = Vector2(40,120)
		bar.size = Vector2(root.size.x - 80,24)
		label.position = Vector2(40,75)
		await shot("zero_hp_" + str(dimensions.x))
	presenter.queue_free()
	bar.queue_free()
	label.queue_free()
	combat.queue_free()
	await process_frame
	print("Phase7 zero health bar: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)
