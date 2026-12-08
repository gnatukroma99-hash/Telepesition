class_name GoalsState
extends RefCounted
## Goals transaction boundary. GameData only forwards calls and persists this optional block.

var read_day: Callable = HomeLife.today_key
var book: GoalsBook = GoalsBook.new()
var daily: GoalsDaily = GoalsDaily.new()
var mutagen_doses: int = 0
var counters: Dictionary = {}
var unlocked: Array[String] = []
var best_stars: Array[int] = []
var _needs_check: bool = true
var _awarding: bool = false
var _gift_notice_pending: bool = false


func _init() -> void:
	best_stars.resize(GameData.TRIALS.size())
	best_stars.fill(0)


func restore(raw: Variant, roster: Array) -> void:
	from_dict(GoalsCodec.object(raw))
	var known_legends: int = 0
	var known_supremes: int = 0
	for p: Dictionary in roster:
		book.record(p)
		known_legends += 1 if int(p.get("rar", 1)) >= 4 else 0
		known_supremes += 1 if bool(p.get("supreme", false)) else 0
	counters["legends"] = maxi(int(counters.get("legends", 0)), known_legends)
	counters["supremes"] = maxi(int(counters.get("supremes", 0)), known_supremes)


func refresh_day(game: Node) -> bool:
	var rolled: bool = _refresh(game)
	var ready: bool = _gift_notice_pending and daily.gift_ready()
	_gift_notice_pending = false
	if rolled or ready or _needs_check:
		publish(game)
	return ready


func breed_cost(mutagen: bool) -> int:
	return GameData.BREED_COST + (GameData.MUTAGEN_COST if mutagen and mutagen_doses == 0 else 0)


func use_dose(mutagen: bool) -> void:
	if mutagen and mutagen_doses > 0:
		mutagen_doses -= 1


func record(game: Node, kind: String, data: Dictionary = {}, p: Dictionary = {}) -> void:
	_refresh(game)
	if kind == "breed":
		book.begin_reveal()
	if kind == "breed" or kind == "mutate":
		book.record(p, kind == "breed")
	if kind == "breed":
		_count_pet(p)
	elif kind == "pet":
		_increment("pets", 1)
	elif kind == "chest":
		_increment("chests", 1)
	_increment("quests_done", daily.event(kind, data))
	publish(game)


## New pets from one summon: Pedia discoveries (GameData.discovery_of(uid) for each of them),
## legend counters and the «Призови» quest; publishes once.
func summoned(game: Node, pets: Array[Dictionary]) -> void:
	_refresh(game)
	book.begin_reveal()
	for p in pets:
		book.record(p, true)
		_count_pet(p)
	_increment("quests_done", daily.event("summon", {"count": pets.size()}))
	publish(game)


func battle(game: Node, won: bool, summary: Dictionary, enemy_count: int, trial: int) -> Dictionary:
	_refresh(game)
	var data: Dictionary = summary.duplicate(true)
	data["won"] = won
	data["en_count"] = maxi(1, int(data.get("en_count", enemy_count)))
	var flags: Array[bool] = [won, false, false]
	if not summary.is_empty():
		flags = BattleStars.flags(data)
	var stars: int = flags.count(true)
	var valid_trial: bool = trial >= 0 and trial < best_stars.size()
	var before: int = best_stars[trial] if valid_trial else -1
	if valid_trial:
		best_stars[trial] = maxi(before, stars)
	if not summary.is_empty():
		data["stars"] = stars
		_increment("crits", maxi(0, int(data.get("crits", 0))))
		_increment("ults", maxi(0, int(data.get("ults", 0))))
		if won:
			_increment("flawless_wins", 1 if flags[1] else 0)
			_increment("three_star_wins", 1 if stars == BattleStars.MAX_STARS else 0)
		_increment("quests_done", daily.event("battle", data))
	else:
		# Old callers know only the win: no inferred flawless win, KO, crit or quest stars.
		_increment("quests_done", daily.event("battle", {"won": won, "pl_lost": 1}))
	counters["win_streak"] = int(counters.get("win_streak", 0)) + 1 if won else 0
	counters["best_win_streak"] = maxi(
		int(counters.get("best_win_streak", 0)), int(counters["win_streak"])
	)
	publish(game)
	return {
		"stars": stars, "star_flags": flags, "en_count": int(data["en_count"]),
		"turn_limit": BattleStars.turn_limit(int(data["en_count"])),
		"best_stars": best_stars[trial] if valid_trial else -1,
		"new_best": valid_trial and stars > before,
	}


## Claims a quest, the login gift or a Pedia milestone; returns what was added to the wallet
## ({} = nothing to claim; the gift also has "day").
func claim(game: Node, kind: String, index: int = -1) -> Dictionary:
	var rolled: bool = _refresh(game)
	var raw: Dictionary = {}
	match kind:
		"quest": raw = daily.claim_quest(index)
		"gift":
			raw = daily.claim_gift()
			_gift_notice_pending = false
		"milestone": raw = book.claim()
	var got: Dictionary = {}
	if not raw.is_empty():
		got = game.grant(raw)
		if raw.has("day"):
			got["day"] = int(raw["day"])
	if not raw.is_empty() or rolled or _needs_check:
		publish(game)
	return got


func currency_changed(game: Node) -> void:
	var rich: Dictionary = Achievements.by_id("custard_rich")
	if not _awarding and not "custard_rich" in unlocked and int(game.custard) >= int(rich["goal"]):
		publish(game)


func trial_stars(index: int) -> int:
	return best_stars[index] if index >= 0 and index < best_stars.size() else 0


func achievement_stats(game: Node) -> Dictionary:
	var out: Dictionary = {}
	for key in Achievements.STAT_KEYS:
		out[key] = int(counters.get(key, 0))
	out.merge(book.stats(), true)
	var afk: AfkState = game.afk
	out["summons"] = afk.summons
	out["stages"] = afk.cleared
	out["chapters"] = floori(float(afk.cleared) / float(CampaignRules.PER_CHAPTER))
	out["wins"] = maxi(0, int(game.wins))
	out["custard"] = maxi(0, int(game.custard))
	out["best_login_streak"] = daily.best_streak
	for p: Dictionary in game.roster:
		out["max_lvl"] = maxi(int(out["max_lvl"]), int(p.get("lvl", 1)))
	return out


func publish(game: Node) -> void:
	if _awarding:
		return
	_awarding = true
	_needs_check = false
	var ids: Array[String] = Achievements.newly_unlocked(achievement_stats(game), unlocked)
	while not ids.is_empty():
		for id in ids:
			unlocked.append(id)
			game.grant(Achievements.reward(id))
			game.achievement_unlocked.emit(id)
		ids = Achievements.newly_unlocked(achievement_stats(game), unlocked)
	_awarding = false
	game.goals_changed.emit()
	game.save_game()


func to_dict() -> Dictionary:
	return {
		"book": book.to_dict(), "daily": daily.to_dict(), "mutagen_doses": mutagen_doses,
		"counters": counters.duplicate(), "unlocked": unlocked.duplicate(),
		"trial_stars": best_stars.duplicate(), "gift_notice_pending": _gift_notice_pending,
	}


func from_dict(raw: Dictionary) -> void:
	book.from_dict(GoalsCodec.object(raw.get("book")))
	daily.from_dict(GoalsCodec.object(raw.get("daily")))
	mutagen_doses = GoalsCodec.number(raw.get("mutagen_doses"))
	counters.clear()
	var saved_counters: Dictionary = GoalsCodec.object(raw.get("counters"))
	for key in Achievements.STAT_KEYS + ["win_streak"]:
		counters[key] = GoalsCodec.number(saved_counters.get(key))
	unlocked.clear()
	for id in GoalsCodec.array(raw.get("unlocked")):
		if id is String and not Achievements.by_id(id).is_empty() and not id in unlocked:
			unlocked.append(id)
	var saved_stars: Array = GoalsCodec.array(raw.get("trial_stars"))
	for index in best_stars.size():
		best_stars[index] = (
			mini(BattleStars.MAX_STARS, GoalsCodec.number(saved_stars[index]))
			if index < saved_stars.size() else 0
		)
	_needs_check = true
	_gift_notice_pending = GoalsCodec.flag(raw.get("gift_notice_pending")) and daily.gift_ready()


func _refresh(game: Node) -> bool:
	var today: String = GoalsCodec.day(read_day.call())
	if today <= daily.day_key:
		return false
	daily.refresh(today, game.team_units())
	_gift_notice_pending = daily.gift_ready()
	return true


func _increment(key: String, amount: int) -> void:
	counters[key] = int(counters.get(key, 0)) + amount


func _count_pet(p: Dictionary) -> void:
	_increment("legends", 1 if int(p.get("rar", 1)) >= 4 else 0)
	_increment("supremes", 1 if bool(p.get("supreme", false)) else 0)
