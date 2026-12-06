extends "res://tests/p7_m6_t3_ui_test.gd"
## Capture the supplied sprites in the Road combat view, including future bosses
## whose route entry is still guarded by their owning milestone tasks.

const ROAD_SPRITES := {
	"Boarceratops": "Boarceratops.png",
	"Gormac": "troll.png",
	"Ezmerelda": "pixie_queen.png",
	"Yeti Chieftain": "yeti.png",
	"Mysterious Hermit": "hermit.png",
	"Pumacorn": "pumacorn.png",
	"Banshee Harpee": "harpee.png",
	"Ice Queen": "ice_queen.png",
	"White Dragon": "ice_dragon.png",
}


func run() -> void:
	check(SaveSystem.save_path != SaveSystem.SAVE_PATH and Phase7AdventureBoundary.paths_valid(), "isolated Road sprite test profile")
	if failed:
		quit(1)
		return
	var game = load("res://scenes/game_root.tscn").instantiate()
	root.add_child(game)
	await screen_settled(game)
	for dimensions: Vector2i in [Vector2i(1280, 720), Vector2i(960, 540)]:
		await size_to(dimensions)
		await check_road_view(game, dimensions.x)
		if failed:
			break
		if dimensions.x == 1280: check_dragon_dominance(game._current_screen._combat_stage)
	game.queue_free()
	await process_frame
	print("M6 Road sprites: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)


func check_road_view(game, width: int) -> void:
	var town = await prepare_town(game, false, false)
	await pointer(town.find_child("RoadDestination", true, false))
	await pointer(town._road_preview.node_buttons["boarceratops"])
	await pointer(town._road_preview.entry_button)
	await confirmation(town, "MountainDepartureConfirmation", true)
	await screen_settled(game)
	var combat = game._current_screen
	if failed:
		return
	check(combat._hud_name_label.text == "Boarceratops", "normal Road entry opens Boarceratops preparation")
	for enemy_name: String in ROAD_SPRITES:
		if enemy_name != "Boarceratops":
			# Supply presentation alone for unavailable or later encounters, while
			# keeping the real Road scene, HUD, backdrop, Rogue and controls.
			var target := Monster.new()
			target.display_name = enemy_name
			target.combat_role = "boss"
			combat._set_enemy_hud_display(enemy_name, 100000.0, 100000, 0, 0.0)
			combat._refresh_enemy_effect_chips(target)
			combat._update_combat_stage_target(target)
		var backdrop_id: String = {"Boarceratops": "boarceratops", "Gormac": "gormac", "Ezmerelda": "ezmerelda", "Yeti Chieftain": "yeti_chieftain", "Mysterious Hermit": "mysterious_hermit", "Pumacorn": "pumacorn", "Banshee Harpee": "banshee_harpee", "Ice Queen": "finale", "White Dragon": "finale"}[enemy_name]
		combat._tavern_background.texture = combat._road_background_texture(backdrop_id)
		combat._tavern_background.flip_h = backdrop_id == "mysterious_hermit"
		await process_frame
		await check_sprite(combat, enemy_name, width)
	# Exercise production playback as well as static preparation previews.
	var state = root.get_node("BuildState")
	combat._reset_enemy_hud()
	var sequence: Array[Skill] = [load("res://data/skills/stab.tres") as Skill]
	state.set_rotation(sequence)
	state.set_locked(true)
	combat.instant_playback = false
	await pointer(combat._enemy_panel.fight_button())
	await create_timer(1.0).timeout
	var sprite: TextureRect = combat._combat_stage.enemy_actor_anchor.get_node("EnemySprite")
	check(combat._playback_active and sprite.is_visible_in_tree() and sprite.texture != null and sprite.flip_h, "live Road playback retains the left-facing boss")
	await shot("road_playback_%d" % width)
	combat._on_playback_skip_pressed()
	await settle()


func check_sprite(combat, enemy_name: String, width: int) -> void:
	var stage = combat._combat_stage
	var sprite := stage.enemy_actor_anchor.get_node("EnemySprite") as TextureRect
	var tag := "%s at %d" % [enemy_name, width]
	check(stage.enemy_sprite_available() and sprite.is_visible_in_tree(), tag + " renders in Road combat")
	if sprite.texture == null:
		return
	var path: String = "res://assets/enemies/road/" + ROAD_SPRITES[enemy_name]
	var matching_art := sprite.texture.resource_path == path
	if sprite.texture is ImageTexture:
		matching_art = sprite.texture.get_image().get_data() == Image.load_from_file(path).get_data()
	check(matching_art and sprite.flip_h, tag + " presents the matching original sprite facing left")
	var alpha_rect := Rect2(sprite.texture.get_image().get_used_rect())
	alpha_rect.position.x = sprite.size.x - alpha_rect.end.x
	var boss_bounds := sprite.get_global_transform() * alpha_rect
	var player_bounds: Rect2 = stage.player_potion_global_bounds()
	var fight_button: Button = combat._enemy_panel.fight_button()
	await shot("road_sprite_%s_%d" % [enemy_name.to_snake_case(), width])
	var height_ratio := boss_bounds.size.y / player_bounds.size.y
	match enemy_name:
		"Boarceratops": check(height_ratio > 2.3, tag + " towers over the Rogue")
		"Yeti Chieftain": check(height_ratio > 2.5, tag + " towers over the Rogue")
		"Mysterious Hermit": check(height_ratio > 0.9 and height_ratio < 1.1, tag + " is player-sized and unassuming")
		"Ice Queen": check(height_ratio > 1.2 and height_ratio < 1.5, tag + " is modestly taller than the player")
		"White Dragon": check(height_ratio > 2.8, tag + " dominates the combat stage")
		_: check(boss_bounds.size.y >= 170.0 and boss_bounds.size.y <= 260.0, tag + " retains its boss scale")
	check(root.get_visible_rect().encloses(boss_bounds) and boss_bounds.position.y >= combat._hud_health_bar.get_global_rect().end.y and boss_bounds.end.y <= fight_button.get_global_rect().position.y, "%s fits between the HUD and controls (bounds %s)" % [tag, boss_bounds])
	check(boss_bounds.position.x >= player_bounds.end.x, "%s clears the Rogue (gap %.1f px)" % [tag, boss_bounds.position.x - player_bounds.end.x])
	check(absf(boss_bounds.end.y - player_bounds.end.y) < 18.0, "%s shares the Rogue's ground (offset %.1f px)" % [tag, boss_bounds.end.y - player_bounds.end.y])
	stage.play_outcome_pose(true, false)
	check(sprite.is_visible_in_tree() and sprite.texture != null and matching_art and sprite.flip_h, tag + " retains the supplied art on defeat")
	stage.outcome_pose = ""


func check_dragon_dominance(stage) -> void:
	stage.configure("Rogue", "White Dragon", "", "boss")
	var sprite: TextureRect = stage.enemy_actor_anchor.get_node("EnemySprite")
	var dragon_size: Vector2 = Vector2(sprite.texture.get_image().get_used_rect().size) * sprite.scale
	var seen := {}
	var largest_height := 0.0
	var largest_area := 0.0
	for enemy_name: String in stage.ENEMY_VISUAL_KEYS_BY_NAME:
		var key: String = stage.ENEMY_VISUAL_KEYS_BY_NAME[enemy_name]
		if key == "road_white_dragon" or seen.has(key): continue
		seen[key] = true
		stage.configure("Rogue", enemy_name, "", "boss")
		if sprite.texture == null: continue
		var visual_size: Vector2 = Vector2(sprite.texture.get_image().get_used_rect().size) * sprite.scale
		largest_height = maxf(largest_height, visual_size.y)
		largest_area = maxf(largest_area, visual_size.x * visual_size.y)
	check(dragon_size.y > largest_height and dragon_size.x * dragon_size.y > largest_area,
		"Dragon is tallest and largest by visible bounds among %d other registered enemy visuals (height %.1f vs %.1f, area %.1f vs %.1f)" % [seen.size(), dragon_size.y, largest_height, dragon_size.x * dragon_size.y, largest_area])
