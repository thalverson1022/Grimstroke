extends "res://tests/p7_m4_t5_potions_test.gd"
## Reuse the potion resolver regression without the old zero-Magic-Find shop fixture.
func run() -> void:
	check(SaveSystem.save_path != SaveSystem.SAVE_PATH and Phase7AdventureBoundary.paths_valid(), "isolated potion regression")
	effects_check()
	print("M6 T6 potion regression: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)
