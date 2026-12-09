class_name Achievements
extends RefCounted
## Shared rules (orchestrator; stage 6В, AFK-1/2 list): 39 achievements. Each one unlocks once, when
## stats[stat] >= goal, and adds its raw reward right away (crystals, summon scrolls, star scrolls).
## GoalsState builds the stats (STAT_KEYS) from its counters and from GameData. Pure functions.

## Every stat an achievement can read (GoalsState.achievement_stats() fills all of them).
const STAT_KEYS: Array[String] = [
	"summons", "legends", "supremes", "top_tier", "muts_found", "vars_found", "discovered",
	"wins", "stages", "chapters", "best_win_streak", "flawless_wins", "three_star_wins", "crits",
	"ults", "max_lvl", "pets", "best_login_streak", "quests_done", "chests", "custard",
	"ascends", "max_stars",
]
## id, name (n), description (d), stat, goal, raw reward, icon (UiIcons id). Display order.
const LIST: Array[Dictionary] = [
	{"id": "first_summon", "n": "Первый призыв", "d": "Призови питомца",
		"stat": "summons", "goal": 1, "reward": {"crystal": 30}, "icon": "scroll"},
	{"id": "summons_50", "n": "Знаток свитков", "d": "Призови 50 питомцев",
		"stat": "summons", "goal": 50, "reward": {"scroll": 2}, "icon": "scroll"},
	{"id": "summons_200", "n": "Мастер призыва", "d": "Призови 200 питомцев",
		"stat": "summons", "goal": 200, "reward": {"scroll": 5}, "icon": "scroll"},
	{"id": "first_legend", "n": "Первая легенда", "d": "Получи Легендарного питомца",
		"stat": "legends", "goal": 1, "reward": {"crystal": 100}, "icon": "rar_4"},
	{"id": "supreme", "n": "Высшая лега", "d": "Получи Высшую легу",
		"stat": "supremes", "goal": 1, "reward": {"crystal": 300}, "icon": "crown"},
	{"id": "tier_four", "n": "Четвёртая ступень", "d": "Получи питомца IV ступени",
		"stat": "top_tier", "goal": 4, "reward": {"crystal": 100}, "icon": "dna"},
	{"id": "all_muts", "n": "Все мутации", "d": "Открой все 10 мутаций",
		"stat": "muts_found", "goal": 10, "reward": {"scroll": 2}, "icon": "mutation"},
	{"id": "all_vars", "n": "Все окрасы", "d": "Открой все 7 окрасов",
		"stat": "vars_found", "goal": 7, "reward": {"scroll": 2}, "icon": "art"},
	{"id": "book_half", "n": "Коллекционер", "d": "Заполни половину Пузипедии",
		"stat": "discovered", "goal": 39, "reward": {"scroll": 2}, "icon": "recipe"},
	{"id": "book_full", "n": "Вся Пузипедия", "d": "Открой всё в Пузипедии",
		"stat": "discovered", "goal": 77, "reward": {"star_scroll": 1}, "icon": "recipe"},
	{"id": "first_win", "n": "Первая победа", "d": "Пройди первый этап Похода",
		"stat": "stages", "goal": 1, "reward": {"crystal": 20}, "icon": "flag"},
	{"id": "chapter_1", "n": "Холмы позади", "d": "Пройди главу 1 Похода",
		"stat": "chapters", "goal": 1, "reward": {"scroll": 1, "crystal": 50}, "icon": "flag"},
	{"id": "chapter_2", "n": "Через цветочный лес", "d": "Пройди главу 2 Похода",
		"stat": "chapters", "goal": 2, "reward": {"scroll": 1, "crystal": 80}, "icon": "flag"},
	{"id": "chapter_3", "n": "Сладкая фабрика", "d": "Пройди главу 3 Похода",
		"stat": "chapters", "goal": 3, "reward": {"scroll": 2, "crystal": 100}, "icon": "flag"},
	{"id": "chapter_4", "n": "Сквозь огонь", "d": "Пройди главу 4 Похода",
		"stat": "chapters", "goal": 4, "reward": {"scroll": 2, "crystal": 150}, "icon": "flag"},
	{"id": "chapter_6", "n": "Укротитель грозы", "d": "Пройди главу 6 Похода",
		"stat": "chapters", "goal": 6, "reward": {"scroll": 3, "crystal": 200}, "icon": "flag"},
	{"id": "chapter_8", "n": "Сияющий путь", "d": "Пройди главу 8 Похода",
		"stat": "chapters", "goal": 8, "reward": {"star_scroll": 1, "crystal": 300}, "icon": "flag"},
	{"id": "chapter_10", "n": "Звёздный берег", "d": "Пройди главу 10 Похода",
		"stat": "chapters", "goal": 10, "reward": {"star_scroll": 1, "crystal": 400},
		"icon": "flag"},
	{"id": "chapter_12", "n": "Небесный Супердом", "d": "Пройди весь Поход",
		"stat": "chapters", "goal": 12, "reward": {"star_scroll": 2, "crystal": 1000},
		"icon": "trophy"},
	{"id": "streak_10", "n": "Десять подряд", "d": "Победи в 10 боях подряд",
		"stat": "best_win_streak", "goal": 10, "reward": {"crystal": 150}, "icon": "speed"},
	{"id": "flawless", "n": "Без потерь", "d": "Победи, не потеряв ни одного бойца",
		"stat": "flawless_wins", "goal": 1, "reward": {"crystal": 50}, "icon": "heal"},
	{"id": "three_stars", "n": "Три звезды", "d": "Получи три звезды в бою",
		"stat": "three_star_wins", "goal": 1, "reward": {"crystal": 60}, "icon": "star"},
	{"id": "crits_100", "n": "Меткий глаз", "d": "Нанеси 100 критов",
		"stat": "crits", "goal": 100, "reward": {"crystal": 150}, "icon": "target"},
	{"id": "first_ult", "n": "Сила Высшей леги", "d": "Используй ульту Высшей леги",
		"stat": "ults", "goal": 1, "reward": {"crystal": 100}, "icon": "ult"},
	{"id": "level_20", "n": "Подрастаем", "d": "Подними питомца до 20 уровня",
		"stat": "max_lvl", "goal": 20, "reward": {"crystal": 50}, "icon": "xp"},
	{"id": "level_40", "n": "Крепкий боец", "d": "Подними питомца до 40 уровня",
		"stat": "max_lvl", "goal": 40, "reward": {"crystal": 100}, "icon": "xp"},
	{"id": "level_60", "n": "Опытный боец", "d": "Подними питомца до 60 уровня",
		"stat": "max_lvl", "goal": 60, "reward": {"scroll": 1}, "icon": "xp"},
	{"id": "level_80", "n": "Мастер Супердома", "d": "Подними питомца до 80 уровня",
		"stat": "max_lvl", "goal": 80, "reward": {"scroll": 2}, "icon": "xp"},
	{"id": "level_120", "n": "Живая легенда", "d": "Подними питомца до 120 уровня",
		"stat": "max_lvl", "goal": 120, "reward": {"star_scroll": 1}, "icon": "xp"},
	{"id": "first_ascend", "n": "Первое вознесение", "d": "Вознеси питомца",
		"stat": "ascends", "goal": 1, "reward": {"crystal": 100}, "icon": "star"},
	{"id": "stars_6", "n": "Шесть звёзд", "d": "Вознеси питомца до 6 звёзд",
		"stat": "max_stars", "goal": 6, "reward": {"scroll": 2}, "icon": "star"},
	{"id": "stars_7", "n": "Семь звёзд", "d": "Вознеси питомца до 7 звёзд",
		"stat": "max_stars", "goal": 7, "reward": {"star_scroll": 1}, "icon": "star"},
	{"id": "ascends_25", "n": "Мастер вознесения", "d": "Вознеси питомцев 25 раз",
		"stat": "ascends", "goal": 25, "reward": {"scroll": 3}, "icon": "star"},
	{"id": "petting", "n": "Ласковые руки", "d": "Погладь питомцев 30 раз",
		"stat": "pets", "goal": 30, "reward": {"crystal": 60}, "icon": "heart"},
	{"id": "login_week", "n": "Неделя вместе", "d": "Заходи в игру 7 дней подряд",
		"stat": "best_login_streak", "goal": 7, "reward": {"scroll": 2}, "icon": "hourglass"},
	{"id": "quests_20", "n": "Исполнитель", "d": "Выполни 20 ежедневных заданий",
		"stat": "quests_done", "goal": 20, "reward": {"scroll": 1, "crystal": 100}, "icon": "check"},
	{"id": "chests_10", "n": "Хозяин сундука", "d": "Забери добычу из сундука 10 раз",
		"stat": "chests", "goal": 10, "reward": {"crystal": 100}, "icon": "hourglass"},
	{"id": "chests_100", "n": "Сундук не пустеет", "d": "Забери добычу из сундука 100 раз",
		"stat": "chests", "goal": 100, "reward": {"scroll": 3}, "icon": "hourglass"},
	{"id": "custard_rich", "n": "Кремовый магнат", "d": "Накопи 50 000 пузи-крема",
		"stat": "custard", "goal": 50000, "reward": {"crystal": 100}, "icon": "custard"},
]


static func by_id(id: String) -> Dictionary:
	for a: Dictionary in LIST:
		if str(a["id"]) == id:
			return a
	return {}


## Raw reward of an achievement ({} for an unknown id).
static func reward(id: String) -> Dictionary:
	return (by_id(id).get("reward", {}) as Dictionary).duplicate()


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
