extends "res://tests/test_case.gd"
## AFK-2 balance: the AFK-1 daily player (four short visits a day) over SIM_DAYS days with
## stars. Each visit claims the chest (and the daily rewards once a day), summons with every
## scroll, star scroll and crystal, ascends its «core» (the three pets that can reach the most
## stars) with AscendRules.auto_pick, releases what can never feed the core, fights with the three
## pets that are strongest at their level cap (levels come back in full, so moving them is free)
## and levels that team evenly. Battles are BattleRules.simulate_battle. Limits per part of the
## Поход: STALL_LIMITS (hours without a new stage).

const VISITS_H: Array[float] = [8.0, 12.5, 18.0, 22.0]
const SIM_DAYS: int = 60
const SEEDS: Array[int] = [20260608, 7, 4242]
const DAILY_RAW: Dictionary = {"loot_min": 100, "crystal": 110, "scroll": 1}
const ORDERS: Array = [[0, 1, 2], [0, 1, 2], [0, 1, 2], [0, 2, 1], [1, 0, 2], [1, 2, 0],
	[2, 0, 1], [2, 1, 0]]
## Worst stall allowed before the first stage of a chapter: [chapter, hours].
const STALL_LIMITS: Array = [[5, 24.0], [9, 48.0], [13, 72.0]]

var _wallet: Dictionary = {}
var _frac: Dictionary = {"scroll": 0.0, "crystal": 0.0}
var _cleared: int = 0
var _roster: Array = []
var _rng: RandomNumberGenerator
var _pity: Dictionary = {}
var _summons: int = 0
var _ascends: int = 0
var _core: Array = []
var _team_uids: Array = []
var _cap_power: Dictionary = {}
## The state at the first lost visit since the last clear (printed for long stalls).
var _stuck_note: String = ""
var _notes: Array[String] = []


func test_daily_player_with_stars() -> void:
	for seed_v: int in SEEDS:
		var res: Dictionary = simulate(SIM_DAYS, seed_v)
		for line: String in res["lines"]:
			info("seed %d: %s" % [seed_v, line])
		for i in STALL_LIMITS.size():
			var lim: float = float(STALL_LIMITS[i][1])
			var got: float = float(res["stalls"][i])
			ok(got <= lim, "seed %d: no stall over %.0f h before chapter %d (%.1f h at %s)" % [
				seed_v, lim, int(STALL_LIMITS[i][0]), got, str(res["stall_at"][i])])


## Runs the player; returns {"lines", "stalls" (worst hours per STALL_LIMITS part), "stall_at"}.
func simulate(days: int, seed_v: int) -> Dictionary:
	seed(seed_v)
	_rng = make_rng(seed_v)
	_wallet = AfkRules.START_WALLET.duplicate()
	_frac = {"scroll": 0.0, "crystal": 0.0}
	_cleared = 0
	_pity = {"normal": 0, "star": 0}
	_summons = 0
	_ascends = 0
	_roster = []
	_cap_power = {}
	for e in GameData.START_FOUNDERS:
		var f: Dictionary = GameData.make_founder_instance(GameData.FOUNDERS[e])
		f["lvl"] = 1
		f["stars"] = AfkRules.start_stars(int(f["rar"]))
		_roster.append(f)
	_core = []
	_team_uids = _roster.map(func(p: Dictionary) -> int: return int(p["uid"]))
	var stalls: Array = [0.0, 0.0, 0.0]
	var stall_at: Array = ["", "", ""]
	var chest_min: float = float(AfkRules.START_CHEST_MIN)
	var last_visit_h: float = 0.0
	var last_clear_h: float = 0.0
	var chapter_h: Dictionary = {}
	for day in days:
		for v in VISITS_H.size():
			var t_h: float = 0.0 if day == 0 and v == 0 else float(day) * 24.0 + VISITS_H[v]
			chest_min = minf(float(AfkRules.CHEST_CAP_MIN), chest_min + (t_h - last_visit_h) * 60.0)
			last_visit_h = t_h
			_claim_chest(chest_min)
			chest_min = 0.0
			if v == 0:
				_add(AfkRules.resolve(DAILY_RAW, _cleared))
				_add(AfkRules.loot(_cleared, float(AfkRules.FAST_LOOT_MIN)))
			var before: int = _cleared
			_visit()
			if _cleared > before:
				_note_stall(stalls, stall_at, before, t_h - last_clear_h, "")
				if t_h - last_clear_h >= 36.0:
					_notes.append("stall %.0f h from day %d: %s" % [
						t_h - last_clear_h, int(last_clear_h / 24.0) + 1, _stuck_note])
				_stuck_note = ""
				last_clear_h = t_h
				for s in range(before, _cleared):
					if CampaignRules.index_in_chapter(s) == CampaignRules.FINAL_INDEX:
						chapter_h[CampaignRules.chapter_of(s)] = t_h
	if _cleared < CampaignRules.TOTAL:
		_note_stall(stalls, stall_at, _cleared, float(days) * 24.0 - last_clear_h, " (still)")
	var lines: Array[String] = []
	for c in chapter_h:
		lines.append("chapter %d cleared on day %d" % [c, int(float(chapter_h[c]) / 24.0) + 1])
	lines.append("reached %s after %d days, summons %d, ascensions %d, bench %d" % [
		CampaignRules.label(mini(_cleared, CampaignRules.TOTAL - 1)), days, _summons, _ascends,
		_roster.size() - GameData.TEAM_SIZE])
	for i in stalls.size():
		lines.append("worst stall before chapter %d: %.1f h at %s" % [
			int(STALL_LIMITS[i][0]), float(stalls[i]), str(stall_at[i])])
	lines.append("team: " + _describe(_team()) + " | core: " + _describe(_core_pets()))
	lines.append_array(_notes)
	_notes.clear()
	return {"lines": lines, "stalls": stalls, "stall_at": stall_at}


func _note_stall(stalls: Array, stall_at: Array, stage: int, hours: float, tag: String) -> void:
	var chapter: int = CampaignRules.chapter_of(mini(stage, CampaignRules.TOTAL - 1))
	for i in STALL_LIMITS.size():
		if chapter < int(STALL_LIMITS[i][0]):
			if hours > float(stalls[i]):
				stalls[i] = hours
				stall_at[i] = CampaignRules.label(stage) + tag
			return


func _claim_chest(minutes: float) -> void:
	_add(AfkRules.loot(_cleared, minutes))
	var per_min: Dictionary = AfkRules.loot_per_min(_cleared)
	for id in _frac:
		_frac[id] = float(_frac[id]) + float(per_min[id]) * minutes
		var whole: int = floori(float(_frac[id]) + 0.000001)
		_frac[id] = float(_frac[id]) - float(whole)
		_wallet[id] = int(_wallet[id]) + whole


func _visit() -> void:
	_grow()
	var guard: int = 0
	while _cleared < CampaignRules.TOTAL and guard < 40:
		guard += 1
		var enemies: Array = GameData.campaign_enemies(_cleared)
		var team: Array = _team()
		var won: bool = false
		for order in ORDERS:
			var line_up: Array = (order as Array).map(func(i: int) -> Dictionary: return team[i])
			if bool(BattleRules.simulate_battle(line_up, enemies, _rng)["won"]):
				won = true
				break
		if not won:
			if _stuck_note == "":
				var els: Array = enemies.map(func(e: Dictionary) -> String:
					return "%d/%d" % [int(e["e1"]), int(e["e2"])])
				_stuck_note = "%s (enemy lv %d %s, els %s) team %s, exp %d" % [
					CampaignRules.label(_cleared), CampaignRules.stage_level(_cleared),
					CampaignRules.boss_kind(_cleared), " ".join(els), _describe(team),
					int(_wallet["exp"])]
				_stuck_note += " els " + " ".join(team.map(func(p: Dictionary) -> String:
					return "%d/%d" % [int(p["e1"]), int(p["e2"])]))
			return
		var stage: int = _cleared
		_cleared += 1
		_add(AfkRules.resolve(CampaignRules.first_clear_reward(stage), _cleared))
		_grow()


func _grow() -> void:
	_summon_all()
	_pick_core()
	_ascend_all()
	_release_useless()
	_pick_team()
	_level_team()


func _summon_all() -> void:
	var buy: int = floori(float(_wallet["crystal"]) / float(AfkRules.CRYSTALS_PER_SCROLL))
	_wallet["crystal"] = int(_wallet["crystal"]) - buy * AfkRules.CRYSTALS_PER_SCROLL
	_wallet["scroll"] = int(_wallet["scroll"]) + buy
	for kind: String in SummonRules.KINDS:
		var cur: String = str(SummonRules.CURRENCY[kind])
		while int(_wallet[cur]) >= 1:
			var count: int = 10 if int(_wallet[cur]) >= 10 else 1
			_wallet[cur] = int(_wallet[cur]) - count
			var res: Dictionary = SummonRules.roll(kind, count, int(_pity[kind]), _rng)
			_pity[kind] = int(res["pity"])
			_summons += count
			for r in res["rars"]:
				var p: Dictionary = GameData.make_summoned(int(r), _rng)
				p["lvl"] = 1
				_roster.append(p)


## The core: most reachable stars, then most stars now, then material at hand, then cap power.
func _pick_core() -> void:
	var pets: Array = _roster.duplicate()
	var has_mat: Dictionary = {}
	for p: Dictionary in pets:
		var n: int = 0
		for q: Dictionary in _roster:
			if AscendRules.is_material(p, q):
				n += 1
		has_mat[int(p["uid"])] = 1 if n > 0 else 0
	pets.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ka: Array = [AfkRules.max_stars(AfkRules.rarity_of(a)), AfkRules.stars_of(a),
			int(has_mat[int(a["uid"])]), _power_at_cap(a)]
		var kb: Array = [AfkRules.max_stars(AfkRules.rarity_of(b)), AfkRules.stars_of(b),
			int(has_mat[int(b["uid"])]), _power_at_cap(b)]
		for i in ka.size():
			if ka[i] != kb[i]:
				return ka[i] > kb[i]
		return int(a["uid"]) < int(b["uid"]))
	_core = pets.slice(0, GameData.TEAM_SIZE).map(func(p: Dictionary) -> int: return int(p["uid"]))


## Ascends the core, then the other team members with fodder of their own rarity only.
func _ascend_all() -> void:
	var blocked: Array = _core + _team_uids
	var targets: Array = _core.duplicate()
	for uid in _team_uids:
		if not uid in targets:
			targets.append(uid)
	for uid in targets:
		var p: Dictionary = _find(int(uid))
		if p.is_empty():
			continue
		var block: Array = blocked.duplicate()
		if not uid in _core:
			for q: Dictionary in _roster:
				if AfkRules.rarity_of(q) > AfkRules.rarity_of(p):
					block.append(int(q["uid"]))
		var pick: Dictionary = AscendRules.auto_pick(p, _roster, block)
		while not pick.is_empty():
			var used: Array = pick["material"] + pick["fodder"]
			_add(AscendRules.refund_of(_roster.filter(func(q: Dictionary) -> bool:
				return int(q["uid"]) in used)))
			_roster = _roster.filter(func(q: Dictionary) -> bool: return not int(q["uid"]) in used)
			p["stars"] = AfkRules.stars_of(p) + 1
			_ascends += 1
			pick = AscendRules.auto_pick(p, _roster, block)


## Releases every pet that is not in the core or the team and can feed neither.
func _release_useless() -> void:
	var targets: Array = []
	for uid in _core + _team_uids:
		var p: Dictionary = _find(int(uid))
		if not p.is_empty() and AscendRules.can_gain_star(p) and not p in targets:
			targets.append(p)
	var keep: Array = []
	for q: Dictionary in _roster:
		var uid: int = int(q["uid"])
		var useful: bool = uid in _core or uid in _team_uids
		for p: Dictionary in targets:
			useful = useful or AscendRules.is_material(p, q) or AscendRules.is_fodder(p, q)
		if useful:
			keep.append(q)
		else:
			_add(AfkRules.release_refund(q))
	_roster = keep


## The three pets strongest at their level cap fight; a pet leaving the team gets its levels back.
func _pick_team() -> void:
	var pets: Array = _roster.duplicate()
	pets.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var pa: int = _power_at_cap(a)
		var pb: int = _power_at_cap(b)
		if pa != pb:
			return pa > pb
		return int(a["uid"]) < int(b["uid"]))
	var new_team: Array = pets.slice(0, GameData.TEAM_SIZE).map(
		func(p: Dictionary) -> int: return int(p["uid"]))
	for uid in _team_uids:
		var p: Dictionary = _find(int(uid))
		if not p.is_empty() and not uid in new_team:
			_add(AfkRules.cost_range(1, int(p["lvl"])))
			p["lvl"] = 1
	_team_uids = new_team


func _level_team() -> void:
	var team: Array = _team()
	var spent_any: bool = true
	while spent_any:
		spent_any = false
		team.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["lvl"]) < int(b["lvl"]))
		for p: Dictionary in team:
			var lvl: int = int(p["lvl"])
			if lvl >= AfkRules.level_cap(p):
				continue
			var cost: Dictionary = AfkRules.level_cost(lvl)
			if int(_wallet["exp"]) >= int(cost["exp"]) and int(_wallet["custard"]) >= int(cost["custard"]):
				_wallet["exp"] = int(_wallet["exp"]) - int(cost["exp"])
				_wallet["custard"] = int(_wallet["custard"]) - int(cost["custard"])
				p["lvl"] = lvl + 1
				spent_any = true
			break


func _power_at_cap(p: Dictionary) -> int:
	var key: String = "%d_%d" % [int(p["uid"]), AfkRules.stars_of(p)]
	if not _cap_power.has(key):
		var at_cap: Dictionary = p.duplicate()
		at_cap["lvl"] = AfkRules.level_cap(p)
		_cap_power[key] = GameData.power(at_cap)
	return int(_cap_power[key])


func _team() -> Array:
	return _team_uids.map(func(uid: int) -> Dictionary: return _find(uid))


func _core_pets() -> Array:
	return _core.map(func(uid: int) -> Dictionary: return _find(uid))


func _find(uid: int) -> Dictionary:
	for p: Dictionary in _roster:
		if int(p["uid"]) == uid:
			return p
	return {}


func _describe(pets: Array) -> String:
	return ", ".join(pets.map(func(p: Dictionary) -> String:
		return "r%d %d* lv%d/%d" % [AfkRules.rarity_of(p), AfkRules.stars_of(p),
			int(p.get("lvl", 0)), AfkRules.level_cap(p)]))


func _add(got: Dictionary) -> void:
	for id in got:
		if _wallet.has(id):
			_wallet[id] = int(_wallet[id]) + int(got[id])
