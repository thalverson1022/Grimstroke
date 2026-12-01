extends RefCounted
## A thread may call only this stateless primitive IO boundary. Arguments and
## results contain Strings/bools/integers/JSON containers, never Nodes, live
## Resources, callbacks, SaveSystem globals or scene-tree state.
static func perform(command: String, data: Dictionary) -> Dictionary:
	match command:
		"read":
			if FileAccess.file_exists(data.path + ".tmp") or FileAccess.file_exists(data.path + ".recovery"):
				return _failure("Uncommitted Adventure candidate preserved; recovery or confirmed replacement is required.")
			var result := {"ok": true}
			for name in ["main", "backup"]:
				var path: String = data.path if name == "main" else data.path + ".bak"
				result[name + "_exists"] = FileAccess.file_exists(path)
				result[name + "_text"] = FileAccess.get_file_as_string(path) if result[name + "_exists"] else ""
				result[name + "_parsed"] = StrictSaveJson.read(result[name + "_text"]) if result[name + "_exists"] else {}
			return result
		"temp":
			var unchanged := _unchanged(data, false)
			if not unchanged.ok: return unchanged
			if FileAccess.file_exists(data.path + ".tmp") or FileAccess.file_exists(data.path + ".recovery"):
				return _failure("Uncommitted Adventure candidate preserved; recovery or confirmed replacement is required.")
			var file := FileAccess.open(data.path + ".tmp", FileAccess.WRITE)
			if file == null: return _failure("Could not create Adventure candidate.")
			file.store_string(data.payload)
			file.flush()
			var error := file.get_error()
			file.close()
			if error != OK: return _failure("Could not flush Adventure candidate; previous generation was preserved.", true)
			var written := FileAccess.get_file_as_string(data.path + ".tmp")
			if written != data.payload: return _failure("Adventure candidate readback did not match its exact payload.", true)
			return {"ok": true, "parsed": StrictSaveJson.read(written), "temp_created": true}
		"commit":
			var unchanged := _unchanged(data, true)
			if not unchanged.ok: return unchanged
			if FileAccess.file_exists(data.path + ".recovery"): return _failure("Adventure recovery must be resolved before saving.")
			if data.main_exists:
				if FileAccess.file_exists(data.path + ".bak") and DirAccess.remove_absolute(data.path + ".bak") != OK:
					return _failure("Could not replace Adventure backup; candidate was preserved.")
				if DirAccess.rename_absolute(data.path, data.path + ".bak") != OK:
					return _failure("Could not retain previous Adventure generation; candidate was preserved.")
			if DirAccess.rename_absolute(data.path + ".tmp", data.path) != OK:
				return _failure("Adventure replacement failed; previous generation and candidate were preserved.")
			return {"ok": true}
	return _failure("Unknown Adventure IO stage.")

static func _unchanged(data: Dictionary, check_temp: bool) -> Dictionary:
	for name in ["main", "backup"]:
		var path: String = data.path if name == "main" else data.path + ".bak"
		if FileAccess.file_exists(path) != data[name + "_exists"]:
			return _failure("Adventure files changed while saving; the existing files were preserved.")
		if data[name + "_exists"] and FileAccess.get_file_as_string(path) != data[name + "_text"]:
			return _failure("Adventure bytes changed while saving; the existing files were preserved.")
	if check_temp and (not FileAccess.file_exists(data.path + ".tmp") or FileAccess.get_file_as_string(data.path + ".tmp") != data.payload):
		return _failure("Adventure candidate changed before commit; all remaining files were preserved.")
	return {"ok": true}

static func _failure(message: String, temp_created: bool = false) -> Dictionary:
	return {"ok": false, "error": message, "temp_created": temp_created}
