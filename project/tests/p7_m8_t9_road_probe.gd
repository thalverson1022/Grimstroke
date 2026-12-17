extends "res://tests/p7_m8_journey_probe.gd"
## Connected ascents and isolated mechanic comparisons from earned town saves.

const EARNED := "res://tests/fixtures/m8_study"
const Catalog = preload("res://scripts/systems/mountain_encounter_catalog.gd")
const Mountain = preload("res://scripts/systems/mountain_adventure_state.gd")
const ROUTES := {
	"gormac_hermit": ["boarceratops", "gormac", "yeti_chieftain", "mysterious_hermit", "finale"],
	"ezmerelda_hermit": ["boarceratops", "ezmerelda", "yeti_chieftain", "mysterious_hermit", "finale"],
	"gormac_ridge": ["boarceratops", "gormac", "yeti_chieftain", "pumacorn", "banshee_harpee", "finale"],
	"ezmerelda_ridge": ["boarceratops", "ezmerelda", "yeti_chieftain", "pumacorn", "banshee_harpee", "finale"],
}
const MODES := ["stock", "reserve", "spend_early"]
const OFFERINGS := ["glowing_mushroom", "chilling_kiss", "boiling_pool", "mysterious_berries",
	"frosted_mirror", "cryptic_poem", "frozen_crown", "haunting_song", "frozen_vial"]
const CALIBRATION := [91071, 91079]
const EVALUATION := [91121, 91127, 91129]

var mode := "stock"
var planned_bar: Array[Skill] = []
var mechanic_rows := []
var route_rows := []
var checked_resume := false
var shopping_for_road := false


func _run() -> void:
	report_dir = SaveSystem.save_path.get_base_dir()
	if SaveSystem.save_path == SaveSystem.SAVE_PATH or not Phase7AdventureBoundary.paths_valid():
		quit(2)
		return
	if not Phase7AdventureBoundary.initialize():
		quit(2)
		return
	state = root.get_node("BuildState")
	for file: String in DirAccess.get_files_at(EARNED):
		if not file.ends_with(".json"): continue
		_study(file)
		_write_study()
	series = _new_series()
	_check(not route_rows.is_empty() or not mechanic_rows.is_empty(), "at least one earned checkpoint was tested")
	_write_study()
	if internal_errors == 0: print("PASS: earned Road attempts and isolated mechanic comparisons")
	quit(1 if internal_errors else 0)


func _write_study() -> void:
	_write_json(report_dir.path_join("road_study.json"), {"routes": route_rows, "mechanics": mechanic_rows,
		"calibration": CALIBRATION, "evaluation": EVALUATION, "verified_resume": checked_resume})


func _study(file: String) -> void:
	case_name = file.get_basename()
	series = _new_series()
	var path := EARNED.path_join(file)
	var parsed := StrictSaveJson.read(FileAccess.get_file_as_string(path))
	if not _check(parsed.error.is_empty() and parsed.data is Dictionary, "parse earned checkpoint"): return
	parsed.data.suspension = SaveSystem.SUSPENSION
	_write_json(SaveSystem.save_path, parsed.data)
	if not _check(SaveSystem.resume_run_result(state).status == "loaded" and state.can_begin_mountain_ascent(),
			"restore earned checkpoint ready for the Road"): return
	primary = state.selected_trees[0].id.get_slice(".", 1)
	policy = file.get_slice("_", 2)
	if policy not in POLICIES: policy = "optimized"
	var parent = state
	var source_hash := FileAccess.get_sha256(path)
	var modes := _args("M8_T9_MODES", ",".join(MODES))
	if OS.get_environment("M8_T9_DIAGNOSTIC_ONLY") == "1": modes.clear()
	var routes := _args("M8_T9_ROUTES", ",".join(ROUTES.keys()))
	for preparation: String in modes:
		mode = preparation
		for route: String in routes:
			state = SaveSystem.detached_candidate(parent)
			series = _new_series()
			series.merge({"file": file, "source_sha256": source_hash, "primary": primary, "policy": policy,
				"route": route, "preparation": mode, "initial": _snapshot()})
			shopping_for_road = true
			_prepare_town(true)
			if OS.get_environment("M8_T9_REINVEST") == "1": _reinvest_town()
			shopping_for_road = false
			if mode != "stock": _road_services()
			series["locked_outfit"] = mode != "stock"
			series["departure"] = _snapshot()
			series["outcome"] = "conquered" if _climb(route) else "stalled"
			series["final"] = _snapshot()
			route_rows.append(series)
			print("T9 %s %s %s %s at %s" % [case_name, mode, route, series.outcome,
				series.fights.back().node if not series.fights.is_empty() else "departure"])
			state.free()
			state = parent
	if OS.get_environment("M8_T9_MECHANICS") != "0":
		state = SaveSystem.detached_candidate(parent)
		_isolate_mechanics()
		state.free()
		state = parent


func _climb(route: String) -> bool:
	if not _check(state.begin_mountain_ascent(), "begin native ascent"): return false
	for encounter: String in ROUTES[route]:
		if not _check(state.enter_mountain_encounter(encounter, -1, "", true), "enter " + encounter): return false
		while state.phase7.mountain.active_encounter == encounter:
			if encounter == "finale" and not _choose_offering(state.mountain_round_context()): return false
			if not _fight_with_retries(true, state.completed_contract_count + 1): return false
			if state.peak_reward_pending() and not _claim_peak(): return false
			if not _check(state.advance_mountain_round(), "advance " + encounter): return false
			if not state.is_mountain_ascent(): return not state.phase7.first_conquest.is_empty()
	return false


func _fight_with_retries(road: bool, contract: int) -> bool:
	var retries := 0
	while state.phase7.status == "alive":
		var result := _attempt(road, contract, retries)
		if result == null: return false
		if result.is_win: return true
		if state.phase7.status != "alive": return false
		if not _check(state.retry_mountain_round(), "retry native mountain loss"): return false
		if not checked_resume:
			var expected := _resume_witness()
			# Save/Resume consumes the isolated snapshot using the same state as the live attempt.
			if not _check(SaveSystem.suspend_run(state), "save the failed round after Retry"): return false
			if not _check(SaveSystem.resume_run_result(state).status == "loaded" and expected == _resume_witness(),
					"Resume preserves entry, seed, consumed potions, blessings and lives"): return false
			checked_resume = true
		retries += 1
	return false


func _resume_witness() -> Array:
	var context: Dictionary = state.mountain_round_context()
	return [context.encounter, context.entry, context.seed, state.phase7.lives, state.gold,
		state.carried_potions.duplicate(true), state.cathedral_blessings.duplicate(true)]


func _choose_offering(context: Dictionary) -> bool:
	if mode == "stock" or OS.get_environment("M8_T9_ADAPT_OFFERS") != "1":
		return super._choose_offering(context)
	var parent = state
	var chosen := ""
	var chosen_item := ""
	var best := -INF
	var scores := {}
	for offer: String in context.entry.locked_offers:
		var items: Array[String] = [""]
		if offer == "frosted_mirror":
			items.clear()
			var owned: Array[GearItem] = parent.equipped_gear()
			owned.append_array(parent.inventory)
			for item: GearItem in owned:
				if item.tier == GearItem.Tier.LEGENDARY: items.append(item.instance_id)
		for item_id: String in items:
			state = SaveSystem.detached_candidate(parent)
			if state.choose_mountain_offering(offer, item_id):
				var entry: Dictionary = state.mountain_round_context().entry
				var plan := _best_plan(_bars(), state.current_target_monster(), entry, [])
				scores[offer + "/" + item_id] = plan.score
				if plan.score > best:
					best = plan.score
					chosen = offer
					chosen_item = item_id
			state.free()
			state = parent
	series.events.append({"kind": "finale_offering", "round": context.entry.round, "offered": context.entry.locked_offers,
		"chosen": chosen, "mirror_item": chosen_item, "estimated_no_potion_margins": scores})
	return _check(not chosen.is_empty() and state.choose_mountain_offering(chosen, chosen_item), "choose answerable finale offering")


func _sell_surplus(town: bool) -> void:
	# Keep one owned alternative available for a later matchup or Mirror.
	if shopping_for_road and mode != "stock" and state.inventory.size() <= 1: return
	super._sell_surplus(town)


func _reinvest_town() -> void:
	# Spend at most half the remaining earned wallet, and preserve current potion stock.
	var reserve := int(state.gold / 2)
	for index in 5:
		if state.gold - state.shop_reroll_cost < reserve: break
		var before: int = state.gold
		if not _check(state.town_shop_transaction("reroll", "", state.phase7.revision), "pay for a visible shop reroll"): return
		_record_purchase("reroll", state.gold - before, {})
		var best: GearItem
		var gain := 0.05
		for item: GearItem in state.shop_offers:
			if not state.can_store_shop_offer(item) or state.gold - state.shop_purchase_price_for(item) < reserve: continue
			var score := Policy.gear_delta(state, item, policy, primary)
			if score > gain:
				best = item
				gain = score
		if best != null:
			before = state.gold
			if not _check(state.town_shop_transaction("buy", best.instance_id, state.phase7.revision),
					"buy a visible reroll upgrade within the earned budget"): return
			_record_purchase("gear", state.gold - before, _item(best))
			_equip_upgrades()


func _use_potion(road: bool, retries: int, monster: Monster) -> void:
	planned_bar.clear()
	if mode == "stock":
		super._use_potion(road, retries, monster)
		return
	var context: Dictionary = state.mountain_round_context()
	var bars := _bars()
	var raw := _best_plan(bars, monster, context.entry, [])
	var parent = state
	var swap_id := ""
	for item: GearItem in parent.inventory:
		if item.is_unidentified: continue
		state = SaveSystem.detached_candidate(parent)
		if state.equip_from_inventory(state.blacksmith_owned_item(item.instance_id)):
			var alternate := _best_plan(_bars(), monster, context.entry, [])
			if alternate.score > raw.score * 1.05:
				raw = alternate
				swap_id = item.instance_id
		state.free()
		state = parent
	if not swap_id.is_empty():
		var before: int = state.gold
		var item: GearItem = state.blacksmith_owned_item(swap_id)
		if _check(state.equip_from_inventory(item), "equip the owned matchup alternative"):
			series.income.resale += state.gold - before
			series.events.append({"kind": "road_gear_swap", "encounter": context.encounter, "round": context.entry.round,
				"item": _item(item)})
			bars = _bars()
			raw = _best_plan(bars, monster, context.entry, [])
	planned_bar = raw.bar
	var reserve: bool = mode == "reserve" and context.encounter != "finale" and state.phase7.lives > 1
	if state.carried_potions.is_empty() or reserve or raw.score >= 1.08: return
	var best := raw
	var winning_potion := ""
	for potion: Dictionary in state.carried_potions:
		var score := _best_plan(bars, monster, context.entry, [potion])
		if score.score > best.score + 0.025:
			best = score
			winning_potion = potion.instance_id
	if not winning_potion.is_empty() and _check(state.use_fight_potion(winning_potion), "apply a real carried potion"):
		planned_bar = best.bar
		series.events.append({"kind": "tactical_potion", "encounter": context.encounter, "round": context.entry.round,
			"item": winning_potion, "no_potion_margin": raw.score, "with_potion_margin": best.score})


func _attempt_rotation(retries: int) -> Array[Skill]:
	if mode == "stock" or planned_bar.is_empty(): return super._attempt_rotation(retries)
	return planned_bar.duplicate()


func _bars() -> Array:
	var available := {}
	for skill: Skill in state.unlocked_skills(): available[skill.id] = skill
	var result: Array = [Policy.rotation(state, primary, "ordinary", 0), state.rotation.duplicate()]
	var patterns := [["rending_thrust", "quick_cut"], ["rending_slash", "quick_cut"],
		["rending_slash", "heavy_slash"], ["venom_jab", "poison_strike"], ["venom_jab", "death_strike"],
		["beguiling_strike", "death_strike"], ["quick_cut", "pick_pocket", "big_score"]]
	for pattern: Array in patterns: result.append(Policy._skills(available, pattern))
	for skill: Skill in available.values():
		if skill.category != Skill.Category.ATTACK or skill.id == "skill.hold": continue
		var single: Array[Skill] = [skill]
		result.append(single)
	return result


func _best_plan(bars: Array, target: Monster, entry: Dictionary, potions: Array) -> Dictionary:
	var best := {"score": -INF, "bar": [] as Array[Skill]}
	var active: Array[Skill] = state.unlocked_skills()
	var player: PlayerStats = state.current_player_stats()
	var seen := {}
	for bar: Array[Skill] in bars:
		var rotation := BuildResolver.resolve_rotation(bar, active)
		var key := ",".join(_skill_ids(rotation))
		if key.is_empty() or seen.has(key): continue
		seen[key] = true
		var worst := INF
		for seed_value: int in CALIBRATION:
			var result := _resolve_target(rotation, player, target, entry, seed_value, potions)
			worst = minf(worst, _margin(result, target.hp))
		if worst > best.score: best = {"score": worst, "bar": bar}
	return best


func _resolve_target(bar: Array[Skill], player: PlayerStats, target: Monster, entry: Dictionary,
		seed_value: int, potions: Array = []) -> CombatResolver.CombatResult:
	var duration := Catalog.duration_ms(target.id)
	if duration == 0: duration = Catalog.BASE_DURATION_MS
	return CombatResolver.resolve_with_potions(bar, player, target, duration, seed_value, false, potions, true, entry)


func _margin(result: CombatResolver.CombatResult, hp: int) -> float:
	if not result.is_valid: return -1.0
	if result.is_win:
		return 1.0 + maxf(0, result.effective_window_ms - result.victory_time_ms) / float(result.effective_window_ms)
	return result.total_health_loss() / float(hp)


func _isolate_mechanics() -> void:
	series = _new_series()
	if not _check(state.begin_mountain_ascent(), "open detached diagnostic ascent"): return
	var bars := _bars()
	for id: String in ["gormac", "ezmerelda", "yeti_chieftain", "mysterious_hermit", "pumacorn", "banshee_harpee"]:
		var first := Mountain.round_entry(1)
		var initial := Catalog.monster(id)
		var bar: Array[Skill] = _best_plan(bars, initial, first, []).bar
		var rotation := BuildResolver.resolve_rotation(bar, state.unlocked_skills())
		var player: PlayerStats = state.current_player_stats()
		for seed_value: int in EVALUATION:
			var opening := _resolve_target(rotation, player, initial, first, seed_value)
			var upper: bool = id in ["mysterious_hermit", "pumacorn", "banshee_harpee"]
			var entry := Mountain.round_entry(2 if upper else 1)
			if upper: entry.entry_signature = opening.mountain_signature
			var target := Catalog.monster(id, entry.round, entry.entry_signature)
			var off := target.duplicate() as Monster
			var control := entry.duplicate(true)
			match id:
				"gormac":
					off.stun_duration_ms = 0
					off.interrupt_skip_count = 0
				"ezmerelda": off.cleanse_threshold = 0
				"yeti_chieftain":
					off.slow = 0.0
					off.suppress = 0.0
				"mysterious_hermit": control.entry_signature.erase("hermit_learning")
				"pumacorn":
					off.armor = 0
					off.poison_resistance = 0.0
				"banshee_harpee": off.id = "diagnostic_without_curse"
			var on := _resolve_target(rotation, player, target, entry, seed_value)
			var without := _resolve_target(rotation, player, off, control, seed_value)
			_record_mechanic(id, entry.round, seed_value, target.hp, rotation, on, without,
				{"starting_round_win": opening.is_win, "entry_signature": entry.entry_signature})
			if id == "banshee_harpee":
				_compare_cooldown_skill(initial, first, player, seed_value)
	_finale_mechanics(bars)
	if OS.get_environment("M8_T9_COOLDOWN_CONTROL") == "1":
		# The authored weapon is a diagnostic substitution, never a route reward.
		state.equipped_weapon = load("res://data/gear/nightkiss_kitana.tres") as GearItem
		var harpee := Catalog.monster("banshee_harpee")
		var player: PlayerStats = state.current_player_stats()
		for seed_value: int in EVALUATION:
			_compare_cooldown_skill(harpee, Mountain.round_entry(), player, seed_value, true)


func _compare_cooldown_skill(initial: Monster, first: Dictionary, player: PlayerStats, seed_value: int,
		conditional_weapon: bool = false) -> void:
	var attacks := Policy.rotation(state, primary, "ordinary", 0)
	for skill: Skill in state.unlocked_skills():
		if skill.cooldown_ms <= 0: continue
		var bar: Array[Skill] = [skill]
		bar.append_array(attacks)
		var opening := _resolve_target(bar, player, initial, first, seed_value)
		var entry := Mountain.round_entry(2)
		entry.entry_signature = opening.mountain_signature
		var target := Catalog.monster("banshee_harpee", 2)
		var control := target.duplicate() as Monster
		control.id = "diagnostic_without_curse"
		_record_mechanic("banshee_harpee_cooldown_skill", 2, seed_value, target.hp, bar,
			_resolve_target(bar, player, target, entry, seed_value), _resolve_target(bar, player, control, entry, seed_value),
			{"starting_round_win": opening.is_win, "entry_signature": entry.entry_signature, "conditional_weapon": conditional_weapon})
		var dragon := Catalog.monster("finale", 3)
		var song := Mountain.round_entry(3)
		song.selected_offerings = ["haunting_song"]
		_record_mechanic("haunting_song_cooldown_skill", 3, seed_value, dragon.hp, bar,
			_resolve_target(bar, player, dragon, song, seed_value),
			_resolve_target(bar, player, dragon, Mountain.round_entry(3), seed_value),
			{"conditional_weapon": conditional_weapon})


func _finale_mechanics(bars: Array) -> void:
	var mirror: GearItem
	for item: GearItem in state.equipped_gear():
		if item.tier == GearItem.Tier.LEGENDARY:
			mirror = item
			break
	var checkpoint: Dictionary = state.phase7.mountain.checkpoints
	for round_number in [1, 2, 3]:
		var control := Mountain.round_entry(round_number)
		checkpoint["finale"] = control
		var target := Catalog.monster("finale", round_number)
		var bar: Array[Skill] = _best_plan(bars, target, control, []).bar
		var player: PlayerStats = state.current_player_stats()
		var rotation := BuildResolver.resolve_rotation(bar, state.unlocked_skills())
		for offering: String in OFFERINGS:
			if offering == "frosted_mirror" and mirror == null: continue
			var entry := Mountain.round_entry(round_number)
			entry.selected_offerings = [offering]
			if offering == "frosted_mirror": entry.mirror_instance_id = mirror.instance_id
			checkpoint["finale"] = entry
			var changed_stats: PlayerStats = state.current_player_stats()
			var changed_bar := BuildResolver.resolve_rotation(bar, state.unlocked_skills())
			var modified := Catalog.monster("finale", round_number, {}, entry)
			var authored_hp := modified.hp
			modified.hp = target.hp
			for seed_value: int in EVALUATION:
				var on := _resolve_target(changed_bar, changed_stats, modified, entry, seed_value)
				var without := _resolve_target(rotation, player, target, control, seed_value)
				_record_mechanic(offering, round_number, seed_value, target.hp, rotation, on, without,
					{"removed_macro": changed_bar.is_empty(), "mirror": mirror.id if offering == "frosted_mirror" else "",
						"authored_hp": authored_hp})
			checkpoint["finale"] = control
	checkpoint.erase("finale")


func _record_mechanic(label: String, round_number: int, seed_value: int, hp: int, bar: Array[Skill],
		on: CombatResolver.CombatResult, off: CombatResolver.CombatResult, details: Dictionary) -> void:
	mechanic_rows.append({"file": case_name, "primary": primary, "mechanic": label, "round": round_number,
		"seed": seed_value, "hp": hp, "bar": _skill_ids(bar), "on": _mechanic_result(on),
		"off": _mechanic_result(off), "details": details})


func _mechanic_result(result: CombatResolver.CombatResult) -> Dictionary:
	return {"valid": result.is_valid, "won": result.is_win, "damage": result.total_health_loss(),
		"margin": result.effective_window_ms - result.victory_time_ms if result.is_win else null,
		"healing": result.enemy_healing, "casts": result.cast_events.size(), "signature": result.mountain_signature}
