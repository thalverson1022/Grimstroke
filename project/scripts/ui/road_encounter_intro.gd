extends Control

signal reveal_interface
signal finished

const MOTION = preload("res://scripts/ui/ui_motion.gd")
const STORY = preload("res://scenes/combat/story_overlay.tscn")
const STORY_BEATS := {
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
const PHASE_REVEALS := {
	"mysterious_hermit": HERMIT_REVEAL,
	"pumacorn": PUMACORN_REVEAL,
	"banshee_harpee": HARPEE_REVEAL,
}
const REVEAL_BEATS := {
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


func stage_scene(world: Control, stage: CombatStage, encounter_id: String) -> void:
	_world = world
	_stage = stage
	_encounter_id = encounter_id
	story_beats = REVEAL_BEATS[encounter_id] if REVEAL_BEATS.has(encounter_id) else STORY_BEATS[encounter_id]
	name = "RoadEncounterIntro"
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	z_index = 120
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
	_story._proceed_button.disabled = true
	MOTION.show(_story, func():
		_story._proceed_button.disabled = false
		_story._proceed_button.grab_focus())


func _next_beat() -> void:
	if _story._proceed_button.disabled: return
	_story._proceed_button.disabled = true
	_beat += 1
	MOTION.hide(_story, _show_beat if _beat < story_beats.size() else _reveal_enemy)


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
	var wobble := create_tween()
	wobble.tween_method(func(progress: float):
		actor.rotation = deg_to_rad(2.4) * sin(TAU * 4.0 * progress) * (1.0 - progress), 0.0, 1.0, 1.25)
	wobble.tween_callback(func():
		actor.rotation = 0.0
		actor.pivot_offset = original_pivot)


func _set_zoom(value: float) -> void:
	_zoom = value
	var center := _world.get_global_transform().affine_inverse() * _stage.enemy_framing_point()
	_world.scale = Vector2.ONE * value
	# Pan toward the enemy while keeping the enlarged artwork over the viewport.
	_world.position = (_world.size * Vector2(0.54, 0.48) - center * value).clamp(
		_world.size * (1.0 - value), Vector2.ZERO)
