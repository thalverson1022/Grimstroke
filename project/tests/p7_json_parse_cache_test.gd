extends "res://tests/p7_m2_t2_integrity_test.gd"
## Pure parse reuse never caches path contents, content gates or live Resources.
func run() -> void:
	check(SaveSystem.save_path != SaveSystem.SAVE_PATH, "parse-cache namespace isolated")
	SaveSystem._clear_parsed_json()
	var first := '{"nested":{"value":1}}'
	var changed := '{"nested":{"value":2}}'
	SaveSystem._registry_scope_depth += 1
	var parsed := SaveSystem._strict_read(first)
	parsed.data.nested.value = 99
	SaveSystem._end_registry_scope()
	check(SaveSystem._parsed_json.has(first) and SaveSystem._operation_json.is_empty(), "pure parse survives operation while operation cache is released")
	check(SaveSystem._strict_read(first).data.nested.value == 1, "returned nested mutation cannot poison later operations")
	check(first.length() == changed.length() and SaveSystem._strict_read(changed).data.nested.value == 2, "same-length changed text parses independently")
	put(SaveSystem.save_path, first)
	check(SaveSystem._strict_read(FileAccess.get_file_as_string(SaveSystem.save_path)).data.nested.value == 1, "read original file bytes")
	put(SaveSystem.save_path, changed)
	check(SaveSystem._strict_read(FileAccess.get_file_as_string(SaveSystem.save_path)).data.nested.value == 2, "reread changed file bytes instead of caching by path")
	for value in 5: SaveSystem._strict_read('{"value":%d}' % value)
	check(SaveSystem._parsed_json.size() == SaveSystem.PARSED_JSON_MAX_ENTRIES and not SaveSystem._parsed_json.has(first), "entry bound evicts least recently used text")
	SaveSystem._clear_parsed_json()
	for value in 3: SaveSystem._strict_read('"' + str(value) + "a".repeat(750000) + '"')
	check(SaveSystem._parsed_json_chars <= SaveSystem.PARSED_JSON_MAX_CHARS and SaveSystem._parsed_json.size() == 2, "total character bound evicts old entries")
	var before: int = SaveSystem._parsed_json.size()
	check(SaveSystem._strict_read('"' + "a".repeat(SaveSystem.PARSED_JSON_MAX_ENTRY_CHARS + 1) + '"').error == "" and SaveSystem._parsed_json.size() == before, "oversize JSON remains readable without entering cache")
	check(SaveSystem._strict_read('{"value":1,"value":2}').error != "" and not SaveSystem._parsed_json.has('{"value":1,"value":2}'), "malformed text is rejected and not retained across operations")
	# Remove the intentionally non-envelope fixture before the normal delete API.
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveSystem.save_path))
	check(SaveSystem.delete_save() and SaveSystem._parsed_json.is_empty() and SaveSystem._parsed_json_chars == 0, "confirmed deletion releases cached JSON")
	print("Phase7 JSON parse cache: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)
