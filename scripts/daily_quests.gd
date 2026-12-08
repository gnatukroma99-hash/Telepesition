class_name DailyQuests
extends RefCounted
## Shared rules (orchestrator; stage 6В, AFK-1 pool): three daily quests from a pool and the
## login-streak gift. Pure functions; the state (today's quests, the streak) lives in GoalsState.
## A day's quests are picked once, deterministically from the local day key and the team's
## elements, then stored. Only Поход battles count (practice never does), won or lost, so a quest
## never needs progress the player cannot make. Rewards are raw (AfkRules.resolve: "loot_min" =
## minutes of chest loot at the current rates).

const PER_DAY: int = 3
## At most this many quests of one group per day.
const MAX_PER_GROUP: int = 2
## kind -> goal, raw reward and group.
const POOL: Dictionary = {
	"battle": {"goal": 3, "reward": {"loot_min": 30, "crystal": 20}, "group": "campaign"},
	"win_element": {"goal": 1, "reward": {"loot_min": 30, "crystal": 20}, "group": "campaign"},
	"crit": {"goal": 3, "reward": {"loot_min": 30, "crystal": 20}, "group": "campaign"},
	"chest": {"goal": 1, "reward": {"loot_min": 20, "crystal": 20}, "group": "idle"},
	"fast": {"goal": 1, "reward": {"crystal": 40}, "group": "idle"},
	"summon": {"goal": 2, "reward": {"loot_min": 20, "crystal": 50}, "group": "summon"},
	"level_up": {"goal": 5, "reward": {"loot_min": 40, "crystal": 10}, "group": "home"},
	"pet": {"goal": 3, "reward": {"loot_min": 20, "crystal": 10}, "group": "home"},
}
## Fixed order for the deterministic shuffle (Dictionary order must not matter).
const KINDS: Array[String] = [
	"battle", "win_element", "crit", "chest", "fast", "summon", "level_up", "pet",
]
## «навыком Тени»: element names (GameData.ELEMENTS order) in the instrumental phrase.
const ELEMENT_GEN: Array[String] = [
	"Пламени", "Воды", "Флоры", "Молнии", "Льда", "Ветра", "Земли", "Света", "Тени", "Космоса",
]
## Login streak: day n of the streak gets STREAK_GIFTS[(n - 1) % 7] (raw), growing to a big 7th day.
const STREAK_GIFTS: Array[Dictionary] = [
	{"crystal": 50},
	{"scroll": 1},
	{"loot_min": 60, "crystal": 80},
	{"scroll": 1, "crystal": 50},
	{"loot_min": 120, "crystal": 100},
	{"scroll": 2},
	{"scroll": 3, "star_scroll": 1},
]


## Today's quests: [{"kind", "el", "goal", "progress", "claimed"}] x PER_DAY. team_elements: element
## ids of the team (the «навыком X» quest only asks for an element the team has).
static func generate(day_key: String, team_elements: Array[int]) -> Array[Dictionary]:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("tubby_quests_" + day_key)
	var kinds: Array[String] = KINDS.duplicate()
	for i in range(kinds.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var tmp: String = kinds[i]
		kinds[i] = kinds[j]
		kinds[j] = tmp
	var per_group: Dictionary = {}
	var out: Array[Dictionary] = []
	for kind in kinds:
		var group: String = str(POOL[kind]["group"])
		if int(per_group.get(group, 0)) >= MAX_PER_GROUP:
			continue
		per_group[group] = int(per_group.get(group, 0)) + 1
		var el: int = -1
		if kind == "win_element":
			el = rng.randi_range(0, ELEMENT_GEN.size() - 1)
			if not team_elements.is_empty():
				el = team_elements[rng.randi_range(0, team_elements.size() - 1)]
		out.append({
			"kind": kind, "el": el, "goal": int(POOL[kind]["goal"]), "progress": 0, "claimed": false,
		})
		if out.size() >= PER_DAY:
			break
	return out


## Adds an event to the quests (changes them in place) and returns the indices that became complete.
## Events: "battle" (a BattleTally summary + "won"), "chest", "fast", "summon" ({"count": n}),
## "level_up" ({} or {"levels": n}), "pet".
static func add_event(quests: Array, event: String, data: Dictionary) -> Array[int]:
	var done_now: Array[int] = []
	for i in quests.size():
		var q: Dictionary = quests[i]
		var goal: int = int(q.get("goal", 1))
		var progress: int = int(q.get("progress", 0))
		if progress >= goal:
			continue
		var inc: int = _increment(q, event, data)
		if inc <= 0:
			continue
		q["progress"] = mini(goal, progress + inc)
		if int(q["progress"]) >= goal:
			done_now.append(i)
	return done_now


static func is_complete(q: Dictionary) -> bool:
	return int(q.get("progress", 0)) >= int(q.get("goal", 1))


static func can_claim(q: Dictionary) -> bool:
	return is_complete(q) and not bool(q.get("claimed", false))


## The raw reward of a quest (AfkRules.resolve turns it into currencies).
static func reward(q: Dictionary) -> Dictionary:
	var cfg: Dictionary = POOL.get(str(q.get("kind", "")), {})
	return (cfg.get("reward", {}) as Dictionary).duplicate()


## The quest line shown to the player, e.g. «Проведи 3 боя в Походе», «Призови 2 питомцев».
static func text(q: Dictionary) -> String:
	var goal: int = int(q.get("goal", 1))
	var out: String = ""
	match str(q.get("kind", "")):
		"battle":
			out = "Проведи %d %s в Походе" % [goal, RuPlural.pick(goal, "бой", "боя", "боёв")]
		"win_element":
			var el: int = clampi(int(q.get("el", 0)), 0, ELEMENT_GEN.size() - 1)
			out = "Победи соперника навыком " + ELEMENT_GEN[el]
		"crit":
			out = "Нанеси " + RuPlural.count(goal, "крит", "крита", "критов")
		"chest":
			out = "Забери добычу из сундука"
		"fast":
			out = "Сходи в быстрый поход"
		"summon":
			out = "Призови " + RuPlural.count(goal, "питомца", "питомцев", "питомцев")
		"level_up":
			out = "Повысь уровень питомцам " + RuPlural.count(goal, "раз", "раза", "раз")
		"pet":
			out = "Погладь питомцев " + RuPlural.count(goal, "раз", "раза", "раз")
	return out


## Streak after logging in on `today` ("YYYY-MM-DD" keys): +1 after yesterday, kept on the same day
## or when the clock went back, otherwise a new streak of 1.
static func next_streak(last_day: String, today: String, streak: int) -> int:
	if last_day.is_empty():
		return 1
	if today <= last_day:
		return maxi(1, streak)
	if previous_day(today) == last_day:
		return maxi(1, streak) + 1
	return 1


static func gift_for(streak: int) -> Dictionary:
	var g: Dictionary = STREAK_GIFTS[(maxi(1, streak) - 1) % STREAK_GIFTS.size()]
	return g.duplicate()


## The day before a "YYYY-MM-DD" key (calendar arithmetic in UTC, no time zone involved).
static func previous_day(day_key: String) -> String:
	var parts: PackedStringArray = day_key.split("-")
	if parts.size() != 3:
		return ""
	var unix: int = Time.get_unix_time_from_datetime_dict({
		"year": int(parts[0]), "month": int(parts[1]), "day": int(parts[2]),
		"hour": 12, "minute": 0, "second": 0,
	})
	return HomeLife.day_key_of(Time.get_date_dict_from_unix_time(unix - 86400))


static func _increment(q: Dictionary, event: String, data: Dictionary) -> int:
	var kind: String = str(q.get("kind", ""))
	var inc: int = 0
	match [event, kind]:
		["battle", "battle"], ["chest", "chest"], ["fast", "fast"], ["pet", "pet"]:
			inc = 1
		["battle", "crit"]:
			inc = int(data.get("crits", 0))
		["battle", "win_element"]:
			inc = (data.get("ko_elements", []) as Array).count(int(q.get("el", -1)))
		["summon", "summon"]:
			inc = maxi(1, int(data.get("count", 1)))
		["level_up", "level_up"]:
			inc = maxi(1, int(data.get("levels", 1)))
	return inc
