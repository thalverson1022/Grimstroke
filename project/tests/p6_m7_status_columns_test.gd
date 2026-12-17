extends SceneTree
var failed := false
func _initialize() -> void: call_deferred("_run")
func check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		printerr("FAILED: " + message)
func check_row(row: Container) -> void:
	var ids := ["status.poison", "status.shred", "status.penetration", "status.decay", "status.potency"]
	var chips := row.get_children()
	check(chips.size() == ids.size(), "Expected all five debuffs in the same row")
	if chips.size() != ids.size(): return
	for index in ids.size():
		var chip: Control = chips[index]
		check(chip.get_node("Icon").texture == GameIcons.icon_for(ids[index]), "Debuff order matches " + ids[index])
		check(chip.get_node("Text").text == "x0", "Inactive count remains visible")
		check(absf(chip.global_position.y - chips[0].global_position.y) < 1.0, "Debuffs align on one row")
func capture(row: Container, mode: String) -> void:
	for resolution in [Vector2i(1280,720),Vector2i(1600,900),Vector2i(1920,1080)]:
		root.size = resolution
		await process_frame
		await process_frame
		check_row(row)
		if DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://reports/status_columns/%s-%d.png" % [mode,resolution.x])
func _run() -> void:
	DirAccess.make_dir_recursive_absolute("res://reports/status_columns")
	var state = root.get_node("BuildState")
	var game = load("res://scenes/game_root.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game._on_contract_test_pressed(1234,45,"tree.assassin","tree.thief")
	await process_frame
	state.accept_contract_offer()
	var screen = game._current_screen
	screen._contract_overlay.hide()
	screen._map_overlay.hide()
	seed_hud(screen)
	await capture(screen._hud_status_row,"test")
	state.is_test_mode = false
	game._show_combat_screen()
	await process_frame
	screen = game._current_screen
	screen._contract_overlay.hide()
	screen._map_overlay.hide()
	seed_hud(screen)
	await capture(screen._hud_status_row,"adventure")
	game.queue_free()
	await process_frame
	var practice := TrainingRoomCombatView.new()
	root.add_child(practice)
	practice.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await process_frame
	await capture(practice._status_row,"practice")
	practice.queue_free()
	await process_frame
	state.reset()
	print("Debuff row placement: " + ("FAIL" if failed else "PASS"))
	quit(1 if failed else 0)

func seed_hud(screen) -> void:
	screen._set_enemy_hud_display("Status layout fixture",100.0,100,0,0.0)
	screen._enemy_hud.show()
	screen._clear_hud_status_chips()
	CombatStatusIcons.add_timed_defense_chips(null, screen._add_hud_status_chip)
	for id in ["status.poison", "status.shred", "status.decay"]:
		screen._add_hud_status_chip("x0", Color.WHITE, GameIcons.icon_for(id))
