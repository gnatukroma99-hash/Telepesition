class_name Achievements
extends RefCounted
## Stage 6В shared rules (orchestrator): 28 achievements. Each one unlocks once, when
## stats[stat] >= goal, and adds its custard reward right away. GoalsState builds the stats
## (STAT_KEYS) from its counters and from GameData. Pure functions, no state.

## Every stat an achievement can read (GoalsState.achievement_stats() fills all of them).
const STAT_KEYS: Array[String] = [
	"bred", "legends", "supremes", "top_tier", "muts_found", "vars_found", "discovered",
	"wins", "best_win_streak", "solo_wins", "flawless_wins", "three_star_wins", "crits", "ults",
	"trials", "trial_stars", "max_lvl", "pets", "best_login_streak", "quests_done", "custard",
]
## id, name (n), description (d), stat, goal, custard reward, icon (UiIcons id). Display order.
const LIST: Array[Dictionary] = [
	{"id": "first_hybrid", "n": "Первый гибрид", "d": "Выведи первого гибрида",
		"stat": "bred", "goal": 1, "custard": 30, "icon": "breed"},
	{"id": "breeder", "n": "Селекционер", "d": "Выведи 25 гибридов",
		"stat": "bred", "goal": 25, "custard": 100, "icon": "breed"},
	{"id": "breed_master", "n": "Мастер селекции", "d": "Выведи 100 гибридов",
		"stat": "bred", "goal": 100, "custard": 300, "icon": "dna"},
	{"id": "first_legend", "n": "Первая лега", "d": "Получи легендарного питомца",
		"stat": "legends", "goal": 1, "custard": 100, "icon": "rar_4"},
	{"id": "supreme", "n": "Высшая лега", "d": "Получи Высшую легу",
		"stat": "supremes", "goal": 1, "custard": 300, "icon": "crown"},
	{"id": "tier_four", "n": "Четвёртая ступень", "d": "Выведи гибрида IV ступени",
		"stat": "top_tier", "goal": 4, "custard": 150, "icon": "dna"},
	{"id": "all_muts", "n": "Все мутации", "d": "Открой все 10 мутаций",
		"stat": "muts_found", "goal": 10, "custard": 250, "icon": "mutation"},
	{"id": "all_vars", "n": "Все окрасы", "d": "Открой все 7 окрасов",
		"stat": "vars_found", "goal": 7, "custard": 250, "icon": "art"},
	{"id": "book_half", "n": "Полкниги", "d": "Заполни Пузипедию наполовину",
		"stat": "discovered", "goal": 36, "custard": 200, "icon": "recipe"},
	{"id": "book_full", "n": "Вся Пузипедия", "d": "Открой всё в Пузипедии",
		"stat": "discovered", "goal": 72, "custard": 600, "icon": "recipe"},
	{"id": "first_win", "n": "Первая победа", "d": "Победи в бою",
		"stat": "wins", "goal": 1, "custard": 20, "icon": "swords"},
	{"id": "wins_50", "n": "Полсотни побед", "d": "Победи в 50 боях",
		"stat": "wins", "goal": 50, "custard": 150, "icon": "swords"},
	{"id": "wins_200", "n": "Чемпион арены", "d": "Победи в 200 боях",
		"stat": "wins", "goal": 200, "custard": 400, "icon": "trophy"},
	{"id": "streak_10", "n": "Десять подряд", "d": "Победи в 10 боях подряд",
		"stat": "best_win_streak", "goal": 10, "custard": 200, "icon": "speed"},
	{"id": "solo_vs_three", "n": "Один против троих", "d": "Победи одним бойцом трёх соперников",
		"stat": "solo_wins", "goal": 1, "custard": 250, "icon": "stat_atk"},
	{"id": "flawless", "n": "Без потерь", "d": "Победи, не потеряв ни одного бойца",
		"stat": "flawless_wins", "goal": 1, "custard": 50, "icon": "heal"},
	{"id": "three_stars", "n": "Три звезды", "d": "Получи три звезды в бою",
		"stat": "three_star_wins", "goal": 1, "custard": 60, "icon": "star"},
	{"id": "crits_100", "n": "Меткий удар", "d": "Нанеси 100 критов",
		"stat": "crits", "goal": 100, "custard": 150, "icon": "target"},
	{"id": "first_ult", "n": "Сила Высшей леги", "d": "Используй ульту Высшей леги",
		"stat": "ults", "goal": 1, "custard": 100, "icon": "ult"},
	{"id": "trial_one", "n": "Первое испытание", "d": "Пройди первое испытание",
		"stat": "trials", "goal": 1, "custard": 100, "icon": "flag"},
	{"id": "trials_all", "n": "Покоритель испытаний", "d": "Пройди все пять испытаний",
		"stat": "trials", "goal": 5, "custard": 500, "icon": "trophy"},
	{"id": "trial_stars", "n": "Звёздная лестница", "d": "Собери все 15 звёзд в испытаниях",
		"stat": "trial_stars", "goal": 15, "custard": 600, "icon": "star"},
	{"id": "level_30", "n": "Опытный боец", "d": "Подними питомца до 30 уровня",
		"stat": "max_lvl", "goal": 30, "custard": 150, "icon": "xp"},
	{"id": "level_60", "n": "Предел силы", "d": "Подними питомца до 60 уровня",
		"stat": "max_lvl", "goal": 60, "custard": 500, "icon": "xp"},
	{"id": "petting", "n": "Ласковые руки", "d": "Погладь питомцев 30 раз",
		"stat": "pets", "goal": 30, "custard": 60, "icon": "heart"},
	{"id": "login_week", "n": "Неделя вместе", "d": "Заходи в игру 7 дней подряд",
		"stat": "best_login_streak", "goal": 7, "custard": 200, "icon": "hourglass"},
	{"id": "quests_20", "n": "Исполнитель", "d": "Выполни 20 ежедневных заданий",
		"stat": "quests_done", "goal": 20, "custard": 200, "icon": "check"},
	{"id": "custard_rich", "n": "Кремовый магнат", "d": "Накопи 5000 пузи-крема",
		"stat": "custard", "goal": 5000, "custard": 100, "icon": "custard"},
]


static func by_id(id: String) -> Dictionary:
	for a: Dictionary in LIST:
		if str(a["id"]) == id:
			return a
	return {}


## Ids (in LIST order) whose goal the stats reach and that are not in `unlocked` yet.
static func newly_unlocked(stats: Dictionary, unlocked: Array) -> Array[String]:
	var out: Array[String] = []
	for a: Dictionary in LIST:
		var id: String = str(a["id"])
		if id in unlocked:
			continue
		if int(stats.get(str(a["stat"]), 0)) >= int(a["goal"]):
			out.append(id)
	return out


## [current, goal] for a progress bar (current clamped to the goal).
static func progress(a: Dictionary, stats: Dictionary) -> Array[int]:
	var goal: int = int(a.get("goal", 1))
	return [clampi(int(stats.get(str(a.get("stat", "")), 0)), 0, goal), goal]
