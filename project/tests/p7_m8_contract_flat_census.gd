extends "res://tests/p7_m8_reference_boar_probe.gd"
## Record live generated defenses and their exact encounter payloads.

const LEVELS := [10, 15, 16, 17, 18, 25, 26, 27, 28, 29, 30]
const ROUTE_SEEDS := [72031, 72046, 72061, 72092, 72107, 72122, 72139, 72157, 72161, 72167, 72173, 72211]
const DIFFICULTIES := ["easy", "medium", "hard"]


func _run() -> void:
	var output := SaveSystem.save_path.get_base_dir()
	var appdata := OS.get_environment("APPDATA").replace("\\", "/").simplify_path()
	var userdata := OS.get_user_data_dir().replace("\\", "/").simplify_path()
	if not _require(SaveSystem.save_path != SaveSystem.SAVE_PATH and Phase7AdventureBoundary.paths_valid()
			and output.begins_with("res://reports/") and userdata.to_lower() == (appdata + "/Grimstroke").to_lower(),
			"Use the isolated Phase 7 runner"): return
	var rows: Array[Dictionary] = []
	for level: int in LEVELS:
		for route: String in DIFFICULTIES:
			for route_seed: int in ROUTE_SEEDS:
				var contract := ContractRouteGenerator.generate(route_seed, {"completed_contract_count": level - 1,
					"route_difficulty": route, "earned_talent_points": mini(45, 6 + (level - 1) * 3)})
				if not _require(contract != null and contract.offer_node != null, "Generate a live contract"): return
				var frontier: Array[ContractRouteNode] = [contract.offer_node]
				var seen := {}
				while not frontier.is_empty():
					var node: ContractRouteNode = frontier.pop_front()
					if seen.has(node.id): continue
					seen[node.id] = true
					frontier.append_array(node.next_nodes)
					if node.node_type not in [ContractRouteNode.NodeType.ELITE, ContractRouteNode.NodeType.BOSS]: continue
					var draft := GeneratedMonsterDraft.from_dictionary(node.generated_encounter_payload)
					if not _require(draft != null and draft.duration_ms > 0, "Read native generated fight"): return
					var monster := draft.to_monster()
					var role := "boss" if node.node_type == ContractRouteNode.NodeType.BOSS else "elite"
					rows.append({"level": level, "route": route, "seed": route_seed, "role": role, "node": node.id,
						"depth": node.depth, "biome": node.biome, "name": monster.display_name,
						"hp": monster.hp, "window_ms": draft.duration_ms, "armor": monster.armor, "block": monster.block,
						"absorb": monster.absorb, "payload": node.generated_encounter_payload})
		print("Sampled C", level)
	var report := FileAccess.open(output.path_join("contract_flat_census.json"), FileAccess.WRITE)
	if not _require(report != null and not rows.is_empty(), "Write sampled encounters"): return
	report.store_string(JSON.stringify({"levels": LEVELS, "seeds": ROUTE_SEEDS, "routes": DIFFICULTIES,
		"generated_offers": LEVELS.size() * ROUTE_SEEDS.size() * DIFFICULTIES.size(), "encounters": rows}) + "\n")
	report.close()
	print("PASS: sampled live Block and Absorb with original encounter payloads")
	quit()
