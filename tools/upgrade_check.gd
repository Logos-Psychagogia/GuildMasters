extends SceneTree
## Build step: clicking an owned location and picking "Upgrade to level II" really upgrades it,
## in solo (vs a bot) and in hot seat (two humans, sealed Build planned on a copy).
## Run: godot --headless --path . --script res://tools/upgrade_check.gd

var main: Control
var frames := 0
var stage := 0   # 0 solo, 1 hot seat
var fails := 0
var lid := ""
var busy := false

func _initialize() -> void:
	main = load("res://src/scenes/main/main.tscn").instantiate()
	root.add_child(main)

func _find(n: Node, cls: String, out: Array) -> void:
	for c in n.get_children():
		if c.is_class(cls) and not c.is_queued_for_deletion():
			out.append(c)
		_find(c, cls, out)

func _press(prefix: String) -> bool:
	var all := []
	_find(main, "Button", all)
	for b in all:
		if b.is_visible_in_tree() and not b.disabled and b.text.begins_with(prefix):
			b.pressed.emit()
			return true
	return false

func _check(cond: bool, what: String) -> void:
	if not cond:
		fails += 1
		print("CHECK FAILED: ", what)
	else:
		print("ok: ", what)

func _process(_d: float) -> bool:
	frames += 1
	if frames % 3 != 0:
		return false
	if frames > 30000:
		print("timeout")
		fails += 1
		print("FAILS: %d" % fails)
		quit(1)
		return true
	if main.cover.visible:
		main.cover_btn.pressed.emit()
		return false
	var g: Game = main.g
	if g == null:
		main._new_game(["Ann", "Bob"], [false, stage == 0], 5)
		return false
	match main.mode:
		"first_bid":
			if main.draft_bids.is_empty():
				main._on_card({"k": "rowmerc", "uid": g.merc_row[0].uid})
				_press("Place bid")
			else:
				_press("Confirm bid")
		"morning":
			var ev := InputEventKey.new()
			ev.keycode = KEY_SPACE
			ev.pressed = true
			main._input(ev)
		"build":
			if not busy:
				busy = true
				_upgrade_test()
			return false
		_:
			for pref in ["No offer", "Decline", "Sell nothing", "Don't", "Skip", "Nobody", "Pass"]:
				if _press(pref):
					return false
	return false

## Give the Build player a location and plenty of resources, then click it and pick Upgrade.
func _give(real: Game, pi: int, amount: int) -> void:
	for r in ["gold", "wood", "stone", "metal"]:
		real.players[pi][r] = amount
	main._end_plan()
	main._begin(main.req)   # hot seat: re-copy the board the player plans on

func _upgrade_test() -> void:
	var real: Game = main._real()
	var pi: int = main.mode_pi
	var label: String = ["solo", "hot seat"][stage]
	if lid == "":
		lid = real.loc_row[0] if not real.loc_row.is_empty() else real.loc_order[0]
		for p in real.players:   # make it this player's, at level 1
			p.locs = p.locs.filter(func(l): return l.id != lid)
		real.loc_row.erase(lid)
		real.players[pi].locs.append({"id": lid, "level": 1, "wall": ""})
		# broke: the card must still open, with the upgrade greyed out and its cost shown
		_give(real, pi, 0)
		_check(main._interactive({"k": "loc", "pi": pi, "lid": lid}), "%s: owned location is clickable in Build with no resources" % label)
		var up: Array = main._loc_actions(lid)[0]
		_check(up[1].begins_with("Upgrade to level II") and up[2] and "not enough" in up[1], "%s: upgrade shown greyed out with its cost: %s" % [label, up[1]])
		_give(real, pi, 50)
	var g: Game = main.g
	_check(main._interactive({"k": "loc", "pi": pi, "lid": lid}), "%s: owned location is clickable in Build" % label)
	main._on_card({"k": "loc", "pi": pi, "lid": lid})
	var pms := []
	_find(main, "PopupMenu", pms)
	var picked := false
	for pm in pms:
		for i in pm.item_count:
			if not picked and pm.get_item_text(i).begins_with("Upgrade to level II") and not pm.is_item_disabled(i):
				pm.id_pressed.emit(pm.get_item_id(i))
				picked = true
		pm.hide()
	_check(picked, "%s: menu offers an enabled Upgrade to level II" % label)
	_check(main.g.loc_level(lid) == 2, "%s: board shows level II while planning (got %d)" % [label, main.g.loc_level(lid)])
	_press("Done building")
	while real.phase == "Build":   # hot seat: the other player plans too, then the engine builds both plans
		await process_frame
		if main.mode == "build" and main.mode_pi != pi:
			_press("Done building")
		elif main.cover.visible:
			main.cover_btn.pressed.emit()
	_check(real.loc_level(lid) == 2, "%s: real game location at level II after Build (got %d)" % [label, real.loc_level(lid)])
	if stage == 0:
		stage = 1
		lid = ""
		main.queue_free()
		main = load("res://src/scenes/main/main.tscn").instantiate()
		root.add_child(main)
		busy = false
	else:
		print("FAILS: %d" % fails)
		quit(1 if fails > 0 else 0)
