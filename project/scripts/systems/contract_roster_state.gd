extends RefCounted
## Roster-cycle persistence and M5's limited known offer history.
const SOURCE = preload("res://scripts/systems/contract_offer_source.gd")
const RNG = preload("res://scripts/systems/run_rng.gd")
const VERSION := 1

static func from_m5(seed: int, defeated: Array, offers: Array) -> Dictionary:
	var ids := _catalog_ids()
	var previous_board: Array = []
	for offer in offers:
		var id := SOURCE.boss_id_for_contract(offer)
		if id in ids and id not in previous_board: previous_board.append(id)
	var last_completed := ""
	for id in defeated:
		if id in ids: last_completed = id
	var order: Array = []
	for id in ids:
		if id not in defeated and id not in previous_board: order.append(id)
	_shuffle(order, seed, 1)
	return {"version": VERSION, "cycle": 1, "order": order, "cursor": 0,
		"previous_board": previous_board, "last_completed_boss": last_completed}

## Draw without mutating the live checkpoint. The caller publishes it only
## after all three generated routes are ready.
static func next_board(previous: Dictionary, seed: int) -> Dictionary:
	var cycle := previous.duplicate(true)
	var board: Array = []
	var excluded: Array = cycle.previous_board + [cycle.last_completed_boss]
	while board.size() < 3:
		if cycle.cursor == cycle.order.size():
			cycle.cycle += 1
			cycle.order = _catalog_ids()
			cycle.cursor = 0
			_shuffle(cycle.order, seed, cycle.cycle)
			# Defer boundary identities without consuming or removing them.
			var blocked := excluded + board
			var safe: Array = []
			var deferred: Array = []
			for id: String in cycle.order:
				if id in blocked: deferred.append(id)
				else: safe.append(id)
			cycle.order = safe + deferred
		board.append(cycle.order[cycle.cursor])
		cycle.cursor += 1
	cycle.previous_board = board
	return cycle


static func _shuffle(order: Array, seed: int, cycle: int) -> void:
	var rng := RNG.rng_for_context(seed, "contract.roster_cycle", [cycle])
	for index in range(order.size() - 1, 0, -1):
		var other := rng.randi_range(0, index)
		var current: String = order[index]
		order[index] = order[other]
		order[other] = current


static func error(record: Dictionary) -> String:
	# Fresh M6 sessions materialize their first deck with the T8 offer producer.
	if record.is_empty(): return ""
	if record.size() != 6 or typeof(record.get("version")) != TYPE_INT or record.version != VERSION:
		return "Unknown contract roster cycle."
	if typeof(record.get("cycle")) != TYPE_INT or record.cycle < 1 or record.cycle > 2147483647:
		return "Invalid contract roster cycle number."
	if typeof(record.get("order")) != TYPE_ARRAY or typeof(record.get("previous_board")) != TYPE_ARRAY or record.previous_board.size() > 3:
		return "Invalid contract roster cycle order or board."
	if typeof(record.get("cursor")) != TYPE_INT or record.cursor < 0 or record.cursor > record.order.size():
		return "Invalid contract roster cycle cursor."
	var ids := _catalog_ids()
	if typeof(record.get("last_completed_boss")) != TYPE_STRING or (record.last_completed_boss != "" and record.last_completed_boss not in ids):
		return "Invalid last completed contract boss."
	for entries in [record.order, record.previous_board]:
		var seen := {}
		for id in entries:
			if not id is String or id not in ids or seen.has(id): return "Invalid or duplicate contract roster identity."
			seen[id] = true
	return ""

static func _catalog_ids() -> Array:
	var ids: Array = []
	for entry in SOURCE.generated_boss_catalog(): ids.append(entry.id)
	return ids
