extends "res://tests/p7_m2_t3b_ui_test.gd"
const POTION_CARD = preload("res://scripts/ui/potion_card.gd")
func run() -> void:
	check(SaveSystem.save_path != SaveSystem.SAVE_PATH, "isolated potion presentation profile")
	var canvas := Panel.new()
	canvas.theme = load("res://assets/ui_theme.tres")
	root.add_child(canvas)
	canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var grid := GridContainer.new()
	grid.columns = 7
	grid.position = Vector2(20, 24)
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 16)
	canvas.add_child(grid)
	for id in POTION_CARD.ENTRIES:
		var texture = POTION_CARD.icon_texture(id)
		check(texture != null and texture.resource_path == POTION_CARD.icon_path(id), "uses the exportable potion texture: " + id)
		check(texture != null and texture.get_image().get_pixel(0, 0).a == 0, "transparent supplied icon: " + id)
		for rarity in POTION_CARD.ENTRIES[id].rarities:
			var cell := VBoxContainer.new()
			cell.custom_minimum_size.x = 208
			grid.add_child(cell)
			var card = POTION_CARD.make_card(id, rarity)
			card.disabled = true
			card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			cell.add_child(card)
			check(card.get_theme_stylebox("disabled").bg_color == POTION_CARD.RARITY_COLORS[rarity], "solid rarity background: " + id + " " + rarity)
			var label := Label.new()
			label.text = POTION_CARD.ENTRIES[id].name + "\n" + rarity
			label.add_theme_font_size_override("font_size", 18)
			label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			cell.add_child(label)
	check(POTION_CARD.make_card("unknown", "Basic") == null, "unknown potion rejected")
	check(POTION_CARD.make_card("poison_potion", "Legendary") == null, "unsupported rarity rejected")
	for dimensions in [Vector2i(1280, 720), Vector2i(960, 540)]:
		await size_to(dimensions)
		await shot("potion_catalog_" + str(dimensions.x))
	canvas.queue_free()
	await process_frame
	print("Potion presentation: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)
