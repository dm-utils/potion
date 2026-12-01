class_name WhiteArgs
extends RefCounted
## Debug arguments (--name=value, bare --name is "1"); anything else is ignored.


static func parse(args: PackedStringArray) -> Dictionary:
	var out := {}
	for a in args:
		if not a.begins_with("--") or a.length() <= 2:
			continue
		var body := a.substr(2)
		var eq := body.find("=")
		if eq == 0:
			continue
		if eq < 0:
			out[body] = "1"
		else:
			out[body.substr(0, eq)] = body.substr(eq + 1)
	return out
