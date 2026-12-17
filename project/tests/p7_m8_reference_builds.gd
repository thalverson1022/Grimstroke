extends "res://tests/p7_m8_t9_road_probe.gd"
## Generate and render a saved Practice library. This probe never resolves combat.

const ANCHOR := "res://tests/fixtures/m8_observation_checkpoint.json"
const BRACKETS := ["early", "middle", "late", "ultra_late"]
const BUDGETS := [15, 36, 45, 45]
const PRIMARY_POINTS := [12, 25, 30, 30]
const SECONDARIES := {"assassin": "shadow", "bladedancer": "shadow", "shadow": "assassin", "thief": "bladedancer"}
const MACROS := {
	"assassin": ["venom_jab", "poison_strike", "stab"],
	"bladedancer": ["rending_thrust", "quick_cut"],
	"shadow": ["toxic_flurry", "stab", "killers_mark"],
	"thief": ["pick_pocket", "steal", "quick_cut", "big_score"],
}
const LEGENDARIES := {
	"assassin": ["wyvern_kriss", "crown_of_concertation", "", "serpents_coil", "lolzorzs_locket", "serpents_scales", "arctic_mittens"],
	"bladedancer": ["mithril_karambit", "helm_of_the_samurai", "cloak_of_speed", "wingjammer", "lolzorzs_locket", "", "hands_of_the_lightning_lord"],
	"shadow": ["umbral_stiletto", "crown_of_concertation", "", "wingjammer", "lolzorzs_locket", "serpents_scales", "hands_of_the_lightning_lord"],
	"thief": ["bandit_blade", "helm_of_the_samurai", "cloak_of_speed", "wingjammer", "lolzorzs_locket", "golden_greeves", ""],
}
const SLOTS := [GearItem.SlotType.WEAPON, GearItem.SlotType.HELM, GearItem.SlotType.ARMOR,
	GearItem.SlotType.TRINKET, GearItem.SlotType.CHARM, GearItem.SlotType.LEGS, GearItem.SlotType.HANDS]
const TIER = GearItem.Tier
const MIX := [
	[TIER.MASTER, TIER.BASIC, TIER.BASIC, TIER.MASTER, TIER.BASIC, TIER.BASIC, TIER.BASIC],
	[TIER.EPIC, TIER.MASTER, TIER.BASIC, TIER.MASTER, TIER.MASTER, TIER.BASIC, TIER.EPIC],
	[TIER.LEGENDARY, TIER.EPIC, TIER.CURSED, TIER.EPIC, TIER.EPIC, TIER.CHAOS, TIER.EPIC],
]
const POOL_SIZE := 32
const WINDOW := Vector2i(1920, 1080)
const ROOM := "res://scenes/training_room/training_room.tscn"
const SHEET := "res://scenes/combat/character_stats_panel.tscn"

var registry: BuildContentRegistry
var reference_wallet := 0
var anchor_build: Dictionary
var anchor_gear: Array[GearItem] = []
var manifest: Array[Dictionary] = []


func _run() -> void:
	report_dir = SaveSystem.save_path.get_base_dir()
	if DisplayServer.get_name() == "headless" or SaveSystem.save_path == SaveSystem.SAVE_PATH or not Phase7AdventureBoundary.paths_valid():
		quit(2)
		return
	series = _new_series()
	root.size = WINDOW
	root.content_scale_size = WINDOW
	root.theme = load("res://assets/ui_theme.tres")
	registry = BuildContentRegistry.test_mode()
	state = root.get_node("BuildState")
	if not _load_anchor():
		quit(1)
		return
	var default_practice := PracticeSaveSystem.core_save_path
	for subclass: String in PRIMARIES:
		var prior_ranks := {}
		for index in BRACKETS.size():
			var path := report_dir.path_join("%s_%s" % [BRACKETS[index], subclass])
			var model := _make(subclass, index, prior_ranks)
			if model == null:
				quit(1)
				return
			prior_ranks = model.ranked_build.rank_map()
			if not await _save_and_render(model, path, subclass, index):
				quit(1)
				return
	PracticeSaveSystem.core_save_path = default_practice
	_write_json(report_dir.path_join("manifest.json"), {"builds": manifest, "reference_wallet": reference_wallet,
		"anchor_sha256": FileAccess.get_sha256(ANCHOR), "gear_pool_size": POOL_SIZE, "fight_attempts": 0})
	print("PASS: ", manifest.size(), " Practice saves round-tripped, 48 requested views captured, 0 fights")
	quit(1 if internal_errors else 0)


func _load_anchor() -> bool:
	var parsed := StrictSaveJson.read(FileAccess.get_file_as_string(ANCHOR))
	if not _check(parsed.error.is_empty() and parsed.data is Dictionary, "read earned C10 snapshot"): return false
	if not _check(Phase7AdventureBoundary.initialize(), "initialize isolated save boundary"): return false
	parsed.data.suspension = SaveSystem.SUSPENSION
	_write_json(SaveSystem.save_path, parsed.data)
	if not _check(SaveSystem.resume_run_result(state).status == "loaded" and state.completed_contract_count == 10,
			"resume earned C10 snapshot"): return false
	primary = "assassin"
	policy = "optimized"
	mode = "reserve"
	shopping_for_road = true
	_prepare_town(true)
	shopping_for_road = false
	_road_services()
	_allocate()
	reference_wallet = state.gold
	anchor_build = BuildSaveCodec.encode(state, registry)
	anchor_gear = state.equipped_gear()
	return _check(anchor_build.earned_talent_points == 36 and anchor_gear.size() == 7
		and state.cathedral_blessings.is_empty(), "earned prepared anchor has 36 points, seven items and no blessing")


func _make(subclass: String, index: int, prior_ranks: Dictionary) -> TrainingRoomState:
	var model := TrainingRoomState.new()
	model.content_registry = registry
	model.set_class(registry.classes["class.rogue"])
	model.set_practice_gold(reference_wallet)
	var first: SubclassTree = registry.trees["tree." + subclass]
	var second: SubclassTree = registry.trees["tree." + SECONDARIES[subclass]]
	var anchor := subclass == "assassin" and index == 1
	if anchor:
		var decoded := BuildSaveCodec.decode(anchor_build, registry)
		if not _check(decoded.error == "", "decode earned Assassin ranks"): return null
		BuildSaveCodec.apply(decoded, model)
	else:
		var ranks := RankedBuild.new()
		if not _check(ranks.configure(first, second, BUDGETS[index], prior_ranks), "configure legal bracket ranks"): return null
		var limit: Dictionary = anchor_build.talent_ranks if subclass == "assassin" and index == 0 else {}
		if not _allocate_tree(ranks, first, PRIMARY_POINTS[index], limit): return null
		if not _allocate_tree(ranks, second, BUDGETS[index] - PRIMARY_POINTS[index], limit): return null
		model.ranked_build = ranks
		model._finish_rank_edit(true)
	for slot_index in SLOTS.size():
		var slot: GearItem.SlotType = SLOTS[slot_index]
		var item: GearItem
		if anchor:
			for owned in anchor_gear:
				if owned.slot == slot:
					item = owned
					break
		else:
			item = _reference_item(model, subclass, index, slot_index)
		if not _check(item != null and item.slot == slot, "equip reference " + PracticeSaveSystem.ITEMS[slot_index]): return null
		model.set("equipped_" + PracticeSaveSystem.ITEMS[slot_index], item)
	var available := {}
	for skill: Skill in model.unlocked_skills(): available[skill.id] = skill
	var bar := Policy._skills(available, MACROS[subclass])
	if bar.size() < 2 and available.has("skill.stab") and available["skill.stab"] not in bar:
		bar.append(available["skill.stab"])
	model.set_rotation(bar)
	if not _check(model.ranked_build.points_spent() == BUDGETS[index] and model.rotation.size() >= 2
		and model.current_player_stats().derivation_error.is_empty(), "validate ranks, general macro and derived stats"): return null
	return model


func _allocate_tree(ranks: RankedBuild, tree: SubclassTree, points: int, limit: Dictionary) -> bool:
	var priorities: Array = Policy.PRIORITY[tree.id.get_slice(".", 1)]
	var choices := tree.talents.duplicate()
	choices.sort_custom(func(a: Talent, b: Talent):
		return _talent_score(a, priorities) > _talent_score(b, priorities))
	while ranks.tree_points(tree) < points:
		var bought := false
		for talent: Talent in choices:
			if not limit.is_empty() and ranks.rank_of(talent.id) >= int(limit.get(talent.id, 0)): continue
			if ranks.buy(talent.id):
				bought = true
				break
		if not _check(bought, "allocate " + tree.display_name + " within normal gates"): return false
	return true


func _talent_score(talent: Talent, priorities: Array) -> int:
	var index := priorities.find(talent.id.get_slice(".", talent.id.get_slice_count(".") - 1))
	return 100 - (priorities.size() if index == -1 else index) * 3 + talent.required_tree_points


func _reference_item(model: TrainingRoomState, subclass: String, index: int, slot_index: int) -> GearItem:
	var file: String = LEGENDARIES[subclass][slot_index] if index == 3 or index == 2 and slot_index == 0 else ""
	if not file.is_empty():
		return load("res://data/gear/%s.tres" % file) as GearItem
	var tier: GearItem.Tier = MIX[index][slot_index] if index < 3 else TIER.EPIC
	var slot: GearItem.SlotType = SLOTS[slot_index]
	var field: String = "equipped_" + PracticeSaveSystem.ITEMS[slot_index]
	var pool: Array[Dictionary] = []
	for roll in POOL_SIZE:
		var key := "reference_%s_%s_%s_%02d" % [subclass, BRACKETS[index], slot_index, roll]
		var result := GearGenerator.generate_from_request({
			"tier": tier, "slot": slot, "deterministic_key": key, "id": "gear.generated." + key,
			"source_context": "procedural", "source_seed": int(key.hash()),
			"contract_depth": [3, 10, 16, 27][index],
		})
		var gear: GearItem = result.get("item")
		if gear == null: continue
		gear.instance_id = key
		model.set(field, gear)
		var stats := model.current_player_stats()
		if stats.derivation_error.is_empty():
			pool.append({"gear": gear, "score": Policy._power(stats, subclass), "roll": roll})
	if pool.is_empty(): return null
	pool.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a.roll < b.roll if a.score == b.score else a.score < b.score)
	var percentile := 0.88 if tier in [TIER.CURSED, TIER.CHAOS] else 0.72
	return pool[roundi((pool.size() - 1) * percentile)].gear


func _save_and_render(model: TrainingRoomState, path: String, subclass: String, index: int) -> bool:
	PracticeSaveSystem.core_save_path = path + ".json"
	model.practice_save_path = PracticeSaveSystem.core_save_path
	if not _check(PracticeSaveSystem.save_setup(model, true), "write native Practice setup: " + PracticeSaveSystem.last_error):
		return false
	var room = load(ROOM).instantiate()
	root.add_child(room)
	await _draw()
	var restored: TrainingRoomState = room._state
	var restored_stats := _stats(restored.current_player_stats())
	var gear: Array[Dictionary] = []
	for item in restored.equipped_gear():
		var row := _item(item)
		row["display"] = Array(CardStyle.gear_tooltip_lines(item))
		gear.append(row)
	if not _check(BuildSaveCodec.encode(restored, registry) == BuildSaveCodec.encode(model, registry)
		and _equipment_entries(restored) == _equipment_entries(model)
		and restored_stats == _stats(model.current_player_stats()) and restored.configured_gold == reference_wallet,
		"Practice reopened the exact ranks, macro, gear, gold and stats"): return false
	var title := "%s  ·  %s / %s" % [BRACKETS[index].capitalize(),
		restored.selected_trees[0].display_name, restored.selected_trees[1].display_name]
	room._show_talent_overlay()
	await _draw()
	var scroll: ScrollContainer = room._talent_overlay_scroll
	var bar := scroll.get_v_scroll_bar()
	if not _check(bar.max_value - bar.page <= 1.0, "both talent trees fit in the capture"): return false
	if not await _capture(path + "_talents.png"): return false
	room.hide()
	if not await _gear_view(restored, title, path + "_gear.png"): return false
	if not await _sheet_view(restored, title, path + "_character.png"): return false
	var macro: Array[String] = []
	for skill: Skill in restored.rotation: macro.append(skill.display_name)
	manifest.append({"id": path.get_file(), "bracket": BRACKETS[index], "primary": subclass,
		"secondary": SECONDARIES[subclass], "points": restored.earned_talent_points,
		"primary_points": restored.ranked_build.tree_points(restored.selected_trees[0]),
		"secondary_points": restored.ranked_build.tree_points(restored.selected_trees[1]),
		"provenance": "earned C10 Assassin with reproduced preparation" if subclass == "assassin" and index == 1 else "assembled legal reference",
		"macro": macro, "gear": gear, "ranks": restored.ranked_build.rank_map(), "stats": restored_stats})
	room.queue_free()
	await process_frame
	return true


func _equipment_entries(model: TrainingRoomState) -> Array:
	var entries := []
	for item: GearItem in model.equipped_gear():
		entries.append(SaveSystem._gear_entry_to_data(item, 1))
	return entries


func _page(title: String, caption: String) -> VBoxContainer:
	var bg := ColorRect.new()
	bg.color = UIColors.BACKGROUND
	root.add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var margin := MarginContainer.new()
	bg.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 42)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 18)
	margin.add_child(body)
	_label(body, title, 34, UIColors.TEXT_GOLD)
	_label(body, caption, 21)
	return body


func _gear_view(model: TrainingRoomState, title: String, path: String) -> bool:
	var body := _page(title, "Equipped gear")
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 12)
	body.add_child(grid)
	for item: GearItem in model.equipped_gear():
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var style := CardStyle.make_stylebox(8)
		style.border_color = GearGenerator.tier_color(item.tier)
		card.add_theme_stylebox_override("panel", style)
		grid.add_child(card)
		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation", 1)
		card.add_child(column)
		var head := HBoxContainer.new()
		column.add_child(head)
		head.add_child(CardStyle.make_pixel_icon(GearIcons.icon_for(item), Vector2(34, 34)))
		_label(head, "%s  ·  %s" % [GearGenerator.universal_slot_label(item.slot), item.display_name], 21,
			GearGenerator.tier_color(item.tier))
		var lines := CardStyle.gear_tooltip_lines(item)
		for line: String in lines.slice(1):
			if not line.is_empty(): _label(column, line, 16)
	await _draw()
	var ok := _check(grid.get_global_rect().end.y <= WINDOW.y - 18, "all seven gear cards fit")
	ok = await _capture(path) and ok
	body.get_parent().get_parent().queue_free()
	await process_frame
	return ok


func _sheet_view(model: TrainingRoomState, title: String, path: String) -> bool:
	var body := _page(title, "Character sheet")
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 38)
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(columns)
	var sheet = load(SHEET).instantiate()
	sheet.state = model
	sheet.custom_minimum_size.x = 670
	sheet.body_font_size = 21
	columns.add_child(sheet)
	var side := VBoxContainer.new()
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.add_theme_constant_override("separation", 14)
	columns.add_child(side)
	_label(side, "%d talent points  ·  %dg reference wallet" % [model.earned_talent_points, reference_wallet], 23)
	_label(side, "General-purpose macro", 26, UIColors.TEXT_GOLD)
	for index in model.rotation.size():
		_label(side, "%d. %s" % [index + 1, model.rotation[index].display_name], 22)
	await _draw()
	var ok := _check(sheet._stats_label.get_content_height() <= sheet._stats_label.size.y, "full Character Stats readout fits")
	ok = await _capture(path) and ok
	body.get_parent().get_parent().queue_free()
	await process_frame
	return ok


func _label(parent: Container, value: String, font_size: int, color: Color = UIColors.TEXT_NORMAL) -> void:
	var line := Label.new()
	line.text = value
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.add_theme_font_size_override("font_size", font_size)
	line.add_theme_color_override("font_color", color)
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(line)


func _draw() -> void:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw


func _capture(path: String) -> bool:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	return _check(image != null and not image.is_empty() and image.save_png(path) == OK, "capture " + path.get_file())
