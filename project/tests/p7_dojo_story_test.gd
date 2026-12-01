extends "res://tests/p7_explicit_suspend_test.gd"

const ARRIVAL := "You enter a humble abode filled with battle worn weapons and blood stained armor. The soft bamboo mat bounces beneath your feet."
const STATUE := "Before you sits an ancient man. He sits so still you are not 100% sure he is not a statue."
const GREETING := "Greetings, I am Master Senzo Tanaka. I have made quite the living training feckless adventurers who seek the mountains riches. What brings you into my humble abode?"
const RETURN := "Welcome back. How may I assist you?"

func enter_dojo(game) -> Control:
	var town = game._current_screen
	var destination_button: Button = town.find_child("WeaponMasterDestination",true,false)
	check(destination_button.text == "The Dojo", "town destination retains the Dojo name")
	await click(destination_button)
	check(town.destination == "Weapon Master" and town._dojo_story.visible, "Dojo has a visible story")
	return town


func check_beat(town, expected: String, proceed: bool) -> void:
	check(town._title.text.is_empty(), "Dojo story screen has no location heading")
	check(town._dojo_story._story_label.text == expected and not town._dojo_story_transitioning, "expected story beat and completed fade")
	check(town._dojo_story._proceed_button.visible == proceed, "Proceed only on the first two beats")
	var train: Button = town.find_child("DojoTraining",true,false)
	var respec: Button = town.find_child("DojoRespec",true,false)
	check((train != null and train.is_visible_in_tree()) == not proceed and (respec != null and respec.is_visible_in_tree()) == not proceed, "service buttons appear with the greeting")
	if proceed:
		fits(town._dojo_story._proceed_button, "Proceed")
	else:
		fits(train, "Train")
		fits(respec, "Respec")


func return_from_training(game, town) -> Control:
	await click(town.find_child("DojoTraining", true, false))
	await screen_settled(game)
	var training = game._current_screen
	check(training.name == "DojoTraining", "Train opens Dojo training")
	for frame in range(240):
		if not training._entering: break
		await process_frame
	await click(training._leave_button)
	await screen_settled(game)
	check(game._current_screen.destination == "Weapon Master", "leaving training returns to the Dojo")
	return game._current_screen


func run() -> void:
	check(SaveSystem.save_path != SaveSystem.SAVE_PATH, "isolated story profile")
	var game = load("res://scenes/game_root.tscn").instantiate()
	root.add_child(game)
	await screen_settled(game)
	var state = root.get_node("BuildState")
	await fresh_town(game)
	await size_to(Vector2i(1280,720))
	var town = await enter_dojo(game)
	check_beat(town,ARRIVAL,true)
	await shot("dojo_arrival_1280")
	await click(town._dojo_story._proceed_button)
	check_beat(town,STATUE,true)
	check(state.dojo_intro_beat == 1 and no_generations(), "first Proceed stores beat in memory")
	check(not state.advance_dojo_introduction(0), "stale Proceed cannot jump to greeting")
	await click(town._back)
	town = await enter_dojo(game)
	check_beat(town,STATUE,true)
	game.activate_navigation("save",game._settings_menu_layer._navigation_buttons["save"])
	await screen_settled(game)
	check(SaveSystem.has_save() and game._current_screen.get_script().resource_path.ends_with("title.gd"), "Save & Quit from second Dojo beat")
	state.dojo_intro_beat = 0
	game._on_continue_pressed()
	await screen_settled(game)
	check(state.dojo_intro_beat == 1 and no_generations(), "Resume restores the second beat and consumes suspension")
	await size_to(Vector2i(960,540))
	town = await enter_dojo(game)
	check_beat(town,STATUE,true)
	await shot("dojo_statue_960")
	await click(town._dojo_story._proceed_button)
	check_beat(town,GREETING,false)
	check(state.dojo_intro_beat == 2 and no_generations(), "second Proceed settles introduction in memory")
	await shot("dojo_senzo_960")
	await size_to(Vector2i(1280,720))
	await shot("dojo_senzo_1280")
	town = await return_from_training(game, town)
	check_beat(town,GREETING,false)
	await shot("dojo_after_training_1280")
	await click(town._back)
	town = await enter_dojo(game)
	check_beat(town,RETURN,false)
	await shot("dojo_return_1280")
	town = await return_from_training(game, town)
	check_beat(town,RETURN,false)
	check(SaveSystem.suspend_run(state), "suspend completed introduction")
	state.dojo_intro_beat = 0
	check(SaveSystem.resume_run_result(state).status == "loaded" and state.dojo_intro_beat == 2 and no_generations(), "completed introduction survives suspension")
	await fresh_town(game)
	town = await enter_dojo(game)
	check_beat(town,ARRIVAL,true)
	print("Dojo story: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)
