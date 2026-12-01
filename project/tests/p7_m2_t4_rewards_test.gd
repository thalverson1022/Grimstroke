extends "res://tests/p7_m2_t3_town_test.gd"

func clear_fault() -> void:
	SaveSystem.write_fault = Callable()

func run() -> void:
	var state = root.get_node("BuildState")
	check(SaveSystem.save_path != SaveSystem.SAVE_PATH and Phase7AdventureBoundary.paths_valid(), "isolated paths")
	if failed:
		quit(1)
		return
	SaveSystem.delete_save()
	state.reset()
	var registry := BuildContentRegistry.adventure()
	state.set_class(registry.classes["class.rogue"])
	state.select_tree(registry.trees["tree.bladedancer"])
	check(SaveSystem.save_run(state) and state.initialize_town_shop(), "fresh tutorial fixture")
	var stock: Array = state.shop_offers.map(func(item): return item.instance_id)
	var potions: Array = state.town_potion_offers.duplicate(true)
	check(state.depart_adventure("tutorial", state.phase7.revision, state.next_adventure_action_id()), "depart tutorial")
	state.phase7.lives = 2
	for encounter in 4:
		check(state.current_encounter_index == encounter, "normal tutorial progression index")
		state.run_phase = state.RunPhase.PLANNING
		state.tavern_map_choice_made = true
		state.rotation.assign(state.unlocked_skills().slice(0,1))
		state.set_locked(true)
		check(SaveSystem.save_run(state), "save preparation")
		var result := CombatResolver.CombatResult.new()
		result.is_win = true
		result.gold_stolen = 7
		result.duration_ms = state.current_target_duration_ms()
		result.total_damage = state.current_target_monster().hp
		var gold: int = state.gold
		var seed_before: int = state.current_combat_rng_seed()
		var history: int = state.run_encounter_history.size()
		SaveSystem.write_fault = func(stage): return stage == "replacement"
		check(not state.commit_fight_result(result, state.current_target_monster()), "failed attempt commit")
		check(state.gold == gold and state.run_phase == state.RunPhase.PLANNING and state.current_combat_rng_seed() == seed_before and state.run_encounter_history.size() == history, "failed attempt preserves preparation theft seed history")
		clear_fault()
		var committed: bool = state.commit_fight_result(result, state.current_target_monster())
		check(committed, "commit result before playback: " + SaveSystem.last_error)
		if not committed:
			quit(1)
			return
		check(state.gold == gold + 7 and not state.commit_fight_result(result, state.current_target_monster()), "theft once and duplicate result rejected")
		check(SaveSystem.load_run_result(state).status == "loaded" and state.gold == gold + 7 and state.run_encounter_history.size() == history + 1, "reload during playback preserves theft result history")
		var points: int = state.earned_talent_points
		gold = state.gold
		var reward_gold: int = state.current_modified_reward_gold()
		var reward_points: int = state.current_reward().talent_points
		check(state.current_reward().gold_amount == [12,18,24,36][encounter] and reward_points == [1,0,2,3][encounter], "explicit accepted tutorial reward table")
		SaveSystem.write_fault = func(stage): return stage == "replacement"
		check(not state.claim_current_reward(true) and state.gold == gold and state.earned_talent_points == points and not state.has_claimed_current_reward(), "failed claim leaves all receipts currency points items unchanged")
		clear_fault()
		check(state.claim_current_reward(true), "claim durable even when caller requests deferred currency")
		check(state.gold == gold + reward_gold and state.earned_talent_points == points + reward_points and not state.claim_current_reward(), "currency points and claim receipt exactly once")
		check(SaveSystem.load_run_result(state).status == "loaded" and state.has_claimed_current_reward() and state.gold == gold + reward_gold and state.committed_reward_gold == reward_gold, "reload before animation retains claimed currency")
		if encounter > 0:
			var slot: int = [GearItem.SlotType.TRINKET, GearItem.SlotType.HELM, GearItem.SlotType.ARMOR][encounter - 1]
			var gear: GearItem = state.inventory.back()
			check(gear != null and gear.slot == slot and gear.instance_id != "" and state.equipped_item_for_slot(slot) == null, "tutorial reward delivered to backpack with durable identity")
			if encounter > 1: check(gear.tier == GearItem.Tier.BASIC and gear.affixes.size() == 1, "Basic fixed slot single subclass affix")
		if encounter < 3: check(state.continue_after_win(), "durable normal tutorial advancement")
	check(state.earned_talent_points == 6, "four fights grant six points")
	check(state.complete_expedition_to_town(), "completed tutorial returns town")
	check(state.phase7.lives == 2 and state.phase7.max_lives == 3, "tutorial completion does not heal lives")
	check(state.ghit_introduction_pending and state.phase7.tutorial_completed and state.pending_contract_offers.size() == 3, "Ghit and contracts unlocked")
	check(state.shop_offers.map(func(item): return item.instance_id) == stock and state.town_potion_offers == potions, "no stock refresh on tutorial completion")
	# Occupied slot routes straight to inventory; full inventory preserves exact item.
	for encounter in [1,2,3]:
		state.current_encounter_index = encounter
		state.run_phase = state.RunPhase.RESULT
		state.last_fight_won = true
		state.claimed_reward_encounter_indices.erase(encounter)
		state.inventory.clear()
		if encounter == 1: state.equipped_trinket = null
		check(SaveSystem.save_run(state) and state.claim_current_reward(), "occupied tutorial slot automatic backpack delivery")
		check(state.inventory.size() == 1 and not state.has_pending_reward_choice(), "occupied gear remains equipped without prompt")
		state.claimed_reward_encounter_indices.erase(encounter)
		if encounter == 1:
			state.inventory.clear()
			state.inventory.append(load("res://data/gear/crude_dagger.tres").duplicate(true))
		for i in state.INVENTORY_CAPACITY - 1: state.inventory.append(load("res://data/gear/crude_dagger.tres").duplicate(true))
		check(SaveSystem.save_run(state) and state.claim_current_reward(), "full capacity claim commits pending tutorial item")
		check(state.has_pending_reward_choice() and state.inventory.size() == state.INVENTORY_CAPACITY, "overflow no replacement or extra capacity")
		var item: GearItem = state.pending_reward_choices[0]
		var payload: Dictionary = SaveSystem._gear_entry_to_data(item)
		check(SaveSystem.load_run_result(state).status == "loaded" and SaveSystem._gear_entry_to_data(state.pending_reward_choices[0]) == payload, "overflow exact item survives reload without reroll")
		item = state.pending_reward_choices[0]
		SaveSystem.write_fault = func(stage): return stage == "replacement"
		check(not state.skip_pending_reward_gear() and state.has_pending_reward_choice(), "failed decline preserves obligation")
		clear_fault()
		if encounter == 2:
			check(state.skip_pending_reward_gear() and not state.skip_pending_reward_gear(), "explicit decline once")
		else:
			state.inventory.pop_back()
			check(SaveSystem.save_run(state), "space-making committed")
			item = state.pending_reward_choices[0]
			SaveSystem.write_fault = func(stage): return stage == "replacement"
			check(not state.choose_pending_reward_gear(item) and state.has_pending_reward_choice(), "failed delivery preserves exact pending item")
			clear_fault()
			check(state.choose_pending_reward_gear(item) and not state.choose_pending_reward_gear(item), "deliver exact overflow item once after room")
	# Retained own candidates recover across partial writes and recovery retries.
	for stage in ["flush", "backup", "replacement"]:
		state.current_encounter_index = 0
		state.run_phase = state.RunPhase.RESULT
		state.last_fight_won = true
		state.claimed_reward_encounter_indices.erase(0)
		check(SaveSystem.save_run(state), "recovery fixture committed")
		SaveSystem.write_fault = func(value): return value == stage
		check(not state.claim_current_reward() and FileAccess.file_exists(SaveSystem.save_path + ".tmp"), "retained candidate after " + stage)
		clear_fault()
		if stage == "flush":
			# Emulate the incomplete bytes a genuine failed store/flush can leave;
			# ownership receipt is captured at failure, as in the real writer.
			var partial := FileAccess.open(SaveSystem.save_path + ".tmp", FileAccess.WRITE)
			partial.store_string("{")
			partial.close()
			SaveSystem._failed_commit_files.files = SaveSystem._commit_files()
		if stage == "replacement":
			SaveSystem.write_fault = func(value): return value == "recovery_replacement"
			check(not state.claim_current_reward() and FileAccess.file_exists(SaveSystem.save_path + ".recovery"), "interrupted recovery remains retryable")
			clear_fault()
		check(state.claim_current_reward() and not FileAccess.file_exists(SaveSystem.save_path + ".tmp"), "retry restores committed generation and claims once after " + stage)
	# Explicit title recovery and reset must not leave a stale in-process receipt.
	for reset_kind in ["explicit", "new"]:
		state.claimed_reward_encounter_indices.erase(0)
		check(SaveSystem.save_run(state), "lifecycle fixture")
		SaveSystem.write_fault = func(value): return value == "replacement"
		check(not state.claim_current_reward(), "lifecycle failed commit")
		clear_fault()
		if reset_kind == "explicit":
			check(SaveSystem.recover_previous_generation(), "explicit recovery")
		else:
			check(SaveSystem.delete_save(), "delete failed transaction run")
			state.reset()
			state.set_class(registry.classes["class.rogue"])
			state.select_tree(registry.trees["tree.bladedancer"])
			state.run_phase = state.RunPhase.RESULT
			state.last_fight_won = true
			check(SaveSystem.save_run(state), "new run after failed transaction")
		check(state.claim_current_reward(), "transaction after " + reset_kind + " succeeds")
	print("Phase7 M2 T4 rewards: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)

