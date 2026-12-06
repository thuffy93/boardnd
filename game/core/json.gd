class_name Json
extends RefCounted
## JSON helpers. Godot parses every JSON number as a float; game data is
## integers, so whole floats are turned back into ints on load. That keeps
## loaded content, network messages and test fixtures exactly comparable.


static func load_file(path: String) -> Variant:
	var text := FileAccess.get_file_as_string(path)
	assert(text != "", "could not read %s" % path)
	return intify(JSON.parse_string(text))


static func intify(v: Variant) -> Variant:
	match typeof(v):
		TYPE_FLOAT:
			if is_finite(v) and v == floor(v) and absf(v) < 9.0e15:
				return int(v)
			return v
		TYPE_ARRAY:
			var out: Array = []
			for x in v:
				out.append(intify(x))
			return out
		TYPE_DICTIONARY:
			var out := {}
			for k in v:
				out[k] = intify(v[k])
			return out
	return v


## Deep equality, treating 1 and 1.0 as equal. Returns "" when equal, else
## the path to the first difference.
static func diff(a: Variant, b: Variant, path := "$") -> String:
	var ta := typeof(a)
	var tb := typeof(b)
	var num := [TYPE_INT, TYPE_FLOAT]
	if num.has(ta) and num.has(tb):
		return "" if float(a) == float(b) else "%s: %s != %s" % [path, a, b]
	if ta != tb:
		return "%s: type %s != %s (%s vs %s)" % [path, type_string(ta), type_string(tb), a, b]
	if ta == TYPE_ARRAY:
		if a.size() != b.size():
			return "%s: length %d != %d" % [path, a.size(), b.size()]
		for i in a.size():
			var d := diff(a[i], b[i], "%s[%d]" % [path, i])
			if d != "":
				return d
		return ""
	if ta == TYPE_DICTIONARY:
		for k in a:
			if not b.has(k):
				return "%s.%s: missing on the right" % [path, k]
		for k in b:
			if not a.has(k):
				return "%s.%s: missing on the left" % [path, k]
		for k in a:
			var d := diff(a[k], b[k], "%s.%s" % [path, k])
			if d != "":
				return d
		return ""
	return "" if a == b else "%s: %s != %s" % [path, a, b]
