extends Node
## Compatibility adapter for town build edits. All work stays in memory;
## Save & Quit owns the separate persistent snapshot and teardown does no work.
signal changed
var state
var _discard := false
var _error := ""

func _ready() -> void:
	SaveSystem.register_town_save_queue(self)

func status() -> Dictionary:
	return {"pending": false, "dirty": _error != "", "error": _error}

func request() -> void:
	if _discard or not is_instance_valid(state): return
	_error = "" if SaveSystem.save_run(state) else SaveSystem.last_error
	changed.emit()

func retry() -> void:
	request()

func step(_wait: bool = false) -> void:
	pass

func drain(force: bool = false) -> bool:
	if force: request()
	return _error == ""

func flush_sync() -> bool:
	return _error == ""

func discard_and_wait() -> void:
	_discard = true

func resume_after_discard() -> void:
	_discard = false
	changed.emit()
