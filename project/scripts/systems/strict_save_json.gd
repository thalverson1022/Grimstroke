class_name StrictSaveJson
extends RefCounted
## JSON reader retaining integer tokens and rejecting duplicate keys at every depth.
var source := ""
var offset := 0
var error := ""
var _length := 0
var _number := RegEx.create_from_string("^-?(0|[1-9][0-9]*)(\\.[0-9]+)?([eE][+-]?[0-9]+)?$")

static func read(text: String) -> Dictionary:
	var reader := StrictSaveJson.new()
	reader.source = text
	reader._length = text.length()
	var value: Variant = reader._value(0)
	reader._space()
	if reader.offset != text.length():
		reader.error = "Trailing JSON data."
	return {"data": value, "error": reader.error}

func _space() -> void:
	while offset < _length:
		match source.unicode_at(offset):
			32, 9, 13, 10: offset += 1
			_: return

func _value(depth: int) -> Variant:
	_space()
	if depth > 64 or offset >= _length:
		error = "Incomplete or excessively nested JSON."
		return null
	var c := source[offset]
	if c == '"':
		return _string()
	if c in ["{", "["]:
		offset += 1
		var object := {}
		var array := []
		var close := "}" if c == "{" else "]"
		_space()
		if offset < _length and source[offset] == close:
			offset += 1
			return object if c == "{" else array
		while error == "":
			var key: Variant = null
			if c == "{":
				_space()
				if offset >= _length or source[offset] != '"':
					break
				key = _string()
				if object.has(key):
					error = "Duplicate JSON key: %s" % str(key)
					return null
				_space()
				if offset >= _length or source[offset] != ":":
					break
				offset += 1
			var item: Variant = _value(depth + 1)
			if c == "{":
				object[key] = item
			else:
				array.append(item)
			_space()
			if offset >= _length:
				break
			var delimiter := source[offset]
			offset += 1
			if delimiter == close:
				return object if c == "{" else array
			if delimiter != ",":
				break
		error = error if error != "" else "Malformed JSON container."
		return null
	var start := offset
	while offset < _length:
		var code := source.unicode_at(offset)
		if code in [44, 125, 93, 32, 9, 13, 10]: break
		offset += 1
	var token := source.substr(start, offset - start)
	if token == "true": return true
	if token == "false": return false
	if token == "null": return null
	if _number.search(token) == null:
		error = "Invalid JSON token."
		return null
	if token.is_valid_int():
		# Retain exact integer tokens without round-tripping through a double.
		var digits := token.trim_prefix("-")
		var bound := "9223372036854775808" if token.begins_with("-") else "9223372036854775807"
		if digits.length() > 19 or (digits.length() == 19 and digits > bound):
			error = "Integer outside supported range."
			return null
		var integer := token.to_int()
		if str(integer) != token and token != "-0": error = "Integer outside supported range."
		return integer
	var json := JSON.new()
	if token == "" or json.parse(token) != OK:
		error = "Invalid JSON value."
		return null
	var result: Variant = json.data
	if typeof(result) == TYPE_FLOAT:
		if not is_finite(result):
			error = "Non-finite JSON number."
	return result

func _string() -> Variant:
	var start := offset
	var escaped := false
	offset += 1
	while offset < _length:
		var code := source.unicode_at(offset)
		if code < 32:
			error = "Unescaped control character in JSON string."
			return ""
		offset += 1
		if code == 92:
			escaped = true
			offset += 1
		elif code == 34:
			# Without escapes, the already-checked characters are exactly the
			# decoded string. Escaped values still use Godot's JSON decoder.
			if not escaped: return source.substr(start + 1, offset - start - 2)
			var json := JSON.new()
			if json.parse(source.substr(start, offset - start)) == OK:
				return json.data
			break
	error = "Invalid JSON string."
	return ""
