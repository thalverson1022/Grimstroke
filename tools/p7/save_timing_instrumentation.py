"""Optional profiling wrappers for a disposable P7 project, never working source."""
import hashlib


def instrument_save_system(project):
    path = project / "scripts/systems/save_system.gd"
    source = path.read_text(encoding="utf-8")
    before = hashlib.sha256(path.read_bytes()).hexdigest()
    wrappers = [
        ("commit_candidate", "state, candidate, expected_revision: int, action_id: String", "state, candidate, expected_revision, action_id", "bool"),
        ("_save_run", "state", "state", "bool"),
        ("_load_run_result", "state", "state", "Dictionary"),
        ("_strict_read", "text: String", "text", "Dictionary"),
        ("_data_error", "data: Dictionary", "data", "String"),
        ("_validated_data", "data: Dictionary", "data", "Dictionary"),
        ("_full_data_error", "data: Dictionary", "data", "String"),
        ("_deserialize", "data: Dictionary, state, validated_offer_data: Dictionary = {}", "data, state, validated_offer_data", "bool"),
        ("_pending_contract_offers_from_data", "list, notices: PackedStringArray", "list, notices", "Dictionary"),
        ("_serialize", "state", "state", "Dictionary"),
        ("_write_generation", "data: Dictionary", "data", "bool"),
    ]
    for name, arguments, invocation, result_type in wrappers:
        signature = f"static func {name}({arguments}) -> {result_type}:"
        assert source.count(signature) == 1, signature
        extra = ""
        if name == "_strict_read":
            extra = '\tvar hit := _registry_scope_depth > 0 and _operation_json.has(text)\n'
        wrapper = f'''{signature}
\tvar started := Time.get_ticks_usec()
{extra}\tprint("SAVE_PROFILE_BEGIN {name}")
\tvar result: {result_type} = _profile{name}({invocation})
\tprint("SAVE_PROFILE ", JSON.stringify({{"stage": "{name}", "ms": (Time.get_ticks_usec() - started) / 1000.0{', "hit": hit, "chars": text.length()' if name == '_strict_read' else ''}}}))
\treturn result

static func _profile{name}({arguments}) -> {result_type}:'''
        source = source.replace(signature, wrapper)
    signature = "static func detached_candidate(state):"
    assert source.count(signature) == 1
    source = source.replace(signature, """static func detached_candidate(state):
	var started := Time.get_ticks_usec()
	var result = _profile_detached_candidate(state)
	print("SAVE_PROFILE ", JSON.stringify({"stage":"detached_candidate","ms":(Time.get_ticks_usec()-started)/1000.0}))
	return result

static func _profile_detached_candidate(state):""")
    signature = "static func copy_state(candidate, state) -> void:"
    assert source.count(signature) == 1
    source = source.replace(signature, """static func copy_state(candidate, state) -> void:
	var started := Time.get_ticks_usec()
	_profile_copy_state(candidate,state)
	print("SAVE_PROFILE ", JSON.stringify({"stage":"copy_state","ms":(Time.get_ticks_usec()-started)/1000.0}))

static func _profile_copy_state(candidate, state) -> void:""")
    for label, statement in [
        ("store_flush", "\tfile.store_string(payload)\n\tfile.flush()"),
        ("readback", '\tvar written := FileAccess.get_file_as_string(save_path + ".tmp")'),
    ]:
        assert source.count(statement) == 1, label
        source = source.replace(statement,
            f'\tvar profile_{label} := Time.get_ticks_usec()\n' + statement +
            f'\n\tprint("SAVE_PROFILE ", JSON.stringify({{"stage": "{label}", "ms": (Time.get_ticks_usec() - profile_{label}) / 1000.0}}))')
    path.write_text(source, encoding="utf-8")
    return {"original_sha256": before,
            "instrumented_sha256": hashlib.sha256(source.encode()).hexdigest(),
            "functions": [row[0] for row in wrappers] + ["detached_candidate", "copy_state"]}
