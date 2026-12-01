extends "res://tests/p7_m2_t3b_ui_test.gd"
## Role sizes must share a floor at both supported resolutions.
func run() -> void:
	var canvas := Control.new()
	root.add_child(canvas)
	canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var stage = load("res://scripts/ui/combat_stage.gd").new()
	canvas.add_child(stage)
	stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var floor_line := ColorRect.new()
	floor_line.color = Color(0.7, 0.6, 0.3, 0.6)
	floor_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(floor_line)
	for dimensions in [Vector2i(1280,720), Vector2i(960,540)]:
		await size_to(dimensions)
		for enemy in ["Tavern Bouncer", "Bog Rat", "Swamp Hydra", "The Bell-Tower Revenant"]:
			var normal_foot := 0.0
			var normal_top := 0.0
			for role in ["normal", "captain", "elite", "boss"]:
				stage.configure("Rogue", enemy, "", role)
				await process_frame
				var sprite: TextureRect = stage._enemy_sprite
				var top: float = stage.enemy_actor_anchor.position.y + stage._sprite_render_top_left(sprite).y
				var foot_y: float = sprite.size.y if stage._is_static_enemy_visual() else stage.PEASANT_VISIBLE_BOUNDS.end.y
				var foot: float = top + foot_y * sprite.scale.y
				if role == "normal":
					normal_foot = foot
					normal_top = top
				else:
					check(absf(foot - normal_foot) < 0.01, "%s %s retains normal foot baseline at %d" % [enemy, role, dimensions.x])
					check(top < normal_top, "%s %s grows upward" % [enemy, role])
				if role == "boss":
					floor_line.position = Vector2(0, normal_foot)
					floor_line.size = Vector2(canvas.size.x, 1)
					await shot("enemy_floor_%s_%d" % [enemy.to_snake_case().replace(" ", "_"), dimensions.x])
	canvas.queue_free()
	await process_frame
	print("Phase7 enemy floor: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)
