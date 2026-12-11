extends Control

signal reveal_interface
signal finished
signal offering_requested

const MOTION = preload("res://scripts/ui/ui_motion.gd")
const STORY = preload("res://scenes/combat/story_overlay.tscn")
const STORY_BEATS := {
	"finale": [
		"At the peak of the mountain, you find the mouth of a cave.",
		"As you make your way deeper into the expansive network, you see the frozen skeletons of the would-be adventurers who have come before you.",
		"The narrow passage opens into a large chamber. Light bounces off the frozen walls.\nAt the center, you see a beautiful woman sobbing.",
		"As you approach, she looks up at you and gestures, presenting you with a choice.",
	],
	"boarceratops": [
		"As you make your way along the road to the foot of the mountain, you hear loud rustling in the trees.",
		"Before you have time to react, a towering beast charges. Its massive scales and thick fur tell you this is a formidable foe.",
	],
	"gormac": [
		"You come to a treacherous bridge above a raging icy river. You try not to look down.",
		"From out of nowhere, a towering ogre appears. You are not sure you can talk your way out of this one.",
	],
	"ezmerelda": [
		"The frosty nip of the mountain air gives way to the sour warmth of a thick, dense forest.",
		"You swear you can hear strange laughter coming from all around, and you get the sense that you are being watched.",
		"From behind a tree, you spy a beautiful, smiling pixie. She smiles back, revealing sharp, jagged teeth. You get the sense her intentions may not be friendly.",
	],
	"yeti_chieftain": [
		"You make your way through a narrow, icy mountain pass. The towering cliffs on both sides make you feel claustrophobic.",
		"In the distance, you see a figure charging toward you. The terrain makes an encounter impossible to avoid.",
	],
	"mysterious_hermit": [
		"Along the road, you come across a broken-down shack. You would think it was abandoned, except for the faint flicker of firelight coming from inside.",
		"An ancient man shambles out of the boarded-up shack. His clothes are tattered. Despite his frail appearance, he lunges at you.",
	],
	"pumacorn": [
		"As you make your way across the frozen field you get a brief respite from the arduous ascent. However, something doesn't feel right.",
		"Out of the corner of your eye you catch the silhouette of ... something.",
		"Using your eye's blind spot and the glare of sun for cover, a majestic & dangerous beast leaps at you.",
	],
	"banshee_harpee": [
		"Near the summit of the mountain, you find yourself surrounded by towering rocky outcrops.",
		"Upon further inspection, you notice giant nests nestled on the rocky towers. You wonder what kind of creature would make its home in this horrific environment.",
		"Before you can finish your thought, something swoops down. The beautiful face of the creature is offset by the gleaming razor talons that begin slashing at you.",
	],
}
const HERMIT_REVEAL := "hermit_reveal"
const PUMACORN_REVEAL := "pumacorn_reveal"
const HARPEE_REVEAL := "harpee_reveal"
const QUEEN_TRANSFORM := "queen_transform"
const QUEEN_SCREAM := "queen_transform_scream"
const DRAGON_ROAR := "white_dragon_reveal"
const DRAGON_FIRE := "dragon_fire"
const FIRE_ROAR := "dragon_fire_roar"
const MORPH_SHADER := preload("res://scripts/ui/queen_dragon_morph.gdshader")
const FIRE_BURST_SHADER := preload("res://scripts/ui/dragon_fire_burst.gdshader")
const PHASE_REVEALS := {
	"finale": QUEEN_TRANSFORM,
	"mysterious_hermit": HERMIT_REVEAL,
	"pumacorn": PUMACORN_REVEAL,
	"banshee_harpee": HARPEE_REVEAL,
}
const REVEAL_BEATS := {
	DRAGON_FIRE: [
		"The mighty beast looks broken, but if this journey has taught you anything… looks can be deceiving.",
		"In that moment, you hear a voice beckoning you to choose once again.",
		"Just as you thought the giant beast was defeated, you begin to hear a growing, terrifying sound.",
		"Suddenly, the beast explodes into flames.",
	],
	QUEEN_TRANSFORM: [
		"The woman falls onto her back. Still, you feel that things aren't going to be that easy.",
		"As she rises to her feet, she gestures for you to make another choice.",
		"You begin to see her skin pulsate and bubble.",
	],
	HERMIT_REVEAL: [
		"The frail old man drops to his knees. You were able to dispatch him with little resistance.",
		"Something is off, though. You see a strange glint in his eye, and he begins to laugh. You find this very disconcerting.",
	],
	PUMACORN_REVEAL: [
		"The majestic animal lays fallen before you. You are not sure if you have even seen anything so beautiful, and you almost feel guilty for taking its life.",
		"As you ponder your decision, the animal's horn begins to shimmer as it springs back to life.",
	],
	HARPEE_REVEAL: [
		"In a flurry of feathers you strike the creature down. Or so you think...",
		"You begin to hear the creature start ... singing.",
		"You feel yourself being pulled toward the creature. You want to resist but the song is intoxicating.",
		"You find the song irresistible, but something doesn't feel .. right.",
	],
}
const PUMACORN_DEFENSE_REVEAL = preload("res://scripts/ui/pumacorn_defense_reveal.gd")
const CAMERA_SCALE := 1.48
const HUD_FADE := 0.55
const CAMERA_PULLBACK := 0.73

var _world: Control
var _stage: CombatStage
var _story: Control
var _beat := 0
var _zoom := 1.0
var _encounter_id: String
var story_beats: Array
var _queen_pose: Control
var _dragon_pose: Control
var _camera_actor: Control
var _queen_material: ShaderMaterial
var _dragon_material: ShaderMaterial
var _fire_pose: Control
var _fire_burst: ColorRect
var _fire_material: ShaderMaterial
var holds_enemy_pose := false


func stage_scene(world: Control, stage: CombatStage, encounter_id: String) -> void:
	_world = world
	_stage = stage
	_encounter_id = encounter_id
	name = "RoadEncounterIntro"
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	z_index = 120
	story_beats = REVEAL_BEATS[encounter_id] if REVEAL_BEATS.has(encounter_id) else STORY_BEATS[encounter_id]
	if not REVEAL_BEATS.has(encounter_id):
		_stage.show_enemy_waiting_for_player()
		_stage.enemy_actor_anchor.modulate.a = 0.0
	_world.resized.connect(func(): _set_zoom(_zoom))
	_story = STORY.instantiate()
	_story.use_parent_background = true
	_story.narrative_text = story_beats[0]
	add_child(_story)
	var story_center := _story._story_content.get_parent().get_parent() as CenterContainer
	story_center.anchor_bottom = 0.60
	_story._story_label.add_theme_color_override("font_outline_color", Color(0.04, 0.03, 0.02, 0.95))
	_story._story_label.add_theme_constant_override("outline_size", 5)
	_story.proceed_pressed.connect(_next_beat)


func start() -> void:
	if _encounter_id == DRAGON_FIRE:
		_dragon_pose = _stage.capture_cinematic_enemy()
		_dragon_pose.name = "IceDragonBeforeFire"
		_camera_actor = _dragon_pose
		holds_enemy_pose = true
		_stage.enemy_actor_anchor.hide()
		_show_beat()
		return
	if _encounter_id == QUEEN_TRANSFORM:
		_queen_pose = _stage.capture_cinematic_enemy()
		_queen_pose.name = "QueenTransformPose"
		holds_enemy_pose = true
		_stage.enemy_actor_anchor.hide()
		_queen_material = _apply_morph_material(_queen_pose, false)
		_show_beat()
		return
	if _encounter_id == "finale": AudioManager.play_ice_cave_story()
	if REVEAL_BEATS.has(_encounter_id):
		_show_beat()
		return
	var duration := _stage.play_player_run_in(not CombatEffectIcons.reduced_motion)
	if duration > 0.0:
		AudioManager.play_footsteps_sfx(duration)
		var approach := create_tween()
		approach.tween_interval(duration)
		await approach.finished
	_show_beat()


func _show_beat() -> void:
	_story._story_label.text = story_beats[_beat]
	if _encounter_id == HARPEE_REVEAL and _beat == 1:
		AudioManager.play_harpee_song()
	elif _encounter_id == "finale" and _beat == 2:
		MOTION.tween(self).tween_property(_stage.enemy_actor_anchor, "modulate:a", 1.0, 0.8)
		AudioManager.play_queen_crying()
	elif _encounter_id == QUEEN_TRANSFORM and _beat == 2 and not CombatEffectIcons.reduced_motion:
		_queen_material.set_shader_parameter("pulse", 1.0)
	_story._proceed_button.disabled = true
	MOTION.show(_story, func():
		_story._proceed_button.disabled = false
		_story._proceed_button.grab_focus())


func _next_beat() -> void:
	if _story._proceed_button.disabled: return
	_story._proceed_button.disabled = true
	_beat += 1
	if _encounter_id == "finale" and _beat == story_beats.size():
		MOTION.hide(_story, func(): offering_requested.emit())
		return
	if _encounter_id in [QUEEN_TRANSFORM, DRAGON_FIRE]:
		if _beat == 2:
			MOTION.hide(_story, func(): offering_requested.emit())
			return
		if _beat == story_beats.size():
			MOTION.hide(_story, _transform_queen if _encounter_id == QUEEN_TRANSFORM else _ignite_dragon)
			return
	MOTION.hide(_story, _show_beat if _beat < story_beats.size() else _reveal_enemy)


func play_queen_reveal() -> void:
	_stage.play_player_run_in(false)
	AudioManager.end_ice_cave_story()
	_reveal_enemy()


func capture_dragon_pose() -> void:
	_dragon_pose = _stage.capture_cinematic_enemy()
	_dragon_pose.name = "DragonTransformPose"
	_dragon_material = _apply_morph_material(_dragon_pose, true)
	_dragon_pose.hide()


func resume_after_offering() -> void:
	_show_beat()


func _apply_morph_material(actor: Control, emerging: bool) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = MORPH_SHADER
	material.set_shader_parameter("emerging", emerging)
	var sprite := actor.get_node_or_null("Sprite") as TextureRect
	if sprite != null: sprite.material = material
	return material


func _transform_queen() -> void:
	var reduced := CombatEffectIcons.reduced_motion
	var max_zoom := 1.0 if reduced else CAMERA_SCALE
	_camera_actor = _queen_pose
	var change := MOTION.tween(self)
	change.tween_method(_set_zoom, 1.0, max_zoom, 0.50)
	change.tween_callback(func():
		AudioManager.play_road_encounter_cue(QUEEN_SCREAM)
		_wobble_actor(_queen_pose))
	change.tween_interval(maxf(0.65, AudioManager.road_encounter_cue_duration(QUEEN_SCREAM) - 1.2))
	change.tween_callback(_dragon_pose.show)
	change.tween_method(_morph_enemies, 0.0, 1.0, 1.2)
	change.tween_callback(func():
		_queen_pose.hide()
		_camera_actor = _dragon_pose)
	change.tween_method(_set_zoom, 1.0, max_zoom, 0.55)
	change.tween_callback(func():
		AudioManager.play_road_encounter_cue(DRAGON_ROAR)
		_wobble_actor(_dragon_pose))
	change.tween_interval(maxf(0.65, AudioManager.road_encounter_cue_duration(DRAGON_ROAR) - CAMERA_PULLBACK - HUD_FADE))
	change.tween_method(_set_zoom, max_zoom, 1.0, CAMERA_PULLBACK)
	change.tween_callback(func():
		restore_stage_enemy()
		reveal_interface.emit())
	change.tween_interval(HUD_FADE)
	change.tween_callback(func(): finished.emit())


func _morph_enemies(progress: float) -> void:
	var reduced := CombatEffectIcons.reduced_motion
	if reduced:
		_queen_pose.modulate.a = 1.0 - progress
		_dragon_pose.modulate.a = progress
		_dragon_material.set_shader_parameter("progress", 1.0)
	else:
		_queen_material.set_shader_parameter("progress", progress)
		_queen_material.set_shader_parameter("pulse", 1.0 - progress)
		_dragon_material.set_shader_parameter("progress", progress)
		_queen_pose.scale = Vector2.ONE * lerpf(1.0, 1.25, progress)
		_dragon_pose.scale = Vector2.ONE * lerpf(0.46, 1.0, progress)
		_set_zoom(lerpf(CAMERA_SCALE, 1.0, progress))


func _ignite_dragon() -> void:
	var reduced := CombatEffectIcons.reduced_motion
	var zoom := 1.0 if reduced else 1.20
	var roar_zoom := 1.0 if reduced else CAMERA_SCALE
	var fire := MOTION.tween(self)
	fire.tween_method(_set_zoom, 1.0, zoom, 0.43)
	fire.tween_callback(AudioManager.play_road_encounter_cue.bind(DRAGON_FIRE))
	fire.tween_property(_dragon_pose, "modulate", Color(1.0, 0.68, 0.40), 0.29)
	fire.tween_callback(_fire_burst.show)
	fire.tween_method(_progress_ignition.bind(zoom), 0.0, 1.0, 1.55)
	fire.tween_callback(func(): _camera_actor = _fire_pose)
	fire.tween_interval(maxf(0.35, AudioManager.road_encounter_cue_duration(DRAGON_FIRE) - 2.39))
	fire.tween_method(_set_zoom, 1.0, roar_zoom, 0.55)
	fire.tween_callback(func():
		AudioManager.play_road_encounter_cue(FIRE_ROAR)
		_wobble_actor(_fire_pose))
	fire.tween_interval(maxf(0.65, AudioManager.road_encounter_cue_duration(FIRE_ROAR) - CAMERA_PULLBACK - HUD_FADE))
	fire.tween_method(_set_zoom, roar_zoom, 1.0, CAMERA_PULLBACK)
	fire.tween_callback(func():
		restore_stage_enemy()
		reveal_interface.emit())
	fire.tween_interval(HUD_FADE)
	fire.tween_callback(func(): finished.emit())


func capture_fire_pose() -> void:
	_fire_pose = _stage.capture_cinematic_enemy()
	_fire_pose.name = "DragonFireForm"
	_fire_pose.modulate.a = 0.0
	_fire_burst = ColorRect.new()
	_fire_burst.name = "DragonFireBurst"
	_fire_burst.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(_fire_burst)
	_fire_burst.size = Vector2(590.0, 440.0)
	_fire_burst.position = _fire_pose.position - Vector2(295.0, 400.0)
	_fire_material = ShaderMaterial.new()
	_fire_material.shader = FIRE_BURST_SHADER
	_fire_material.set_shader_parameter("strength", 0.42 if CombatEffectIcons.reduced_motion else 1.0)
	_fire_burst.material = _fire_material
	_fire_burst.hide()


func _progress_ignition(progress: float, zoom: float) -> void:
	if not is_instance_valid(_fire_pose): return
	_fire_material.set_shader_parameter("progress", progress)
	_dragon_pose.modulate.a = 1.0 - smoothstep(0.05, 0.47, progress)
	_fire_pose.modulate.a = smoothstep(0.14, 0.62, progress)
	if not CombatEffectIcons.reduced_motion:
		_fire_pose.scale = Vector2.ONE * (1.0 + sin(progress * PI) * 0.055)
		_set_zoom(lerpf(zoom, 1.0, progress))


func restore_stage_enemy() -> void:
	holds_enemy_pose = false
	_camera_actor = null
	for actor in [_queen_pose, _dragon_pose, _fire_pose, _fire_burst]:
		if is_instance_valid(actor):
			actor.hide()
			actor.queue_free()
	_stage.enemy_actor_anchor.show()


func _reveal_enemy() -> void:
	var reveal := MOTION.tween(self)
	var max_zoom := 1.0 if CombatEffectIcons.reduced_motion else CAMERA_SCALE
	if _encounter_id == HERMIT_REVEAL:
		reveal.tween_callback(_stage.flash_hermit_eyes)
		reveal.tween_interval(0.24)
	elif _encounter_id == PUMACORN_REVEAL:
		reveal.tween_callback(_stage.flash_pumacorn_horn)
		reveal.tween_interval(0.38)
	elif _encounter_id == HARPEE_REVEAL:
		reveal.tween_property(_stage.enemy_actor_anchor, "modulate", Color.WHITE, 0.30)
	elif _encounter_id == "finale":
		reveal.tween_property(_stage.enemy_actor_anchor, "modulate:a", 1.0, 0.20)
	else:
		reveal.tween_property(_stage.enemy_actor_anchor, "modulate:a", 1.0, 0.45)
		reveal.tween_interval(0.30)
	reveal.tween_method(_set_zoom, 1.0, max_zoom, 0.50)
	reveal.tween_callback(_play_reveal_cue)
	var cue_time := AudioManager.road_encounter_cue_duration(_encounter_id)
	reveal.tween_interval(maxf(1.45, cue_time - CAMERA_PULLBACK - HUD_FADE))
	reveal.tween_method(_set_zoom, max_zoom, 1.0, CAMERA_PULLBACK)
	reveal.tween_callback(func(): reveal_interface.emit())
	var hud_duration := HUD_FADE
	if _encounter_id == PUMACORN_REVEAL and not CombatEffectIcons.reduced_motion:
		hud_duration = PUMACORN_DEFENSE_REVEAL.DURATION
	reveal.tween_interval(hud_duration)
	reveal.tween_callback(func(): finished.emit())


func _play_reveal_cue() -> void:
	if _encounter_id == HARPEE_REVEAL:
		AudioManager.play_harpee_scream()
	else:
		AudioManager.play_road_encounter_cue(_encounter_id)
	if CombatEffectIcons.reduced_motion: return
	var actor := _stage.enemy_actor_anchor
	var original_pivot := actor.pivot_offset
	actor.pivot_offset = actor.get_global_transform().affine_inverse() * _stage.enemy_framing_point()
	_wobble_actor(actor, original_pivot)


func _wobble_actor(actor: Control, original_pivot: Vector2 = Vector2.ZERO) -> void:
	if CombatEffectIcons.reduced_motion: return
	var wobble := create_tween()
	wobble.tween_method(func(progress: float):
		actor.rotation = deg_to_rad(2.4) * sin(TAU * 4.0 * progress) * (1.0 - progress), 0.0, 1.0, 1.25)
	wobble.tween_callback(func():
		actor.rotation = 0.0
		actor.pivot_offset = original_pivot)


func _set_zoom(value: float) -> void:
	_zoom = value
	var focus := _stage.enemy_framing_point()
	if is_instance_valid(_camera_actor):
		var local_focus: Vector2 = _camera_actor.get_meta("focus", Vector2.ZERO)
		focus = _camera_actor.get_global_transform() * local_focus
	var center := _world.get_global_transform().affine_inverse() * focus
	_world.scale = Vector2.ONE * value
	# Pan toward the enemy while keeping the enlarged artwork over the viewport.
	_world.position = (_world.size * Vector2(0.54, 0.48) - center * value).clamp(
		_world.size * (1.0 - value), Vector2.ZERO)
