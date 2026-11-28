extends SceneTree
## Card text layout: "per 3 Might" (word, stat icon, number, stat) never wraps inside, and "Owner:" starts its own line.
## Renders every text in the card tables at many widths.
## Run: godot --headless --path . -s tools/wrap_check.gd

func _texts(v, out: Array) -> void:
	if v is String:
		out.append(v)
	elif v is Array:
		for x in v:
			_texts(x, out)
	elif v is Dictionary:
		for x in v.values():
			_texts(x, out)

func _initialize() -> void:
	var main = load("res://src/scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var texts := []
	for t in ["MERCS", "LOCS", "ITEMS", "QUESTS", "LEGENDS"]:
		_texts(Cards.table(t), texts)
	var g := Game.new()
	for q in Cards.QUESTS.keys() + Cards.LEGENDS.keys():
		texts.append(g.qsummary(q))
	var stat := RegEx.create_from_string("\\S*[\uE000-\uE002]\\S*")   # a stat icon glyph with the words glued to it
	var r: RichTextLabel = main._rich("", 100, 15)
	root.add_child(r)
	var checked := 0
	var bad := 0
	for t in texts:
		if not (t.contains("Might") or t.contains("Skill") or t.contains("Intellect") or t.contains(". Owner:")):
			continue
		for w in range(160, 330, 6):
			r.custom_minimum_size.x = w
			r.size.x = w
			r.text = main.fmt(t)
			await process_frame
			var p := r.get_parsed_text()
			for m in stat.search_all(p):
				checked += 1
				if r.get_character_line(m.get_start()) != r.get_character_line(m.get_end() - 1):
					bad += 1
					printerr("split at %d px: %s" % [w, t])
			var o := p.find("Owner:")
			if t.contains(". Owner:") and (o < 1 or p[o - 1] != "\n"):
				bad += 1
				printerr("Owner not on its own line: %s" % t)
	print("wrap_check: %d stat phrases checked, %d problems" % [checked, bad])
	quit(1 if bad > 0 or checked == 0 else 0)
