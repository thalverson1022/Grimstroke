extends SceneTree
## Focused opt-in actor/effect positioning; synthetic stage only, isolated runner.
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var canvas := Control.new()
	canvas.size = Vector2(1600,900)
	root.add_child(canvas)
	var stage = load("res://scripts/ui/combat_stage.gd").new()
	canvas.add_child(stage)
	await process_frame
	stage.size = canvas.size
	stage._layout_stage()
	var stun: Vector2 = stage.player_status_anchor.position
	var snow: float = stage.player_actor_anchor.position.y + stage._slow_aura_position().y
	var requested := Vector2(-0.65,2.8)
	stage.player_stage_grid = requested
	stage._layout_stage()
	var expected: float = stage._stage_point_for_grid(requested).y - stage._stage_point_for_grid(stage.PLAYER_STAGE_GRID).y
	var passed: bool = is_equal_approx(stage.player_status_anchor.position.y-stun.y, expected) and is_equal_approx(stage.player_actor_anchor.position.y + stage._slow_aura_position().y - snow, expected)
	print("Stage size=", stage.size, " expected=", expected, " stun delta=", stage.player_status_anchor.position.y-stun.y, " snow delta=", stage.player_actor_anchor.position.y + stage._slow_aura_position().y - snow)
	print("Phase7 actor effect anchors: ", "PASS" if passed else "FAIL")
	canvas.queue_free()
	await process_frame
	quit(0 if passed else 1)
