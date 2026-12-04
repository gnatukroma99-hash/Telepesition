class_name DailyQuests
extends RefCounted
## Stage 6В shared rules (orchestrator): three daily quests from a pool and the login-streak gift.
## Pure functions; the state (today's quests, the streak) lives in GoalsState. A day's quests are
## picked once, deterministically from the local day key and the team's elements, then stored.
## Practice battles never count.

const PER_DAY: int = 3
## At most this many quests of one group per day.
const MAX_PER_GROUP: int = 2
## kind -> goal, reward and group. Rewards are custard plus free mutagen doses.
const POOL: Dictionary = {
	"win": {"goal": 3, "custard": 50, "mutagen": 0, "group": "battle"},
	"win_element": {"goal": 1, "custard": 60, "mutagen": 1, "group": "battle"},
	"flawless": {"goal": 1, "custard": 70, "mutagen": 1, "group": "battle"},
	"stars": {"goal": 6, "custard": 60, "mutagen": 1, "group": "battle"},
	"crit": {"goal": 3, "custard": 50, "mutagen": 0, "group": "battle"},
	"breed": {"goal": 2, "custard": 40, "mutagen": 1, "group": "lab"},
	"breed_mutagen": {"goal": 1, "custard": 50, "mutagen": 1, "group": "lab"},
	"mutate": {"goal": 1, "custard": 60, "mutagen": 0, "group": "lab"},
	"pet": {"goal": 5, "custard": 40, "mutagen": 0, "group": "home"},
	"level_up": {"goal": 1, "custard": 50, "mutagen": 0, "group": "home"},
}
## Fixed order for the deterministic shuffle (Dictionary order must not matter).
const KINDS: Array[String] = [
	"win", "win_element", "flawless", "stars", "crit",
	"breed", "breed_mutagen", "mutate", "pet", "level_up",
]
## «навыком Тени»: element names (GameData.ELEMENTS order) in the instrumental phrase.
const ELEMENT_GEN: Array[String] = [
	"Пламени", "Воды", "Флоры", "Молнии", "Льда", "Ветра", "Земли", "Света", "Тени", "Космоса",
]
## Login streak: day n of the streak gets STREAK_GIFTS[(n - 1) % 7], growing to a big 7th day.
const STREAK_GIFTS: Array[Dictionary] = [
	{"custard": 30, "mutagen": 0},
	{"custard": 40, "mutagen": 0},
	{"custard": 50, "mutagen": 1},
	{"custard": 60, "mutagen": 0},
	{"custard": 80, "mutagen": 1},
	{"custard": 100, "mutagen": 1},
	{"custard": 150, "mutagen": 2},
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
## Events: "battle" (a BattleTally summary + "stars"), "breed" ({"mutagen": bool}), "mutate", "pet",
## "level_up" ({} or {"levels": n}).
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


static func reward(q: Dictionary) -> Dictionary:
	var cfg: Dictionary = POOL.get(str(q.get("kind", "")), {})
	return {"custard": int(cfg.get("custard", 0)), "mutagen": int(cfg.get("mutagen", 0))}


## The quest line shown to the player, e.g. «Выведи 2 гибрида», «Победи соперника навыком Тени».
static func text(q: Dictionary) -> String:
	var goal: int = int(q.get("goal", 1))
	var out: String = ""
	match str(q.get("kind", "")):
		"win":
			out = "Победи в %d %s" % [goal, RuPlural.pick(goal, "бою", "боях", "боях")]
		"win_element":
			var el: int = clampi(int(q.get("el", 0)), 0, ELEMENT_GEN.size() - 1)
			out = "Победи соперника навыком " + ELEMENT_GEN[el]
		"flawless":
			out = "Победи, не потеряв ни одного бойца"
		"stars":
			out = "Собери в боях " + RuPlural.count(goal, "звезду", "звезды", "звёзд")
		"crit":
			out = "Нанеси " + RuPlural.count(goal, "крит", "крита", "критов")
		"breed":
			out = "Выведи " + RuPlural.count(goal, "гибрида", "гибрида", "гибридов")
		"breed_mutagen":
			out = "Скрести питомцев с мутагеном"
		"mutate":
			out = "Добавь или измени мутацию питомцу"
		"pet":
			out = "Погладь питомцев " + RuPlural.count(goal, "раз", "раза", "раз")
		"level_up":
			out = "Повысь уровень любому питомцу"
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
	var won: bool = bool(data.get("won", false))
	var inc: int = 0
	match [event, kind]:
		["battle", "win"]:
			inc = 1 if won else 0
		["battle", "flawless"]:
			inc = 1 if won and int(data.get("pl_lost", 0)) <= 0 else 0
		["battle", "stars"]:
			inc = int(data.get("stars", 0))
		["battle", "crit"]:
			inc = int(data.get("crits", 0))
		["battle", "win_element"]:
			inc = (data.get("ko_elements", []) as Array).count(int(q.get("el", -1)))
		["breed", "breed"]:
			inc = 1
		["breed", "breed_mutagen"]:
			inc = 1 if bool(data.get("mutagen", false)) else 0
		["mutate", "mutate"], ["pet", "pet"]:
			inc = 1
		["level_up", "level_up"]:
			inc = maxi(1, int(data.get("levels", 1)))
	return inc
