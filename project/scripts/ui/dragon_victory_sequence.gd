extends Control
## Presentation of the already-committed final Dragon result.

const MOTION := preload("res://scripts/ui/ui_motion.gd")
const DEATH_SHADER := preload("res://scripts/ui/dragon_death.gdshader")
const STORY_OVERLAY := preload("res://scenes/combat/story_overlay.tscn")
const FINISHER_FRAME_SEC := 0.14
const IMPACT_TO_BREATH_SEC := 0.23
const STORY := [
	"The beast screams with its last dying breath. The battle was arduous, but you are the victor.",
	"You have done what most have failed... you have conquered Peak Deeps.",
	"To the victor go the spoils",
]


func play(world: Control, stage: CombatStage, cast: CombatResolver.CastEvent) -> void:
	name = "DragonVictorySequence"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	z_index = 30
	var reduced := CombatEffectIcons.reduced_motion
	var original_position := world.position
	var original_scale := world.scale
	var focus := world.get_global_transform().affine_inverse() * stage.enemy_framing_point()
	var zoom := 1.0 if reduced else 1.42
	AudioManager.fade_out_all_menu_audio(0.28)
	await _play_last_attack(world, stage, cast, focus, original_position, original_scale, zoom)

	var dragon := stage.capture_cinematic_enemy()
	dragon.name = "DefeatedWhiteDragon"
	var sprite := dragon.get_node_or_null("Sprite") as TextureRect
	var material := ShaderMaterial.new()
	material.shader = DEATH_SHADER
	if sprite != null:
		sprite.material = material
		stage.enemy_actor_anchor.hide()
	var death := MOTION.tween(self).set_ignore_time_scale(true)
	death.tween_callback(AudioManager.play_road_encounter_cue.bind("dragon_dying_breath"))
	var breath_length := maxf(2.0, AudioManager.road_encounter_cue_duration("dragon_dying_breath"))
	death.tween_method(func(progress: float):
		if not reduced:
			var envelope := smoothstep(0.0, 0.10, progress) * (1.0 - smoothstep(0.32, 0.94, progress))
			dragon.rotation = deg_to_rad(2.5) * sin(progress * TAU * 6.0) * envelope
	, 0.0, 1.0, breath_length)
	death.tween_method(_set_camera.bind(world, focus, original_position, original_scale), zoom, 1.0, 0.64)
	death.tween_interval(0.12)
	death.tween_method(_set_shader.bind(material, "cooling"), 0.0, 1.0, 0.85)
	if reduced:
		death.tween_property(dragon, "modulate:a", 0.0, 0.95)
	else:
		death.tween_method(_set_shader.bind(material, "dissolve"), 0.0, 1.0, 1.28)
	death.tween_callback(dragon.hide)
	death.tween_callback(AudioManager.play_peak_victory_ambience)
	await death.finished
	await _play_story()
	world.position = original_position
	world.scale = original_scale
	dragon.queue_free()


func _play_last_attack(world: Control, stage: CombatStage, cast: CombatResolver.CastEvent,
		focus: Vector2, original_position: Vector2, original_scale: Vector2, zoom: float) -> void:
	var frame_count := stage.begin_dragon_finisher(cast)
	await get_tree().create_timer(1.0, true, false, true).timeout
	if cast != null and frame_count > 0:
		for index in frame_count:
			stage.show_dragon_finisher_frame(index, frame_count)
			var fraction := float(index + 1) / float(frame_count)
			_set_camera(lerpf(1.0, zoom, fraction), world, focus, original_position, original_scale)
			await get_tree().create_timer(FINISHER_FRAME_SEC, true, false, true).timeout
	else:
		var closeup := MOTION.tween(self).set_ignore_time_scale(true)
		closeup.tween_method(_set_camera.bind(world, focus, original_position, original_scale), 1.0, zoom, 0.6)
		await closeup.finished
	AudioManager.play_dragon_finisher_hit(cast)
	# Let the last echo trail into the breath while the Dragon starts to shudder.
	await get_tree().create_timer(IMPACT_TO_BREATH_SEC, true, false, true).timeout
	stage.finish_dragon_finisher()


func _set_camera(zoom: float, world: Control, focus: Vector2, position: Vector2, base_scale: Vector2) -> void:
	world.scale = base_scale * zoom
	var target := (world.size * Vector2(0.57, 0.48) - focus * zoom).clamp(world.size * (1.0 - zoom), Vector2.ZERO)
	world.position = position + target * smoothstep(1.0, 1.42, zoom)


func _set_shader(progress: float, material: ShaderMaterial, parameter: StringName) -> void:
	material.set_shader_parameter(parameter, progress)


func _play_story() -> void:
	var story = STORY_OVERLAY.instantiate()
	story.name = "DragonVictoryStory"
	story.use_parent_background = true
	add_child(story)
	var center: CenterContainer = story._story_content.get_parent().get_parent()
	center.anchor_bottom = 0.60
	story._story_label.add_theme_color_override("font_outline_color", Color(0.04, 0.03, 0.02, 0.95))
	story._story_label.add_theme_constant_override("outline_size", 7)
	for beat: String in STORY:
		story._story_label.text = beat
		MOTION.show(story)
		story._proceed_button.grab_focus()
		await story.proceed_pressed
	story.queue_free()
