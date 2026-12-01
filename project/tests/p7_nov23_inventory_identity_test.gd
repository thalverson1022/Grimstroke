extends "res://tests/p7_m2_t3_town_test.gd"
func run() -> void:
	check(SaveSystem.save_path != SaveSystem.SAVE_PATH, "isolated identity fixture")
	check(SaveSystem.delete_save(), "reset disposable fixture")
	var state = root.get_node("BuildState")
	state.reset()
	var registry := BuildContentRegistry.adventure()
	state.set_class(registry.classes["class.rogue"])
	state.select_tree(registry.trees["tree.bladedancer"])
	var item := load("res://data/gear/bandit_blade.tres").duplicate(true) as GearItem
	check(state.add_inventory_item(item) and SaveSystem.save_run(state), "own a persisted inventory item")
	var item_id: String = item.instance_id
	var panel = load("res://scenes/combat/gear_panel.tscn").instantiate()
	root.add_child(panel)
	await process_frame
	var slot: Button = panel._inventory_button_for_item(item)
	panel._pending_inventory_action_item = item
	check(SaveSystem.load_run_result(state).status == "loaded", "detached reload replaces owned Resource")
	state.build_changed.emit()
	await process_frame
	check(state.inventory[0] != item and state.inventory[0].instance_id == item_id, "same persistent identity has a new Resource")
	check(panel._inventory_button_for_item(state.inventory[0]) == slot, "resource clone retains exact item Control")
	check(panel._slot_inventory_item(slot) == state.inventory[0], "slot resolves current owned Resource")
	panel._on_inventory_action_selected(panel.ACTION_EQUIP_ID)
	await process_frame
	check(state.equipped_weapon != null and state.equipped_weapon.instance_id == item_id, "context action opened before clone equips current item")
	var remaining: int = state.inventory.size()
	panel._pending_inventory_action_item = item
	panel._on_inventory_action_selected(panel.ACTION_DESTROY_ID)
	check(not panel._destroy_dialog.visible and state.inventory.size() == remaining and state.equipped_weapon.instance_id == item_id, "removed inventory target cannot act on replacement or equipped item")
	panel._pending_inventory_action_item = item
	panel._on_inventory_action_selected(panel.ACTION_EQUIP_ID)
	check(state.inventory.size() == remaining and state.equipped_weapon.instance_id == item_id, "stale duplicate action is inert")
	panel.queue_free()
	await process_frame
	print("November23 inventory identity: ","FAIL" if failed else "PASS"," (",checks," checks)")
	quit(1 if failed else 0)
