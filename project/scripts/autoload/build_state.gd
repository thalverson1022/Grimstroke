extends Node
## Shared in-progress build state for the P2:M3 Build Planner screens.
## Holds only data + signals per docs/Conventions.md's UI architecture
## principle -- screens read/write this instead of holding game state
## themselves.

signal build_changed
signal lock_changed
signal run_state_changed
signal stats_preview_changed
signal gold_spent

enum RunPhase {
	PLANNING,
	FIGHTING,
	RESULT,
	CONTRACT_OFFER,
	CONTRACT_ROUTE,
	RUN_ENDED,
}

enum RunOutcome {
	NONE,
	FIGHT_WIN,
	FIGHT_LOSS_RETRY,
	ADVENTURE_RESTART_REQUIRED,
	CONTRACT_FAILED,
	CONTRACT_VICTORY,
	ALL_BOSSES_DEFEATED,
}

const INVENTORY_CAPACITY := 3
const TALENT_POINT_CAP := BuildProgression.POINT_CAP
const SELL_VALUE_RATIO := 0.5
const DEFAULT_ADVENTURE_SEED := 1
const RunRngSystem = preload("res://scripts/systems/run_rng.gd")
const ContractOfferSourceScript = preload("res://scripts/systems/contract_offer_source.gd")
const StatCatalog := preload("res://scripts/systems/stat_catalog.gd")
const STARTER_DAGGER_PATH := "res://data/gear/crude_dagger.tres"
const SHOP_REROLL_INITIAL_COST := 5
const SHOP_REROLL_COST_STEP := 5
const OVERKILL_GOLD_DAMAGE_STEP := 100.0
const OVERKILL_GOLD_PER_STEP := 10
const OVERKILL_GOLD_CAP := 50
const GOLDEN_GREEVES_OVERKILL_MULTIPLIER := 10

var introduction_pending := false
var ghit_introduction_pending := false
const DOJO_INTRO_COMPLETE := 2
var dojo_intro_beat := 0
var blacksmith_intro_beat := 0
var skip_contract_departure_confirmation := false
var skip_temper_confirmation := false
var cathedral_intro_beat := 0
var cathedral_pending_gear: Array[GearItem] = []
var cathedral_pending_potions: Array = []
var cathedral_pending_blessing: Dictionary = {}
var cathedral_return_position := -1
## A streak belongs to the current visit. Pending ritual rewards are saved separately.
var cathedral_basic_dagger_streak := 0
var cathedral_blessings: Array = []
var cathedral_result := ""
var alchemist_intro_beat := 0
var shop_intro_beat := 0
var phase7: Dictionary = Phase7AdventureState.fresh()
# Presentation records retain sold slots without owning purchased gear twice.
var town_shop_slots: Array = []
var town_potion_offers: Array = []
var potion_reroll_count := 0
var carried_potions: Array = []
var applied_fight_potions: Array = []
const UPGRADE_CATALOG = preload("res://scripts/systems/town_upgrade_catalog.gd")
var town_services: Dictionary = UPGRADE_CATALOG.fresh()
var town_upgrade_offers: Array = []
var relic_purchase_order: Array = []
const POTION_CATALOG = preload("res://scripts/systems/potion_catalog.gd")
const BLACKSMITH = preload("res://scripts/systems/blacksmith_service.gd")
const CATHEDRAL = preload("res://scripts/systems/cathedral_service.gd")
const MOUNTAIN = preload("res://scripts/systems/mountain_adventure_state.gd")
const MOUNTAIN_ENCOUNTERS = preload("res://scripts/systems/mountain_encounter_catalog.gd")

var ranked_build: RankedBuild = null
var is_test_mode := false
var last_build_error := ""
var rotation_changes: Dictionary = {"removed": [], "overflow": []}

var selected_class: ClassDef = null
var selected_trees: Array[SubclassTree] = []
var selected_talents: Array[Talent] = []
var rotation: Array[Skill] = []
var adventure_seed: int = DEFAULT_ADVENTURE_SEED
var gold: int = 0
var combat_stolen_gold: int = 0
var earned_talent_points: int = 0
var inventory: Array[GearItem] = []
var claimed_reward_encounter_indices: Array[int] = []
var shop_unlocked: bool = false
var shop_round_pending: bool = false
var shop_reroll_used: bool = false
var shop_reroll_count: int = 0
var shop_reroll_cost: int = SHOP_REROLL_INITIAL_COST
var shop_round_index: int = 0
var shop_offers: Array[GearItem] = []
const SHOP_OFFER_COUNT := 6
const CONTRACT_SHOP_RARITY_CURVE := [
	{
		"depth": 1,
		"weights": {
			GearItem.Tier.BASIC: 65,
			GearItem.Tier.MASTER: 23,
			GearItem.Tier.EPIC: 6,
			GearItem.Tier.CURSED: 2,
			GearItem.Tier.CHAOS: 3,
			GearItem.Tier.UNIQUE: 1,
			GearItem.Tier.LEGENDARY: 1,
		},
	},
	{
		"depth": 6,
		"weights": {
			GearItem.Tier.BASIC: 55,
			GearItem.Tier.MASTER: 26,
			GearItem.Tier.EPIC: 10,
			GearItem.Tier.CURSED: 4,
			GearItem.Tier.CHAOS: 4,
			GearItem.Tier.UNIQUE: 2,
			GearItem.Tier.LEGENDARY: 1,
		},
	},
	{
		"depth": 12,
		"weights": {
			GearItem.Tier.BASIC: 43,
			GearItem.Tier.MASTER: 29,
			GearItem.Tier.EPIC: 15,
			GearItem.Tier.CURSED: 7,
			GearItem.Tier.CHAOS: 5,
			GearItem.Tier.UNIQUE: 3,
			GearItem.Tier.LEGENDARY: 1,
		},
	},
]
const SHOP_ROLL_TIERS: Array[GearItem.Tier] = [
	GearItem.Tier.BASIC,
	GearItem.Tier.MASTER,
	GearItem.Tier.EPIC,
	GearItem.Tier.CURSED,
	GearItem.Tier.CHAOS,
	GearItem.Tier.UNIQUE,
	GearItem.Tier.LEGENDARY,
]
const SHOP_UNIQUE_ROLL_ATTEMPTS := 80
const STANDARD_MAX_ATTEMPTS := 2
const REWARD_UPGRADE_BASIC_TO_MASTER_BP := 1500
const REWARD_UPGRADE_MASTER_SPLIT_BP := 800
const REWARD_UPGRADE_BRANCH_BP := 300
const REWARD_UPGRADE_LEGENDARY_BP := 100
const RARITY_UPGRADE_STEPS := [
	[GearItem.Tier.BASIC, GearItem.Tier.MASTER, "basic_to_master", REWARD_UPGRADE_BASIC_TO_MASTER_BP],
	[GearItem.Tier.MASTER, GearItem.Tier.EPIC, "master_to_epic_or_cursed", REWARD_UPGRADE_MASTER_SPLIT_BP],
	[GearItem.Tier.EPIC, GearItem.Tier.UNIQUE, "epic_to_unique", REWARD_UPGRADE_BRANCH_BP],
	[GearItem.Tier.CURSED, GearItem.Tier.CHAOS, "cursed_to_chaos", REWARD_UPGRADE_BRANCH_BP],
	[GearItem.Tier.CHAOS, GearItem.Tier.LEGENDARY, "chaos_to_legendary", REWARD_UPGRADE_LEGENDARY_BP],
	[GearItem.Tier.UNIQUE, GearItem.Tier.LEGENDARY, "unique_to_legendary", REWARD_UPGRADE_LEGENDARY_BP],
]
const REWARD_UPGRADE_BP_DENOMINATOR := 10000
const REWARD_UPGRADE_MIN_CONTRACT_DEPTH := 1
const REWARD_UPGRADE_MAX_CONTRACT_DEPTH := 12
const REWARD_UPGRADE_MAX_RELATIVE_DEPTH_BONUS := 0.5
var pending_reward_choices: Array[GearItem] = []
var equipped_weapon: GearItem = null
var equipped_helm: GearItem = null
var equipped_armor: GearItem = null
var equipped_trinket: GearItem = null
var equipped_charm: GearItem = null
var committed_reward_gold: int = 0
var equipped_legs: GearItem = null
var equipped_hands: GearItem = null
var pending_contract_offers: Array[ContractDef] = []
var active_contract: ContractDef = null
var current_route_node: ContractRouteNode = null
var claimed_route_reward_ids: Array[String] = []
var completed_contract_count: int = 0
# Stable reward identities; optional in older version-2 saves.
var secondary_subclass_offer_ids: Array[String] = []
var highest_run_dps: float = 0.0
var run_encounter_history: Array[Dictionary] = []
const RECAP_TOTALS := {"slain": 0, "biggest_hit": 0.0, "legendaries": 0, "rerolls": 0, "imbued": 0, "sacrificed": 0}
var run_recap_totals: Dictionary = RECAP_TOTALS.duplicate()
var contract_offer_index: int = 0
var defeated_generated_boss_ids: Array[String] = []
var current_encounter_index: int = 0
var encounter_failure_counts: Dictionary = {}
var encounter_retry_counts: Dictionary = {}
var run_phase: int = RunPhase.PLANNING
var run_outcome: int = RunOutcome.NONE
var last_fight_won: bool = false
var reward_result_basis: Dictionary = {}
var last_combat_result: CombatResolver.CombatResult = null
var tavern_map_choice_made: bool = false
## Build lock flag: locking the build enables the FIGHT button. Any build
## mutation (talents, macro, gear, ...) automatically clears it, since the
## lock refers to the build as it was when locked -- see _ready().
var build_locked: bool = false


func _ready() -> void:
	build_changed.connect(_clear_lock_on_change)


func _clear_lock_on_change() -> void:
	if build_locked:
		build_locked = false
		lock_changed.emit()


func set_locked(locked: bool) -> void:
	if locked and rotation.is_empty():
		locked = false
	if build_locked == locked:
		return
	build_locked = locked
	lock_changed.emit()


func reset(preserve_adventure_seed: bool = false) -> void:
	introduction_pending = false
	ghit_introduction_pending = false
	dojo_intro_beat = 0
	blacksmith_intro_beat = 0
	skip_contract_departure_confirmation = false
	skip_temper_confirmation = false
	cathedral_intro_beat = 0
	cathedral_pending_gear = []
	cathedral_pending_potions = []
	cathedral_pending_blessing = {}
	cathedral_return_position = -1
	cathedral_basic_dagger_streak = 0
	cathedral_blessings = []
	cathedral_result = ""
	alchemist_intro_beat = 0
	shop_intro_beat = 0
	town_potion_offers = []
	potion_reroll_count = 0
	carried_potions = []
	applied_fight_potions = []
	town_services = UPGRADE_CATALOG.fresh()
	town_upgrade_offers = []
	relic_purchase_order = []
	phase7 = Phase7AdventureState.fresh()
	town_shop_slots = []
	committed_reward_gold = 0
	is_test_mode = false
	SaveSystem.session_only = false
	var kept_seed := adventure_seed
	ranked_build = null
	last_build_error = ""
	rotation_changes = {"removed": [], "overflow": []}
	selected_class = null
	selected_trees = []
	selected_talents = []
	rotation = []
	adventure_seed = kept_seed if preserve_adventure_seed else DEFAULT_ADVENTURE_SEED
	gold = 0
	combat_stolen_gold = 0
	earned_talent_points = 0
	inventory = []
	claimed_reward_encounter_indices = []
	shop_unlocked = false
	shop_round_pending = false
	shop_reroll_used = false
	shop_reroll_count = 0
	shop_reroll_cost = SHOP_REROLL_INITIAL_COST
	shop_round_index = 0
	shop_offers = []
	pending_reward_choices = []
	equipped_weapon = null
	equipped_helm = null
	equipped_armor = null
	equipped_trinket = null
	equipped_charm = null
	equipped_legs = null
	equipped_hands = null
	pending_contract_offers = []
	active_contract = null
	current_route_node = null
	claimed_route_reward_ids = []
	completed_contract_count = 0
	secondary_subclass_offer_ids = []
	highest_run_dps = 0.0
	run_encounter_history = []
	run_recap_totals = RECAP_TOTALS.duplicate()
	contract_offer_index = 0
	defeated_generated_boss_ids = []
	current_encounter_index = 0
	encounter_failure_counts = {}
	encounter_retry_counts = {}
	run_phase = RunPhase.PLANNING
	run_outcome = RunOutcome.NONE
	last_fight_won = false
	last_combat_result = null
	reward_result_basis = {}
	tavern_map_choice_made = false
	build_changed.emit()
	run_state_changed.emit()


func set_adventure_seed(seed: int) -> void:
	adventure_seed = max(0, seed)
	run_state_changed.emit()


func current_encounter() -> Encounter:
	return RunFlow.load_encounter(current_encounter_index)


func is_contract_fight_active() -> bool:
	return (
		active_contract != null
		and current_route_node != null
		and current_route_node.monster != null
		and (
			run_phase == RunPhase.PLANNING
			or run_phase == RunPhase.FIGHTING
			or run_phase == RunPhase.RESULT
		)
	)


func current_target_monster() -> Monster:
	if is_mountain_ascent(): return mountain_target_monster(phase7.mountain.active_encounter)
	if is_contract_fight_active():
		return current_route_node.monster
	var encounter := current_encounter()
	return encounter.monster if encounter != null else null


func current_target_duration_ms() -> int:
	if is_mountain_ascent():
		return MOUNTAIN_ENCOUNTERS.duration_ms(phase7.mountain.active_encounter)
	if is_contract_fight_active():
		return current_route_node.duration_ms
	var encounter := current_encounter()
	return encounter.duration_ms if encounter != null else 0


func current_reward() -> EncounterReward:
	if is_mountain_ascent(): return null
	var reward: EncounterReward
	var points := 0
	if is_contract_fight_active():
		reward = current_route_node.reward
		if current_route_node.node_type == ContractRouteNode.NodeType.BOSS:
			points = BuildProgression.CONTRACT_POINTS
	else:
		var encounter := current_encounter()
		reward = encounter.reward if encounter != null else null
		if current_encounter_index >= 0 and current_encounter_index < BuildProgression.TAVERN_POINTS.size():
			points = BuildProgression.TAVERN_POINTS[current_encounter_index]
	if reward == null:
		return null
	var effective := reward.duplicate(false) as EncounterReward
	effective.talent_points = BuildProgression.reward_amount(earned_talent_points, points)
	if not is_test_mode and not is_contract_fight_active(): effective.unlocks_shop = false
	if not is_test_mode and not is_contract_fight_active() and current_encounter_index in [2, 3]:
		effective.fixed_gear_rewards = reward.fixed_gear_rewards.duplicate()
		var item := _tutorial_subclass_reward()
		if item != null: effective.fixed_gear_rewards.append(item)
	return effective


func _tutorial_subclass_reward() -> GearItem:
	if current_encounter_index not in [2, 3] or selected_trees.is_empty() or selected_trees[0] == null:
		return null
	# Authored tutorial values use the primary tree only. Ordinary generated loot,
	# and already committed owned/pending items, keep their existing behavior.
	var rewards := {
		"tree.assassin": [[StatCatalog.PERCENT_ELEMENTAL_DAMAGE, 0.30], [StatCatalog.INCREASED_ALL_STACKS, 2.0]],
		"tree.shadow": [[StatCatalog.PERCENT_PHYSICAL_DAMAGE, 0.23], [StatCatalog.PERCENT_ELEMENTAL_DAMAGE, 0.35]],
		"tree.bladedancer": [[StatCatalog.INCREASED_ALL_STACKS, 2.0], [StatCatalog.CRIT_CHANCE, 0.03]],
		"tree.thief": [[StatCatalog.CRIT_CHANCE, 0.04], [StatCatalog.INCREASED_GOLD, 0.25]],
	}
	var primary_id := selected_trees[0].id
	if not rewards.has(primary_id): return null
	var spec: Array = rewards[primary_id][current_encounter_index - 2]
	var modifier := StatModifier.new()
	modifier.stat_id = spec[0]
	modifier.stat = GearGenerator._legacy_stat_for_stat_id(modifier.stat_id)
	modifier.category = StatModifier.StatCategory.BASIC
	modifier.operation = StatModifier.OperationType.ADD
	modifier.value = spec[1]
	modifier.display_label = StatCatalog.label_for(modifier.stat_id)
	var slot := GearItem.SlotType.HELM if current_encounter_index == 2 else GearItem.SlotType.ARMOR
	var context := "tutorial:%d" % current_encounter_index
	var stable_id := RunRngSystem.id_for_context("gear.generated.reward", adventure_seed,
		RunRngSystem.CONTEXT_REWARD_CHOICE, [context, GearItem.Tier.BASIC, 0, 0, slot, 1])
	# Keep normal generated-gear serialization, validation and naming; no stat roll.
	return GearGenerator._generate_item_unchecked(GearGenerator._normalized_generation_request({
		"tier": GearItem.Tier.BASIC, "slot": slot, "id": stable_id,
		"deterministic_key": stable_id, "source_context": "reward_choice:%s" % context,
		"source_seed": adventure_seed, "contract_depth": 1, "value_scale": 1.0,
	}), [modifier])


func current_fight_label() -> String:
	if is_mountain_ascent():
		var target := current_target_monster()
		return target.display_name if target != null else ""
	if is_contract_fight_active():
		return current_route_node.display_name
	var encounter := current_encounter()
	return encounter.monster.display_name if encounter != null and encounter.monster != null else ""


func current_combat_rng_seed() -> int:
	if is_mountain_ascent(): return int(mountain_round_context().get("seed", 0))
	var fight_key := _current_fight_key()
	return RunRngSystem.seed_for_context(adventure_seed, RunRngSystem.CONTEXT_COMBAT, [fight_key, int(encounter_retry_counts.get(fight_key, 0))])


func can_start_current_fight() -> bool:
	return (
		build_locked
		and not rotation.is_empty()
		and run_phase == RunPhase.PLANNING
		and current_target_monster() != null
		and current_target_duration_ms() > 0
		and not needs_tavern_map_choice()
		and (not is_mountain_ascent() or _mountain_round_ready())
	)


func is_tavern_planning() -> bool:
	return (
		run_phase == RunPhase.PLANNING
		and not is_mountain_ascent()
		and not is_contract_fight_active()
		and current_encounter_index < RunFlow.tavern_encounter_count()
	)


func needs_tavern_map_choice() -> bool:
	return is_tavern_planning() and not tavern_map_choice_made


func choose_current_tavern_encounter() -> bool:
	if not is_test_mode:
		if not needs_tavern_map_choice() or phase7.expedition.get("kind", "") != "tutorial": return false
		var candidate = SaveSystem.detached_candidate(self)
		candidate._apply_tavern_encounter_entry()
		return _commit_town_candidate(candidate)
	return _apply_tavern_encounter_entry()

func _apply_tavern_encounter_entry() -> bool:
	if not is_tavern_planning():
		return false
	tavern_map_choice_made = true
	if not is_test_mode and not phase7.expedition.is_empty(): phase7.expedition.entered_encounter = str(current_encounter_index)
	run_state_changed.emit()
	return true


func pending_contract_offer() -> bool:
	return (
		run_phase == RunPhase.CONTRACT_OFFER
		and active_contract != null
		and current_route_node != null
		and not pending_contract_offers.is_empty()
	)


func start_contract_offer(context: Dictionary = {}) -> bool:
	if is_mountain_ascent() or (not is_test_mode and (phase7.status != "alive" or completed_contract_count >= 30)): return false
	var offer_context := context.duplicate(true)
	if offer_context.is_empty():
		offer_context = ContractOfferSourceScript.offer_context(
			adventure_seed,
			contract_offer_index,
			completed_contract_count
		)
	if not offer_context.has("earned_talent_points"):
		offer_context["earned_talent_points"] = earned_talent_points
	var defeated_value: Variant = offer_context.get("defeated_generated_boss_ids", [])
	if not offer_context.has("defeated_generated_boss_ids") or (typeof(defeated_value) == TYPE_ARRAY and defeated_value.is_empty()):
		offer_context["defeated_generated_boss_ids"] = defeated_generated_boss_ids.duplicate()
	var offers: Array[ContractDef]
	var cycle := {}
	if not is_test_mode and offer_context.get("include_generated", false) and not offer_context.get("include_authored", true):
		var roster = Phase7AdventureState.ROSTER
		var prior: Dictionary = phase7.roster_cycle
		if prior.is_empty():
			prior = roster.from_m5(adventure_seed, defeated_generated_boss_ids, pending_contract_offers)
		cycle = roster.next_board(prior, adventure_seed)
		offers = ContractOfferSourceScript.offers_for_roster_board(offer_context, cycle.previous_board)
	else:
		offers = ContractOfferSourceScript.contract_offers(offer_context)
	var contract: ContractDef = offers[0] if not offers.is_empty() else null
	if contract == null or contract.offer_node == null:
		return false
	contract_offer_index = int(offer_context.get("contract_offer_index", contract_offer_index))
	completed_contract_count = int(offer_context.get("completed_contract_count", completed_contract_count))
	pending_contract_offers = offers
	if not cycle.is_empty(): phase7.roster_cycle = cycle
	if not is_test_mode: phase7.offer_set_id = "%s/offers/%d" % [phase7.run_id, contract_offer_index]
	active_contract = contract
	current_route_node = contract.offer_node
	run_phase = RunPhase.CONTRACT_OFFER
	run_outcome = RunOutcome.NONE
	last_fight_won = false
	tavern_map_choice_made = false
	set_locked(false)
	run_state_changed.emit()
	return true


func start_generated_contract_loop_offer(settings: Dictionary = {}, generated_offer_count: int = 3) -> bool:
	return start_contract_offer(ContractOfferSourceScript.offer_context(
		adventure_seed,
		contract_offer_index,
		completed_contract_count,
		-1,
		settings,
		false,
		true,
		generated_offer_count
	))


func select_pending_contract_offer(contract_id: String) -> bool:
	if not is_test_mode and not phase7.expedition.is_empty(): return false
	if not pending_contract_offer():
		return false
	var contract := pending_contract_offer_by_id(contract_id)
	if contract == null or contract.offer_node == null:
		return false
	active_contract = contract
	current_route_node = contract.offer_node
	run_state_changed.emit()
	return true


func pending_contract_offer_by_id(contract_id: String) -> ContractDef:
	if contract_id == "":
		return null
	for contract in pending_contract_offers:
		if contract != null and _contract_offer_key(contract) == contract_id:
			return contract
	return null


func contract_offer_key(contract: ContractDef) -> String:
	return _contract_offer_key(contract)


func _contract_offer_key(contract: ContractDef) -> String:
	if contract == null:
		return ""
	if contract.id != "":
		return contract.id
	if contract.generated_route_id != "":
		return contract.generated_route_id
	return "%s:%s" % [contract.display_name, contract.source_seed]


func accept_contract_offer(contract_id: String = "") -> bool:
	if not is_test_mode and not phase7.expedition.is_empty(): return false
	if contract_id != "" and not select_pending_contract_offer(contract_id):
		return false
	if not pending_contract_offer():
		return false
	if current_route_node.next_nodes.is_empty():
		return false
	if active_contract == null or not active_contract.has_generated_route_state():
		current_route_node = current_route_node.next_nodes[0]
	run_phase = RunPhase.CONTRACT_ROUTE
	run_outcome = RunOutcome.NONE
	set_locked(false)
	run_state_changed.emit()
	return true


func can_return_to_contract_offer() -> bool:
	if not is_test_mode and not phase7.expedition.is_empty(): return false
	return (
		run_phase == RunPhase.CONTRACT_ROUTE
		and active_contract != null
		and active_contract.offer_node != null
		and current_route_node == active_contract.offer_node
		and not pending_contract_offers.is_empty()
		and claimed_route_reward_ids.is_empty()
	)


func return_to_contract_offer() -> bool:
	if not can_return_to_contract_offer():
		return false
	if active_contract.offer_node == null:
		return false
	current_route_node = active_contract.offer_node
	run_phase = RunPhase.CONTRACT_OFFER
	run_outcome = RunOutcome.NONE
	last_fight_won = false
	set_locked(false)
	run_state_changed.emit()
	return true


func needs_secondary_subclass_choice() -> bool:
	return (
		selected_class != null
		and (is_test_mode or phase7.status == "alive")
		and selected_trees.size() == 1
		and (completed_contract_count >= 1 if not is_test_mode else active_contract != null)
		and (run_phase in [RunPhase.CONTRACT_ROUTE, RunPhase.PLANNING] if is_test_mode else run_phase in [RunPhase.CONTRACT_OFFER, RunPhase.CONTRACT_ROUTE, RunPhase.PLANNING, RunPhase.RESULT])
	)


func secondary_subclass_choices() -> Array[SubclassTree]:
	var choices: Array[SubclassTree] = []
	if not needs_secondary_subclass_choice():
		return choices
	var pool: Array[SubclassTree] = []
	for tree in selected_class.trees:
		if tree != null and not selected_trees.has(tree):
			pool.append(tree)
	# Test Mode keeps all supported trees available.
	if is_test_mode:
		return pool
	if secondary_subclass_offer_ids.is_empty():
		var rng := RunRng.rng_for_context(adventure_seed, "secondary_tree_choices", [selected_class.id, selected_trees[0].id])
		while secondary_subclass_offer_ids.size() < 2 and not pool.is_empty():
			secondary_subclass_offer_ids.append(pool.pop_at(rng.randi_range(0, pool.size() - 1)).id)
	for id in secondary_subclass_offer_ids:
		for tree in selected_class.trees:
			if tree.id == id and not selected_trees.has(tree):
				choices.append(tree)
	return choices


func choose_secondary_tree(tree: SubclassTree) -> bool:
	if not is_test_mode:
		if not needs_secondary_subclass_choice() or tree == null or tree.id not in secondary_subclass_offer_ids:
			last_build_error = "Choose one of the earned subclass offers while preparing."
			return false
		var candidate = SaveSystem.detached_candidate(self)
		var candidate_tree: SubclassTree
		for choice in candidate.secondary_subclass_choices():
			if choice.id == tree.id: candidate_tree = choice
		if candidate_tree == null or not candidate._apply_secondary_tree(candidate_tree):
			candidate.free()
			return false
		var saved: bool = _commit_town_candidate(candidate)
		last_build_error = "" if saved else "Secondary selection was not saved. Retry. " + SaveSystem.last_error
		return saved
	return _apply_secondary_tree(tree)

func _apply_secondary_tree(tree: SubclassTree) -> bool:
	if tree == null or not secondary_subclass_choices().has(tree):
		last_build_error = "Choose one of the earned subclass offers."
		return false
	if ranked_build != null:
		if tree == null or selected_class == null or not selected_class.trees.has(tree):
			return false
		last_build_error = RankedBuild.content_error(tree)
		if last_build_error != "":
			return false
		return _finish_rank_edit(ranked_build.choose_secondary(tree, needs_secondary_subclass_choice()))
	if not needs_secondary_subclass_choice() or tree == null:
		return false
	if selected_trees.has(tree):
		return false
	if not PassiveAllocator.can_select_tree(selected_trees, tree):
		return false
	selected_trees.append(tree)
	_prune_rotation_to_unlocked()
	build_changed.emit()
	run_state_changed.emit()
	return true


func choose_contract_route_node(node: ContractRouteNode) -> bool:
	if not can_commit_contract_route_node(node): return false
	if not is_test_mode and not phase7.expedition.is_empty():
		var candidate = SaveSystem.detached_candidate(self)
		var target: ContractRouteNode
		for choice in candidate.current_route_node.next_nodes:
			if choice.id == node.id: target = choice
		if target == null or not candidate._apply_contract_route_entry(target):
			candidate.free()
			return false
		candidate.phase7.expedition.entered_encounter = target.id
		candidate.phase7.expedition.branches[candidate.phase7.expedition.last_cleared_node] = target.id
		return _commit_town_candidate(candidate)
	return _apply_contract_route_entry(node)


func _apply_contract_route_entry(node: ContractRouteNode) -> bool:
	if not can_commit_contract_route_node(node):
		return false
	if not _prepare_contract_route_node_for_combat(node):
		return false
	current_route_node = node
	run_phase = RunPhase.PLANNING
	run_outcome = RunOutcome.NONE
	last_fight_won = false
	set_locked(false)
	run_state_changed.emit()
	return true


func can_commit_contract_route_node(node: ContractRouteNode) -> bool:
	if run_phase != RunPhase.CONTRACT_ROUTE:
		return false
	if node == null or current_route_node == null:
		return false
	if not current_route_node.next_nodes.has(node):
		return false
	return _contract_route_node_has_commit_payload(node)


func _contract_route_node_has_commit_payload(node: ContractRouteNode) -> bool:
	if node == null:
		return false
	if node.monster != null and node.duration_ms > 0:
		return true
	if active_contract == null or not active_contract.has_generated_route_state():
		return false
	if not (node.node_type in [
		ContractRouteNode.NodeType.FIGHT,
		ContractRouteNode.NodeType.CAPTAIN,
		ContractRouteNode.NodeType.ELITE,
		ContractRouteNode.NodeType.BOSS,
	]):
		return false
	return not node.generated_encounter_payload.is_empty()


func _prepare_contract_route_node_for_combat(node: ContractRouteNode) -> bool:
	if node == null:
		return false
	if node.monster != null and node.duration_ms > 0:
		return true
	if active_contract == null or not active_contract.has_generated_route_state():
		return false
	if node.generated_encounter_payload.is_empty():
		return false
	var draft := GeneratedMonsterDraft.from_dictionary(node.generated_encounter_payload)
	if draft == null or draft.hp <= 0 or draft.duration_ms <= 0:
		return false
	var monster := draft.to_monster()
	monster.display_name = _generated_route_monster_display_name(node, draft)
	node.monster = monster
	node.duration_ms = draft.duration_ms
	return true


func _generated_route_monster_display_name(node: ContractRouteNode, draft: GeneratedMonsterDraft) -> String:
	var combat_name := String(node.combat_preview.get("monster_name", ""))
	if combat_name != "":
		return combat_name
	var route_name := String(node.route_preview.get("monster_name", ""))
	if route_name != "":
		return route_name
	return draft.display_name


func can_prepare_fight_potions() -> bool:
	if is_mountain_ascent(): return _mountain_round_ready()
	return not is_test_mode and phase7.status == "alive" and phase7.lives > 0 and not phase7.expedition.get("entered_encounter", "").is_empty() and run_phase == RunPhase.PLANNING and current_target_monster() != null and not needs_tavern_map_choice()


func use_fight_potion(id: String) -> bool:
	if not can_prepare_fight_potions(): return false
	for index in carried_potions.size():
		if carried_potions[index].instance_id != id: continue
		var candidate = SaveSystem.detached_candidate(self)
		candidate.applied_fight_potions.append(candidate.carried_potions.pop_at(index))
		# Potion use changes the encounter and belt, so keep the macro locked.
		return _commit_town_candidate(candidate, false)
	return false


## Settle a resolved attempt before exposing any playback or result controls.
func commit_fight_result(result: CombatResolver.CombatResult, monster: Monster, applied_potions: Array = []) -> bool:
	if is_mountain_ascent() or result == null or not result.is_valid or monster == null or not can_start_current_fight(): return false
	var candidate = SaveSystem.detached_candidate(self)
	if not candidate.start_fight():
		candidate.free()
		return false
	if applied_potions != candidate.applied_fight_potions:
		candidate.free()
		return false
	# Retire the encounter effects with its result and reward modifiers.
	var potion_effects := POTION_CATALOG.attempt_effects(applied_potions)
	candidate.applied_fight_potions.clear()
	candidate.reward_result_basis = {"is_valid": true, "is_win": result.is_win, "overkill_damage": result.overkill_damage,
		"potion_midas": potion_effects.midas if result.is_win else 0,
		"potion_gambler": potion_effects.gambler if result.is_win else 0, "bonus_gear_remaining": 0,
		"cathedral_gold": CATHEDRAL.count(candidate.cathedral_blessings, "victory_gold") if result.is_win else 0}
	if result.is_win:
		candidate.freeze_fought_rewards(current_player_stats())
	candidate.cathedral_blessings = CATHEDRAL.after_attempt(candidate.cathedral_blessings)
	candidate.record_combat_stolen_gold(result.gold_stolen)
	candidate.record_fight_result(result, monster)
	candidate.finish_fight(result.is_win)
	if not candidate.phase7.expedition.is_empty():
		candidate.phase7.expedition.entered_encounter = candidate.current_route_node.id if candidate.is_contract_fight_active() else str(candidate.current_encounter_index)
		candidate.phase7.expedition.attempt_sequence += 1
		candidate.phase7.expedition.withdrawal_covered = false
		candidate.phase7.result = {"schema": 1, "attempt_id": "%s/attempt/%d" % [candidate.phase7.expedition.id, candidate.phase7.expedition.attempt_sequence], "outcome": "win" if result.is_win else "loss", "summary": monster.display_name}
		candidate.phase7.location = "ended" if candidate.run_phase == RunPhase.RUN_ENDED else "result"
		if candidate.run_phase == RunPhase.RUN_ENDED: candidate.phase7.status = "failed"
		if result.is_win and candidate.phase7.expedition.kind == "contract" \
				and candidate.completed_contract_count == 29 and candidate._is_terminal_contract_victory_pending():
			candidate._begin_c30_rewards()
	var success := _commit_town_candidate(candidate)
	if success: last_combat_result = result
	return success


func start_fight() -> bool:
	if is_mountain_ascent() or not can_start_current_fight():
		return false
	combat_stolen_gold = 0
	last_combat_result = null
	reward_result_basis = {}
	tavern_map_choice_made = false
	if is_test_mode and is_contract_fight_active():
		pending_contract_offers = []
	run_phase = RunPhase.FIGHTING
	run_outcome = RunOutcome.NONE
	stats_preview_changed.emit()
	run_state_changed.emit()
	return true


## An invalid simulation is neither a loss nor a reward-bearing result.
func cancel_invalid_fight(result: CombatResolver.CombatResult) -> bool:
	if result == null or result.is_valid or run_phase != RunPhase.FIGHTING:
		return false
	run_phase = RunPhase.PLANNING
	run_outcome = RunOutcome.NONE
	if is_tavern_planning():
		tavern_map_choice_made = true
	run_state_changed.emit()
	return true


func finish_fight(won: bool) -> void:
	if is_mountain_ascent(): return
	last_fight_won = won
	if won:
		if _is_generated_boss_fight_active():
			mark_generated_boss_defeated(active_contract)
		run_outcome = RunOutcome.FIGHT_WIN
		run_phase = RunPhase.RESULT
	else:
		var key := _current_fight_key()
		encounter_failure_counts[key] = failure_count_for_current_encounter() + 1
		if not is_test_mode:
			_spend_global_life("Defeat")
			if phase7.lives > 0:
				run_outcome = RunOutcome.FIGHT_LOSS_RETRY
				run_phase = RunPhase.RESULT
		elif is_unlimited_retry_encounter() or failure_count_for_current_encounter() <= 1:
			run_outcome = RunOutcome.FIGHT_LOSS_RETRY
			run_phase = RunPhase.RESULT
		else:
			run_outcome = RunOutcome.CONTRACT_FAILED if is_contract_fight_active() else RunOutcome.ADVENTURE_RESTART_REQUIRED
			run_phase = RunPhase.RUN_ENDED
			set_locked(false)
	clear_combat_stolen_gold()
	run_state_changed.emit()


func record_fight_dps(dps: float) -> void:
	highest_run_dps = maxf(highest_run_dps, maxf(0.0, dps))


func record_fight_result(result: CombatResolver.CombatResult, monster: Monster) -> void:
	if result == null or monster == null or not result.is_valid:
		return
	last_combat_result = result
	record_fight_dps(result.dps)
	var summary := CombatRecap.summarize(result, monster)
	if result.is_win: run_recap_totals.slain += 1
	run_recap_totals.biggest_hit = maxf(run_recap_totals.biggest_hit, summary.biggest_hit)
	run_encounter_history.append({
		"fight_number": run_encounter_history.size() + 1,
		"contract_count": completed_contract_count + 1 if active_contract != null else 0,
		"contract_name": active_contract.display_name if active_contract != null else "Tavern",
		"enemy_name": monster.display_name,
		"enemy_role": _current_enemy_history_role(),
		"enemy_color": _current_enemy_history_color().to_html(false),
		"enemy_hp": monster.hp,
		"duration_ms": result.duration_ms,
		"total_damage": result.total_damage,
		"overkill_damage": result.overkill_damage,
		"player_dps": result.dps,
		"required_dps": float(summary.get("required_dps", 0.0)),
		"dps_difference": result.dps - float(summary.get("required_dps", 0.0)),
		"is_win": result.is_win,
	})


func failure_count_for_current_encounter() -> int:
	return int(encounter_failure_counts.get(_current_fight_key(), 0))


func attempts_remaining_for_current_encounter() -> int:
	if not is_test_mode: return phase7.lives
	if is_unlimited_retry_encounter():
		return -1
	return max(0, STANDARD_MAX_ATTEMPTS - failure_count_for_current_encounter())


func current_attempts_text() -> String:
	if not is_test_mode: return "Lives: %d/%d" % [phase7.lives, phase7.max_lives]
	if is_unlimited_retry_encounter():
		return "Attempts: unlimited"
	return "Attempts: %d/%d remaining" % [
		attempts_remaining_for_current_encounter(),
		STANDARD_MAX_ATTEMPTS,
	]


## The very first Tavern encounter (Mouthy Drunk, encounter index 0 in
## RunFlow.ENCOUNTER_PATHS) -- see docs/Phase_2_R5_Run_Rules_And_Determinism.md
## for the unlimited-retry exception this identifies. Must be an actual
## Tavern encounter (not a contract route node -- route nodes never reuse
## current_encounter_index) so a contract fight can never accidentally match
## on a stale index 0.
func is_unlimited_retry_encounter() -> bool:
	return is_test_mode and not is_contract_fight_active() and current_encounter_index == 0


func can_retry_current_encounter() -> bool:
	return (
		run_phase == RunPhase.RESULT
		and not is_mountain_ascent()
		and run_outcome == RunOutcome.FIGHT_LOSS_RETRY
		and not last_fight_won
	)


func retry_current_encounter() -> bool:
	if not is_test_mode:
		if not can_retry_current_encounter(): return false
		var candidate = SaveSystem.detached_candidate(self)
		if not candidate._apply_retry_current_encounter():
			candidate.free()
			return false
		candidate.phase7.result = {}
		candidate.phase7.location = "expedition"
		return _commit_town_candidate(candidate)
	return _apply_retry_current_encounter()


func _apply_retry_current_encounter() -> bool:
	if not can_retry_current_encounter():
		return false
	var key := _current_fight_key()
	encounter_retry_counts[key] = int(encounter_retry_counts.get(key, 0)) + 1
	run_phase = RunPhase.PLANNING
	run_outcome = RunOutcome.NONE
	last_fight_won = false
	# RETRY BUG FIX (combat-playback adjustment round 2 + retry bug,
	# 2026-07-19): Tavern retries must make the same encounter fightable
	# again without forcing a redundant map click. Contract retries do not
	# use tavern_map_choice_made, but setting it true here is harmless and
	# keeps the retry path uniform.
	tavern_map_choice_made = true
	set_locked(false)
	run_state_changed.emit()
	return true


func has_claimed_current_reward() -> bool:
	if is_contract_fight_active():
		return current_route_node != null and claimed_route_reward_ids.has(current_route_node.id)
	return claimed_reward_encounter_indices.has(current_encounter_index)


func claim_current_reward(defer_currency: bool = false) -> bool:
	if not is_test_mode:
		var candidate = SaveSystem.detached_candidate(self)
		if not candidate._apply_current_reward(false):
			candidate.free()
			return false
		return _commit_town_candidate(candidate)
	return _apply_current_reward(defer_currency)


func _apply_current_reward(defer_currency: bool = false) -> bool:
	if is_mountain_ascent(): return false
	if run_phase != RunPhase.RESULT or not last_fight_won:
		return false
	if has_claimed_current_reward():
		return false
	var reward := current_reward()
	if not can_claim_current_reward():
		return false
	# Freeze before points/items/economy mutations or deferred presentation.
	if not has_c30_completion():
		committed_reward_gold = current_modified_reward_gold() if reward != null else 0
	if is_contract_fight_active():
		claimed_route_reward_ids.append(current_route_node.id)
	else:
		var encounter := current_encounter()
		if encounter == null:
			return false
		claimed_reward_encounter_indices.append(current_encounter_index)
	if reward != null:
		if not defer_currency:
			add_gold(committed_reward_gold)
		# Points commit with the claim, not after a cosmetic animation.
		add_talent_points(reward.talent_points)
		if not has_c30_completion(): _prepare_contract_reward_choices(reward)
		for gear in reward.fixed_gear_rewards:
			if not is_test_mode and not is_contract_fight_active():
				_deliver_tutorial_gear(_detach_catalog_gear(gear))
			else:
				grant_gear(gear)

		if reward.unlocks_shop:
			shop_unlocked = true
	build_changed.emit()
	run_state_changed.emit()
	return true


func _prepare_contract_reward_choices(reward: EncounterReward) -> void:
	pending_reward_choices = _gear_choices_for_reward(reward)
	if is_contract_fight_active() and (not pending_reward_choices.is_empty() or not reward.fixed_gear_rewards.is_empty()):
		for index in int(reward_result_basis.get("potion_gambler", 0)):
			var bonus := _gear_choices_for_reward(reward, "/gambler/%d" % index)
			if bonus.is_empty(): bonus = _detach_catalog_gear_list(_eligible_legendary_rewards(reward.fixed_gear_rewards))
			if not bonus.is_empty():
				var draw := RunRngSystem.rng_for_context(adventure_seed, RunRngSystem.CONTEXT_REWARD_CHOICE, [_current_reward_context_key(), "gambler_pick", index])
				pending_reward_choices.append(bonus[draw.randi_range(0, bonus.size() - 1)])
				reward_result_basis.bonus_gear_remaining = int(reward_result_basis.get("bonus_gear_remaining", 0)) + 1


func has_c30_completion() -> bool:
	return not is_test_mode and not phase7.c30_completion.is_empty()


func _begin_c30_rewards() -> void:
	var reward := current_reward()
	committed_reward_gold = current_modified_reward_gold() if reward != null else 0
	if reward != null: _prepare_contract_reward_choices(reward)
	_record_completed_roster_boss()
	completed_contract_count = 30
	pending_contract_offers.clear()
	phase7.reserved_offer_id = ""
	phase7.status = "completed"
	phase7.location = "ended"
	phase7.c30_completion = {"schema": 1, "attempt_id": phase7.result.attempt_id, "stage": "rewards", "final_build": {}}


func finish_c30_rewards() -> bool:
	if not has_c30_completion() or phase7.c30_completion.stage != "rewards":
		return false
	if not has_claimed_current_reward() or has_pending_reward_choice(): return false
	var candidate = SaveSystem.detached_candidate(self)
	var specializations: Array[String] = []
	for tree: SubclassTree in candidate.selected_trees:
		specializations.append(tree.display_name)
	candidate.phase7.c30_completion.final_build = {
		"specializations": specializations,
		"build": BuildSaveCodec.encode(candidate, SaveSystem.registry()),
		"equipment": SaveSystem._gear_list_to_data(candidate.equipped_gear()),
	}
	candidate.phase7.c30_completion.stage = "summary"
	candidate.phase7.expedition = {}
	candidate.active_contract = null
	candidate.current_route_node = null
	candidate.run_outcome = RunOutcome.CONTRACT_VICTORY
	candidate.run_phase = RunPhase.RUN_ENDED
	candidate.set_locked(false)
	return _commit_town_candidate(candidate)


func can_claim_current_reward() -> bool:
	if is_mountain_ascent(): return false
	if run_phase != RunPhase.RESULT or not last_fight_won:
		return false
	if has_claimed_current_reward():
		return false
	var reward := current_reward()
	if reward == null:
		return true
	# Fixed rewards commit as a batch. Check every identity before recording
	# the claim or granting currency, so a stale/duplicate Legendary cannot
	# leave a partially collected reward behind.
	var fixed_legendary_ids := {}
	for gear in reward.fixed_gear_rewards:
		if gear == null: return false
		if gear.tier != GearItem.Tier.LEGENDARY:
			continue
		if fixed_legendary_ids.has(gear.id) or not _legendary_claim_eligible(gear):
			return false
		fixed_legendary_ids[gear.id] = true
	return (not is_test_mode and not is_contract_fight_active()) or inventory_space_available() >= _fixed_reward_inventory_slots_needed(reward)


func _deliver_tutorial_gear(gear: GearItem) -> void:
	if can_add_inventory_item():
		grant_gear(gear)
	else:
		pending_reward_choices.append(gear)


func has_pending_reward_choice() -> bool:
	return not pending_reward_choices.is_empty()


func visible_pending_reward_choices() -> Array[GearItem]:
	var bonus_count := int(reward_result_basis.get("bonus_gear_remaining", 0))
	if bonus_count == 0: return pending_reward_choices
	return pending_reward_choices.slice(0, maxi(1, pending_reward_choices.size() - bonus_count))


func _resolve_pending_reward_group() -> void:
	var count := visible_pending_reward_choices().size()
	var bonus_count := int(reward_result_basis.get("bonus_gear_remaining", 0))
	if bonus_count > 0 and bonus_count == pending_reward_choices.size():
		reward_result_basis.bonus_gear_remaining = bonus_count - 1
	pending_reward_choices = pending_reward_choices.slice(count)


func can_choose_pending_reward_gear(gear: GearItem) -> bool:
	if has_c30_completion() and not has_claimed_current_reward(): return false
	if gear == null or not visible_pending_reward_choices().has(gear):
		return false
	if not is_test_mode and not is_contract_fight_active():
		return can_add_inventory_item() and _legendary_claim_eligible(gear)
	if gear.tier == GearItem.Tier.LEGENDARY:
		return _legendary_claim_eligible(gear)
	return can_add_inventory_item()


func choose_pending_reward_gear(gear: GearItem) -> bool:
	if not is_test_mode:
		if not can_choose_pending_reward_gear(gear): return false
		var candidate = SaveSystem.detached_candidate(self)
		var index := pending_reward_choices.find(gear)
		if not candidate._apply_pending_reward_gear(candidate.pending_reward_choices[index]):
			candidate.free()
			return false
		return _commit_town_candidate(candidate)
	return _apply_pending_reward_gear(gear)


func _apply_pending_reward_gear(gear: GearItem) -> bool:
	if not can_choose_pending_reward_gear(gear):
		return false
	var should_auto_equip := (is_test_mode or is_contract_fight_active()) and gear.tier == GearItem.Tier.LEGENDARY
	var granted := grant_gear(gear, should_auto_equip)
	if not granted:
		return false
	_resolve_pending_reward_group()
	build_changed.emit()
	run_state_changed.emit()
	return true


func skip_pending_reward_gear() -> bool:
	if has_c30_completion() and not has_claimed_current_reward(): return false
	if not is_test_mode:
		if not has_pending_reward_choice(): return false
		var candidate = SaveSystem.detached_candidate(self)
		candidate._resolve_pending_reward_group()
		return _commit_town_candidate(candidate)
	return _apply_skip_pending_reward_gear()


func _apply_skip_pending_reward_gear() -> bool:
	if not has_pending_reward_choice():
		return false
	_resolve_pending_reward_group()
	build_changed.emit()
	run_state_changed.emit()
	return true


func should_open_shop_after_current_reward() -> bool:
	if not is_test_mode: return false
	if is_contract_fight_active():
		if _is_generated_boss_fight_active() and all_generated_bosses_defeated():
			return false
		return _is_terminal_contract_victory_pending()
	return shop_unlocked and current_encounter_index + 1 < RunFlow.encounter_count()


## True right when claiming the current reward is what starts the Contract
## Offer -- the P2:R7 story pass's "skip the shop, head straight into the
## contract story" transition hooks off this. Mirrors continue_after_win()'s
## own "last tavern encounter" check exactly, evaluated before that call
## changes current_encounter_index, so the two stay in lockstep.
func is_last_tavern_reward() -> bool:
	return not is_contract_fight_active() and current_encounter_index + 1 >= RunFlow.tavern_encounter_count()


func open_shop_round() -> bool:
	if not should_open_shop_after_current_reward():
		return false
	shop_round_pending = true
	shop_reroll_used = false
	shop_reroll_count = 0
	shop_reroll_cost = SHOP_REROLL_INITIAL_COST
	shop_offers = _generate_tavern_shop_offers(shop_round_index, false)
	build_changed.emit()
	run_state_changed.emit()
	return true


func can_reroll_shop_offers() -> bool:
	return shop_round_pending and shop_reroll_count < 2147483647 and gold >= shop_reroll_cost


func reroll_shop_offers() -> bool:
	if not can_reroll_shop_offers():
		return false
	var paid_cost := shop_reroll_cost
	if not spend_gold(paid_cost):
		return false
	shop_reroll_count += 1
	run_recap_totals.rerolls += 1
	shop_reroll_used = true
	shop_offers = _generate_tavern_shop_offers(shop_round_index, shop_reroll_count)
	shop_reroll_cost = UPGRADE_CATALOG.reroll_price(town_services, shop_reroll_count)
	build_changed.emit()
	run_state_changed.emit()
	return true


func buy_shop_offer(offer: GearItem) -> bool:
	if not shop_round_pending or offer == null or not shop_offers.has(offer):
		return false
	if not can_store_shop_offer(offer):
		return false
	var price := shop_purchase_price_for(offer)
	if not spend_gold(price):
		return false
	shop_offers.erase(offer)
	offer.is_unidentified = false
	grant_gear(offer)
	build_changed.emit()
	run_state_changed.emit()
	return true


func can_store_shop_offer(offer: GearItem) -> bool:
	return offer != null and can_add_inventory_item() and _legendary_claim_eligible(offer)


func has_open_equipment_slot(slot: GearItem.SlotType) -> bool:
	return equipped_item_for_slot(slot) == null


func close_shop_round() -> bool:
	if not shop_round_pending:
		return false
	shop_round_pending = false
	shop_round_index += 1
	shop_offers = []
	shop_reroll_used = false
	shop_reroll_count = 0
	shop_reroll_cost = SHOP_REROLL_INITIAL_COST
	run_state_changed.emit()
	return true


func continue_after_win() -> bool:
	if not is_test_mode:
		if not has_claimed_current_reward() or has_pending_reward_choice(): return false
		if _is_terminal_contract_victory_pending() or (not is_contract_fight_active() and is_last_tavern_reward()): return false
		var candidate = SaveSystem.detached_candidate(self)
		if not candidate._apply_continue_after_win():
			candidate.free()
			return false
		return _commit_town_candidate(candidate)
	return _apply_continue_after_win()


func _apply_continue_after_win() -> bool:
	if run_phase != RunPhase.RESULT or not last_fight_won:
		return false
	if is_contract_fight_active():
		if current_route_node.next_nodes.is_empty():
			return _complete_contract_and_offer_next()
		_record_contract_clear()
		run_phase = RunPhase.CONTRACT_ROUTE
		run_outcome = RunOutcome.NONE
		last_fight_won = false
		set_locked(false)
		run_state_changed.emit()
		return true
	if current_encounter_index + 1 >= RunFlow.tavern_encounter_count():
		return start_generated_contract_loop_offer()
	if not is_test_mode and not phase7.expedition.is_empty():
		phase7.expedition.last_cleared_node = str(current_encounter_index)
		if not phase7.expedition.cleared_nodes.has(str(current_encounter_index)): phase7.expedition.cleared_nodes.append(str(current_encounter_index))
		phase7.expedition.entered_encounter = ""
		phase7.expedition.withdrawal_covered = false
		phase7.result = {}
		phase7.location = "expedition"
	var has_next := advance_encounter()
	if has_next:
		run_phase = RunPhase.PLANNING
		run_outcome = RunOutcome.NONE
		tavern_map_choice_made = false
	else:
		run_phase = RunPhase.RUN_ENDED
		run_outcome = RunOutcome.CONTRACT_VICTORY if active_contract != null else RunOutcome.FIGHT_WIN
	run_state_changed.emit()
	return has_next


func _complete_contract_and_offer_next() -> bool:
	mark_generated_boss_defeated(active_contract)
	if not is_test_mode and phase7.roster_cycle.is_empty():
		phase7.roster_cycle = Phase7AdventureState.ROSTER.from_m5(adventure_seed, defeated_generated_boss_ids, pending_contract_offers)
	_record_completed_roster_boss()
	completed_contract_count += 1
	contract_offer_index += 1
	claimed_route_reward_ids = []
	pending_contract_offers = []
	active_contract = null
	current_route_node = null
	run_outcome = RunOutcome.NONE
	last_fight_won = false
	shop_unlocked = false
	set_locked(false)
	if is_test_mode and all_generated_bosses_defeated():
		end_run(true, RunOutcome.ALL_BOSSES_DEFEATED)
		return false
	run_phase = RunPhase.CONTRACT_OFFER
	secondary_subclass_choices()
	if start_generated_contract_loop_offer():
		return true
	if is_test_mode: end_run(true, RunOutcome.CONTRACT_VICTORY)
	return false


func _record_completed_roster_boss() -> void:
	if not is_test_mode and not phase7.roster_cycle.is_empty():
		var boss_id := generated_boss_id_for_contract(active_contract)
		if not boss_id.is_empty(): phase7.roster_cycle.last_completed_boss = boss_id


func generated_boss_id_for_contract(contract: ContractDef) -> String:
	return ContractOfferSourceScript.boss_id_for_contract(contract)


func generated_boss_catalog() -> Array[Dictionary]:
	return ContractOfferSourceScript.generated_boss_catalog()


func mark_generated_boss_defeated(contract: ContractDef) -> void:
	var boss_id := generated_boss_id_for_contract(contract)
	if boss_id == "" or defeated_generated_boss_ids.has(boss_id):
		return
	defeated_generated_boss_ids.append(boss_id)
	run_state_changed.emit()


func is_generated_boss_defeated(boss_id: String) -> bool:
	return boss_id != "" and defeated_generated_boss_ids.has(boss_id)


func defeated_generated_boss_count() -> int:
	return defeated_generated_boss_ids.size()


func generated_bosses_total_count() -> int:
	return generated_boss_catalog().size()


func all_generated_bosses_defeated() -> bool:
	var catalog := generated_boss_catalog()
	if catalog.is_empty():
		return false
	for entry in catalog:
		if not defeated_generated_boss_ids.has(String(entry.get("id", ""))):
			return false
	return true


func _is_generated_boss_fight_active() -> bool:
	return (
		is_contract_fight_active()
		and active_contract != null
		and active_contract.has_generated_route_state()
		and current_route_node != null
		and current_route_node.node_type == ContractRouteNode.NodeType.BOSS
	)


func _generate_tavern_shop_offers(round_index: int, reroll_key: Variant) -> Array[GearItem]:
	var shop_context := _current_reward_context_key()
	var roll_key := _shop_offer_roll_key(reroll_key)
	var contract_depth := _current_shop_contract_depth()
	var magic_find := current_magic_find()
	var rng := RunRngSystem.rng_for_context(
		adventure_seed,
		RunRngSystem.CONTEXT_SHOP_OFFER,
		[shop_context, round_index, roll_key, contract_depth]
	)
	var offers: Array[GearItem] = []
	var seen_signatures := {}
	for i in (SHOP_OFFER_COUNT if is_test_mode else UPGRADE_CATALOG.gear_count(town_services)):
		var stable_id := RunRngSystem.id_for_context(
			"gear.generated.shop",
			adventure_seed,
			RunRngSystem.CONTEXT_SHOP_OFFER,
			[shop_context, round_index, roll_key, i, contract_depth]
		)
		offers.append(_generate_unique_shop_offer(rng, stable_id, contract_depth, seen_signatures, magic_find))
	return offers


func _shop_offer_roll_key(reroll_key: Variant) -> String:
	if typeof(reroll_key) == TYPE_BOOL:
		return "reroll:1" if bool(reroll_key) else "initial"
	var reroll_index := int(reroll_key)
	return "initial" if reroll_index <= 0 else "reroll:%d" % reroll_index


func _generate_unique_shop_offer(rng: RandomNumberGenerator, stable_id: String, contract_depth: int, seen_signatures: Dictionary, magic_find: float = 0.0) -> GearItem:
	var fallback_offer: GearItem = null
	var fallback_signature := ""
	# A duplicate affix retry must not redraw and bias the eligible slot odds.
	var slot: GearItem.SlotType = GearGenerator.ALL_SLOTS[rng.randi_range(0, GearGenerator.ALL_SLOTS.size() - 1)]
	for attempt in SHOP_UNIQUE_ROLL_ATTEMPTS:
		var base_tier := _shop_tier_for_current_phase(rng, contract_depth)
		var story := _shop_tier_upgrade_story(base_tier, stable_id, attempt, contract_depth, magic_find)
		var tier: GearItem.Tier = int(story["final_tier"])
		if tier == GearItem.Tier.LEGENDARY and base_tier != tier and _unowned_shop_legendary_paths().is_empty():
			story = _rarity_upgrade_story(RunRngSystem.CONTEXT_SHOP_OFFER, base_tier, stable_id, attempt, contract_depth, magic_find, false)
			tier = int(story["final_tier"])
		var offer := _shop_offer_for_tier(tier, slot, rng, stable_id, contract_depth)
		if offer != null and offer.tier != tier:
			# Exhausted Legendary catalog fallback is not a rarity upgrade.
			story = {"base_tier": offer.tier, "final_tier": offer.tier, "tier_steps": [offer.tier], "magic_find_upgraded": false}
		# Direct catalog offers need no upgrade provenance.
		if offer != null and (offer.tier != GearItem.Tier.LEGENDARY or base_tier != GearItem.Tier.LEGENDARY):
			_apply_reward_upgrade_story(offer, story)
		var signature := _shop_offer_signature(offer)
		if fallback_offer == null:
			fallback_offer = offer
			fallback_signature = signature
		if not seen_signatures.has(signature):
			seen_signatures[signature] = true
			return offer
	# The visible item space is much larger than SHOP_OFFER_COUNT, so this is
	# a deterministic guardrail rather than an expected path.
	seen_signatures[fallback_signature] = true
	return fallback_offer


func _shop_tier_for_current_phase(rng: RandomNumberGenerator, contract_depth: int = REWARD_UPGRADE_MIN_CONTRACT_DEPTH) -> GearItem.Tier:
	if active_contract == null and not phase7.tutorial_completed:
		return GearItem.Tier.BASIC
	var weights := _shop_rarity_weights_for_depth(contract_depth)
	var total_weight := 0
	for tier in SHOP_ROLL_TIERS:
		total_weight += int(weights.get(tier, 0))
	var roll := rng.randi_range(1, total_weight)
	var cumulative := 0
	for tier in SHOP_ROLL_TIERS:
		cumulative += int(weights.get(tier, 0))
		if roll <= cumulative:
			return tier
	return GearItem.Tier.BASIC


func _upgraded_shop_tier(base_tier: GearItem.Tier, shop_context: String, offer_index: int, contract_depth: int = REWARD_UPGRADE_MIN_CONTRACT_DEPTH, magic_find: float = 0.0) -> GearItem.Tier:
	return int(_shop_tier_upgrade_story(base_tier, shop_context, offer_index, contract_depth, magic_find)["final_tier"])


func _shop_tier_upgrade_story(base_tier: GearItem.Tier, shop_context: String, offer_index: int, contract_depth: int = REWARD_UPGRADE_MIN_CONTRACT_DEPTH, magic_find: float = 0.0) -> Dictionary:
	return _rarity_upgrade_story(RunRngSystem.CONTEXT_SHOP_OFFER, base_tier, shop_context, offer_index, contract_depth, magic_find)


func _shop_rarity_weights_for_depth(contract_depth: int) -> Dictionary:
	var depth := _reward_upgrade_contract_depth(contract_depth)
	var previous: Dictionary = CONTRACT_SHOP_RARITY_CURVE[0]
	for i in range(1, CONTRACT_SHOP_RARITY_CURVE.size()):
		var next: Dictionary = CONTRACT_SHOP_RARITY_CURVE[i]
		if depth <= int(next["depth"]):
			return _interpolated_shop_rarity_weights(previous, next, depth)
		previous = next
	return (CONTRACT_SHOP_RARITY_CURVE[CONTRACT_SHOP_RARITY_CURVE.size() - 1]["weights"] as Dictionary).duplicate()


func _interpolated_shop_rarity_weights(from_anchor: Dictionary, to_anchor: Dictionary, depth: int) -> Dictionary:
	var from_depth := int(from_anchor["depth"])
	var to_depth := int(to_anchor["depth"])
	var span := maxf(1.0, float(to_depth - from_depth))
	var progress := clampf(float(depth - from_depth) / span, 0.0, 1.0)
	var from_weights: Dictionary = from_anchor["weights"]
	var to_weights: Dictionary = to_anchor["weights"]
	var weights := {}
	for tier in SHOP_ROLL_TIERS:
		var from_weight := float(from_weights.get(tier, 0))
		var to_weight := float(to_weights.get(tier, 0))
		weights[tier] = int(round(lerpf(from_weight, to_weight, progress)))
	return weights


func _current_shop_contract_depth() -> int:
	return _current_contract_reward_depth()


func _shop_offer_for_tier(tier: GearItem.Tier, slot: GearItem.SlotType, rng: RandomNumberGenerator, stable_id: String, contract_depth: int = REWARD_UPGRADE_MIN_CONTRACT_DEPTH) -> GearItem:
	if tier != GearItem.Tier.LEGENDARY:
		var generated: GearItem = GearGenerator.generate_from_request({
			"tier": tier,
			"slot": slot,
			"rng": rng,
			"id": stable_id,
			"deterministic_key": stable_id,
			"source_context": "shop_offer:%s" % _current_reward_context_key(),
			"source_seed": adventure_seed,
			"contract_depth": _reward_upgrade_contract_depth(contract_depth),
			"value_scale": 1.0,
		}).get("item")
		if generated != null and generated.tier == GearItem.Tier.CHAOS:
			generated.is_unidentified = true
		return generated
	var available_paths := _unowned_shop_legendary_paths()
	if available_paths.is_empty():
		# Every Legendary is already owned -- fall back to the next-lower
		# tier rather than offering a duplicate the player can't use.
		return GearGenerator.generate_from_request({
			"tier": GearItem.Tier.CURSED,
			"slot": slot,
			"rng": rng,
			"id": stable_id,
			"deterministic_key": stable_id,
			"source_context": "shop_offer:legendary_fallback:%s" % _current_reward_context_key(),
			"source_seed": adventure_seed,
			"contract_depth": _reward_upgrade_contract_depth(contract_depth),
			"value_scale": 1.0,
		}).get("item")
	var path := available_paths[rng.randi_range(0, available_paths.size() - 1)]
	var offer: GearItem = _detach_catalog_gear(load(path))
	return offer


## Excludes Legendaries already owned (inventory or equipped) from the
## shop's Legendary roll (P2:R9:T6) -- compares by `.id` rather than object
## identity, consistent with `_shop_offer_signature()`'s property-based
## comparison.
## The full Legendary path list, sourced from `LegendaryCatalog` (P2:R9/R10's
## single shared source) rather than a duplicated literal here.
func shop_legendary_paths() -> Array[String]:
	return LegendaryCatalog.all_paths()


func _unowned_shop_legendary_paths() -> Array[String]:
	var owned_ids := {}
	for gear in inventory:
		if gear != null:
			owned_ids[gear.id] = true
	for gear in equipped_gear():
		if gear != null:
			owned_ids[gear.id] = true
	var available: Array[String] = []
	for path in shop_legendary_paths():
		var candidate: GearItem = load(path)
		if not owned_ids.has(candidate.id) and candidate.id != LegendaryCatalog.MYSTERIOUS_LUCKY_COIN_ID:
			available.append(path)
	return available


func _shop_offer_signature(offer: GearItem) -> String:
	var affix_parts: PackedStringArray = []
	for affix in offer.affixes:
		affix_parts.append(_affix_signature(affix))
	affix_parts.sort()
	return "%d|%d|%s" % [offer.tier, offer.slot, ",".join(affix_parts)]


func _gear_choices_for_reward(reward: EncounterReward, context_suffix: String = "") -> Array[GearItem]:
	var choices := _eligible_legendary_rewards(reward.gear_choice_rewards)
	var offered_legendary_ids := {}
	for gear in choices:
		if gear.tier == GearItem.Tier.LEGENDARY:
			offered_legendary_ids[gear.id] = true
	var reward_context := _current_reward_context_key() + context_suffix
	if reward.legendary_choice_count > 0 and not reward.legendary_choice_pool.is_empty():
		var legendary_rng := RunRngSystem.rng_for_context(
			adventure_seed,
			RunRngSystem.CONTEXT_REWARD_CHOICE,
			[reward_context, "legendary", reward.legendary_choice_count]
		)
		choices.append_array(_sample_distinct_gear(_eligible_legendary_rewards(reward.legendary_choice_pool, offered_legendary_ids), reward.legendary_choice_count, legendary_rng))
	for gear in choices:
		if gear.tier == GearItem.Tier.LEGENDARY:
			offered_legendary_ids[gear.id] = true
	if reward.generated_gear_choice_count <= 0:
		return _detach_catalog_gear_list(choices)
	var rng := RunRngSystem.rng_for_context(
		adventure_seed,
		RunRngSystem.CONTEXT_REWARD_CHOICE,
		[reward_context, reward.generated_gear_tier, reward.generated_gear_choice_count]
	)
	var slots: Array = reward.generated_gear_slots if not reward.generated_gear_slots.is_empty() else GearGenerator.ALL_SLOTS
	var seen_stat_signatures := {}
	var contract_depth := _current_contract_reward_depth()
	var fought: Dictionary = reward_result_basis.get("fought_rewards", {})
	var magic_find: float = current_magic_find() if fought.is_empty() else fought.magic_find
	var is_elite := is_contract_fight_active() and current_route_node.node_type == ContractRouteNode.NodeType.ELITE
	var premium := GearItem.Tier.BASIC
	var premium_by_find := false
	var premium_rng := RunRngSystem.rng_for_context(adventure_seed, RunRngSystem.CONTEXT_REWARD_CHOICE,
		[reward_context, "m8_elite_premium"])
	if is_elite and context_suffix.is_empty():
		var depth := completed_contract_count + 1
		var thresholds := _elite_premium_thresholds(depth, magic_find)
		var base_thresholds := _elite_premium_thresholds(depth, 0.0)
		var ticket := premium_rng.randi_range(1, 10000)
		if ticket <= thresholds.x:
			premium = GearItem.Tier.LEGENDARY
			premium_by_find = ticket > base_thresholds.x
		elif ticket <= thresholds.x + thresholds.y:
			premium = GearItem.Tier.UNIQUE
			premium_by_find = ticket > base_thresholds.x + base_thresholds.y
	for i in reward.generated_gear_choice_count:
		var upgrade_story := _reward_tier_upgrade_story(reward.generated_gear_tier, reward_context, i, contract_depth, magic_find)
		var premium_legendary := i == 0 and premium == GearItem.Tier.LEGENDARY
		if premium_legendary or upgrade_story["final_tier"] == GearItem.Tier.LEGENDARY:
			var pool: Array[GearItem] = []
			for path in _unowned_shop_legendary_paths():
				pool.append(load(path) as GearItem)
			var available := _eligible_legendary_rewards(pool, offered_legendary_ids)
			if not available.is_empty():
				var catalog_rng := premium_rng if premium_legendary else rng
				var legendary := _detach_catalog_gear(available[catalog_rng.randi_range(0, available.size() - 1)])
				if premium_legendary:
					upgrade_story = {"base_tier": int(reward.generated_gear_tier),
						"tier_steps": [int(reward.generated_gear_tier), int(GearItem.Tier.LEGENDARY)],
						"magic_find_upgraded": premium_by_find}
				_apply_reward_upgrade_story(legendary, upgrade_story)
				offered_legendary_ids[legendary.id] = true
				choices.append(legendary)
				continue
			if premium_legendary:
				premium = GearItem.Tier.UNIQUE
			if upgrade_story["final_tier"] == GearItem.Tier.LEGENDARY:
				upgrade_story = _rarity_upgrade_story(RunRngSystem.CONTEXT_REWARD_CHOICE, reward.generated_gear_tier, reward_context, i, contract_depth, magic_find, false)
		if i == 0 and premium == GearItem.Tier.UNIQUE:
			upgrade_story = {"base_tier": int(reward.generated_gear_tier), "final_tier": int(GearItem.Tier.UNIQUE),
				"tier_steps": [int(reward.generated_gear_tier), int(GearItem.Tier.UNIQUE)],
				"magic_find_upgraded": premium_by_find}
		var upgraded_tier := int(upgrade_story["final_tier"])
		var generated := _generate_reward_choice_item(upgraded_tier, slots, rng, reward_context, i, contract_depth, seen_stat_signatures)
		_apply_reward_upgrade_story(generated, upgrade_story)
		choices.append(generated)
	return _detach_catalog_gear_list(choices)


func _rarity_magic_find_multiplier(magic_find: float) -> float:
	var bonus := maxf(0.0, magic_find)
	return 1.0 + bonus / (1.0 + 0.5 * bonus)


func _elite_premium_thresholds(depth: int, magic_find: float) -> Vector2i:
	var steps := clampi(depth - 1, 0, 17)
	var find_multiplier := _rarity_magic_find_multiplier(magic_find)
	return Vector2i(roundi((200 + 23 * steps) * find_multiplier),
		roundi((400 + 25 * steps) * find_multiplier))


func _upgraded_reward_tier(base_tier: GearItem.Tier, reward_context: String, choice_index: int, contract_depth: int = REWARD_UPGRADE_MIN_CONTRACT_DEPTH, magic_find: float = 0.0) -> GearItem.Tier:
	return int(_reward_tier_upgrade_story(base_tier, reward_context, choice_index, contract_depth, magic_find)["final_tier"])


func _reward_tier_upgrade_story(base_tier: GearItem.Tier, reward_context: String, choice_index: int, contract_depth: int = REWARD_UPGRADE_MIN_CONTRACT_DEPTH, magic_find: float = 0.0) -> Dictionary:
	return _rarity_upgrade_story(RunRngSystem.CONTEXT_REWARD_CHOICE, base_tier, reward_context, choice_index, contract_depth, magic_find)


func _rarity_upgrade_story(rng_context: String, base_tier: GearItem.Tier, source_key: String, index: int, contract_depth: int, magic_find: float, allow_legendary: bool = true) -> Dictionary:
	var tier := int(base_tier)
	var steps: Array[int] = [tier]
	var magic_find_upgraded := false
	for step in RARITY_UPGRADE_STEPS:
		if tier != int(step[0]) or (not allow_legendary and int(step[1]) == GearItem.Tier.LEGENDARY):
			continue
		var result := _rarity_upgrade_roll_result(rng_context, source_key, index, base_tier, contract_depth, String(step[2]), int(step[3]), magic_find)
		if not bool(result["succeeded"]):
			break
		var previous_tier := tier
		tier = int(step[1])
		if previous_tier == GearItem.Tier.MASTER:
			var split := _rarity_upgrade_rng(rng_context, source_key, index, base_tier, contract_depth, "master_rarity_split")
			if split.randi_range(0, 1) == 1:
				tier = GearItem.Tier.CURSED
		steps.append(tier)
		magic_find_upgraded = magic_find_upgraded or bool(result["magic_find_upgraded"])
	return {"base_tier": int(base_tier), "final_tier": tier, "tier_steps": steps, "magic_find_upgraded": magic_find_upgraded}


func _apply_reward_upgrade_story(gear: GearItem, story: Dictionary) -> void:
	if gear == null:
		return
	gear.reward_base_tier = int(story.get("base_tier", gear.tier))
	gear.reward_tier_steps = _reward_upgrade_int_array(story.get("tier_steps", [gear.tier]))
	gear.reward_magic_find_upgraded = bool(story.get("magic_find_upgraded", false))


func _rarity_upgrade_rng(rng_context: String, source_key: String, index: int, base_tier: GearItem.Tier, contract_depth: int, step: String) -> RandomNumberGenerator:
	return RunRngSystem.rng_for_context(adventure_seed, rng_context,
		[source_key, "rarity_upgrade", index, base_tier, _reward_upgrade_contract_depth(contract_depth), step])


func _rarity_upgrade_roll_result(rng_context: String, source_key: String, index: int, base_tier: GearItem.Tier, contract_depth: int, step: String, chance_bp: int, magic_find: float) -> Dictionary:
	var scaled_chance := _scaled_reward_upgrade_chance_bp(chance_bp, contract_depth, magic_find)
	var base_chance := _scaled_reward_upgrade_chance_bp(chance_bp, contract_depth, 0.0)
	var rng := _rarity_upgrade_rng(rng_context, source_key, index, base_tier, contract_depth, step)
	var roll := rng.randi_range(1, REWARD_UPGRADE_BP_DENOMINATOR)
	return {
		"succeeded": roll <= scaled_chance,
		"magic_find_upgraded": roll > base_chance and roll <= scaled_chance,
		"roll": roll,
		"chance_bp": scaled_chance,
		"base_chance_bp": base_chance,
	}


func _current_contract_reward_depth() -> int:
	return _reward_upgrade_contract_depth(completed_contract_count + 1)


func _reward_upgrade_contract_depth(contract_depth: int) -> int:
	return clampi(contract_depth, REWARD_UPGRADE_MIN_CONTRACT_DEPTH, REWARD_UPGRADE_MAX_CONTRACT_DEPTH)


func _reward_upgrade_depth_bonus_bp(base_chance_bp: int, contract_depth: int) -> int:
	var depth := _reward_upgrade_contract_depth(contract_depth)
	var depth_progress := float(depth - REWARD_UPGRADE_MIN_CONTRACT_DEPTH) / float(REWARD_UPGRADE_MAX_CONTRACT_DEPTH - REWARD_UPGRADE_MIN_CONTRACT_DEPTH)
	return int(round(float(base_chance_bp) * REWARD_UPGRADE_MAX_RELATIVE_DEPTH_BONUS * depth_progress))


func _scaled_reward_upgrade_chance_bp(base_chance_bp: int, contract_depth: int, magic_find: float = 0.0) -> int:
	var depth_scaled_chance := base_chance_bp + _reward_upgrade_depth_bonus_bp(base_chance_bp, contract_depth)
	var magic_find_multiplier := _rarity_magic_find_multiplier(magic_find)
	return clampi(int(round(float(depth_scaled_chance) * magic_find_multiplier)), 0, REWARD_UPGRADE_BP_DENOMINATOR)


func _reward_upgrade_int_array(value: Variant) -> Array[int]:
	var result: Array[int] = []
	if value is PackedInt32Array:
		for item in value:
			result.append(int(item))
	elif value is Array:
		for item in value:
			result.append(int(item))
	return result


func _generate_reward_choice_item(
	tier: GearItem.Tier,
	slots: Array,
	rng: RandomNumberGenerator,
	reward_context: String,
	choice_index: int,
	contract_depth: int,
	seen_stat_signatures: Dictionary
) -> GearItem:
	var max_attempts := 64
	var fallback: GearItem = null
	# Preserve the uniform slot draw while rerolling a duplicate stat signature.
	var slot: GearItem.SlotType = slots[rng.randi_range(0, slots.size() - 1)]
	for attempt in max_attempts:
		var stable_id := RunRngSystem.id_for_context(
			"gear.generated.reward",
			adventure_seed,
			RunRngSystem.CONTEXT_REWARD_CHOICE,
			[reward_context, tier, choice_index, attempt, slot, _reward_upgrade_contract_depth(contract_depth)]
		)
		var item: GearItem = GearGenerator.generate_from_request({
			"tier": tier,
			"slot": slot,
			"rng": rng,
			"id": stable_id,
			"deterministic_key": stable_id,
			"source_context": "reward_choice:%s" % reward_context,
			"source_seed": adventure_seed,
			"contract_depth": _reward_upgrade_contract_depth(contract_depth),
			"value_scale": 1.0,
		}).get("item")
		if fallback == null:
			fallback = item
		var stat_signature := _generated_reward_stat_signature(item)
		if not seen_stat_signatures.has(stat_signature):
			seen_stat_signatures[stat_signature] = true
			return item
	return fallback


func _generated_reward_stat_signature(item: GearItem) -> String:
	if item == null:
		return ""
	var affix_parts: PackedStringArray = []
	for affix in item.affixes:
		affix_parts.append(_affix_signature(affix))
	affix_parts.sort()
	return "%d|%s" % [item.tier, ",".join(affix_parts)]


func _affix_signature(affix: StatModifier) -> String:
	if affix == null:
		return "null"
	return "%s:%d:%d:%s:%0.4f" % [
		StatCatalog.canonical_id_for_modifier(affix),
		affix.category,
		affix.operation,
		"drawback" if affix.is_drawback else "positive",
		affix.value,
	]


## Picks up to `count` distinct entries from `pool` in seeded order.
func _sample_distinct_gear(pool: Array[GearItem], count: int, rng: RandomNumberGenerator) -> Array[GearItem]:
	var remaining: Array[GearItem] = pool.duplicate()
	var picked: Array[GearItem] = []
	var take := mini(count, remaining.size())
	for i in take:
		var index := rng.randi_range(0, remaining.size() - 1)
		picked.append(remaining[index])
		remaining.remove_at(index)
	return picked


func _current_reward_context_key() -> String:
	if is_contract_fight_active() and current_route_node != null:
		return "route:%s" % current_route_node.id
	return "encounter:%d" % current_encounter_index


func _is_terminal_contract_victory_pending() -> bool:
	return (
		is_contract_fight_active()
		and run_phase == RunPhase.RESULT
		and last_fight_won
		and current_route_node != null
		and current_route_node.next_nodes.is_empty()
	)


func end_run(won: bool, outcome: int = RunOutcome.NONE) -> void:
	last_fight_won = won
	if outcome != RunOutcome.NONE:
		run_outcome = outcome
	elif won:
		run_outcome = RunOutcome.CONTRACT_VICTORY if active_contract != null else RunOutcome.FIGHT_WIN
	else:
		run_outcome = RunOutcome.CONTRACT_FAILED if active_contract != null else RunOutcome.ADVENTURE_RESTART_REQUIRED
	run_phase = RunPhase.RUN_ENDED
	run_state_changed.emit()


## Advances to the next encounter. Returns false when the ladder is
## exhausted (i.e. the just-fought encounter was the last one).
func advance_encounter() -> bool:
	if is_mountain_ascent(): return false
	current_encounter_index += 1
	build_changed.emit()
	return current_encounter_index < RunFlow.encounter_count()


func _current_fight_key() -> String:
	if active_contract != null and current_route_node != null and current_route_node.monster != null:
		return current_route_node.id
	return "encounter:%d" % current_encounter_index


func _current_enemy_history_role() -> String:
	if current_route_node == null:
		return "Normal"
	match current_route_node.node_type:
		ContractRouteNode.NodeType.BOSS:
			return "Boss"
		ContractRouteNode.NodeType.ELITE:
			return "Elite"
		ContractRouteNode.NodeType.CAPTAIN:
			return "Captain"
		_:
			if current_route_node.monster_presentation_type.strip_edges() != "":
				return current_route_node.monster_presentation_type.capitalize()
			return "Normal"


func _current_enemy_history_color() -> Color:
	if current_route_node == null:
		return UIColors.TEXT_POISON
	match current_route_node.node_type:
		ContractRouteNode.NodeType.BOSS:
			return UIColors.TEXT_WARNING
		ContractRouteNode.NodeType.ELITE:
			return UIColors.TEXT_MAGIC
		ContractRouteNode.NodeType.CAPTAIN:
			return UIColors.TIER_MASTER
		_:
			return UIColors.TEXT_POISON


func add_gold(amount: int) -> void:
	gold += amount
	build_changed.emit()


func record_combat_stolen_gold(amount: int) -> void:
	if amount <= 0:
		return
	gold += amount
	combat_stolen_gold += amount
	stats_preview_changed.emit()


func clear_combat_stolen_gold() -> void:
	if combat_stolen_gold == 0:
		return
	combat_stolen_gold = 0
	stats_preview_changed.emit()


func modified_gold_reward(base_amount: int) -> int:
	var stats := current_player_stats()
	return max(0, int(floor(float(base_amount) * stats.gold_reward_multiplier)))


func overkill_gold_for_result(result: CombatResolver.CombatResult) -> int:
	if result == null or not result.is_valid or not result.is_win or not is_finite(result.overkill_damage):
		return 0
	return _overkill_component(result.overkill_damage, current_player_stats().legendary_golden_greeves)


func _overkill_component(damage: float, golden_greeves: bool) -> int:
	if not is_finite(damage): return 0
	var component := int(minf(float(OVERKILL_GOLD_CAP), floor(maxf(0.0, damage) / OVERKILL_GOLD_DAMAGE_STEP) * OVERKILL_GOLD_PER_STEP))
	return component * (GOLDEN_GREEVES_OVERKILL_MULTIPLIER if golden_greeves else 1)


## Freeze the fight's gold and Magic Find before the player can edit the build.
## Older unclaimed suspensions fall back to the saved build once, when loaded.
func freeze_fought_rewards(stats: PlayerStats) -> void:
	if not reward_result_basis.get("is_win", false) or not reward_result_basis.get("fought_rewards", {}).is_empty():
		return
	var reward := current_reward()
	var damage: float = reward_result_basis.overkill_damage
	var overkill := _overkill_component(damage, stats.legendary_golden_greeves)
	if reward != null and _uses_generated_victory_curve() and is_finite(damage):
		var cap := mini(24, floori(0.75 * reward.gold_amount))
		var steps := floori(clampf(damage, 0.0, 400.0) / 100.0)
		overkill = mini(cap, 6 * steps) * (GOLDEN_GREEVES_OVERKILL_MULTIPLIER if stats.legendary_golden_greeves else 1)
	var midas := int(reward_result_basis.get("potion_midas", 0))
	var blessing := int(reward_result_basis.get("cathedral_gold", 0))
	var amount := 0
	if reward != null:
		amount = maxi(0, int(floor(float(maxi(0, reward.gold_amount) + overkill) *
			_victory_gold_find_multiplier(stats.gold_reward_multiplier) * (1 + midas) * (1 + blessing))))
	reward_result_basis.fought_rewards = {"gold": amount, "overkill_gold": overkill,
		"magic_find": maxf(0.0, stats.magic_find)}


func _uses_generated_victory_curve() -> bool:
	return active_contract != null and active_contract.has_generated_route_state()


func _victory_gold_find_multiplier(multiplier: float) -> float:
	if not _uses_generated_victory_curve():
		return multiplier
	var bonus := maxf(0.0, multiplier - 1.0)
	return minf(multiplier, 1.0) + bonus / (1.0 + 0.5 * bonus)


func current_overkill_gold() -> int:
	if is_mountain_ascent(): return 0
	var fought: Dictionary = reward_result_basis.get("fought_rewards", {})
	if run_phase == RunPhase.RESULT and last_fight_won and not fought.is_empty(): return fought.overkill_gold
	if last_combat_result != null:
		return overkill_gold_for_result(last_combat_result)
	if reward_result_basis.is_empty():
		return 0
	# Resume restores reward evidence only; it must not manufacture a replay/result.
	var basis := CombatResolver.CombatResult.new()
	basis.is_valid = reward_result_basis.is_valid
	basis.is_win = reward_result_basis.is_win
	basis.overkill_damage = reward_result_basis.overkill_damage
	return overkill_gold_for_result(basis)


func current_base_reward_gold() -> int:
	var reward := current_reward()
	if reward == null:
		return 0
	return max(0, reward.gold_amount) + current_overkill_gold()


func current_modified_reward_gold() -> int:
	if has_c30_completion(): return committed_reward_gold
	var fought: Dictionary = reward_result_basis.get("fought_rewards", {})
	if run_phase == RunPhase.RESULT and last_fight_won and not fought.is_empty(): return fought.gold
	var copies := int(reward_result_basis.get("potion_midas", 0)) if run_phase == RunPhase.RESULT and last_fight_won else 0
	var blessings := int(reward_result_basis.get("cathedral_gold", 0)) if run_phase == RunPhase.RESULT and last_fight_won else 0
	var stats := current_player_stats()
	return max(0, int(floor(float(current_base_reward_gold()) * _victory_gold_find_multiplier(stats.gold_reward_multiplier) * (1 + copies) * (1 + blessings))))


func current_player_stats() -> PlayerStats:
	if ranked_build != null:
		var resolved := BuildResolver.resolve_ranked_build(selected_class, ranked_build, equipped_gear(), gold, inventory, CATHEDRAL.inherited_items(cathedral_blessings), cathedral_blessings, finale_effect_context())
		if resolved.get("error", "") != "":
			var invalid := PlayerStats.new()
			invalid.derivation_error = resolved.error
			return invalid
		return _with_legendary_encounter_context(resolved.get("stats"))
	return _with_legendary_encounter_context(BuildResolver.resolve_stats(selected_class, selected_trees, selected_talents, equipped_gear(), gold, inventory, {}, [], [], finale_effect_context()))


func current_shop_discount() -> float:
	return maxf(0.0, current_player_stats().shop_discount + (0.0 if is_test_mode else UPGRADE_CATALOG.purchase_discount(town_services)))


func current_magic_find() -> float:
	return maxf(0.0, current_player_stats().magic_find)


func shop_purchase_price_for(offer: GearItem) -> int:
	if offer == null:
		return 0
	var base_price := GearGenerator.price_for_tier(offer.tier)
	if base_price <= 0:
		return 0
	var multiplier := maxf(0.0, 1.0 - current_shop_discount())
	return maxi(sell_value_for(offer) + 1, int(floor(float(base_price) * multiplier)))


func add_talent_points(amount: int) -> void:
	earned_talent_points += BuildProgression.reward_amount(earned_talent_points, amount)
	if ranked_build != null:
		ranked_build.set_budget(earned_talent_points)
	build_changed.emit()


func spend_gold(amount: int) -> bool:
	if amount > gold:
		return false
	gold -= amount
	build_changed.emit()
	if amount > 0: gold_spent.emit()
	return true


func add_inventory_item(gear: GearItem, track_legendary: bool = true) -> bool:
	if gear == null or not can_add_inventory_item() or not _legendary_claim_eligible(gear):
		return false
	_place_in_backpack(_detach_catalog_gear(gear), first_free_backpack_position())
	if track_legendary and gear.tier == GearItem.Tier.LEGENDARY: run_recap_totals.legendaries += 1
	build_changed.emit()
	return true


## Preserve explicit positions and pack older items into the remaining gaps.
func backpack_positions() -> Array[int]:
	var positions: Array[int] = []
	var occupied := {}
	var capacity := backpack_capacity()
	for item in inventory:
		var position := item.backpack_position if item != null else -1
		if position < 0 or position >= capacity or occupied.has(position):
			positions.append(-1)
		else:
			positions.append(position)
			occupied[position] = true
	var first_free := 0
	for index in positions.size():
		if positions[index] != -1: continue
		while occupied.has(first_free): first_free += 1
		positions[index] = first_free
		first_free += 1
	return positions


func backpack_item_at(position: int) -> GearItem:
	if position < 0 or position >= backpack_capacity(): return null
	var index := backpack_positions().find(position)
	return inventory[index] if index >= 0 else null


func backpack_position_of(gear: GearItem) -> int:
	var index := inventory.find(gear)
	return backpack_positions()[index] if index >= 0 else -1


func first_free_backpack_position() -> int:
	var positions := backpack_positions()
	for position in backpack_capacity():
		if not positions.has(position): return position
	return -1


func can_move_backpack_item(gear: GearItem, target: int) -> bool:
	return not build_locked and has_inventory_item(gear) and target >= 0 and target < backpack_capacity() and backpack_position_of(gear) != target


func move_backpack_item(gear: GearItem, target: int) -> bool:
	if not can_move_backpack_item(gear, target): return false
	var other := backpack_item_at(target)
	_normalize_backpack_positions()
	if other != null: other.backpack_position = gear.backpack_position
	gear.backpack_position = target
	build_changed.emit()
	return true


func _normalize_backpack_positions() -> void:
	var positions := backpack_positions()
	for index in inventory.size():
		if inventory[index] != null: inventory[index].backpack_position = positions[index]


func _place_in_backpack(gear: GearItem, position: int) -> void:
	_normalize_backpack_positions()
	gear.backpack_position = position
	inventory.append(gear)


func _remove_from_backpack(gear: GearItem) -> void:
	if not inventory.has(gear): return
	_normalize_backpack_positions()
	inventory.erase(gear)
	gear.backpack_position = -1


func can_add_inventory_item() -> bool:
	return inventory.size() < backpack_capacity()


func inventory_space_available() -> int:
	return max(0, backpack_capacity() - inventory.size())


func _fixed_reward_inventory_slots_needed(reward: EncounterReward) -> int:
	if reward == null:
		return 0
	var needed := 0
	for gear in reward.fixed_gear_rewards:
		if gear != null:
			needed += 1
	return needed


func remove_inventory_item(gear: GearItem) -> bool:
	if gear == null or not inventory.has(gear):
		return false
	_remove_from_backpack(gear)
	build_changed.emit()
	return true


func has_inventory_item(gear: GearItem) -> bool:
	return gear != null and inventory.has(gear)


func grant_gear(gear: GearItem, auto_equip: bool = false) -> bool:
	if gear == null or not _legendary_claim_eligible(gear):
		return false
	if auto_equip:
		equip(gear)
		if gear.tier == GearItem.Tier.LEGENDARY: run_recap_totals.legendaries += 1
	else:
		return add_inventory_item(gear)
	return true


func sell_inventory_item(gear: GearItem) -> bool:
	if not has_inventory_item(gear):
		return false
	_retire_mountain_mirror_item(gear)
	_remove_from_backpack(gear)
	gold += sell_value_for(gear)
	build_changed.emit()
	run_state_changed.emit()
	return true


func sell_equipped_item(slot: GearItem.SlotType) -> bool:
	var gear := equipped_item_for_slot(slot)
	if gear == null:
		return false
	_retire_mountain_mirror_item(gear)
	match slot:
		GearItem.SlotType.WEAPON:
			equipped_weapon = null
		GearItem.SlotType.HELM:
			equipped_helm = null
		GearItem.SlotType.ARMOR:
			equipped_armor = null
		GearItem.SlotType.TRINKET:
			equipped_trinket = null
		GearItem.SlotType.CHARM:
			equipped_charm = null
		GearItem.SlotType.LEGS:
			equipped_legs = null
		GearItem.SlotType.HANDS:
			equipped_hands = null
	gold += sell_value_for(gear)
	build_changed.emit()
	run_state_changed.emit()
	return true


func destroy_inventory_item(gear: GearItem) -> bool:
	if not has_inventory_item(gear):
		return false
	_retire_mountain_mirror_item(gear)
	_remove_from_backpack(gear)
	build_changed.emit()
	run_state_changed.emit()
	return true


func destroy_equipped_item(slot: GearItem.SlotType) -> bool:
	var gear := equipped_item_for_slot(slot)
	if gear == null:
		return false
	_retire_mountain_mirror_item(gear)
	match slot:
		GearItem.SlotType.WEAPON:
			equipped_weapon = null
		GearItem.SlotType.HELM:
			equipped_helm = null
		GearItem.SlotType.ARMOR:
			equipped_armor = null
		GearItem.SlotType.TRINKET:
			equipped_trinket = null
		GearItem.SlotType.CHARM:
			equipped_charm = null
		GearItem.SlotType.LEGS:
			equipped_legs = null
		GearItem.SlotType.HANDS:
			equipped_hands = null
	build_changed.emit()
	run_state_changed.emit()
	return true


func sell_value_for(gear: GearItem) -> int:
	if gear == null:
		return 0
	if _is_starter_weapon(gear):
		return 5
	return max(1, int(floor(float(GearGenerator.price_for_tier(gear.tier)) * SELL_VALUE_RATIO)))


func equip_from_inventory(gear: GearItem) -> bool:
	if not has_inventory_item(gear):
		return false
	equip(gear)
	return true


func equip(gear: GearItem) -> void:
	if gear == null:
		return
	gear = _detach_catalog_gear(gear)
	var carried_position := backpack_position_of(gear)
	if carried_position < 0 and equipped_item_for_slot(gear.slot) == gear:
		return
	_remove_from_backpack(gear)
	var replaced: GearItem = equipped_item_for_slot(gear.slot)
	match gear.slot:
		GearItem.SlotType.WEAPON:
			equipped_weapon = gear
		GearItem.SlotType.HELM:
			equipped_helm = gear
		GearItem.SlotType.ARMOR:
			equipped_armor = gear
		GearItem.SlotType.TRINKET:
			equipped_trinket = gear
		GearItem.SlotType.CHARM:
			equipped_charm = gear
		GearItem.SlotType.LEGS:
			equipped_legs = gear
		GearItem.SlotType.HANDS:
			equipped_hands = gear
	# A full inventory must not silently grow past INVENTORY_CAPACITY when a
	# swap displaces the previously-equipped item -- every other way to
	# acquire gear (buy/reward/claim) is gated on inventory space, so this
	# would otherwise be the one path that isn't. Selling the displaced item
	# for gold mirrors sell_equipped_item()'s existing resolution for "this
	# gear is going away" and keeps equip() always succeeding, which
	# choose_pending_reward_gear() relies on for auto-equipped Legendaries.
	var sold_displaced_for_gold := false
	if replaced != null:
		if can_add_inventory_item():
			_place_in_backpack(replaced, carried_position if carried_position >= 0 else first_free_backpack_position())
		else:
			gold += sell_value_for(replaced)
			sold_displaced_for_gold = true
	build_changed.emit()
	if sold_displaced_for_gold:
		run_state_changed.emit()


func unequip(slot: GearItem.SlotType, target_position: int = -1) -> void:
	var removed: GearItem = equipped_item_for_slot(slot)
	var position := first_free_backpack_position() if target_position == -1 else target_position
	if removed == null or position < 0 or position >= backpack_capacity() or backpack_item_at(position) != null:
		return
	match slot:
		GearItem.SlotType.WEAPON:
			equipped_weapon = null
		GearItem.SlotType.HELM:
			equipped_helm = null
		GearItem.SlotType.ARMOR:
			equipped_armor = null
		GearItem.SlotType.TRINKET:
			equipped_trinket = null
		GearItem.SlotType.CHARM:
			equipped_charm = null
		GearItem.SlotType.LEGS:
			equipped_legs = null
		GearItem.SlotType.HANDS:
			equipped_hands = null
	_place_in_backpack(removed, position)
	build_changed.emit()


## Public so other screens (e.g. combat_screen.gd's shop/reward gear-compare
## tooltips) can look up what's currently equipped in a slot without keeping
## their own mirrored copy of this lookup.
func equipped_item_for_slot(slot: GearItem.SlotType) -> GearItem:
	match slot:
		GearItem.SlotType.WEAPON:
			return equipped_weapon
		GearItem.SlotType.HELM:
			return equipped_helm
		GearItem.SlotType.ARMOR:
			return equipped_armor
		GearItem.SlotType.TRINKET:
			return equipped_trinket
		GearItem.SlotType.CHARM:
			return equipped_charm
		GearItem.SlotType.LEGS:
			return equipped_legs
		GearItem.SlotType.HANDS:
			return equipped_hands
	return null


## Universal Phase 5 paper-doll order.
func equipped_gear() -> Array[GearItem]:
	var gear: Array[GearItem] = []
	for item in [equipped_weapon, equipped_helm, equipped_armor, equipped_trinket, equipped_charm, equipped_legs, equipped_hands]:
		if item != null:
			gear.append(item)
	return gear


func set_class(class_def: ClassDef) -> void:
	if ranked_build != null:
		last_build_error = "Ranked Adventure class is fixed until a new run."
		return
	selected_class = class_def
	selected_trees = []
	selected_talents = []
	rotation = []
	equipped_weapon = _starter_weapon_for_class(class_def)
	build_changed.emit()


func _starter_weapon_for_class(class_def: ClassDef) -> GearItem:
	if class_def == null:
		return null
	var starter: GearItem = load(STARTER_DAGGER_PATH)
	return starter.duplicate(true) if starter != null else null


func _is_starter_weapon(gear: GearItem) -> bool:
	return gear != null and gear.id == "gear.crude_dagger"


## Picks exactly one subclass tree, clearing any other selection -- distinct
## from toggle_tree()'s multi-select (up to PassiveAllocator.MAX_TREES)
## semantics, used by the single-choice subclass_select screen.
func select_tree(tree: SubclassTree) -> void:
	if ranked_build == null and tree != null and tree.ranked_content_ready:
		configure_ranked_build(tree)
		return
	if ranked_build != null:
		last_build_error = "Ranked Adventure trees and roles are fixed."
		return
	selected_trees = [tree]
	var remaining: Array[Talent] = []
	for talent in selected_talents:
		if tree.talents.has(talent):
			remaining.append(talent)
	selected_talents = remaining
	_prune_rotation_to_unlocked()
	build_changed.emit()


func toggle_tree(tree: SubclassTree) -> bool:
	if ranked_build != null:
		last_build_error = "Ranked Adventure trees and roles are fixed."
		return false
	if selected_trees.has(tree):
		selected_trees.erase(tree)
		var remaining: Array[Talent] = []
		for talent in selected_talents:
			for kept_tree in selected_trees:
				if kept_tree.talents.has(talent):
					remaining.append(talent)
					break
		selected_talents = remaining
	elif PassiveAllocator.can_select_tree(selected_trees, tree):
		selected_trees.append(tree)
	else:
		return false
	_prune_rotation_to_unlocked()
	build_changed.emit()
	return true


func select_talent(talent: Talent) -> bool:
	if ranked_build != null:
		if talent == null or run_phase not in [RunPhase.PLANNING, RunPhase.CONTRACT_ROUTE, RunPhase.CONTRACT_OFFER]:
			last_build_error = "Talent purchases require a planning phase."
			return false
		return _finish_rank_edit(ranked_build.buy(talent.id))
	if not PassiveAllocator.can_select_talent(selected_trees, selected_talents, talent, earned_talent_points):
		return false
	selected_talents.append(talent)
	_prune_rotation_to_unlocked()
	build_changed.emit()
	return true


func deselect_talent(talent: Talent) -> bool:
	if ranked_build != null:
		return _finish_rank_edit(ranked_build.refund(talent.id, can_respec())) if talent != null else false
	if not PassiveAllocator.can_deselect_talent(selected_talents, talent):
		return false
	selected_talents.erase(talent)
	_prune_rotation_to_unlocked()
	build_changed.emit()
	return true


func set_rotation(skills: Array[Skill]) -> void:
	rotation_changes = BuildResolver.normalize_rotation(skills, unlocked_skills())
	rotation = rotation_changes["rotation"]
	build_changed.emit()


func unlocked_skills() -> Array[Skill]:
	return _finale_unlocked_skills(finale_effect_context())


func _finale_unlocked_skills(entry: Dictionary) -> Array[Skill]:
	if ranked_build != null:
		var resolved := BuildResolver.resolve_ranked_build(selected_class, ranked_build, equipped_gear(), gold, inventory, CATHEDRAL.inherited_items(cathedral_blessings), cathedral_blessings, entry)
		if resolved.get("error", "") != "":
			last_build_error = resolved["error"]
			return []
		return resolved["skills"]
	return BuildResolver.resolve_unlocked_skills(selected_class, selected_trees, selected_talents, equipped_gear(), [], entry)


func _prune_rotation_to_unlocked() -> void:
	var unlocked := unlocked_skills()
	rotation_changes = BuildResolver.normalize_rotation(rotation, unlocked)
	rotation = rotation_changes["rotation"]


## T7 calls this only after converting a complete, reviewed content registry.
## Current authored trees have ranked_content_ready=false and cannot activate it.
func configure_ranked_build(primary: SubclassTree, secondary: SubclassTree = null) -> bool:
	if primary == null:
		last_build_error = "Adventure requires a primary tree."
		return false
	if ranked_build != null:
		return false
	if secondary != null and not is_test_mode:
		last_build_error = "Adventure secondary access is earned by completing the first contract."
		return false
	var candidate := RankedBuild.new()
	if not candidate.configure(primary, secondary, earned_talent_points):
		last_build_error = candidate.last_error
		return false
	if candidate.resolved_content()["error"] != "":
		last_build_error = candidate.resolved_content()["error"]
		return false
	ranked_build = candidate
	return _finish_rank_edit(true)


func can_respec() -> bool:
	if is_test_mode:
		return run_phase in [RunPhase.PLANNING, RunPhase.CONTRACT_ROUTE, RunPhase.CONTRACT_OFFER]
	return not is_mountain_ascent() and not phase7.tutorial_completed and phase7.status == "alive" and run_phase in [RunPhase.PLANNING, RunPhase.CONTRACT_ROUTE, RunPhase.CONTRACT_OFFER, RunPhase.RESULT]


func refund_all_talents() -> bool:
	if ranked_build == null:
		return false
	return _finish_rank_edit(ranked_build.refund_all(can_respec()))


func refund_tree_talents(tree_id: String) -> bool:
	if ranked_build == null: return false
	return _finish_rank_edit(ranked_build.refund_tree(tree_id, can_respec()))


func _finish_rank_edit(success: bool) -> bool:
	last_build_error = ranked_build.last_error
	if not success:
		return false
	selected_trees = ranked_build.trees()
	# No binary projection of ranks: updated callers use the model directly.
	selected_talents = []
	earned_talent_points = ranked_build.budget()
	_prune_rotation_to_unlocked()
	set_locked(false)
	build_changed.emit()
	return true


func _with_legendary_encounter_context(stats: PlayerStats) -> PlayerStats:
	if stats != null:
		var effects: Dictionary = stats.special_effects.get("legendary", {})
		effects["missing_attempts"] = failure_count_for_current_encounter() if is_test_mode else phase7.max_lives - phase7.lives
		effects["unlimited_retries"] = is_unlimited_retry_encounter()
		stats.special_effects["legendary"] = effects
		if stats.derivation_base != null:
			stats.derivation_base.special_effects["legendary"] = effects.duplicate(true)
	return stats


func _legendary_claim_eligible(gear: GearItem) -> bool:
	if gear.tier != GearItem.Tier.LEGENDARY:
		return true
	for path in _unowned_shop_legendary_paths():
		if (load(path) as GearItem).id == gear.id:
			return true
	return false


func _eligible_legendary_rewards(pool: Array[GearItem], excluded_legendary_ids: Dictionary = {}) -> Array[GearItem]:
	var result: Array[GearItem] = []
	var seen_ids := excluded_legendary_ids.duplicate()
	for item in pool:
		if item != null and _legendary_claim_eligible(item):
			if item.tier == GearItem.Tier.LEGENDARY:
				if seen_ids.has(item.id):
					continue
				seen_ids[item.id] = true
			result.append(item)
	return result


## Mountain combat uses an authored-round resolver. These transactions own
## preparation and settled results while each boss's combat is integrated.
func is_mountain_ascent() -> bool:
	return not phase7.mountain.is_empty()


## Effects remain while inspecting the route after fleeing; only ascent cleanup
## restores them. Return a detached view so previews cannot edit checkpoints.
func finale_effect_context() -> Dictionary:
	if is_test_mode or not is_mountain_ascent() or peak_victory_pending(): return {}
	return phase7.mountain.get("checkpoints", {}).get(MOUNTAIN.FINALE, {}).duplicate(true)


func preview_mountain_mirror(instance_id: String) -> Dictionary:
	var item := blacksmith_owned_item(instance_id)
	var preview := {"removed_skills": [], "changed_skills": [], "note": ""}
	if item == null or item.tier != GearItem.Tier.LEGENDARY: return preview
	var entry := finale_effect_context()
	if entry.is_empty(): return preview
	var before := _finale_unlocked_skills(entry)
	if MOUNTAIN.MIRROR not in entry.selected_offerings: entry.selected_offerings.append(MOUNTAIN.MIRROR)
	entry.mirror_instance_id = instance_id
	var after := _finale_unlocked_skills(entry)
	for skill: Skill in before:
		var replacement: Skill = null
		for available: Skill in after:
			if available.id == skill.id: replacement = available
		if replacement == null:
			preview.removed_skills.append(skill.display_name)
		elif _finale_skill_payload(skill) != _finale_skill_payload(replacement):
			preview.changed_skills.append(skill.display_name)
	var independent := CATHEDRAL.inherited_items(cathedral_blessings)
	independent.append_array(equipped_gear())
	for source: GearItem in independent:
		if source != null and source.instance_id != instance_id and source.legendary_effect_id == item.legendary_effect_id:
			preview.note = "An independent source retains this Legendary effect."
	var equipped := equipped_item_for_slot(item.slot)
	if preview.note.is_empty() and (equipped == null or equipped.instance_id != instance_id):
		preview.note = "Carried item: current skills and stats stay as shown. Its effect stays suppressed if equipped later."
	return preview


func _finale_skill_payload(value: Variant) -> Variant:
	if value is Resource:
		var result := {}
		for property: Dictionary in value.get_property_list():
			var key: String = property.name
			if property.usage & PROPERTY_USAGE_STORAGE and key not in ["script", "icon", "resource_name", "resource_local_to_scene"]:
				result[key] = _finale_skill_payload(value.get(key))
		return result
	if value is Array:
		var result: Array = []
		for child: Variant in value: result.append(_finale_skill_payload(child))
		return result
	return value


func mountain_target_monster(encounter_id: String) -> Monster:
	var entry: Dictionary = phase7.mountain.get("checkpoints", {}).get(encounter_id, {})
	return MOUNTAIN_ENCOUNTERS.monster(encounter_id, entry.get("round", 1), entry.get("entry_signature", {}), entry)


func mountain_round_context() -> Dictionary:
	if not is_mountain_ascent() or phase7.status != "alive": return {}
	var mountain: Dictionary = phase7.mountain
	var encounter: String = mountain.active_encounter
	var entry: Dictionary = mountain.checkpoints.get(encounter, {})
	if entry.is_empty(): return {}
	var attempt: int = phase7.expedition.attempt_sequence + 1
	return {"ascent_id": mountain.ascent_id, "encounter": encounter, "entry": entry.duplicate(true),
		"revision": phase7.revision, "action_id": next_adventure_action_id(),
		"seed": MOUNTAIN.attempt_seed(adventure_seed, mountain.ascent_id, encounter, entry.round, attempt)}


func can_begin_mountain_ascent() -> bool:
	if not phase7.first_conquest.is_empty(): return false
	if not can_visit_town() or selected_class == null or _cathedral_blocks_departure(): return false
	if phase7.location != "town" or run_phase not in [RunPhase.PLANNING, RunPhase.CONTRACT_OFFER]: return false
	return not introduction_pending and not ghit_introduction_pending


func begin_mountain_ascent(expected_revision: int = -1, action_id: String = "", enter_first: bool = false) -> bool:
	if not can_begin_mountain_ascent(): return false
	var candidate = SaveSystem.detached_candidate(self)
	var ascent_id := Phase7AdventureState.allocate(candidate.phase7, "ascent")
	var expedition_id := Phase7AdventureState.allocate(candidate.phase7, "expedition")
	candidate.phase7.mountain = MOUNTAIN.fresh(ascent_id, candidate.phase7.lives)
	candidate.phase7.expedition = Phase7AdventureState.expedition_record(expedition_id, "mountain", "")
	candidate.active_contract = null
	candidate.current_route_node = null
	candidate.tavern_map_choice_made = false
	candidate._mountain_set_position("", RunPhase.CONTRACT_ROUTE)
	if enter_first:
		candidate.phase7.mountain.checkpoints["boarceratops"] = MOUNTAIN.round_entry()
		candidate._mountain_set_position("boarceratops", RunPhase.PLANNING)
	return _commit_mountain_candidate(candidate, expected_revision, action_id)


func can_enter_playable_mountain_encounter(encounter_id: String) -> bool:
	return MOUNTAIN_ENCOUNTERS.is_playable(encounter_id) and _can_enter_mountain_encounter(encounter_id)


func _can_enter_mountain_encounter(encounter_id: String) -> bool:
	if not _mountain_available() or run_phase != RunPhase.CONTRACT_ROUTE: return false
	var mountain: Dictionary = phase7.mountain
	return mountain.active_encounter == "" and encounter_id in MOUNTAIN.reachable(mountain.cleared_nodes, mountain.get("summit_playtest", false))


## The lifecycle can exercise all checkpoints before their combat is authored.
func enter_mountain_encounter(encounter_id: String, expected_revision: int = -1, action_id: String = "", playable_only: bool = false) -> bool:
	if not _can_enter_mountain_encounter(encounter_id): return false
	if playable_only and not MOUNTAIN_ENCOUNTERS.is_playable(encounter_id): return false
	var candidate = SaveSystem.detached_candidate(self)
	var checkpoint: Dictionary = candidate.phase7.mountain.checkpoints
	if not checkpoint.has(encounter_id):
		checkpoint[encounter_id] = MOUNTAIN.round_entry()
		if encounter_id == MOUNTAIN.FINALE: candidate._lock_mountain_offers(checkpoint[encounter_id])
	candidate._mountain_set_position(encounter_id, RunPhase.PLANNING)
	return _commit_mountain_candidate(candidate, expected_revision, action_id)


## The pair is materialized on entry before it can be presented.
func reveal_mountain_offers() -> bool:
	if not _mountain_available() or phase7.mountain.active_encounter != MOUNTAIN.FINALE: return false
	return phase7.mountain.checkpoints[MOUNTAIN.FINALE].locked_offers.size() == 2


func choose_mountain_offering(offering_id: String, mirror_instance_id: String = "", expected_revision: int = -1, action_id: String = "") -> bool:
	if not reveal_mountain_offers() or run_phase != RunPhase.PLANNING: return false
	var entry: Dictionary = phase7.mountain.checkpoints[MOUNTAIN.FINALE]
	if entry.selected_offerings.size() != entry.round - 1 or offering_id not in entry.locked_offers: return false
	if offering_id == MOUNTAIN.MIRROR:
		var mirror_item := blacksmith_owned_item(mirror_instance_id)
		if mirror_item == null or mirror_item.tier != GearItem.Tier.LEGENDARY: return false
	elif mirror_instance_id != "":
		return false
	var candidate = SaveSystem.detached_candidate(self)
	var locked: Dictionary = candidate.phase7.mountain.checkpoints[MOUNTAIN.FINALE]
	locked.selected_offerings.append(offering_id)
	if offering_id == MOUNTAIN.MIRROR:
		locked.mirror_instance_id = mirror_instance_id
		candidate._prune_rotation_to_unlocked()
	return _commit_mountain_candidate(candidate, expected_revision, action_id)


func resolve_mountain_round(context: Dictionary, trace_enabled: bool = false) -> CombatResolver.CombatResult:
	if not is_mountain_ascent() or not can_start_current_fight() or context != mountain_round_context():
		var invalid := CombatResolver.CombatResult.new()
		invalid.is_valid = false
		invalid.failure = {"code": "invalid_mountain_context", "message": "The mountain round is no longer ready."}
		return invalid
	var resolved_rotation := BuildResolver.resolve_rotation(rotation, unlocked_skills())
	var result := CombatResolver.resolve_with_potions(resolved_rotation, current_player_stats(), current_target_monster(),
		current_target_duration_ms(), context.seed, trace_enabled, applied_fight_potions, true, context.entry)
	result.mountain_context = context.duplicate(true)
	return result


func commit_mountain_round_result(result: CombatResolver.CombatResult, signature: Dictionary, expected_revision: int, action_id: String) -> bool:
	if expected_revision != phase7.revision or action_id != next_adventure_action_id(): return false
	if not _mountain_round_ready() or result == null or not result.is_valid or result.gold_stolen < 0: return false
	var context := mountain_round_context()
	if result.combat_rng != null and result.combat_rng.seed != context.seed: return false
	if not result.mountain_context.is_empty() and (result.mountain_context != context or signature != result.mountain_signature): return false
	var metrics := {"duration_ms": result.duration_ms, "total_damage": result.total_damage,
		"total_health_removed": result.total_health_removed, "dps": result.dps, "enemy_healing": result.enemy_healing}
	if not MOUNTAIN.metrics_valid(metrics): return false
	if not MOUNTAIN.result_signature_valid(signature, context.encounter, context.entry): return false
	var candidate = SaveSystem.detached_candidate(self)
	var expedition: Dictionary = candidate.phase7.expedition
	expedition.attempt_sequence += 1
	expedition.withdrawal_covered = false
	var attempt := MOUNTAIN.receipt("%s/attempt/%d" % [expedition.id, expedition.attempt_sequence],
		context.encounter, context.entry, context.seed, result.is_win, signature, result.gold_stolen,
		candidate.applied_fight_potions, MOUNTAIN.charged_blessings(candidate.cathedral_blessings), metrics)
	candidate.applied_fight_potions.clear()
	candidate.cathedral_blessings = CATHEDRAL.after_attempt(candidate.cathedral_blessings)
	candidate.gold += result.gold_stolen
	candidate.combat_stolen_gold = 0
	candidate.last_fight_won = result.is_win
	candidate.run_phase = RunPhase.RESULT
	candidate.run_outcome = RunOutcome.FIGHT_WIN if result.is_win else RunOutcome.FIGHT_LOSS_RETRY
	candidate.phase7.mountain.receipts.append(attempt)
	candidate.phase7.mountain.checkpoints[context.encounter].result = attempt
	candidate.phase7.result = attempt
	candidate.phase7.location = "result"
	if MOUNTAIN.is_final_victory(attempt):
		candidate._record_mountain_conquest()
		candidate._lock_peak_reward()
	candidate._record_mountain_history(attempt, result.effective_window_ms, result.overkill_damage)
	if result.is_win and context.entry.round == MOUNTAIN.ROUNDS[context.encounter]:
		candidate.run_recap_totals.slain += 1
	for cast: CombatResolver.CastEvent in result.cast_events:
		candidate.run_recap_totals.biggest_hit = maxf(candidate.run_recap_totals.biggest_hit, cast.physical_damage)
	candidate.set_locked(false)
	if not result.is_win: candidate._spend_global_life("Defeat")
	var success := _commit_mountain_candidate(candidate, expected_revision, action_id)
	if success: last_combat_result = result
	return success


func mountain_conquest_pending() -> bool:
	return peak_victory_pending() and not phase7.mountain.get("summit_playtest", false)


func peak_victory_pending() -> bool:
	return is_mountain_ascent() and phase7.status == "alive" and MOUNTAIN.is_final_victory(phase7.result)


func _record_mountain_conquest() -> void:
	var mountain: Dictionary = phase7.mountain
	if mountain.get("summit_playtest", false): return
	if phase7.latest_conquest.get("ascent_id", "") == mountain.ascent_id: return
	var conquest := MOUNTAIN.conquest_record(mountain.ascent_id, completed_contract_count + 1,
		mountain.cleared_nodes + [MOUNTAIN.FINALE], phase7.result.entry.selected_offerings, phase7.lives)
	if phase7.first_conquest.is_empty():
		phase7.first_conquest = conquest.duplicate(true)
	phase7.latest_conquest = conquest


func _lock_peak_reward() -> void:
	var mountain: Dictionary = phase7.mountain
	if mountain.has("peak_reward"): return
	var eligible := _unowned_shop_legendary_paths()
	var rng := RunRng.rng_for_context(adventure_seed, "mountain.peak_reward", [mountain.ascent_id])
	var paths: Array[String] = []
	for index in mini(3, eligible.size()):
		paths.append(eligible.pop_at(rng.randi_range(0, eligible.size() - 1)))
	mountain["peak_reward"] = {"paths": paths, "claimed": ""}


## Older suspensions may contain a settled win without its reward or conquest record.
func ensure_peak_victory_result() -> bool:
	if not peak_victory_pending(): return false
	var have_record: bool = not mountain_conquest_pending() or phase7.latest_conquest.get("ascent_id", "") == phase7.mountain.ascent_id
	if have_record and phase7.mountain.has("peak_reward"): return true
	var candidate = SaveSystem.detached_candidate(self)
	candidate._record_mountain_conquest()
	candidate._lock_peak_reward()
	return _commit_mountain_candidate(candidate, phase7.revision, next_adventure_action_id())


func peak_reward_pending() -> bool:
	var reward: Dictionary = phase7.mountain.get("peak_reward", {})
	return peak_victory_pending() and not reward.is_empty() and reward.claimed == "" and reward.paths.any(
		func(path: String) -> bool: return path != LegendaryCatalog.MYSTERIOUS_LUCKY_COIN_PATH)


func peak_reward_choices() -> Array[GearItem]:
	var choices: Array[GearItem] = []
	if not peak_reward_pending(): return choices
	for path: String in phase7.mountain.peak_reward.paths:
		if path != LegendaryCatalog.MYSTERIOUS_LUCKY_COIN_PATH:
			choices.append(load(path) as GearItem)
	return choices


func claim_peak_reward(gear: GearItem) -> bool:
	if not peak_reward_pending() or gear == null or gear.resource_path not in phase7.mountain.peak_reward.paths:
		return false
	var candidate = SaveSystem.detached_candidate(self)
	if not candidate.add_inventory_item(gear):
		candidate.free()
		return false
	candidate.phase7.mountain.peak_reward.claimed = gear.resource_path
	return _commit_mountain_candidate(candidate, phase7.revision, next_adventure_action_id())


func advance_mountain_round(expected_revision: int = -1, action_id: String = "") -> bool:
	if not _mountain_available() or run_phase != RunPhase.RESULT or phase7.result.get("outcome", "") != "win": return false
	if peak_reward_pending(): return false
	var candidate = SaveSystem.detached_candidate(self)
	var mountain: Dictionary = candidate.phase7.mountain
	var encounter: String = mountain.active_encounter
	var previous: Dictionary = mountain.checkpoints[encounter]
	if MOUNTAIN.is_final_victory(phase7.result):
		candidate._record_mountain_conquest()
		candidate._mountain_return_to_town()
	elif previous.round < MOUNTAIN.ROUNDS[encounter]:
		var entry := MOUNTAIN.round_entry(previous.round + 1)
		entry.entry_signature = previous.result.signature.duplicate(true)
		entry.selected_offerings = previous.selected_offerings.duplicate()
		entry.mirror_instance_id = previous.mirror_instance_id
		if encounter == MOUNTAIN.FINALE: candidate._lock_mountain_offers(entry)
		mountain.checkpoints[encounter] = entry
		candidate._mountain_set_position(encounter, RunPhase.PLANNING)
	else:
		var cleared: Array = mountain.cleared_nodes
		if not cleared.is_empty() and cleared.back() in MOUNTAIN.BRANCH_POINTS:
			candidate.phase7.expedition.branches[cleared.back()] = encounter
		cleared.append(encounter)
		mountain.checkpoints.clear()
		mountain.fled_encounters.clear()
		candidate.phase7.expedition.cleared_nodes = cleared.duplicate()
		candidate.phase7.expedition.last_cleared_node = encounter
		candidate._mountain_set_position("", RunPhase.CONTRACT_ROUTE)
	return _commit_mountain_candidate(candidate, expected_revision, action_id)


func retry_mountain_round(expected_revision: int = -1, action_id: String = "") -> bool:
	if not _mountain_available() or run_phase != RunPhase.RESULT or phase7.result.get("outcome", "") != "loss": return false
	var candidate = SaveSystem.detached_candidate(self)
	var encounter: String = candidate.phase7.mountain.active_encounter
	candidate._mountain_set_position(encounter, RunPhase.PLANNING)
	return _commit_mountain_candidate(candidate, expected_revision, action_id)


func flee_mountain_encounter(expected_revision: int = -1, action_id: String = "") -> bool:
	if not can_flee_mountain_encounter(): return false
	var candidate = SaveSystem.detached_candidate(self)
	var encounter: String = candidate.phase7.mountain.active_encounter
	var entry: Dictionary = candidate.phase7.mountain.checkpoints[encounter]
	entry.result = {}
	if encounter not in candidate.phase7.mountain.fled_encounters:
		candidate.phase7.mountain.fled_encounters.append(encounter)
	candidate.phase7.mountain.withdrawal_receipts.append(MOUNTAIN.withdrawal_receipt(encounter, entry.round,
		candidate.phase7.expedition.attempt_sequence, candidate.applied_fight_potions))
	candidate.applied_fight_potions.clear()
	candidate._mountain_set_position("", RunPhase.CONTRACT_ROUTE)
	candidate.phase7.mountain.withdrawals += 1
	candidate.phase7.expedition.withdrawal_covered = true
	candidate._spend_global_life("Encounter withdrawal")
	return _commit_mountain_candidate(candidate, expected_revision, action_id)


func can_abandon_mountain_ascent() -> bool:
	return _mountain_available() and not peak_victory_pending() and run_phase in [RunPhase.CONTRACT_ROUTE, RunPhase.PLANNING, RunPhase.RESULT]


func abandon_mountain_ascent(expected_revision: int = -1, action_id: String = "") -> bool:
	if not can_abandon_mountain_ascent(): return false
	var cost := mountain_abandonment_cost()
	var candidate = SaveSystem.detached_candidate(self)
	candidate._mountain_return_to_town()
	if cost > 0: candidate._spend_global_life("Mountain abandonment")
	return _commit_mountain_candidate(candidate, expected_revision, action_id)


func can_flee_mountain_encounter() -> bool:
	return _mountain_available() and phase7.mountain.active_encounter != "" and (
		run_phase == RunPhase.PLANNING or (run_phase == RunPhase.RESULT and phase7.result.get("outcome", "") == "loss"))


func mountain_abandonment_cost() -> int:
	if not can_abandon_mountain_ascent(): return 0
	var started: bool = not phase7.mountain.active_encounter.is_empty() or not phase7.mountain.cleared_nodes.is_empty() or phase7.expedition.attempt_sequence > 0
	return 1 if started and not phase7.expedition.withdrawal_covered else 0


func _mountain_available() -> bool:
	return not is_test_mode and is_mountain_ascent() and phase7.status == "alive"

func _record_mountain_history(attempt: Dictionary, effective_window_ms: int, overkill_damage: float) -> void:
	var metrics: Dictionary = attempt.metrics
	var target := mountain_target_monster(attempt.encounter)
	var hp := 0 if target == null else target.hp
	var required_dps := float(hp) / (float(effective_window_ms) / 1000.0) if effective_window_ms > 0 else 0.0
	record_fight_dps(metrics.dps)
	run_encounter_history.append({
		"fight_number": run_encounter_history.size() + 1,
		"contract_count": completed_contract_count + 1,
		"contract_name": "Mountain Road",
		"enemy_name": attempt.summary if target == null else target.display_name,
		"enemy_role": "Boss",
		"enemy_color": UIColors.TEXT_WARNING.to_html(false),
		"enemy_hp": hp,
		"duration_ms": metrics.duration_ms,
		"total_damage": metrics.total_damage,
		"overkill_damage": overkill_damage,
		"player_dps": metrics.dps,
		"required_dps": required_dps,
		"dps_difference": metrics.dps - required_dps,
		"is_win": attempt.outcome == "win",
	})


func _mountain_round_ready() -> bool:
	if not _mountain_available() or run_phase != RunPhase.PLANNING or not phase7.result.is_empty():
		return false
	var mountain: Dictionary = phase7.mountain
	if mountain.active_encounter == "": return false
	var entry: Dictionary = mountain.checkpoints[mountain.active_encounter]
	return mountain.active_encounter != MOUNTAIN.FINALE or entry.selected_offerings.size() == entry.round


func _lock_mountain_offers(entry: Dictionary) -> void:
	var gear := equipped_gear() + inventory
	entry.mirror_eligible_at_reveal = gear.any(func(item: GearItem) -> bool: return item != null and item.tier == GearItem.Tier.LEGENDARY)
	entry.locked_offers = MOUNTAIN.offers(adventure_seed, phase7.mountain.ascent_id, entry)


func _retire_mountain_mirror_item(item: GearItem) -> void:
	if not is_mountain_ascent() or item.instance_id == "": return
	var entry: Dictionary = phase7.mountain.checkpoints.get(MOUNTAIN.FINALE, {})
	if item.instance_id == entry.get("mirror_instance_id", ""):
		phase7.mountain.retired_mirror_id = item.instance_id


func _mountain_set_position(encounter: String, next_phase: RunPhase) -> void:
	phase7.mountain.active_encounter = encounter
	phase7.expedition.entered_encounter = encounter
	var entry: Dictionary = phase7.mountain.checkpoints.get(encounter, {})
	if not entry.is_empty(): entry.result = {}
	phase7.expedition.round = entry.get("round", 0)
	phase7.location = "expedition"
	phase7.result = {}
	run_phase = next_phase
	run_outcome = RunOutcome.NONE
	last_fight_won = false
	last_combat_result = null
	reward_result_basis = {}
	set_locked(false)


func _mountain_return_to_town() -> void:
	_mountain_set_position("", RunPhase.CONTRACT_OFFER if phase7.tutorial_completed else RunPhase.PLANNING)
	phase7.mountain = {}
	phase7.expedition = {}
	phase7.location = "town"
	applied_fight_potions.clear()


func _commit_mountain_candidate(candidate, expected_revision: int, action_id: String) -> bool:
	var revision: int = phase7.revision if expected_revision == -1 else expected_revision
	var receipt_id := next_adventure_action_id() if action_id == "" else action_id
	var success := SaveSystem.commit_candidate(self, candidate, revision, receipt_id)
	candidate.free()
	return success


## Phase 7 foundation transition APIs. Later tasks wire their UI and gameplay.
func next_adventure_action_id() -> String:
	return "%s/action/%d" % [phase7.run_id, phase7.next_action]

func adventure_resume_destination() -> String:
	if phase7.status != "alive" or run_phase == RunPhase.RUN_ENDED: return "ended"
	if not phase7.result.is_empty() or run_phase == RunPhase.RESULT: return "result"
	if not phase7.expedition.is_empty(): return "expedition"
	return "town"

func reserve_adventure_offer(offer_id: String, revision: int, action_id: String) -> bool:
	if ghit_introduction_pending: return false
	if not phase7.tutorial_completed or not phase7.expedition.is_empty() or phase7.status != "alive": return false
	var found := false
	for offer in pending_contract_offers:
		if SaveSystem._contract_key(offer) == offer_id: found = true
	if not found: return false
	var candidate = SaveSystem.detached_candidate(self)
	candidate.phase7.reserved_offer_id = offer_id
	var success := SaveSystem.commit_candidate(self, candidate, revision, action_id)
	candidate.free()
	return success

## Accept an exact offer and starting encounter as a single persisted transition.
## Preview selection never writes a reservation or mutates the route resources.
func accept_adventure_offer(offer_id: String, route_id: String, revision: int, action_id: String, remember_skip: bool = false) -> bool:
	if _cathedral_blocks_departure(): return false
	if ghit_introduction_pending or not can_visit_town() or not phase7.tutorial_completed or phase7.status != "alive": return false
	if has_pending_reward_choice() or not phase7.result.is_empty() or run_phase == RunPhase.RESULT: return false
	if revision != phase7.revision or action_id != next_adventure_action_id(): return false
	var offer := pending_contract_offer_by_id(offer_id)
	if offer == null or offer.offer_node == null: return false
	var candidate = SaveSystem.detached_candidate(self)
	candidate.phase7.reserved_offer_id = offer_id
	candidate.active_contract = candidate.pending_contract_offer_by_id(offer_id)
	candidate.current_route_node = candidate.active_contract.offer_node
	candidate.run_phase = RunPhase.CONTRACT_ROUTE
	var selected: ContractRouteNode
	for node in candidate.current_route_node.next_nodes:
		if node.id == route_id: selected = node
	if selected == null or not candidate._apply_contract_route_entry(selected):
		candidate.free()
		return false
	var expedition_id := Phase7AdventureState.allocate(candidate.phase7, "expedition")
	candidate.phase7.expedition = Phase7AdventureState.expedition_record(expedition_id, "contract", offer_id)
	candidate.phase7.expedition.entered_encounter = selected.id
	candidate.phase7.expedition.branches[""] = selected.id
	candidate.phase7.location = "expedition"
	if remember_skip: candidate.skip_contract_departure_confirmation = true
	var success := SaveSystem.commit_candidate(self, candidate, revision, action_id)
	candidate.free()
	return success


func depart_adventure(kind: String, revision: int, action_id: String) -> bool:
	if _cathedral_blocks_departure(): return false
	if ghit_introduction_pending: return false
	if phase7.status != "alive" or not phase7.expedition.is_empty() or kind not in ["tutorial", "contract"]: return false
	if kind == "tutorial" and phase7.tutorial_completed: return false
	if has_pending_reward_choice() or not phase7.result.is_empty() or run_phase == RunPhase.RESULT: return false
	if kind == "contract" and (not phase7.tutorial_completed or phase7.reserved_offer_id == ""): return false
	if kind == "contract":
		var found := false
		for offer in pending_contract_offers:
			if SaveSystem._contract_key(offer) == phase7.reserved_offer_id: found = true
		if not found: return false
	var candidate = SaveSystem.detached_candidate(self)
	var expedition_id := Phase7AdventureState.allocate(candidate.phase7, "expedition")
	candidate.phase7.expedition = Phase7AdventureState.expedition_record(expedition_id, kind, candidate.phase7.reserved_offer_id if kind == "contract" else "")
	candidate.phase7.location = "expedition"
	if kind == "contract":
		candidate.active_contract = candidate.pending_contract_offer_by_id(candidate.phase7.reserved_offer_id)
		candidate.current_route_node = candidate.active_contract.offer_node
		candidate.run_phase = RunPhase.CONTRACT_ROUTE
	else:
		candidate.active_contract = null
		candidate.current_route_node = null
	var success := SaveSystem.commit_candidate(self, candidate, revision, action_id)
	candidate.free()
	return success


func _detach_catalog_gear(item: GearItem) -> GearItem:
	if item == null or item.resource_path == "": return item
	var owned := item.duplicate(true) as GearItem
	owned.set_meta("save_source_path", item.resource_path)
	return owned

func _detach_catalog_gear_list(items: Array[GearItem]) -> Array[GearItem]:
	var owned: Array[GearItem] = []
	for item in items: owned.append(_detach_catalog_gear(item))
	return owned


## T3 town entrypoints. All economic writes happen on detached candidates.
func can_visit_town() -> bool:
	return not is_test_mode and adventure_resume_destination() == "town" and not has_pending_reward_choice()


func blacksmith_owned_item(item_id: String) -> GearItem:
	if item_id.is_empty():
		return null
	for item in equipped_gear():
		if item.instance_id == item_id:
			return item
	for item in inventory:
		if item.instance_id == item_id:
			return item
	return null


func blacksmith_quote(action: String, item_id: String, slot_token: String) -> Dictionary:
	if not can_visit_town() or phase7.location != "town" or run_phase not in [RunPhase.PLANNING, RunPhase.CONTRACT_OFFER] or selected_class == null:
		return BLACKSMITH.blocked("Blacksmith services are available during an active Adventure in town.")
	return BLACKSMITH.quote(blacksmith_owned_item(item_id), action, slot_token, gold)


func commit_blacksmith(action: String, item_id: String, slot_token: String, fee: int, revision: int, action_id: String, destination: String = "Blacksmith", remember_skip: bool = false) -> bool:
	if destination != "Blacksmith" or revision != phase7.revision or action_id != next_adventure_action_id() or phase7.actions.has(action_id):
		SaveSystem.last_error = "This Blacksmith offer is no longer current."
		return false
	var offer := blacksmith_quote(action, item_id, slot_token)
	if not offer.ok:
		SaveSystem.last_error = offer.reason
		return false
	if fee != offer.fee:
		SaveSystem.last_error = "This Blacksmith fee is no longer current."
		return false
	var candidate = SaveSystem.detached_candidate(self)
	var item: GearItem = candidate.blacksmith_owned_item(item_id)
	if item == null or not BLACKSMITH.apply(item, action, slot_token, offer, candidate.adventure_seed):
		candidate.free()
		SaveSystem.last_error = "Could not resolve this Blacksmith action."
		return false
	candidate.gold -= fee
	if action == "reroll" and remember_skip: candidate.skip_temper_confirmation = true
	if action == "forge": candidate.run_recap_totals.imbued += 1
	var committed := SaveSystem.commit_candidate(self, candidate, revision, action_id)
	candidate.free()
	if committed and fee > 0 and action == "reroll": gold_spent.emit()
	return committed

func has_pending_cathedral_rewards() -> bool:
	return not cathedral_pending_gear.is_empty() or not cathedral_pending_potions.is_empty() or not cathedral_pending_blessing.is_empty()


func _cathedral_blocks_departure() -> bool:
	if not has_pending_cathedral_rewards(): return false
	SaveSystem.last_error = "Claim or decline your pending rewards at the Cathedral before departing."
	return true


func cathedral_tithe_price(tier: int, level: int) -> int:
	return CATHEDRAL.price(tier, level, town_services.levels[UPGRADE_CATALOG.TITHE_RELIC])


func cathedral_quote(item_id: String, level: int) -> Dictionary:
	if not can_visit_town() or phase7.location != "town" or cathedral_intro_beat != 2:
		return {"ok": false, "reason": "The altar is unavailable."}
	if has_pending_cathedral_rewards():
		return {"ok": false, "reason": "Claim or decline the last ritual's rewards first."}
	var item := blacksmith_owned_item(item_id)
	if item == null: return {"ok": false, "reason": "Place gear on the altar to make an offering."}
	var fee := cathedral_tithe_price(item.tier, level)
	if fee == 0: return {"ok": false, "reason": "This offering is ineligible."}
	if gold < fee: return {"ok": false, "reason": "Not enough gold for this tithe."}
	if item.id == CATHEDRAL.LUCKY_COIN_ID:
		for owned: GearItem in inventory + equipped_gear():
			if owned != null and owned.id == LegendaryCatalog.MYSTERIOUS_LUCKY_COIN_ID:
				return {"ok": false, "reason": "You already own the Mysterious Lucky Coin."}
	return {"ok": true, "fee": fee, "equipped": equipped_item_for_slot(item.slot) == item}


func commit_cathedral(item_id: String, level: int, fee: int, revision: int, action_id: String, destination: String = "Cathedral") -> bool:
	if destination != "Cathedral" or revision != phase7.revision or action_id != next_adventure_action_id():
		SaveSystem.last_error = "This ritual offer is no longer current."
		return false
	var quote := cathedral_quote(item_id, level)
	if not quote.ok or fee != quote.fee:
		SaveSystem.last_error = quote.get("reason", "This tithe is no longer current.")
		return false
	var candidate = SaveSystem.detached_candidate(self)
	var item: GearItem = candidate.blacksmith_owned_item(item_id)
	candidate.gold -= fee
	var basic_dagger := item.tier == GearItem.Tier.BASIC and item.slot == GearItem.SlotType.WEAPON and GearGenerator.item_family_for(item) == "Dagger"
	candidate.cathedral_basic_dagger_streak = cathedral_basic_dagger_streak + 1 if basic_dagger else 0
	var hidden_reward: GearItem
	if candidate.cathedral_basic_dagger_streak == 3:
		candidate.cathedral_basic_dagger_streak = 0
		hidden_reward = CATHEDRAL.BANDIT_BLADE
	elif CATHEDRAL.qualifies_for_signet(item, level):
		hidden_reward = CATHEDRAL.SIGNET_OF_THE_OLD_KINGS
	if item.id == CATHEDRAL.LUCKY_COIN_ID:
		var coin := _detach_catalog_gear(load(LegendaryCatalog.MYSTERIOUS_LUCKY_COIN_PATH) as GearItem)
		coin.instance_id = item.instance_id
		candidate._apply_cathedral_outcome(item, {"kind": "returned", "gear": coin}, GearItem.Tier.LEGENDARY)
	elif hidden_reward != null:
		candidate._apply_cathedral_outcome(item, {"kind": "gear", "gear": _detach_catalog_gear(hidden_reward)}, GearItem.Tier.LEGENDARY)
	else:
		var rng := RunRng.rng_for_context(adventure_seed, "cathedral_ritual", [phase7.next_action, item_id.get_slice("/", 2)])
		var draw := CATHEDRAL.draw_result(item.tier, level, rng)
		var outcome := CATHEDRAL.resolve(candidate, item, draw.id, rng)
		candidate._apply_cathedral_outcome(item, outcome, draw.block)
	candidate.run_recap_totals.sacrificed += 1
	return _commit_town_candidate(candidate, true, false)


func _apply_cathedral_outcome(item: GearItem, outcome: Dictionary, block: int) -> void:
	var equipped := equipped_item_for_slot(item.slot) == item
	if outcome.kind == "returned":
		cathedral_return_position = -2 if equipped else backpack_position_of(item)
	if equipped:
		for field in Phase7AdventureState.EQUIPMENT:
			if get(field) == item:
				set(field, null)
				break
	else:
		_remove_from_backpack(item)
	match outcome.kind:
		"returned":
			cathedral_pending_gear.append(outcome.gear)
			cathedral_result = "The ritual transformed " + outcome.gear.display_name + "."
		"gear":
			var gear: GearItem = outcome.gear
			cathedral_pending_gear.append(gear)
			cathedral_result = "Reward: " + gear.display_name + "."
		"potions":
			var names := PackedStringArray()
			for potion in outcome.potions:
				potion.instance_id = Phase7AdventureState.allocate(phase7, "instance")
				names.append(potion.rarity + " " + POTION_CATALOG.ENTRIES[potion.id].name)
				cathedral_pending_potions.append(potion)
			cathedral_result = "Reward: " + ", ".join(names) + "."
		"blessing":
			cathedral_pending_blessing = CATHEDRAL.blessing_record(outcome.id, block)
			cathedral_result = "Blessing: " + outcome.name + "."
		_:
			cathedral_result = "The ritual consumed your offering and tithe. Nothing was returned."


func resolve_cathedral_reward(item_id: String, claim: bool, revision: int, action_id: String) -> bool:
	SaveSystem.last_error = "This Cathedral reward is no longer current."
	if not can_visit_town() or revision != phase7.revision or action_id != next_adventure_action_id(): return false
	var candidate = SaveSystem.detached_candidate(self)
	if not candidate._take_cathedral_reward(item_id, claim):
		candidate.free()
		return false
	return _commit_town_candidate(candidate)


func _take_cathedral_reward(item_id: String, claim: bool) -> bool:
	for gear in cathedral_pending_gear:
		if gear.instance_id != item_id: continue
		var coin_exchange := gear.id == LegendaryCatalog.MYSTERIOUS_LUCKY_COIN_ID
		if coin_exchange and not claim:
			SaveSystem.last_error = "Collect the Mysterious Lucky Coin from the altar."
			return false
		if claim:
			var reason := cathedral_claim_error(gear)
			if not reason.is_empty():
				SaveSystem.last_error = reason
				return false
			if cathedral_return_position == -2:
				var field_index := GearItem.universal_slot_order().find(gear.slot)
				set(Phase7AdventureState.EQUIPMENT[field_index], gear)
			else:
				var position := cathedral_return_position if cathedral_return_position >= 0 else first_free_backpack_position()
				_place_in_backpack(gear, position)
			if (cathedral_return_position == -1 or coin_exchange) and gear.tier == GearItem.Tier.LEGENDARY:
				run_recap_totals.legendaries += 1
		cathedral_pending_gear.erase(gear)
		cathedral_return_position = -1
		return true
	for potion in cathedral_pending_potions:
		if potion.instance_id != item_id: continue
		if claim and carried_potions.size() >= potion_capacity():
			SaveSystem.last_error = "Make room in your Potion Belt before claiming this potion."
			return false
		cathedral_pending_potions.erase(potion)
		if claim: carried_potions.append(potion)
		return true
	if item_id == "blessing" and claim and not cathedral_pending_blessing.is_empty():
		if cathedral_pending_blessing.id == "life":
			if phase7.lives >= phase7.max_lives:
				cathedral_result = "Your lives are already full."
			else:
				phase7.lives += 1
		else:
			cathedral_blessings.append(cathedral_pending_blessing.duplicate(true))
		cathedral_pending_blessing = {}
		return true
	return false


func cathedral_claim_error(gear: GearItem) -> String:
	if cathedral_return_position == -2:
		return "" if equipped_item_for_slot(gear.slot) == null else "Clear its original equipment slot to collect it."
	if cathedral_return_position >= 0:
		return "" if backpack_item_at(cathedral_return_position) == null else "Clear its original Backpack slot to collect it."
	return "" if can_add_inventory_item() else "Make room in your Backpack before collecting this item."


func cathedral_extra_fight_time_ms() -> int:
	return 10000 * CATHEDRAL.count(cathedral_blessings, "time")


const DOJO_RESPEC_BASE_GOLD := 60

func dojo_respec_fee() -> int:
	if not phase7.get("free_dojo_respec_used", false):
		return 0
	var count: int = phase7.paid_respec_count
	# At 58 doublings the exact fee exceeds the maximum signed wallet value.
	return DOJO_RESPEC_BASE_GOLD << count if count < 58 else -1


func dojo_respec_block_reason() -> String:
	if not can_visit_town() or phase7.location != "town" or run_phase == RunPhase.FIGHTING:
		return "Return to town to respec."
	if not phase7.tutorial_completed:
		return "Finish the tutorial to unlock Dojo respecs. Tutorial refunds are free in Talents."
	if ranked_build == null or ranked_build.points_spent() == 0:
		return "Allocate talent points before requesting a respec."
	var fee := dojo_respec_fee()
	if fee < 0 or gold < fee:
		return "You need more gold for this respec."
	return ""


func commit_dojo_respec(destination: String, fee: int, revision: int, action_id: String) -> bool:
	if destination != "Weapon Master" or revision != phase7.revision or action_id != next_adventure_action_id() or fee != dojo_respec_fee():
		SaveSystem.last_error = "This respec offer is no longer current."
		return false
	SaveSystem.last_error = dojo_respec_block_reason()
	if SaveSystem.last_error != "": return false
	var candidate = SaveSystem.detached_candidate(self)
	if not candidate._finish_rank_edit(candidate.ranked_build.refund_all(true)):
		SaveSystem.last_error = candidate.last_build_error
		candidate.free()
		return false
	candidate.gold -= fee
	if fee == 0:
		candidate.phase7.free_dojo_respec_used = true
	else:
		candidate.phase7.paid_respec_count += 1
	var committed := SaveSystem.commit_candidate(self, candidate, revision, action_id)
	candidate.free()
	if committed and fee > 0: gold_spent.emit()
	return committed


const DOJO_TARGET_RULES := preload("res://scripts/systems/training_target_rules.gd")

func can_enter_dojo_training() -> bool:
	return can_visit_town() and phase7.location == "town" and not introduction_pending and not ghit_introduction_pending and ranked_build != null and run_phase != RunPhase.FIGHTING


func resolve_dojo_training(defenses: Dictionary, seconds: int, seed: int, revision: int, action_id: String) -> Dictionary:
	if not can_enter_dojo_training() or revision != phase7.revision or action_id != next_adventure_action_id():
		return {"error": "This training attempt is no longer available."}
	if seconds < DOJO_TARGET_RULES.MIN_SECONDS or seconds > DOJO_TARGET_RULES.MAX_SECONDS or rotation.is_empty():
		return {"error": "Choose a legal duration and at least one skill."}
	var target := DOJO_TARGET_RULES.make_dummy(defenses)
	if target == null:
		return {"error": "The dummy defenses are outside the training limits."}
	# Training uses the current build and blessings. Theft stays in the combat result.
	var stats := current_player_stats()
	var result := CombatResolver.resolve(rotation, stats, target, seconds * 1000, seed)
	if not result.is_valid or result.gold_stolen < 0:
		return {"error": "Could not resolve this training attempt."}
	var candidate = SaveSystem.detached_candidate(self)
	var committed := SaveSystem.commit_candidate(self, candidate, revision, action_id)
	candidate.free()
	if not committed:
		return {"error": SaveSystem.last_error}
	return {"result": result, "target": target, "stats": stats}


func initialize_town_shop() -> bool:
	if not can_visit_town(): return false
	if town_services.initialized: return true
	var candidate = SaveSystem.detached_candidate(self)
	candidate.shop_offers = candidate._generate_tavern_shop_offers(candidate.shop_round_index, false)
	candidate._record_town_shop_slots()
	candidate._generate_town_potions()
	candidate._generate_town_upgrades()
	candidate.town_services.initialized = true
	return _commit_town_candidate(candidate)

func _generate_town_potions() -> void:
	potion_reroll_count = 0
	town_potion_offers = POTION_CATALOG.generate(adventure_seed, shop_round_index, phase7.run_id, UPGRADE_CATALOG.potion_count(town_services), [], 0, current_magic_find())

func _generate_town_upgrades() -> void:
	town_upgrade_offers = UPGRADE_CATALOG.generate(adventure_seed, shop_round_index, phase7.run_id, town_services)

func _record_town_shop_slots() -> void:
	Phase7AdventureState.prepare_items(self)
	town_shop_slots = []
	for item in shop_offers:
		town_shop_slots.append(_town_gear_slot(item, town_shop_slots.size()))

func _town_gear_slot(item: GearItem, index: int) -> Dictionary:
	return {"offer_id": "%s/gear/%d/%d/%d" % [phase7.run_id, shop_round_index, shop_reroll_count, index], "instance_id": item.instance_id, "name": item.display_name, "sold": false}

## Detached-candidate helper for T4's atomic level purchase. Never refresh old slots.
func append_town_stock_capacity() -> bool:
	var gear_count: int = UPGRADE_CATALOG.gear_count(town_services)
	var potion_count: int = UPGRADE_CATALOG.potion_count(town_services)
	if town_shop_slots.size() > gear_count or town_potion_offers.size() > potion_count: return false
	if town_shop_slots.size() < gear_count:
		var generated := _generate_tavern_shop_offers(shop_round_index, shop_reroll_count)
		for index in range(town_shop_slots.size(), gear_count):
			var item := generated[index]
			item.instance_id = Phase7AdventureState.allocate(phase7, "instance")
			shop_offers.append(item)
			town_shop_slots.append(_town_gear_slot(item, index))
		Phase7AdventureState.prepare_items(self)
	if town_potion_offers.size() < potion_count:
		town_potion_offers = POTION_CATALOG.generate(adventure_seed, shop_round_index, phase7.run_id, potion_count, town_potion_offers, potion_reroll_count, current_magic_find())
	return true

func backpack_capacity() -> int:
	return INVENTORY_CAPACITY if is_test_mode else UPGRADE_CATALOG.backpack_capacity(town_services)

func relic_purchase_error(offer: Dictionary) -> String:
	if not UPGRADE_CATALOG.RELICS.has(offer.get("id", "")): return "This relic is unavailable."
	if offer.get("sold", true): return "This relic is sold out."
	if offer.level != town_services.levels[offer.id] + 1 or offer.level > UPGRADE_CATALOG.LIMITS[offer.id]: return "This relic has changed."
	if offer.id == "restore_life" and phase7.lives >= phase7.max_lives: return "Your lives are already full."
	if offer.id == "maximum_lives" and phase7.max_lives >= 5: return "Maximum life capacity reached."
	if gold < UPGRADE_CATALOG.price(offer.id, offer.level): return "Not enough gold."
	return ""

func town_relic_transaction(id: String, expected_revision: int) -> bool:
	SaveSystem.last_error = ""
	if is_test_mode or phase7.lives <= 0 or not can_visit_town() or not town_services.initialized or expected_revision != phase7.revision:
		SaveSystem.last_error = "Relic purchases are unavailable or this offer has changed."
		return false
	var candidate = SaveSystem.detached_candidate(self)
	var changed := false
	for offer in candidate.town_upgrade_offers:
		if offer.offer_id != id: continue
		SaveSystem.last_error = candidate.relic_purchase_error(offer)
		if SaveSystem.last_error != "": break
		candidate.gold -= UPGRADE_CATALOG.price(offer.id, offer.level)
		candidate.town_services.levels[offer.id] = offer.level
		offer.sold = true
		if offer.id == "maximum_lives":
			candidate.phase7.max_lives += 1
			candidate.phase7.lives += 1
		elif offer.id == "restore_life": candidate.phase7.lives += 1
		if offer.id not in ["maximum_lives", "restore_life"]: candidate.relic_purchase_order.erase(offer.id)
		if not candidate.relic_purchase_order.has(offer.id): candidate.relic_purchase_order.append(offer.id)
		candidate.shop_reroll_cost = UPGRADE_CATALOG.reroll_price(candidate.town_services, candidate.shop_reroll_count)
		changed = candidate.append_town_stock_capacity()
		break
	if not changed:
		candidate.free()
		if SaveSystem.last_error == "": SaveSystem.last_error = "That relic is no longer available."
		return false
	return _commit_town_candidate(candidate)

func potion_capacity() -> int:
	return UPGRADE_CATALOG.potion_capacity(town_services)

func potion_purchase_price(potion: Dictionary) -> int:
	return maxi(potion_sell_value(potion) + 1, int(floor(POTION_CATALOG.base_price(potion) * maxf(0.0, 1.0 - current_shop_discount()))))

func potion_sell_value(potion: Dictionary) -> int:
	return int(floor(POTION_CATALOG.base_price(potion) * 0.5))

func potion_purchase_error(offer: Dictionary) -> String:
	if offer.get("sold", true): return "This potion is sold out."
	if carried_potions.size() >= potion_capacity(): return "Potion Belt is full. Sell a carried potion to make room."
	if gold < potion_purchase_price(offer): return "Not enough gold."
	return ""

func potion_reroll_price() -> int:
	return UPGRADE_CATALOG.potion_reroll_price(town_services, potion_reroll_count)


func potion_reroll_error() -> String:
	if town_potion_offers.is_empty() or potion_reroll_count >= 2147483647:
		return "Potion rerolls are unavailable."
	if gold < potion_reroll_price():
		return "Not enough gold."
	return ""


func town_potion_transaction(operation: String, id: String, expected_revision: int) -> bool:
	SaveSystem.last_error = ""
	if is_test_mode or not can_visit_town() or not town_services.initialized or expected_revision != phase7.revision:
		SaveSystem.last_error = "Potion trading is unavailable or this offer has changed."
		return false
	var candidate = SaveSystem.detached_candidate(self)
	var changed := false
	if operation == "buy":
		for offer in candidate.town_potion_offers:
			if offer.offer_id != id: continue
			SaveSystem.last_error = candidate.potion_purchase_error(offer)
			if SaveSystem.last_error != "": break
			candidate.gold -= candidate.potion_purchase_price(offer)
			candidate.carried_potions.append({"instance_id": Phase7AdventureState.allocate(candidate.phase7, "instance"), "id": offer.id, "rarity": offer.rarity})
			offer.sold = true
			changed = true
			break
	elif operation == "reroll":
		SaveSystem.last_error = candidate.potion_reroll_error()
		if SaveSystem.last_error == "":
			candidate.gold -= candidate.potion_reroll_price()
			candidate.potion_reroll_count += 1
			candidate.town_potion_offers = POTION_CATALOG.generate(candidate.adventure_seed, candidate.shop_round_index,
				candidate.phase7.run_id, UPGRADE_CATALOG.potion_count(candidate.town_services), [], candidate.potion_reroll_count, candidate.current_magic_find())
			changed = true
	elif operation in ["sell", "destroy"]:
		for potion in candidate.carried_potions:
			if potion.instance_id != id: continue
			if operation == "sell": candidate.gold += candidate.potion_sell_value(potion)
			candidate.carried_potions.erase(potion)
			changed = true
			break
	if not changed:
		candidate.free()
		if SaveSystem.last_error == "": SaveSystem.last_error = "That potion is no longer available."
		return false
	return _commit_town_candidate(candidate)

func town_shop_transaction(operation: String, item_id: String = "", expected_revision: int = -1) -> bool:
	if expected_revision >= 0 and phase7.revision != expected_revision: return false
	if not can_visit_town() or town_shop_slots.is_empty(): return false
	var candidate = SaveSystem.detached_candidate(self)
	var changed := false
	match operation:
		"buy":
			for item in candidate.shop_offers:
				if item.instance_id != item_id: continue
				candidate.shop_round_pending = true
				changed = candidate.buy_shop_offer(item)
				candidate.shop_round_pending = false
				if changed:
					for slot in candidate.town_shop_slots:
						if slot.instance_id == item_id: slot.sold = true
				break
		"sell":
			for item in candidate.inventory:
				if item.instance_id == item_id:
					changed = candidate.sell_inventory_item(item)
					break
			if not changed:
				for item in candidate.equipped_gear():
					if item.instance_id == item_id:
						changed = candidate.sell_equipped_item(item.slot)
						break
		"reroll":
			candidate.shop_round_pending = true
			changed = candidate.reroll_shop_offers()
			candidate.shop_round_pending = false
			if changed: candidate._record_town_shop_slots()
	if not changed:
		candidate.free()
		return false
	return _commit_town_candidate(candidate)

func _commit_town_candidate(candidate, notify_build_change: bool = true, notify_gold_spend: bool = true) -> bool:
	var spent: bool = notify_gold_spend and candidate.gold < gold
	var success := SaveSystem.commit_candidate(self, candidate, phase7.revision, next_adventure_action_id(), notify_build_change)
	candidate.free()
	if success and spent: gold_spent.emit()
	return success

## Transitional completion bridge only: T4/T5 own final reward and offer rules.
## Called after reward deposits and gear decisions, never while rewards are owed.
func complete_expedition_to_town() -> bool:
	if has_c30_completion(): return false
	if is_test_mode or phase7.expedition.is_empty() or run_phase != RunPhase.RESULT or not last_fight_won or not has_claimed_current_reward() or has_pending_reward_choice(): return false
	var kind: String = phase7.expedition.kind
	if kind not in ["tutorial", "contract"]: return false
	if kind == "tutorial" and not is_last_tavern_reward(): return false
	if kind == "contract" and not _is_terminal_contract_victory_pending(): return false
	var candidate = SaveSystem.detached_candidate(self)
	if kind == "tutorial":
		candidate.phase7.tutorial_completed = true
		candidate.ghit_introduction_pending = true
		if not candidate.start_generated_contract_loop_offer():
			candidate.free()
			return false
	else:
		candidate._record_contract_clear()
		if not candidate._complete_contract_and_offer_next():
			candidate.free()
			return false
		candidate.shop_round_index += 1
		candidate.shop_reroll_used = false
		candidate.shop_reroll_count = 0
		candidate.shop_reroll_cost = UPGRADE_CATALOG.reroll_price(candidate.town_services, 0)
		candidate.shop_offers = candidate._generate_tavern_shop_offers(candidate.shop_round_index, false)
		candidate._record_town_shop_slots()
		candidate._generate_town_potions()
		candidate._generate_town_upgrades()
	candidate.phase7.expedition = {}
	candidate.phase7.result = {}
	candidate.phase7.reserved_offer_id = ""
	candidate.phase7.location = "ended" if candidate.run_phase == RunPhase.RUN_ENDED else "town"
	candidate.phase7.status = "completed" if candidate.run_phase == RunPhase.RUN_ENDED else "alive"
	candidate.last_fight_won = false
	# Offers are town-owned until explicit Road departure.
	candidate.active_contract = null
	candidate.current_route_node = null
	candidate.set_locked(false)
	return _commit_town_candidate(candidate)


## T2 saved the old presenter before town was wired. Normalize only on explicit
## Resume, preserving its exact encounter, reward, offers, and partial stock.
func prepare_adventure_navigation() -> bool:
	if is_test_mode or not phase7.expedition.is_empty() or phase7.status != "alive" or run_phase == RunPhase.RUN_ENDED: return true
	var legacy_offer := run_phase == RunPhase.CONTRACT_OFFER and not pending_contract_offers.is_empty()
	var legacy_progress := run_phase in [RunPhase.FIGHTING, RunPhase.RESULT, RunPhase.CONTRACT_ROUTE] or current_encounter_index > 0 or tavern_map_choice_made
	if not legacy_offer and not legacy_progress: return true
	# A T3 town with materialized stock and completed tutorial is already normalized.
	if phase7.tutorial_completed and active_contract == null and run_phase == RunPhase.CONTRACT_OFFER: return true
	var candidate = SaveSystem.detached_candidate(self)
	if legacy_offer and not has_pending_reward_choice():
		candidate.phase7.tutorial_completed = true
		candidate.phase7.location = "town"
		candidate.active_contract = null
		candidate.current_route_node = null
		candidate.last_fight_won = false
	else:
		var kind := "contract" if active_contract != null else "tutorial"
		var offer_id: String = contract_offer_key(active_contract) if kind == "contract" else ""
		if kind == "contract":
			candidate.phase7.tutorial_completed = true
			candidate.phase7.reserved_offer_id = offer_id
		var id := Phase7AdventureState.allocate(candidate.phase7, "expedition")
		candidate.phase7.expedition = Phase7AdventureState.expedition_record(id, kind, offer_id)
		candidate.phase7.location = "expedition"
	# The former automatic shop is now town stock; no reroll or re-grant.
	candidate.shop_round_pending = false
	if candidate.town_shop_slots.is_empty() and not candidate.shop_offers.is_empty(): candidate._record_town_shop_slots()
	return _commit_town_candidate(candidate)


## Presentation acknowledgement uses the same detached commit as town actions.
func acknowledge_introduction() -> bool:
	if not introduction_pending or not can_visit_town(): return false
	var candidate = SaveSystem.detached_candidate(self)
	candidate.introduction_pending = false
	return _commit_town_candidate(candidate)


## First Tavern story Proceed must publish its encounter choice only after save.
func commit_first_tavern_encounter() -> bool:
	if is_test_mode or current_encounter_index != 0 or not needs_tavern_map_choice() or phase7.expedition.get("kind", "") != "tutorial": return false
	var candidate = SaveSystem.detached_candidate(self)
	if not candidate._apply_tavern_encounter_entry():
		candidate.free()
		return false
	return _commit_town_candidate(candidate)


func advance_shop_introduction(expected_beat: int) -> bool:
	if not can_visit_town() or shop_intro_beat != expected_beat or expected_beat not in [0, 1]: return false
	var candidate = SaveSystem.detached_candidate(self)
	candidate.shop_intro_beat += 1
	return _commit_town_candidate(candidate)

func advance_alchemist_introduction(expected_beat: int) -> bool:
	if not can_visit_town() or alchemist_intro_beat != expected_beat or expected_beat not in [0, 1, 2]: return false
	var candidate = SaveSystem.detached_candidate(self)
	candidate.alchemist_intro_beat += 1
	return _commit_town_candidate(candidate)

func advance_blacksmith_introduction(expected_beat: int) -> bool:
	if not can_visit_town() or blacksmith_intro_beat != expected_beat or expected_beat not in [0, 1, 2]: return false
	var candidate = SaveSystem.detached_candidate(self)
	candidate.blacksmith_intro_beat += 1
	return _commit_town_candidate(candidate)

func advance_cathedral_introduction(expected_beat: int) -> bool:
	if not can_visit_town() or cathedral_intro_beat != expected_beat or expected_beat not in [0, 1]: return false
	var candidate = SaveSystem.detached_candidate(self)
	candidate.cathedral_intro_beat += 1
	return _commit_town_candidate(candidate)

func advance_dojo_introduction(expected_beat: int) -> bool:
	if not can_enter_dojo_training() or dojo_intro_beat != expected_beat or dojo_intro_beat >= DOJO_INTRO_COMPLETE:
		return false
	var candidate = SaveSystem.detached_candidate(self)
	candidate.dojo_intro_beat += 1
	return _commit_town_candidate(candidate)


## Acknowledge the broker story without reserving, rerolling or departing.
func acknowledge_ghit_introduction() -> bool:
	if not ghit_introduction_pending or not can_visit_town(): return false
	var candidate = SaveSystem.detached_candidate(self)
	candidate.ghit_introduction_pending = false
	return _commit_town_candidate(candidate)


## Route checkpoints advance only after all rewards from the won encounter settle.
func _record_contract_clear() -> void:
	if is_test_mode or phase7.expedition.get("kind", "") != "contract" or current_route_node == null: return
	if not phase7.expedition.cleared_nodes.has(current_route_node.id): phase7.expedition.cleared_nodes.append(current_route_node.id)
	phase7.expedition.withdrawal_covered = false
	phase7.expedition.last_cleared_node = current_route_node.id
	phase7.expedition.entered_encounter = ""
	phase7.result = {}
	phase7.location = "expedition"


## T6 owns paid withdrawal/coverage. Until then no post-entry exit is free.
func contract_abandonment_reason() -> String:
	if is_test_mode or phase7.expedition.get("kind", "") != "contract": return "Only an active contract can be abandoned here."
	if active_contract == null or current_route_node == null: return "The current contract is unavailable."
	if pending_contract_offers.size() <= 1: return "This is the final remaining contract. Complete it or reach the end of this Adventure."
	if run_phase != RunPhase.CONTRACT_ROUTE or has_pending_reward_choice() or not phase7.result.is_empty(): return "Settle the current encounter before leaving its map."
	return ""


func abandon_contract_to_town(expected_revision: int = -1, expedition_id: String = "") -> bool:
	if expected_revision >= 0 and phase7.revision != expected_revision: return false
	if expedition_id != "" and phase7.expedition.get("id", "") != expedition_id: return false
	if contract_abandonment_reason() != "": return false
	var candidate = SaveSystem.detached_candidate(self)
	candidate.applied_fight_potions.clear()
	var offer_id: String = candidate.phase7.expedition.offer_id
	var abandoned: ContractDef = candidate.pending_contract_offer_by_id(offer_id)
	if abandoned == null:
		candidate.free()
		return false
	if candidate.contract_abandonment_cost() > 0:
		candidate._spend_global_life("Map abandonment")
		if candidate.phase7.lives == 0: return _commit_town_candidate(candidate)
	candidate.pending_contract_offers.erase(abandoned)
	candidate.phase7.expedition = {}
	candidate.phase7.result = {}
	candidate.phase7.reserved_offer_id = ""
	candidate.phase7.location = "town"
	candidate.active_contract = null
	candidate.current_route_node = null
	candidate.claimed_route_reward_ids.clear()
	candidate.run_phase = RunPhase.CONTRACT_OFFER
	candidate.run_outcome = RunOutcome.NONE
	candidate.last_fight_won = false
	candidate.set_locked(false)
	return _commit_town_candidate(candidate)


## Global costs publish together with their navigation, never before a save.
func _spend_global_life(cause: String) -> void:
	phase7.lives = maxi(0, phase7.lives - 1)
	if phase7.lives == 0:
		phase7.status = "failed"
		phase7.location = "ended"
		phase7.cause = cause
		run_phase = RunPhase.RUN_ENDED
		run_outcome = RunOutcome.ADVENTURE_RESTART_REQUIRED
		set_locked(false)

func contract_abandonment_cost() -> int:
	if phase7.expedition.is_empty() or phase7.expedition.withdrawal_covered: return 0
	# Old supported saves can lack checkpoint values; the graph pointer and
	# claimed receipts remain authoritative evidence of encounter progress.
	return 1 if current_route_node != active_contract.offer_node or not claimed_route_reward_ids.is_empty() or not phase7.expedition.cleared_nodes.is_empty() or phase7.expedition.last_cleared_node != "" or phase7.expedition.entered_encounter != "" else 0

func can_flee_encounter() -> bool:
	return not is_test_mode and phase7.status == "alive" and not phase7.expedition.is_empty() and not has_pending_reward_choice() and ((run_phase == RunPhase.PLANNING and (is_contract_fight_active() or tavern_map_choice_made)) or can_retry_current_encounter())

func flee_encounter(expected_revision: int = -1, expedition_id: String = "") -> bool:
	if (expected_revision >= 0 and expected_revision != phase7.revision) or (expedition_id != "" and expedition_id != phase7.expedition.get("id", "")) or not can_flee_encounter(): return false
	var candidate = SaveSystem.detached_candidate(self)
	candidate.applied_fight_potions.clear()
	candidate._spend_global_life("Encounter withdrawal")
	if candidate.phase7.lives == 0: return _commit_town_candidate(candidate)
	if candidate.is_contract_fight_active():
		# The current uncleared node is the only commitment reopened. Earlier
		# branches remain closed because navigation starts at its predecessor.
		var predecessor: ContractRouteNode
		var nodes := SaveSystem._collect_route_nodes(candidate.active_contract.offer_node)
		for node in nodes:
			if node.id == candidate.phase7.expedition.last_cleared_node and node.next_nodes.has(candidate.current_route_node): predecessor = node
		if predecessor == null:
			# Legacy checkpoints may be empty. Reward receipts are ordered by
			# actual clear, so a shortcut parent cannot reopen an older branch.
			var receipts: Array = candidate.claimed_route_reward_ids.duplicate()
			receipts.reverse()
			for id in receipts:
				for node in nodes:
					if node.id == id and node.next_nodes.has(candidate.current_route_node):
						predecessor = node
						break
				if predecessor != null: break
		if predecessor == null and candidate.active_contract.offer_node.next_nodes.has(candidate.current_route_node): predecessor = candidate.active_contract.offer_node
		if predecessor == null:
			candidate.free()
			return false
		candidate.phase7.expedition.branches.erase("" if predecessor == candidate.active_contract.offer_node else predecessor.id)
		candidate.current_route_node = predecessor
		candidate.phase7.expedition.last_cleared_node = "" if predecessor == candidate.active_contract.offer_node else predecessor.id
		candidate.run_phase = RunPhase.CONTRACT_ROUTE
	else:
		candidate.tavern_map_choice_made = false
		candidate.run_phase = RunPhase.PLANNING
	candidate.phase7.result = {}
	candidate.phase7.expedition.entered_encounter = ""
	candidate.phase7.expedition.withdrawal_covered = true
	candidate.phase7.location = "expedition"
	candidate.run_outcome = RunOutcome.NONE
	candidate.last_fight_won = false
	candidate.set_locked(false)
	return _commit_town_candidate(candidate)
