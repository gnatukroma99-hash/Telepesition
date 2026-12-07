class_name TutorialSteps
extends RefCounted
## The first-launch tutorial: four steps, each pointing at one control (tagged with CoachTarget).
## While the step's tab is not open, the finger points at that tab's button instead.
## GameData.tutorial_step keeps the progress (DONE = finished or skipped).

const DONE: int = 4
const SKIP_TEXT: String = "Пропустить обучение"
const STEPS: Array[Dictionary] = [
	{
		"id": "team", "tab": "home", "target": "team", "button": "Дальше",
		"title": "Твоя команда",
		"text": "Эти трое выходят в бой по очереди. Нажми на питомца в списке ниже, "
			+ "чтобы рассмотреть его или поставить в команду.",
	},
	{
		"id": "battle", "tab": "arena", "target": "fight", "button": "",
		"title": "Первый бой",
		"text": "Пора проверить команду! Открой Арену и нажми «В бой», "
			+ "а в бою выбирай навык на каждый ход.",
	},
	{
		"id": "breed", "tab": "lab", "target": "breed", "button": "",
		"title": "Первое скрещивание",
		"text": "Два питомца дают нового гибрида со стихиями родителей. "
			+ "Открой Лабораторию и нажми «Скрестить».",
	},
	{
		"id": "goal", "tab": "supremes", "target": "legends", "button": "Понятно",
		"title": "Главная цель",
		"text": "Собери Высших лег, самых сильных Телепузиков. У каждой свой рецепт: "
			+ "две стихии и нужная ступень. Нажми на карточку, чтобы его увидеть.",
	},
]


static func count() -> int:
	return STEPS.size()


static func step(i: int) -> Dictionary:
	if i < 0 or i >= STEPS.size():
		return {}
	return STEPS[i]


## «Шаг 2 из 4».
static func header(i: int) -> String:
	return "Шаг %d из %d" % [clampi(i + 1, 1, STEPS.size()), STEPS.size()]


## The CoachTarget id the finger points at: the step's control on its tab, else the tab button.
static func route_target(i: int, current_tab: String) -> String:
	var s: Dictionary = step(i)
	if s.is_empty():
		return ""
	if current_tab != str(s["tab"]):
		return CoachTarget.tab_id(str(s["tab"]))
	return str(s["target"])
