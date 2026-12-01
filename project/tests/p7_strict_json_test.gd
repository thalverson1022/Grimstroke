extends "res://tests/p7_m2_t2_integrity_test.gd"
## Exact numeric tokens, duplicates, escaping and grammar remain persistence gates.
func run() -> void:
	for token in ["0", "-0", "9007199254740993", "9223372036854775807", "-9223372036854775808"]:
		var result := StrictSaveJson.read(token)
		check(result.error == "" and typeof(result.data) == TYPE_INT and result.data == token.to_int(), "exact integer " + token)
	for token in ["1.0", "1e2", "-0.0", "1.7976931348623157e308"]:
		var result := StrictSaveJson.read(token)
		check(result.error == "" and typeof(result.data) == TYPE_FLOAT and is_finite(result.data), "floating token " + token)
	for token in ["9223372036854775808", "-9223372036854775809", "999999999999999999999999999999", "1e999", "NaN", "Infinity", "+1", "01", "-01", ".5", "1.", "1e", "true false", "[1,]", "{\"a\":1,}", '"bad\\q"', '"unclosed']:
		check(StrictSaveJson.read(token).error != "", "reject malformed or overflowing token " + token)
	for token in ['{"a":1,"a":2}', '{"nested":{"a":1,"\\u0061":2}}', '{"items":[{"x":0,"x":1}]}']:
		check(StrictSaveJson.read(token).error != "", "reject duplicate decoded keys " + token)
	var escapes := StrictSaveJson.read('{"text":"quote: \\" slash: \\\\ snow: \\u2603","enabled":true,"disabled":false,"missing":null}')
	check(escapes.error == "" and escapes.data.text == 'quote: " slash: \\ snow: ☃' and escapes.data.enabled == true and escapes.data.disabled == false and escapes.data.missing == null, "escaped strings and literal types")
	var unicode_text := StrictSaveJson.read('{"☃":"é — 😀","empty":""}')
	check(unicode_text.error == "" and unicode_text.data["☃"] == "é — 😀" and unicode_text.data.empty == "", "unescaped Unicode and empty strings")
	check(StrictSaveJson.read('"raw' + String.chr(10) + 'line"').error != "", "unescaped control remains invalid")
	check(StrictSaveJson.read(" \t\r\n [ 1 , 2 ] \n").data == [1, 2], "JSON whitespace accepted")
	check(StrictSaveJson.read(String.chr(160) + "1").error != "", "non-JSON whitespace rejected")
	for token in ['"plain text"', '"é — 😀"', '"\\u00e9"', '"\\uD83D\\uDE00"', '"escaped \\" quote"', '"slash \\\\"', '"\\b\\f\\n\\r\\t"']:
		var native := JSON.new()
		var native_error := native.parse(token)
		var strict := StrictSaveJson.read(token)
		check(native_error == OK and strict.error == "" and strict.data == native.data, "string matches native decoding " + token)
	check(StrictSaveJson.read("[".repeat(66) + "0" + "]".repeat(66)).error != "", "depth limit unchanged")
	print("Phase7 strict JSON: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)
