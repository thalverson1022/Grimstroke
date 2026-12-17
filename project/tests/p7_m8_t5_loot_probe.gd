extends "res://tests/p7_m8_acquisition_probe.gd"
## Matched native stock and contract choices for the isolated T5 review.

const LOOT_DEPTHS := [1, 8, 10, 18, 30]
const LOOT_MAGIC_FIND := [0.0, 1.0, 2.0]
const SHOP_AND_ELITE_SETS := 256
const OTHER_SETS := 96
const KNIVES = preload("res://data/contract_routes/gilded_serpent/knives.tres")


func run() -> void:
	var actual := OS.get_user_data_dir().replace("\\", "/").simplify_path()
	var appdata := OS.get_environment("APPDATA").replace("\\", "/").simplify_path()
	var project_dir := ProjectSettings.globalize_path("res://").replace("\\", "/").simplify_path().trim_suffix("/")
	var output_dir := ProjectSettings.globalize_path(SaveSystem.save_path).replace("\\", "/").simplify_path().get_base_dir()
	check(actual.to_lower() == (appdata + "/Grimstroke").to_lower()
		and SaveSystem.save_path != SaveSystem.SAVE_PATH and Phase7AdventureBoundary.paths_valid()
		and output_dir.begins_with(project_dir + "/reports/"), "disposable loot workspace")
	if failed:
		state.free()
		quit(1)
		return
	SaveSystem.session_only = true
	state.phase7.tutorial_completed = true
	var depths := []
	for depth: int in LOOT_DEPTHS:
		state.completed_contract_count = depth - 1
		var roles := route_nodes(depth)
		var cells := []
		for magic_find: float in LOOT_MAGIC_FIND:
			state.inputs.magic_find = magic_find
			var sources := {"shop": full_items([], SHOP_AND_ELITE_SETS)}
			for role: String in ROLES:
				sources[role] = full_items(roles[role], SHOP_AND_ELITE_SETS if role == "elite" else OTHER_SETS)
			cells.append({"magic_find": magic_find, "sources": sources})
		var weights := {}
		for tier: int in state._shop_rarity_weights_for_depth(depth):
			weights[tier_name(tier)] = state._shop_rarity_weights_for_depth(depth)[tier]
		depths.append({"depth": depth, "shop_weights": weights, "roles": describe_roles(roles), "cells": cells})
		print("M8_T5_LOOT_DEPTH=", depth)
	var potions := []
	for magic_find: float in LOOT_MAGIC_FIND:
		potions.append(potion_cell(magic_find, 3 * SHOP_AND_ELITE_SETS))
	state.completed_contract_count = 9
	state.inputs.magic_find = 0.0
	var knives_contract := ContractDef.new()
	knives_contract.offer_node = KNIVES
	var knives := full_items([{"contract": knives_contract, "node": KNIVES}], SHOP_AND_ELITE_SETS)
	var report := {"depths": depths, "potions": potions, "knives_c10_mf0": knives, "checks": checks}
	state.free()
	var file := FileAccess.open(output_dir.path_join("t5_loot.json"), FileAccess.WRITE)
	if file == null:
		quit(1)
		return
	file.store_string(JSON.stringify(report, "\t") + "\n")
	file.close()
	if not failed:
		print("PASS: matched full-item stock and reward rolls")
	quit(1 if failed else 0)


func tally_quality(quality: Dictionary, item: GearItem) -> void:
	# Committing an offer normally installs the original-roll metadata.
	super.tally_quality(quality, Phase7AdventureState._identify(item, state.phase7))
