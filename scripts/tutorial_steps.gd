class_name TutorialSteps
extends RefCounted
## The first-launch tutorial (AFK-1): five steps, each pointing at one control (tagged with
## CoachTarget). While the step's tab is not open, the finger points at that tab's button instead.
## GameData.tutorial_step keeps the progress (DONE = finished or skipped). IntroFlow advances the
## steps: a Поход battle starts, the chest is claimed, a summon happens, a pet levels up, the
## Supreme Legend card opens.

const DONE: int = 5
const SKIP_TEXT: String = "Пропустить обучение"
const STEPS: Array[Dictionary] = [
	{
		"id": "battle", "tab": "arena", "target": "fight", "button": "",
		"title": "Первый поход",
		"text": "Открой Поход и нажми «В бой». Питомцы сражаются сами, "
			+ "а бой можно ускорить.",
	},
	{
		"id": "chest", "tab": "arena", "target": "chest", "button": "",
		"title": "Сундук с добычей",
		"text": "Пока ты в походе или отдыхаешь, сундук копит пузи-крем, опыт и свитки. "
			+ "Нажми на него и забери добычу.",
	},
	{
		"id": "summon", "tab": "lab", "target": "summon", "button": "",
		"title": "Призыв",
		"text": "Свитки призывают новых питомцев. Призови десять сразу: "
			+ "среди них точно будет Эпический.",
	},
	{
		"id": "level", "tab": "home", "target": "level_up", "button": "",
		"title": "Улучшение",
		"text": "Опыт и пузи-крем поднимают уровень. Выбери питомца и нажми «Улучшить».",
	},
	{
		"id": "goal", "tab": "supremes", "target": "legends", "button": "Понятно",
		"title": "Главная цель",
		"text": "Собери Высших лег: они редко выпадают в призыве и охраняют главы Похода. "
			+ "Нажми на карточку, чтобы узнать больше.",
	},
]


static func count() -> int:
	return STEPS.size()


static func step(i: int) -> Dictionary:
	if i < 0 or i >= STEPS.size():
		return {}
	return STEPS[i]


## «Шаг 2 из 5».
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
