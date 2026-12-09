extends "res://tests/test_case.gd"
## AFK-1 balance: a simulated daily player (four short visits a day) from a new game. Each visit
## claims the chest, takes the daily rewards once a day, summons with every scroll (and crystals),
## keeps the three best pets in the team (a replaced pet is released: everything comes back),
## levels the team evenly and pushes the Поход (three tries per stage per visit). Battles are
## BattleRules.simulate_battle, so the real battle rules decide. The run must never stall for more
## than MAX_STALL_H hours before the end of chapter 4 and must reach it within MAX_DAYS days.

const VISITS_H: Array[float] = [8.0, 12.5, 18.0, 22.0]
const TRIES: int = 3
const TARGET_STAGE: int = 80
const MAX_STALL_H: float = 24.0
const MAX_DAYS: int = 12
## Daily quests and gift on average (three quests + the streak gift; achievements not counted).
const DAILY_RAW: Dictionary = {"loot_min": 100, "crystal": 110, "scroll": 1}

var _wallet: Dictionary = {}
var _frac: Dictionary = {"scroll": 0.0, "crystal": 0.0}
var _cleared: int = 0
var _roster: Array = []
var _rng: RandomNumberGenerator
var _pity: int = 0
var _summons: int = 0


func test_daily_player_reaches_chapter_four() -> void:
	for seed_v in [20260608, 7, 4242, 31337, 555]:
		var lines: Array[String] = simulate(MAX_DAYS, seed_v)
		for line in lines:
			info("seed %d: %s" % [seed_v, line])
		ok(_cleared >= TARGET_STAGE, "chapter 4 cleared within %d days (got %s)" % [
			MAX_DAYS, CampaignRules.label(mini(_cleared, CampaignRules.TOTAL - 1))])


## Runs the player for `days` days; returns readable lines (chapter times, stalls, the team).
func simulate(days: int, seed_v: int) -> Array[String]:
	# Passives and looks of new pets use the global RNG: pin it so every run is the same.
	seed(seed_v)
	_rng = make_rng(seed_v)
	_wallet = AfkRules.START_WALLET.duplicate()
	_cleared = 0
	_pity = 0
	_summons = 0
	_roster = []
	_frac = {"scroll": 0.0, "crystal": 0.0}
	for e in GameData.START_FOUNDERS:
		var f: Dictionary = GameData.make_founder_instance(GameData.FOUNDERS[e])
		f["lvl"] = 1
		_roster.append(f)
	var out: Array[String] = []
	var chest_min: float = float(AfkRules.START_CHEST_MIN)
	var last_visit_h: float = 0.0
	var last_clear_h: float = 0.0
	var worst_stall: float = 0.0
	var worst_at: String = ""
	var chapter_h: Dictionary = {}
	var t_h: float = 0.0
	for day in days:
		for v in VISITS_H.size():
			t_h = float(day) * 24.0 + VISITS_H[v]
			if day == 0 and v == 0:
				t_h = 0.0
			chest_min = minf(float(AfkRules.CHEST_CAP_MIN), chest_min + (t_h - last_visit_h) * 60.0)
			last_visit_h = t_h
			_add(AfkRules.loot(_cleared, chest_min))
			var per_min: Dictionary = AfkRules.loot_per_min(_cleared)
			for id in _frac:
				_frac[id] = float(_frac[id]) + float(per_min[id]) * chest_min
				var whole: int = floori(float(_frac[id]) + 0.000001)
				_frac[id] = float(_frac[id]) - float(whole)
				_wallet[id] = int(_wallet[id]) + whole
			chest_min = 0.0
			if v == 0:
				_add(AfkRules.resolve(DAILY_RAW, _cleared))
				_add(AfkRules.loot(_cleared, float(AfkRules.FAST_LOOT_MIN)))
			var before: int = _cleared
			_visit()
			if _cleared > before:
				var stall: float = t_h - last_clear_h
				if stall > worst_stall and before < TARGET_STAGE:
					worst_stall = stall
					worst_at = CampaignRules.label(before)
				last_clear_h = t_h
				for s in range(before, _cleared):
					if CampaignRules.index_in_chapter(s) == CampaignRules.FINAL_INDEX:
						chapter_h[CampaignRules.chapter_of(s)] = t_h
	for c in chapter_h:
		var h: float = float(chapter_h[c])
		out.append("chapter %d cleared at %.1f h (day %d)" % [c, h, int(h / 24.0) + 1])
	var reached: String = CampaignRules.label(mini(_cleared, CampaignRules.TOTAL - 1))
	out.append("reached %s after %d days, summons %d" % [reached, days, _summons])
	out.append("worst stall before 5-1: %.1f h at %s" % [worst_stall, worst_at])
	var team: Array = _team()
	out.append("team: " + ", ".join(team.map(func(p: Dictionary) -> String:
		return "r%d lv%d" % [AfkRules.rarity_of(p), int(p["lvl"])])))
	ok(worst_stall <= MAX_STALL_H, "no stall over %.0f h before 5-1 (%.1f at %s)" % [
		MAX_STALL_H, worst_stall, worst_at])
	return out


func _visit() -> void:
	_summon_all()
	_level_team()
	var guard: int = 0
	while _cleared < CampaignRules.TOTAL and guard < 40:
		guard += 1
		var won: bool = false
		var enemies: Array = GameData.campaign_enemies(_cleared)
		var team: Array = _team()
		# Three tries in the usual order, then one try in each other order of the three.
		var orders: Array = [[0, 1, 2], [0, 1, 2], [0, 1, 2], [0, 2, 1], [1, 0, 2], [1, 2, 0],
			[2, 0, 1], [2, 1, 0]]
		for order in orders.slice(0, TRIES + 5):
			var line_up: Array = (order as Array).map(func(i: int) -> Dictionary: return team[i])
			if bool(BattleRules.simulate_battle(line_up, enemies, _rng)["won"]):
				won = true
				break
		if not won:
			return
		var stage: int = _cleared
		_cleared += 1
		_add(AfkRules.resolve(CampaignRules.first_clear_reward(stage), _cleared))
		_summon_all()
		_level_team()


func _summon_all() -> void:
	var buy: int = floori(float(_wallet["crystal"]) / float(AfkRules.CRYSTALS_PER_SCROLL))
	_wallet["crystal"] = int(_wallet["crystal"]) - buy * AfkRules.CRYSTALS_PER_SCROLL
	_wallet["scroll"] = int(_wallet["scroll"]) + buy
	while int(_wallet["scroll"]) >= 1:
		var count: int = 10 if int(_wallet["scroll"]) >= 10 else 1
		_wallet["scroll"] = int(_wallet["scroll"]) - count
		var res: Dictionary = SummonRules.roll("normal", count, _pity, _rng)
		_pity = int(res["pity"])
		_summons += count
		for r in res["rars"]:
			_roster.append(GameData.make_summoned(int(r), _rng))
	# Keep the best three (the team); the others are released (their levels come back).
	_roster.sort_custom(_better)
	while _roster.size() > GameData.TEAM_SIZE:
		var gone: Dictionary = _roster.pop_back()
		_add(AfkRules.release_refund(gone))


func _team() -> Array:
	_roster.sort_custom(_better)
	return _roster.slice(0, GameData.TEAM_SIZE)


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


func _add(got: Dictionary) -> void:
	for id in got:
		if _wallet.has(id):
			_wallet[id] = int(_wallet[id]) + int(got[id])


## Higher rarity first, then the higher level.
static func _better(a: Dictionary, b: Dictionary) -> bool:
	var ra: int = AfkRules.rarity_of(a)
	var rb: int = AfkRules.rarity_of(b)
	if ra != rb:
		return ra > rb
	return int(a["lvl"]) > int(b["lvl"])
