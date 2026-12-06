extends "res://tests/p7_tavern_story_test.gd"


func run() -> void:
	var game = load("res://scenes/game_root.tscn").instantiate()
	root.add_child(game)
	await screen_settled(game)
	var audio = root.get_node("AudioManager")
	check(audio._theme_player.playing, "Title still plays its theme")
	for dimensions in [Vector2i(1280, 720), Vector2i(960, 540)]:
		await size_to(dimensions)
		var town = await fresh_town(game)
		var lightning: TitleLightningFlashOverlay = town._town_lightning
		var thunder: AudioStreamPlayer = town._town_thunder
		check(lightning.visible and lightning.mouse_filter == Control.MOUSE_FILTER_IGNORE,
			"Town lightning sits behind interactive controls")
		check(thunder.stream != null and thunder.bus == &"Effects" and thunder.volume_db < 0.0,
			"Town thunder is a quiet Sound Effects cue")
		check(lightning.minimum_burst_interval >= thunder.stream.get_length(), "Thunder has time to finish")
		lightning.hide()
		await shot("town_rain_%d" % dimensions.x)
		lightning.show()
		var flash_deadline := create_timer(20.0)
		while lightning._flash_strength < 0.7 and flash_deadline.time_left > 0.0: await process_frame
		check(lightning._flash_strength >= 0.7 and thunder.playing, "A natural burst lights the sky and plays thunder")
		await shot("town_lightning_%d" % dimensions.x)
		await create_timer(audio.DEFAULT_FADE_SECONDS).timeout
		check(audio._pending_audio_scene == audio.AUDIO_SCENE_TOWN and audio._rain_player.playing
			and not audio._theme_player.playing and not audio._tavern_theme_player.playing,
			"The town rain bed plays without music")
		await click(town.find_child("RoadDestination", true, false))
		check(lightning.is_visible_in_tree() and audio._rain_player.playing, "Road keeps the town storm during the zoom")
		flash_deadline = create_timer(20.0)
		while lightning._flash_strength < 0.7 and flash_deadline.time_left > 0.0: await process_frame
		check(lightning._flash_strength >= 0.7 and thunder.playing, "A natural burst lights the zoomed Road and plays thunder")
		await shot("road_lightning_%d" % dimensions.x)
		await click(town._road_preview.town_button)
		await click(town.find_child("TavernDestination", true, false))
		check(not lightning.visible and not thunder.playing, "Leaving Ponesville hides the flash and stops thunder")
		await click(town._back)
		check(lightning.visible, "Returning to Ponesville restores lightning")
		if dimensions.x == 1280:
			await _check_location_audio(town, audio)
			_check_gold_sounds(town, root.get_node("BuildState"), audio)
	game.queue_free()
	await process_frame
	print("Town weather: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)


func _check_location_audio(town, audio) -> void:
	town.show_destination("Shop")
	var bell: AudioStreamPlayer = town._location_audio_players["ShopBell"]
	check(bell.playing and bell.bus == &"Effects", "Entering Shop rings the bell")
	town.show_destination("Alchemist")
	check(not bell.playing and town._location_ambience.is_empty(), "Alchemist waits for the rain fade and stops the bell")
	await create_timer(town.LOCATION_AUDIO_FADE + 0.15).timeout
	var music: AudioStreamPlayer = town._location_audio_players["AlchemistMusic"]
	var bubbles: AudioStreamPlayer = town._location_audio_players["PotionBubbles"]
	check(not audio._rain_player.playing and music.playing and music.bus == &"Music" and music.stream.loop,
		"Alchemist music loops after the rain fades out")
	check(bubbles.playing and bubbles.bus == &"Effects" and bubbles.stream.loop,
		"Alchemist bubbles loop on Sound Effects")
	town.show_destination("Cathedral")
	await create_timer(town.LOCATION_AUDIO_FADE + 0.15).timeout
	var church: AudioStreamPlayer = town._location_audio_players["CathedralMusic"]
	check(church.playing and church.bus == &"Music" and not music.playing and not bubbles.playing,
		"Cathedral music replaces both Alchemist loops")
	town.show_destination("Blacksmith")
	await create_timer(town.LOCATION_AUDIO_FADE + 0.15).timeout
	check(not church.playing and not audio._rain_player.playing and town._forge_anvil_cadence != null,
		"Forge keeps its anvil cadence in place of music and rain")
	town.show_destination("Road")
	check(town._forge_anvil_cadence == null and audio._rain_player.playing, "Road replaces Forge sounds with the town rain")
	town.show_destination("")
	check(audio._rain_player.playing, "Leaving a location brings back the rain")


func _check_gold_sounds(town, state, audio) -> void:
	var before: int = audio.shop_change_sfx_play_count
	var offer_id: String = state.shop_offers[0].instance_id
	state.gold = 0
	check(not state.town_shop_transaction("buy", offer_id) and audio.shop_change_sfx_play_count == before,
		"Rejected purchases stay silent")
	state.gold = 10000
	check(state.town_shop_transaction("buy", offer_id), "Buy gear")
	check(audio.shop_change_sfx_play_count == before + 1, "Gear purchase plays once")
	check(state.town_shop_transaction("reroll"), "Reroll gear stock")
	check(audio.shop_change_sfx_play_count == before + 2, "Gear reroll plays once")
	var potion: Dictionary = state.town_potion_offers[0]
	check(state.town_potion_transaction("buy", potion.offer_id, state.phase7.revision), "Buy a potion")
	check(audio.shop_change_sfx_play_count == before + 3, "Potion purchase plays once")
	check(state.town_potion_transaction("reroll", "", state.phase7.revision), "Reroll potion stock")
	check(audio.shop_change_sfx_play_count == before + 4, "Potion reroll plays once")
	var relic: Dictionary = state.town_upgrade_offers.filter(func(offer): return state.relic_purchase_error(offer).is_empty())[0]
	check(state.town_relic_transaction(relic.offer_id, state.phase7.revision), "Buy a relic")
	check(audio.shop_change_sfx_play_count == before + 5, "Relic purchase plays once")
	town.show_destination("Blacksmith")
	var gear: GearItem = state.blacksmith_owned_item(offer_id)
	var token: String = gear.affixes[0].slot_token
	var quote: Dictionary = state.blacksmith_quote("reroll", offer_id, token)
	check(quote.ok and town._commit_blacksmith("reroll", offer_id, token, quote.fee,
		state.phase7.revision, state.next_adventure_action_id()), "Pay to Temper an item")
	check(audio.shop_change_sfx_play_count == before + 6, "Temper plays the purchase cue once")
	var gold_before: int = state.gold
	quote = state.blacksmith_quote("forge", offer_id, token)
	check(quote.ok and town._commit_blacksmith("forge", offer_id, token, quote.fee,
		state.phase7.revision, state.next_adventure_action_id()) and state.gold == gold_before - quote.fee, "Pay to Imbue an item")
	check(town._forge_imbue_player.playing and town._forge_imbue_player.bus == &"Effects"
		and audio.shop_change_sfx_play_count == before + 6, "Imbue plays the hammer cue alone")
	state.cathedral_intro_beat = 2
	town.show_destination("Cathedral")
	gold_before = state.gold
	quote = state.cathedral_quote(offer_id, 0)
	check(quote.ok and town._commit_cathedral(offer_id, 0, quote.fee,
		state.phase7.revision, state.next_adventure_action_id()) and state.gold == gold_before - quote.fee, "Pay the Cathedral tithe")
	check(town._location_audio_players.has("RitualBurn") and town._location_audio_players["RitualBurn"].playing
		and audio.shop_change_sfx_play_count == before + 6, "The ritual plays the burn cue alone")
