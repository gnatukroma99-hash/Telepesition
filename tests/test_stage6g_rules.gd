extends "res://tests/test_case.gd"
## Stage 6Г shared rules: seasons, battle quips, tutorial steps + coach targets, favourites,
## tutorial progress in the save, card export.


func _all_mut_ids() -> Array:
	var out: Array = []
	for m in GameData.MUTATIONS:
		out.append(str(m["id"]))
	return out


func _share(hits: int, total: int) -> float:
	return float(hits) / float(maxi(1, total))


func test_season_months() -> void:
	for m in range(1, 13):
		var want: String = Season.NONE
		if m == 10:
			want = Season.HALLOWEEN
		elif m == 12:
			want = Season.WINTER
		eq(Season.of_month(m), want, "month %d" % m)
	Season.month_override = 10
	eq(Season.current(), Season.HALLOWEEN, "override October")
	Season.month_override = 12
	eq(Season.current(), Season.WINTER, "override December")
	eq(Season.snow_amount(Season.current()), 1.0, "snow in December")
	Season.month_override = Season.NEUTRAL_MONTH
	eq(Season.current(), Season.NONE, "neutral month has no event")
	eq(Season.snow_amount(Season.current()), 0.0, "no snow outside December")
	eq(Season.title(Season.NONE), "", "no title outside events")
	ok(Season.title(Season.HALLOWEEN) != "" and Season.hint(Season.WINTER) != "", "texts exist")


func test_season_weights() -> void:
	var base: Array = [42, 20, 14, 10, 5, 5, 4]
	var hw: Array = Season.variant_weights(base, Season.HALLOWEEN)
	eq(int(hw[3]), 10 + Season.HALLOWEEN_VARIANT_BONUS, "Halloween colour weight")
	eq(int(base[3]), 10, "base weights untouched")
	eq(Season.variant_weights(base, Season.WINTER), base, "winter keeps colours")
	var ids: Array = _all_mut_ids()
	var w_h: Array = Season.mutation_weights(ids, Season.HALLOWEEN)
	var w_w: Array = Season.mutation_weights(ids, Season.WINTER)
	var w_n: Array = Season.mutation_weights(ids, Season.NONE)
	for i in range(ids.size()):
		eq(int(w_h[i]), Season.MUTATION_WEIGHT if ids[i] == "pumpkin" else 1, "Oct " + str(ids[i]))
		var w_ice: int = Season.MUTATION_WEIGHT if ids[i] == "crystal_spikes" else 1
		eq(int(w_w[i]), w_ice, "Dec " + str(ids[i]))
		eq(int(w_n[i]), 1, "off-season " + str(ids[i]))
	ok("pumpkin" in ids and "crystal_spikes" in ids, "featured mutations exist")
	eq(int(GameData.VARIANTS.size()), 7, "seven colours")
	eq(str(GameData.VARIANTS[Season.HALLOWEEN_VARIANT]["n"]), "Хэллоуин", "colour 3 is Halloween")


func test_season_off_season_pick_is_unchanged() -> void:
	var ids: Array = _all_mut_ids()
	for s in [3, 17, 99, 1234]:
		seed(s)
		var want: String = str(ids[randi() % ids.size()])
		var after_want: int = randi()
		seed(s)
		var got: String = GameData._pick_mut_id(ids)
		eq(got, want, "same pick off-season (seed %d)" % s)
		eq(randi(), after_want, "same random stream after the pick (seed %d)" % s)


func test_season_rates() -> void:
	var ids: Array = _all_mut_ids()
	var rates: Dictionary = {}
	for m in [Season.NEUTRAL_MONTH, 10, 12]:
		Season.month_override = m
		seed(4242 + m)
		var n: int = 3000
		var hallo: int = 0
		var pumpkin: int = 0
		var ice: int = 0
		for i in range(n):
			if GameData._pick_variant() == Season.HALLOWEEN_VARIANT:
				hallo += 1
			var mid: String = GameData._pick_mut_id(ids)
			if mid == "pumpkin":
				pumpkin += 1
			elif mid == "crystal_spikes":
				ice += 1
		rates[m] = [_share(hallo, n), _share(pumpkin, n), _share(ice, n)]
	var off: Array = rates[Season.NEUTRAL_MONTH]
	var oct: Array = rates[10]
	var dec: Array = rates[12]
	info("halloween colour %.2f -> %.2f, pumpkin %.2f -> %.2f, ice spikes %.2f -> %.2f" % [
		off[0], oct[0], off[1], oct[1], off[2], dec[2],
	])
	near(float(off[0]), 0.10, 0.025, "Halloween colour off-season ~10%")
	near(float(oct[0]), 30.0 / 120.0, 0.03, "Halloween colour in October ~25%")
	near(float(oct[1]), 4.0 / 13.0, 0.03, "Pumpkin spirit in October ~31%")
	near(float(off[1]), 0.10, 0.025, "Pumpkin spirit off-season ~10%")
	near(float(dec[2]), 4.0 / 13.0, 0.03, "Ice spikes in December ~31%")
	near(float(dec[0]), float(off[0]), 0.03, "December keeps the colours")


func test_season_summons_follow_the_colour_weights() -> void:
	Season.month_override = 10
	GameData.grant({"scroll": 200})
	var hallo: int = 0
	var n: int = 0
	for _i in 20:
		for p: Dictionary in GameData.summon("normal", 10):
			n += 1
			if int(p.get("v", 0)) == Season.HALLOWEEN_VARIANT:
				hallo += 1
	near(_share(hallo, n), 0.25, 0.1, "October summons follow the Halloween colour weights")
	Season.month_override = Season.NEUTRAL_MONTH


func test_season_campaign_enemies_unchanged() -> void:
	for stage in [0, 47, 79]:
		Season.month_override = Season.NEUTRAL_MONTH
		var plain: Array = GameData.campaign_enemies(stage)
		Season.month_override = 10
		var hallo: Array = GameData.campaign_enemies(stage)
		for i in plain.size():
			for k in ["e1", "e2", "v", "rar", "genes", "muts"]:
				eq(hallo[i][k], plain[i][k], "October Поход enemy %s (stage %d)" % [k, stage])
	Season.month_override = Season.NEUTRAL_MONTH


func test_season_wild_enemies_unchanged() -> void:
	for lvl_tier in [[12, 0], [30, 2], [50, 4]]:
		Season.month_override = Season.NEUTRAL_MONTH
		seed(777 + int(lvl_tier[0]))
		var plain: Dictionary = GameData.make_wild(int(lvl_tier[0]), int(lvl_tier[1]))
		Season.month_override = 10
		seed(777 + int(lvl_tier[0]))
		var hallo: Dictionary = GameData.make_wild(int(lvl_tier[0]), int(lvl_tier[1]))
		Season.month_override = 12
		seed(777 + int(lvl_tier[0]))
		var winter: Dictionary = GameData.make_wild(int(lvl_tier[0]), int(lvl_tier[1]))
		for k in ["e1", "e2", "v", "rar", "genes", "muts"]:
			eq(hallo[k], plain[k], "October wild %s (lvl %d)" % [k, int(lvl_tier[0])])
			eq(winter[k], plain[k], "December wild %s (lvl %d)" % [k, int(lvl_tier[0])])


func test_season_mutate_existing() -> void:
	Season.month_override = 10
	GameData.grant({"crystal": 100000})
	fill_roster()
	var p: Dictionary = GameData.roster[3]
	var pumpkin: int = 0
	var n: int = 150
	for i in range(n):
		p["muts"] = ["horns", "claws"]
		GameData.mutate_existing(p)
		var muts: Array = p["muts"]
		eq(muts.size(), 2, "two mutations after a reroll")
		ok(str(muts[0]) != str(muts[1]), "rerolled mutations differ")
		if "pumpkin" in muts:
			pumpkin += 1
	info("October reroll-both with the Pumpkin spirit: %.2f" % _share(pumpkin, n))
	ok(_share(pumpkin, n) > 0.45, "October rerolls give the Pumpkin spirit often")
	Season.month_override = Season.NEUTRAL_MONTH
	p["muts"] = ["horns"]
	GameData.mutate_existing(p)
	eq((p["muts"] as Array).size(), 2, "adding a second mutation still works off-season")


func _ev(kind: String, actor: String, extra: Dictionary = {}) -> Dictionary:
	var ev: Dictionary = {"type": kind, "actor": actor, "target": "en" if actor == "pl" else "pl"}
	ev.merge(extra, true)
	return ev


func test_quips_triggers() -> void:
	var freeze_skip: Dictionary = BattleQuips.find_trigger([
		_ev("skip", "en", {"who": "a", "reason": "freeze"}),
	])
	eq(str(freeze_skip.get("trigger", "")), "freeze", "frozen skip")
	eq(str(freeze_skip.get("side", "")), "en", "the frozen fighter speaks")
	var frozen: Dictionary = BattleQuips.find_trigger([
		_ev("hit", "pl", {"dmg": 30, "crit": false}),
		_ev("status", "pl", {"who": "d", "status": "freeze", "turns": 2}),
	])
	eq(str(frozen.get("side", "")), "en", "freeze status: the target speaks")
	eq(int(frozen.get("index", -1)), 1, "event index")
	var crit: Dictionary = BattleQuips.find_trigger([_ev("hit", "en", {"dmg": 50, "crit": true})])
	eq(str(crit.get("trigger", "")), "crit", "crit")
	eq(str(crit.get("side", "")), "pl", "the hit fighter says Ой")
	var miss: Dictionary = BattleQuips.find_trigger([_ev("miss", "pl", {"who": "a"})])
	eq([str(miss.get("trigger", "")), str(miss.get("side", ""))], ["miss", "pl"], "miss")
	var dodge: Dictionary = BattleQuips.find_trigger([_ev("dodge", "pl", {"who": "d"})])
	eq([str(dodge.get("trigger", "")), str(dodge.get("side", ""))], ["dodge", "en"], "dodge")
	var prio: Dictionary = BattleQuips.find_trigger([
		_ev("hit", "pl", {"dmg": 50, "crit": true}),
		_ev("skip", "en", {"who": "a", "reason": "freeze"}),
	])
	eq(str(prio.get("trigger", "")), "freeze", "freeze beats a crit")
	ok(BattleQuips.find_trigger([
		_ev("ult", "pl", {"who": "a"}), _ev("hit", "pl", {"dmg": 50, "crit": true, "ult": true}),
	]).is_empty(), "no quips on an ultimate turn")
	ok(BattleQuips.find_trigger([_ev("hit", "pl", {"dmg": 5, "crit": false})]).is_empty(),
		"a plain hit says nothing")
	ok(BattleQuips.find_trigger([]).is_empty(), "no events")
	for trig in BattleQuips.ORDER:
		ok(BattleQuips.LINES.has(trig) and not (BattleQuips.LINES[trig] as Array).is_empty(),
			"lines for " + trig)
		for line in BattleQuips.LINES[trig]:
			ok(str(line).length() <= 16, "short line: " + str(line))
	ok("Бррр…" in BattleQuips.LINES["freeze"], "spec line Бррр…")
	ok("Ой!" in BattleQuips.LINES["crit"] and "Ещё разочек!" in BattleQuips.LINES["miss"],
		"spec lines Ой! / Ещё разочек!")


func test_quips_cooldown_and_rng() -> void:
	var freeze_turn: Array = [_ev("skip", "pl", {"who": "a", "reason": "freeze"})]
	var q := BattleQuips.new()
	q.begin(11)
	var spoke: Array = []
	for t in range(10):
		spoke.append(not q.next_turn(freeze_turn).is_empty())
	eq(spoke, [true, false, false, true, false, false, true, false, false, true],
		"once every three turns at most")
	var crit_turn: Array = [_ev("hit", "en", {"dmg": 50, "crit": true})]
	var a := BattleQuips.new()
	var b := BattleQuips.new()
	a.begin(5)
	b.begin(5)
	var said: int = 0
	seed(99)
	var before: int = randi()
	seed(99)
	for t in range(600):
		var qa: Dictionary = a.next_turn(crit_turn)
		var qb: Dictionary = b.next_turn(crit_turn)
		eq(qa, qb, "same seed, same quips (turn %d)" % t)
		if not qa.is_empty():
			said += 1
			eq(int(qa["index"]), 0, "index of the crit")
			ok(str(qa["text"]) in BattleQuips.LINES["crit"], "crit line")
	eq(randi(), before, "quips never touch the global random numbers")
	# A quip blocks two turns, then each allowed turn speaks with CHANCE: one per ~3.7 turns.
	info("crit quips in 600 turns: %d (expected ~164)" % said)
	ok(said >= 130 and said <= 200, "chance gate within the cooldown")


func test_tutorial_steps() -> void:
	eq(TutorialSteps.count(), 5, "five steps")
	eq(TutorialSteps.DONE, TutorialSteps.count(), "DONE follows the last step")
	var tabs: Array = []
	for cfg in NavBar.TABS:
		tabs.append(str(cfg["id"]))
	var ids: Array = []
	for i in range(TutorialSteps.count()):
		var s: Dictionary = TutorialSteps.step(i)
		ids.append(str(s["id"]))
		ok(str(s["tab"]) in tabs or str(s["tab"]) in TutorialSteps.VALLEY_ONLY, "step %d tab exists" % i)
		ok(str(s["title"]) != "" and str(s["text"]) != "", "step %d texts" % i)
	eq(ids, ["battle", "chest", "summon", "level", "goal"], "AFK order")
	eq(TutorialSteps.header(1), "Шаг 2 из 5", "header")
	eq(TutorialSteps.route_target(0, "home"), "tab_campaign", "points at the Поход tab first")
	eq(TutorialSteps.route_target(0, "campaign"), "fight", "then at «В бой»")
	eq(TutorialSteps.route_target(1, "campaign"), "chest", "the chest on the Поход screen")
	eq(TutorialSteps.route_target(2, "campaign"), "tab_summon", "the summon tab")
	eq(TutorialSteps.route_target(2, "summon"), "summon", "then the x10 button")
	eq(TutorialSteps.route_target(3, "home"), "level_up", "«Улучшить» on the home screen")
	eq(TutorialSteps.route_target(4, "summon"), "tab_valley", "the goal step goes to «Долина» first")
	eq(TutorialSteps.route_target(4, "valley"), "valley_supremes", "then to the temple building")
	eq(TutorialSteps.route_target(4, "supremes"), "legends", "then to the legends")
	eq(TutorialSteps.route_target(9, "home"), "", "no target after the end")
	ok(TutorialSteps.step(-1).is_empty() and TutorialSteps.step(5).is_empty(), "out of range")

func test_coach_target_find() -> void:
	var box := Control.new()
	add_child(box)
	var btn := Button.new()
	box.add_child(btn)
	CoachTarget.tag(btn, "probe_target")
	await get_tree().process_frame
	eq(CoachTarget.find(get_tree(), "probe_target"), btn, "finds the tagged control")
	btn.visible = false
	ok(CoachTarget.find(get_tree(), "probe_target") == null, "hidden targets are skipped")
	btn.visible = true
	box.visible = false
	ok(CoachTarget.find(get_tree(), "probe_target") == null, "hidden parents too")
	ok(CoachTarget.find(get_tree(), "nope") == null, "unknown id")
	ok(CoachTarget.find(get_tree(), "") == null, "empty id")
	eq(CoachTarget.tab_id("summon"), "tab_summon", "tab ids")
	box.free()


func test_favorites() -> void:
	fill_roster()
	var team_uids: Array = GameData.team.duplicate()
	var pet: Dictionary = {}
	for p in GameData.roster:
		if not (int(p["uid"]) in team_uids):
			pet = p
			break
	var uid: int = int(pet["uid"])
	ok(not GameData.is_favorite(uid), "not a favourite by default")
	ok(GameData.can_release(uid), "releasable before the heart")
	var hits: Array = [0]
	var on_roster: Callable = func() -> void: hits[0] += 1
	GameData.roster_changed.connect(on_roster)
	ok(GameData.set_favorite(uid, true), "heart on")
	ok(not GameData.set_favorite(uid, true), "same value is no change")
	GameData.roster_changed.disconnect(on_roster)
	eq(hits[0], 1, "roster_changed once")
	ok(GameData.is_favorite(uid), "favourite now")
	ok(not GameData.can_release(uid), "favourites cannot be released")
	eq(GameData.release(uid), {}, "release refuses a favourite")
	ok(not GameData.get_by_uid(uid).is_empty(), "the favourite stays")
	ok(not GameData.set_favorite(-5, true), "unknown uid")
	ok(GameData.set_favorite(uid, false), "heart off")
	ok(GameData.can_release(uid), "releasable again")


func test_favorites_come_first() -> void:
	fill_roster()
	var uids: Array = []
	for p in GameData.roster:
		uids.append(int(p["uid"]))
	var fav_a: int = int(uids[2])
	var fav_b: int = int(uids[7])
	GameData.set_favorite(fav_a, true)
	GameData.set_favorite(fav_b, true)
	for key in ["new", "rarity", "level"]:
		var plain: Array = []
		var sorted: Array = GameData.sorted_roster(key)
		eq(sorted.size(), GameData.roster.size(), "%s keeps everyone" % key)
		var head: Array = [int(sorted[0]["uid"]), int(sorted[1]["uid"])]
		ok(fav_a in head and fav_b in head, "%s: favourites first" % key)
		for p in sorted.slice(2):
			plain.append(int(p["uid"]))
		ok(not (fav_a in plain) and not (fav_b in plain), "%s: no favourite below" % key)
	var newest: Array = GameData.sorted_roster("new")
	eq([int(newest[0]["uid"]), int(newest[1]["uid"])], [fav_b, fav_a], "newest favourite first")
	var el: int = int(GameData.get_by_uid(fav_a)["e1"])
	var filtered: Array = GameData.sorted_roster("new", el)
	eq(int(filtered[0]["uid"]), fav_a, "filtered list keeps the favourite first")


func test_favorites_save_roundtrip() -> void:
	fill_roster()
	var uid: int = int(GameData.roster[5]["uid"])
	GameData.set_favorite(uid, true)
	GameData.save_game()
	GameData.load_game()
	ok(GameData.is_favorite(uid), "heart survives a restart")
	var raw: Dictionary = GameData.get_by_uid(uid).duplicate(true)
	raw.erase("fav")
	eq(GameData._normalize_creature(raw)["fav"], false, "old pets are not favourites")
	raw["fav"] = "yes"
	eq(GameData._normalize_creature(raw)["fav"], false, "garbage is not a favourite")
	raw["fav"] = true
	eq(GameData._normalize_creature(raw)["fav"], true, "true stays")


func test_tutorial_progress() -> void:
	eq(GameData.tutorial_step, 0, "a new game starts the tutorial")
	ok(GameData.tutorial_active(), "active")
	var hits: Array = [0]
	var on_tut: Callable = func() -> void: hits[0] += 1
	GameData.tutorial_changed.connect(on_tut)
	GameData.set_tutorial_step(2)
	GameData.set_tutorial_step(2)
	eq(hits[0], 1, "emits once per change")
	GameData.load_game()
	eq(GameData.tutorial_step, 2, "progress survives a restart")
	GameData.skip_tutorial()
	ok(not GameData.tutorial_active(), "skipped")
	eq(GameData.tutorial_step, TutorialSteps.DONE, "skip = DONE")
	GameData.set_tutorial_step(99)
	eq(GameData.tutorial_step, TutorialSteps.DONE, "clamped")
	var before: int = hits[0]
	GameData.restart_tutorial()
	GameData.restart_tutorial()
	eq(GameData.tutorial_step, 0, "restart from the first step")
	eq(hits[0], before + 2, "restart always emits")
	GameData.tutorial_changed.disconnect(on_tut)


func _load_with_tutorial(value: Variant, drop: bool) -> int:
	GameData.save_game()
	var f := FileAccess.open(GameData.save_path, FileAccess.READ)
	var data: Dictionary = JSON.parse_string(f.get_as_text())
	f = null
	if drop:
		data.erase("tutorial")
	else:
		data["tutorial"] = value
	var w := FileAccess.open(GameData.save_path, FileAccess.WRITE)
	w.store_string(JSON.stringify(data))
	w = null
	GameData.load_game()
	return GameData.tutorial_step


func test_tutorial_old_and_garbage_saves() -> void:
	eq(_load_with_tutorial(null, true), TutorialSteps.DONE, "old save: no tutorial")
	eq(_load_with_tutorial("x", false), TutorialSteps.DONE, "garbage: no tutorial")
	eq(_load_with_tutorial({"step": "two"}, false), TutorialSteps.DONE, "garbage step")
	eq(_load_with_tutorial({"step": 1}, false), 1, "a real step")
	eq(_load_with_tutorial({"step": 40}, false), TutorialSteps.DONE, "clamped high")
	GameData.new_game()
	eq(GameData.tutorial_step, 0, "reset progress starts it again")


func test_mirrored_2d_rigs_stay_upright() -> void:
	var prev: bool = Settings.graphics_3d
	Settings.graphics_3d = false
	fill_roster()
	var view := CreatureView.new()
	view.size = Vector2(240.0, 240.0)
	add_child(view)
	view.show_creature(GameData.roster[8], -1.0)
	await get_tree().process_frame
	view.size = Vector2(300.0, 260.0)
	view._on_resized()
	var rig: TubbyRig = view.creature() as TubbyRig
	ok(rig != null, "the 2D view shows a rig")
	if rig != null:
		var xf: Transform2D = rig.transform
		ok(xf.x.x < 0.0 and xf.y.y > 0.0, "a mirrored view rig stays upright after a resize")
	view.free()
	var main = load("res://scenes/Main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main._start_practice("0_8_4")
	for i in range(3):
		await get_tree().process_frame
	var arena: BattleArena = main.arena
	var has_rigs: bool = is_instance_valid(arena) and is_instance_valid(arena.en_rig)
	ok(has_rigs, "2D battle rigs")
	if has_rigs:
		var en_xf: Transform2D = arena.en_rig.transform
		var pl_xf: Transform2D = arena.pl_rig.transform
		ok(en_xf.x.x < 0.0 and en_xf.y.y > 0.0, "the enemy faces left and stands upright")
		ok(pl_xf.x.x > 0.0 and pl_xf.y.y > 0.0, "the player faces right and stands upright")
	main.free()
	Settings.graphics_3d = prev


func test_card_export() -> void:
	var stamp: Dictionary = {"year": 2026, "month": 12, "day": 7, "hour": 9, "minute": 5, "second": 3}
	eq(CardExport.file_name(12, stamp), "card_12_20261207_090503.png", "file name")
	ok(not bool(CardExport.save(null, 1)["ok"]), "no image, no file")
	ok(not bool(CardExport.save(Image.new(), 1)["ok"]), "empty image, no file")
	var img: Image = Image.create(8, 8, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.6, 0.3, 0.9, 1.0))
	var res: Dictionary = CardExport.save(img, 77, stamp)
	ok(bool(res["ok"]), "saved")
	eq(str(res["path"]), "user://cards/card_77_20261207_090503.png", "inside user://cards")
	ok(FileAccess.file_exists(str(res["path"])), "the file exists")
	var back: Image = Image.load_from_file(ProjectSettings.globalize_path(str(res["path"])))
	ok(back != null and back.get_size() == Vector2i(8, 8), "a real PNG")
	eq(str(res["gallery"]), "", "no gallery copy on the PC")
	eq(CardExport.gallery_dir(), "", "gallery only on Android")
	ok(CardExport.can_open_folder(), "the PC can open the folder")
	eq(CardExport.SIZE, Vector2i(720, 1008), "card size")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(str(res["path"])))
