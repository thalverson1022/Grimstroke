extends Node
## Town adapter for the shop overlay's sequential tier-provenance reveal.
## Reads committed offers only; cancellation never touches gameplay or RNG.
signal finished
const PREFERENCES := preload("res://scripts/ui/shop_reveal_preferences.gd")
const UPGRADE_EFFECT := preload("res://scripts/ui/gear_upgrade_effect.gd")
var active := false
var _generation := 0
var _entries: Array = []
var _effects: Array[Control] = []

func begin(entries: Array) -> void:
	cancel(active)
	_entries = entries
	active = not entries.is_empty()
	for entry in _entries:
		entry.card.disabled = true
		_render(entry)
	if not active: return
	if PREFERENCES.load_skip_animations() or CombatEffectIcons.reduced_motion:
		settle()
	else:
		_play.call_deferred(_generation)

func _play(generation: int) -> void:
	await get_tree().create_timer(0.20, true, false, true).timeout
	for entry in _entries:
		if not _current(generation): return
		var steps := _steps_for(entry)
		for index in steps.size():
			if not _current(generation): return
			_render(entry, steps[index])
			if index > 0: _effects.append(UPGRADE_EFFECT.play(entry.card, steps[index]))
			await get_tree().create_timer(0.10 if index == 0 else UPGRADE_EFFECT.DURATION_SEC + 0.02, true, false, true).timeout
		if not _current(generation): return
		_render(entry, steps[-1], true)
		await get_tree().create_timer(0.06, true, false, true).timeout
	if _current(generation): settle(false)

func _process(_delta: float) -> void:
	if active and CombatEffectIcons.reduced_motion: settle()

func _current(generation: int) -> bool:
	return generation == _generation and active and is_inside_tree()


func _steps_for(entry: Dictionary) -> Array[int]:
	if entry.has("render"):
		return entry.steps
	var steps: Array[int] = entry.offer.reward_tier_steps.duplicate()
	if steps.is_empty(): steps.append(entry.offer.tier)
	return steps


func _render(entry: Dictionary, tier: int = -1, final: bool = false) -> void:
	if not is_instance_valid(entry.card): return
	if entry.has("render"):
		entry.render.call(tier, active)
		return
	if final:
		_visual(entry, entry.offer)
		return
	var proxy: GearItem
	if tier >= 0:
		proxy = GearItem.new()
		proxy.id = entry.offer.id
		proxy.slot = entry.offer.slot
		proxy.tier = tier
		proxy.item_family = entry.offer.item_family
		proxy.class_family = entry.offer.class_family
		proxy.source_kind = entry.offer.source_kind
		proxy.is_unidentified = entry.offer.is_unidentified and tier == GearItem.Tier.CHAOS
	_visual(entry, proxy)

func _visual(entry: Dictionary, item: GearItem) -> void:
	var card: Button = entry.card
	if not is_instance_valid(card): return
	for child in card.get_children():
		card.remove_child(child)
		child.queue_free()
	CardStyle.style_shop_item_box(card, item)
	CardStyle.add_shop_slot_bevel(card)
	if item != null:
		CardStyle.build_gear_box_content(card, item)
		var art := card.get_node("Icon") as TextureRect
		art.offset_left = 16
		art.offset_top = 16
		art.offset_right = -16
		art.offset_bottom = -16
		CardStyle.add_shop_price_badge(card, BuildState.shop_purchase_price_for(entry.offer))
	card.tooltip_text = "" if active else entry.tooltip
	card.tooltip_builder = Callable() if active else entry.tooltip_builder

func settle(stop_audio: bool = true) -> void:
	_generation += 1
	active = false
	_cancel_effects(stop_audio)
	for entry in _entries:
		if is_instance_valid(entry.card): _render(entry, _steps_for(entry)[-1], true)
	finished.emit()

func cancel(stop_audio: bool = true) -> void:
	_generation += 1
	active = false
	_cancel_effects(stop_audio)
	_entries = []

func _cancel_effects(stop_audio: bool) -> void:
	for effect in _effects:
		if is_instance_valid(effect): effect.cancel()
	_effects.clear()
	if stop_audio: AudioManager.cancel_magic_find_sfx()

func _exit_tree() -> void:
	cancel()
