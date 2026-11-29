extends SceneTree
## Headless check: plays bot-vs-bot games and a few rule assertions.
## Run: godot --headless --path . --script res://tools/sim_check.gd

func _initialize() -> void:
	_run()

func _run() -> void:
	var fails := 0
	fails += await _rules_checks()
	var fired := 0
	for s in range(1, 41):
		var g := Game.new()
		g.setup(["A", "B"], [true, true], s)
		g.max_rounds = 25
		await g.run()
		if not g.game_over:
			print("seed %d did not finish" % s)
			fails += 1
		elif s <= 3:
			for l in g.log_lines.slice(-4):
				print("  ", l)
		fired += g.log_lines.filter(func(l): return " fires " in l).size()
		print("seed %d: rounds %d, legends done %d, winner %s, scores %s" % [s, g.round_num, g.legends_done.size(), g.players[g.winner].name, g.final_scores.map(func(x): return x.total)])
	print("bot firings in 40 games: %d" % fired)
	fails += _check(fired > 0, "a bot with a full guild fires its weakest mercenary at least once in 40 games")
	print("FAILS: %d" % fails)
	quit(1 if fails > 0 else 0)

func _check(cond: bool, what: String) -> int:
	if not cond:
		print("CHECK FAILED: ", what)
		return 1
	return 0

func _rules_checks() -> int:
	var f := 0
	var g := Game.new()
	g.setup(["A", "B"], [true, true], 7)
	var m := g.new_merc("varn", 0)          # M2
	g.players[0].guild = "IW"
	g.players[0].mercs.append(m)
	f += _check(g.attack_power(0, [m]) == 5, "Varn L1 IW attack power 2 + Might 2 + guild 1 = 5, got %d" % g.attack_power(0, [m]))
	m.xp = 3
	f += _check(g.level(m) == 2, "level 2 at 3 XP")
	m.xp = 10
	f += _check(g.level(m) == 3, "level 3 at 10 XP")
	var c := g.new_merc("corvina", 0)
	var b := g.new_merc("brenna", 0)
	g.players[1].mercs = [c, b]
	c.order = {"t": "defend"}
	b.order = {"t": "defend"}
	# Corvina 3 +1 (one other) = 4; Brenna 2 + Might 2 = 4
	f += _check(g.garrison_power(1) == 8, "garrison 8, got %d" % g.garrison_power(1))
	var k := g.new_merc("kael", 0)
	# Monster quests are attacks: Iron Wolves +1 Power per attacker counts; contracts aren't attacks
	f += _check(g.quest_power(0, [k], "wolf_pack") == 5, "Kael alone vs monster, IW 5, got %d" % g.quest_power(0, [k], "wolf_pack"))
	f += _check(g.quest_power(0, [k], "wolf_pack") == g.attack_power(0, [k]) + g.quest_power(0, [k], "firewood") - g.power(0, k), "monster quest = attack power + quest bonuses")
	g.fame_tiles = {5: "treasure", 10: "builders", 20: "stipend", 30: "lumber", 50: "quarry"}
	var gold0: int = g.players[1].gold
	g.add_fame(1, 6)
	f += _check(g.players[1].gold == gold0 + 10 and g.fame_taken.get(5, -1) == 1, "treasure tile")
	g.add_fame(0, 6)
	f += _check(not "treasure" in g.players[0].tiles, "second player gets nothing")
	# firing: -1 fame per level, never below 0; a bot with room in its guild keeps everyone
	var fm := g.new_merc("varn", 0)
	fm.xp = 3
	g.players[0].mercs = [fm]
	g.players[0].fame = 1
	g.bots[0] = false
	g.need_choice.connect(func(r): if r.kind == "pick": g.provide.call_deferred(0), CONNECT_ONE_SHOT)
	await g.fire_mercs(0)
	f += _check(g.players[0].mercs.is_empty() and g.players[0].fame == 0, "firing a Lv 2 at 1 fame leaves 0 fame")
	g.bots[0] = true
	g.players[0].mercs = [g.new_merc("kael", 0)]
	await g.fire_mercs(0)
	f += _check(g.players[0].mercs.size() == 1, "bot with room keeps its mercenary")
	g.players[0].fame = 0
	g.players[1].fame = 3
	f += _check(g.tie_winner([0, 1]) == 0, "tie: less fame wins")
	g.players[1].fame = 0
	f += _check(g.tie_winner([0, 1]) == g.priority, "tie: priority holder")
	# sealed Vickrey auctions: winner pays the second bid; ties: less fame, fewer mercs, not the first player
	var va: Dictionary = await g.auction("x", {0: 9, 1: 6}, 4)
	f += _check(va.w == 0 and va.price == 6, "vickrey: 9 beats 6 and pays 6, got %s" % va)
	va = await g.auction("x", {1: 7}, 4)
	f += _check(va.w == 1 and va.price == 4, "vickrey alone pays the minimum, got %s" % va)
	g.players[0].fame = 2
	f += _check(g.auction_rank({0: 5, 1: 5})[0] == 1, "auction tie: less fame wins")
	g.players[0].fame = 0
	f += _check(g.auction_rank({0: 5, 1: 5})[0] == 0, "auction tie: fewer mercs wins")
	var pm: Array = g.players[0].mercs
	g.players[0].mercs = g.players[1].mercs.duplicate()
	f += _check(g.auction_rank({0: 5, 1: 5})[0] != g.priority, "auction tie: first player loses")
	g.players[0].mercs = pm
	g.players[1].wood = 6
	g.players[0].wood = 0
	va = await g.auction("x", {0: 9, 1: 6}, 4)
	f += _check(va.w == 1 and va.price == 6 and g.players[0].wood == 4, "bot buy-out: runner-up wins at its own bid, got %s" % va)
	# defense with wall and ward stone
	g.players[1].locs.append({"id": "quarry", "level": 1, "wall": "stone"})
	var lid := "quarry"
	var base: int = Cards.LOC_DEF[0]
	f += _check(base == 5, "base defense 5 at level 1")
	f += _check(g.loc_defense(lid) == base + 5, "stone wall")
	f += _check(g.loc_defense(lid, 2) == base + 3, "rook -2")
	f += _check(g.loc_defense(lid, 0, true) == base, "ignore walls")
	g.players[1].relics.append("ward_stone")
	f += _check(g.loc_defense(lid) == base + 7, "ward stone")
	# every mercenary has exactly one stat, at every level
	for id in Cards.MERCS:
		for s in Cards.MERCS[id].stats:
			f += _check(s.filter(func(x): return x != 0).size() == 1, "%s has one stat, got %s" % [id, s])
	for id in Cards.ITEMS:
		f += _check(Cards.ITEMS[id].get("stats", [0, 0, 0]).filter(func(x): return x != 0).size() <= 1, "item %s gives at most one stat" % id)
	# n+1 on display: mercs in stat slots, quests refill, locations and legends are dealt once
	f += _check(Game.merc_slots(2) == [0, 1, 2] and Game.merc_slots(3) == [0, 1, 2, 3] and Game.merc_slots(4) == [0, 1, 2, 3, 3], "merc slots by player count")
	var g2 := Game.new()
	g2.setup(["A", "B"], [true, true], 3)
	f += _check(g2.players[0].locs.is_empty() and g2.players[1].locs.is_empty(), "no starting locations")
	f += _check(g2.legends.size() == 3, "3 legendary quests on display with 2 players")
	g2.round_num = 1
	await g2.dawn()
	f += _check(g2.merc_row.map(func(x): return Cards.merc_stat(x.id)) == [0, 1, 2], "2 players: one Might, Skill and Intellect merc, got %s" % [g2.merc_row.map(func(x): return x.id)])
	f += _check(g2.quest_row.size() == 3 and g2.loc_row.size() == 3, "3 quests and 3 locations with 2 players")
	var rl: String = g2.loc_row[0]
	f += _check(g2.loc_defense(rl) == 5, "row locations have no wall")
	g2.transfer(rl, 0)
	g2.hire(1, g2.merc_row[1])
	g2.legends_done.append(g2.legends.pop_back())
	g2.round_num = 2
	await g2.dawn()
	f += _check(g2.loc_row.size() == 2, "locations are not restocked")
	f += _check(g2.legends.size() == 2, "legendary quests are not restocked")
	f += _check(g2.merc_row.size() == 3 and Cards.merc_stat(g2.merc_row[1].id) == 1, "Skill slot refills from the Skill deck")
	g2.players[0].locs.clear()
	rl = g2.loc_row[0]
	var gw4 := Game.new()   # wild slots with 4 players (the engine has 2 guilds, so set n by hand)
	gw4.setup(["A", "B"], [true, true], 3)
	gw4.n = 4
	gw4.refill_mercs()
	f += _check(gw4.merc_row.map(func(x): return Cards.merc_stat(x.id)) == [0, 1, 2, 0, 1], "4 players: wild slots take Might then Skill, got %s" % [gw4.merc_row.map(func(x): return x.id)])
	gw4.merc_row.pop_back()
	gw4.merc_row.pop_back()
	gw4.refill_mercs()
	f += _check(gw4.merc_row.map(func(x): return Cards.merc_stat(x.id)) == [0, 1, 2, 2, 0], "wild slots go on with Intellect, then Might, got %s" % [gw4.merc_row.map(func(x): return x.id)])
	# one worker per player on an unowned location
	var w1 := g2.new_merc("tomas", 0)
	var w2 := g2.new_merc("ultor", 0)
	g2.players[0].mercs = [w1, w2]
	g2.apply_morning(0, {"orders": {w1.uid: {"t": "work", "loc": rl}, w2.uid: {"t": "work", "loc": rl}}, "bids": {}})
	f += _check(w1.order.t == "work" and w2.order.t == "defend", "second worker on unowned location refused")
	# pass: "none" orders are allowed
	g2.apply_morning(0, {"orders": {w1.uid: {"t": "none"}, w2.uid: {"t": "none"}}, "bids": {}})
	f += _check(w1.order.t == "none" and w2.order.t == "none", "passing gives no orders")
	# unpaid wages: lost mercenaries cost fame equal to their level
	w2.xp = 3
	g2.players[0].gold = 0
	g2.players[0].fame = 5
	g2.players[0].today.wage_cut = 0
	g2.wages(0)
	f += _check(g2.players[0].mercs.is_empty() and g2.players[0].fame == 5 - 3, "unpaid L1 + L2 cost 3 fame, got fame %d" % g2.players[0].fame)
	print("rule checks done, failures: %d" % f)
	var g3 := Game.new()
	g3.setup(["A", "B"], [true, true], 3)
	f += _check(g3.projected_production(0, false).gold == Cards.GUILDS[g3.players[0].guild].income, "fresh guild projects only its base income")
	var bid: String = Cards.BUILDINGS.keys().filter(func(k): return Cards.BUILDINGS[k].prod != "" and Cards.BUILDINGS[k].guild == "")[0]
	g3.players[0].gold = 50
	g3.players[0].wood = 50
	g3.players[0].stone = 50
	g3.players[0].metal = 50
	g3.do_build(0, bid)
	f += _check(g3.projected_production(0, false)[Cards.BUILDINGS[bid].prod] == (Cards.GUILDS[g3.players[0].guild].income if Cards.BUILDINGS[bid].prod == "gold" else 0), "a building built tonight does not produce tonight")
	g3.reset_today(0)
	f += _check(g3.projected_production(0, false)[Cards.BUILDINGS[bid].prod] >= 1, "the building produces from the next night")
	for q in Cards.QUESTS:
		f += _check(Cards.QUESTS[q].reward.get("xp", 0) >= 1, "quest %s gives XP" % q)
	var team := [g3.new_merc("kael", 0), g3.new_merc("varn", 2), g3.new_merc("mira", 2)]
	g3.share_xp(0, team, 10)   # 3 each -> 3, 5, 5; the leftover 1 goes to the lowest
	f += _check(team.map(func(x): return x.xp) == [4, 5, 5], "10 XP shared by 0/2/2 gives 4/5/5, got %s" % [team.map(func(x): return x.xp)])
	g3.share_xp(0, team, 4)    # 1 each -> 5, 6, 6; leftover 1 -> 6, 6, 6
	f += _check(team.map(func(x): return x.xp) == [6, 6, 6], "4 more XP evens them at 6, got %s" % [team.map(func(x): return x.xp)])
	g3.share_xp(0, team, 2)    # 3 tied, 2 left: the player (bot) picks two
	f += _check(team.map(func(x): return x.xp).reduce(func(a, b): return a + b) == 20 and team.map(func(x): return x.xp).max() == 7, "2 XP among 3 tied go to two of them, got %s" % [team.map(func(x): return x.xp)])
	var gn := Game.new()
	gn.setup(["A", "B"], [true, true], 5)
	var iso := gn.new_merc("isolde", 0)   # Night: +2 gold, only when defending
	gn.players[0].mercs.append(iso)
	var base5: int = gn.projected_production(0, false).gold
	iso.order = {"t": "defend"}
	f += _check(gn.projected_production(0, false).gold == base5 + 2, "Isolde's Night gold needs Defend")
	var gw := Game.new()
	gw.setup(["A", "B"], [true, true], 6)
	gw.players[0].guild = "IW"
	var gold_w: int = gw.players[0].gold
	gw.on_conquer(0, [])
	f += _check(gw.players[0].gold == gold_w + 3, "Iron Wolves gain 3 gold on conquest")
	# guild levels: gold buys levels II and III; size 3 / 5 / 7; Iron Wolves Might bonus grows
	f += _check(gw.gval(0, "size") == 3 and gw.glevel(0) == 1, "level I guild holds 3 mercenaries")
	gw.players[0].mercs = [gw.new_merc("varn", 0), gw.new_merc("kael", 0), gw.new_merc("mira", 0)]
	f += _check(gw.guild_full(0) and gw.bid_min("M%d" % gw.new_merc("varn", 0).uid, 0) == -1, "a full guild can't bid on mercenaries")
	gw.players[0].gold = 9
	f += _check(not gw.do_guild_up(0), "level II costs 10 gold")
	gw.players[0].gold = 30
	f += _check(gw.do_guild_up(0) and gw.glevel(0) == 2 and gw.players[0].gold == 20 and gw.gval(0, "size") == 5 and not gw.guild_full(0), "level II: size 5 for 10 gold")
	f += _check(gw.do_guild_up(0) and gw.gval(0, "size") == 7 and gw.guild_up_cost(0) == -1 and not gw.do_guild_up(0), "level III: size 7, then no more")
	var vw: Dictionary = gw.players[0].mercs[0]
	f += _check(gw.attack_power(0, [vw]) == 2 + 2 + 3, "level III Iron Wolves: +3 Power, got %d" % gw.attack_power(0, [vw]))
	f += _check(gw.attack_power(0, [gw.players[0].mercs[1]]) == 3 + 3, "Kael (Skill) gets the Iron Wolves Power too, got %d" % gw.attack_power(0, [gw.players[0].mercs[1]]))
	f += _check(Cards.LEGENDS.kraken.min_mercs == 7, "Kraken needs 7 mercenaries")
	gw.players[0].mercs = []
	var vet := gw.new_merc("kael", 3)   # level II
	gw.players[0].relics.append("veterans_pact")
	f += _check(gw.wage_of(0, vet) == 1, "Veteran's Pact cuts a level II wage to 1")
	var g4 := Game.new()
	g4.setup(["A", "B"], [true, true], 4)
	var w4 := g4.new_merc("kael", 0)   # Might 1: Arena pays only its base 2 gold
	g4.players[0].mercs.append(w4)
	var gold4: int = g4.players[0].gold
	g4.do_work(0, w4, "arena")
	f += _check(g4.players[0].gold == gold4 + 2, "Arena level I pays 2 gold base to a Might 1 worker, got %d" % (g4.players[0].gold - gold4))
	var g5 := Game.new()
	g5.setup(["A", "B"], [true, true], 6)
	# Wolf Pack: equal Power, Might decides; then fame; then priority
	f += _check(g5.contest_winner({0: [4, 2], 1: [4, 3]}) == 1, "second requirement breaks a Power tie")
	g5.players[0].fame = 5
	g5.players[1].fame = 2
	f += _check(g5.contest_winner({0: [4, 3], 1: [4, 3]}) == 1, "then the lowest fame wins")
	g5.players[0].gold = 9
	g5.players[1].gold = 4
	f += _check(g5.quest_contest_key(0, "loan", [])[0] == 9, "contracts compare reserves of the paid resource")
	return f
