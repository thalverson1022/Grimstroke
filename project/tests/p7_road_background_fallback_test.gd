extends "res://tests/p7_m6_t2_fixture.gd"

func run() -> void:
	if not isolated_mountain_setup():
		quit(1)
		return
	var screen = load("res://scenes/combat/combat_screen.gd").new()
	for id: String in screen.ROAD_BACKGROUNDS:
		var path: String = "res://assets/backgrounds/road/" + screen.ROAD_BACKGROUNDS[id]
		var texture: Texture2D = screen._road_background_texture(id)
		check(texture is ImageTexture, id + " uses original JPEG without generated import")
		if texture != null:
			check(texture.get_image().get_data() == Image.load_from_file(path).get_data(), id + " retains original image pixels")
			check(screen._road_background_texture(id) == texture, id + " caches the decoded texture")
	screen.free()
	print("Road background fallback: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)
