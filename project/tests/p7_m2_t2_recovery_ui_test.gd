extends SceneTree
var failed := false
var checks := 0
func _initialize() -> void: call_deferred("run")
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failed = true
		push_error("FAILED: " + label)
func run() -> void:
	check(SaveSystem.save_path != SaveSystem.SAVE_PATH and Phase7AdventureBoundary.paths_valid(), "isolated UI persistence paths")
	if failed:
		quit(1)
		return
	var state = root.get_node("BuildState")
	check(SaveSystem.delete_save(), "synthetic UI profile initialized")
	state.reset()
	var registry := BuildContentRegistry.adventure()
	state.set_class(registry.classes["class.rogue"])
	state.select_tree(registry.trees["tree.bladedancer"])
	state.gold = 23
	check(SaveSystem.save_run(state), "committed UI fixture")
	state.gold = 999
	SaveSystem.write_fault = func(stage): return stage == "replacement"
	check(not SaveSystem.save_run(state), "interrupted candidate fixture")
	SaveSystem.write_fault = Callable()
	var game = load("res://scenes/game_root.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game._on_continue_pressed()
	await process_frame
	var dialog := game.get_node_or_null("AdventureRecoveryDialog") as ConfirmationDialog
	check(dialog != null and dialog.visible, "Resume exposes keep-committed recovery confirmation")
	if dialog != null:
		if DisplayServer.get_name() != "headless":
			await create_timer(0.4).timeout
			await RenderingServer.frame_post_draw
			var screenshot := root.get_texture().get_image()
			check(screenshot.save_png(SaveSystem.save_path.get_base_dir().path_join("recovery.png")) == OK, "recovery confirmation screenshot saved")
		dialog.confirmed.emit()
		await process_frame
		check(state.gold == 23 and not FileAccess.file_exists(SaveSystem.save_path + ".tmp"), "confirmed recovery retains committed wallet and resolves candidate")
		check(SaveSystem.save_run(state), "resumed gameplay can save after recovery")
	game.queue_free()
	await process_frame
	print("Phase7 M2 T2 recovery UI: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)
