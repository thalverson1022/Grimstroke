extends Control
## Short, presentation-only potion cue. Never advances the encounter clock.
const DURATION := 0.43
const THROW_IMPACT := 0.52
# Each entry pairs the motion (throw or drink) with the effect color.
const PROFILES := {
	"death_potion": [true, Color("#ff736e")],
	"poison_potion": [true, Color("#9ee852")],
	"blood_vile": [true, Color("#df4370")],
	"vile_of_ichor": [true, Color("#b487ec")],
	"shatter_bomb": [true, Color("#efa957")],
	"smoke_bomb": [true, Color("#abbacc")],
	"fallen_angel": [true, Color("#c3b5ff")],
	"potion_of_speed": [false, Color("#6fe9cc")],
	"liquid_luck": [false, Color("#cfe46d")],
	"weapon_master": [false, Color("#ff925e")],
	"poison_master": [false, Color("#81d84a")],
	"everlasting_death": [false, Color("#a5dc43")],
	"holy_water": [false, Color("#f4e9ae")],
	"chrono_potion": [false, Color("#75c4ff")],
	"gamblers_brew": [false, Color("#e489d7")],
	"touch_of_midas": [false, Color("#ffce53")],
}
static var _sounds: Dictionary = {}

var thrown := false
var reduced_motion := false
var flask: Texture2D
var tint := Color.WHITE
var origin := Vector2.ZERO
var destination := Vector2.ZERO
var feet := Vector2.ZERO
var progress := 0.0
var impact := Callable()
var _impacted := false


func set_profile(id: String) -> void:
	var profile: Array = PROFILES[id]
	thrown = profile[0]
	tint = profile[1]


func play() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var animation := create_tween()
	animation.tween_method(_advance, 0.0, 1.0, DURATION if not reduced_motion else 0.22)
	animation.tween_callback(queue_free)


func _advance(value: float) -> void:
	progress = value
	if not _impacted and (reduced_motion or value >= (THROW_IMPACT if thrown else 0.42)):
		_impacted = true
		_play_sound(thrown)
		if impact.is_valid(): impact.call()
	queue_redraw()


func _draw() -> void:
	var impact_at := 0.0 if reduced_motion else (THROW_IMPACT if thrown else 0.42)
	if not reduced_motion and progress < impact_at:
		var phase := progress / impact_at
		var point := origin.lerp(destination, phase)
		point.y -= sin(PI * phase) * (54.0 if thrown else 5.0)
		draw_set_transform(point, PI * phase if thrown else -0.45 * phase)
		if flask != null:
			draw_texture_rect(flask, Rect2(-18, -18, 36, 36), false)
		draw_set_transform(Vector2.ZERO)
		return
	var burst := clampf((progress - impact_at) / (1.0 - impact_at), 0.0, 1.0)
	var alpha := 1.0 - burst
	var center := destination if thrown else feet
	var radius := 22.0 if reduced_motion else lerpf(10.0, 52.0 if thrown else 43.0, burst)
	var ring := Color(tint, alpha * 0.9)
	if not thrown:
		draw_set_transform(center, 0.0, Vector2(1.0, 0.48))
		draw_arc(Vector2.ZERO, radius, 0, TAU, 36, ring, 3.0, true)
		draw_set_transform(Vector2.ZERO)
	else:
		draw_circle(center, radius * 0.9, Color(tint, alpha * 0.22))
		draw_arc(center, radius, 0, TAU, 32, ring, 2.0, true)
	if reduced_motion: return
	for index in 9:
		var angle := TAU * float(index) / 9.0
		var offset := Vector2.from_angle(angle) * radius * (0.7 if index % 2 == 0 else 1.15)
		if not thrown: offset = Vector2(offset.x * 0.6, -burst * (32.0 + index * 4.0))
		draw_rect(Rect2(center + offset, Vector2.ONE * (4.0 - 2.0 * burst)), Color(tint, alpha))


func _play_sound(is_throw: bool) -> void:
	if DisplayServer.get_name() == "headless": return
	if not _sounds.has(is_throw): _sounds[is_throw] = _make_sound(is_throw)
	var sound := AudioStreamPlayer.new()
	sound.bus = "Effects"
	sound.volume_db = -16.0
	sound.stream = _sounds[is_throw]
	add_child(sound)
	sound.play()


static func _make_sound(is_throw: bool) -> AudioStreamWAV:
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = 22050
	var samples := PackedByteArray()
	var count := 2200 if is_throw else 2350
	samples.resize(count * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 711
	for i in count:
		var t := float(i) / stream.mix_rate
		var wave := (0.48 * rng.randf_range(-1.0, 1.0) + 0.30 * sin(TAU * 1700.0 * t)) if is_throw else (0.6 * sin(TAU * (285.0 * t - 820.0 * t * t)) + 0.13 * sin(TAU * 540.0 * t))
		var decay := exp(-t * (37.0 if is_throw else 24.0))
		var attack := minf(1.0, t * 1000.0)
		samples.encode_s16(i * 2, roundi(22500.0 * wave * decay * attack))
	stream.data = samples
	return stream
