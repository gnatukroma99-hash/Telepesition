class_name TutorialSteps
extends RefCounted
## The first-launch tutorial (AFK-1): five steps, each pointing at one control (tagged with
## CoachTarget). While the step's tab is not open, the finger points at that tab's button instead.
## GameData.tutorial_step keeps the progress (DONE = finished or skipped). IntroFlow advances the
## steps: a Поход battle starts, the chest is claimed, a summon happens, a pet levels up, the
## Supreme Legend card opens.

const DONE: int = 5
## Tabs opened by a Valley building, not by a nav button (the building's id = the tab id).
const VALLEY_ONLY: Array[String] = ["supremes"]
const SKIP_TEXT: String = "Пропустить обучение"
const STEPS: Array[Dictionary] = [
	{
		"id": "battle", "tab": "campaign", "target": "fight", "button": "",
		"title": "Первый поход",
		"text": "Открой Поход и нажми «В бой». Питомцы сражаются сами, "
			+ "а бой можно ускорить.",
	},
	{
		"id": "chest", "tab": "campaign", "target": "chest", "button": "",
		"title": "Сундук с добычей",
		"text": "Пока ты в походе или отдыхаешь, сундук копит пузи-крем, опыт и свитки. "
			+ "Нажми на него и забери добычу.",
	},
	{
		"id": "summon", "tab": "summon", "target": "summon", "button": "",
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


## The CoachTarget id the finger points at: the step's control on its tab, else the tab button;
## a tab without a nav button (the Valley's buildings) goes through «Долина» and the building.
static func route_target(i: int, current_tab: String) -> String:
	var s: Dictionary = step(i)
	if s.is_empty():
		return ""
	var tab: String = str(s["tab"])
	if current_tab == tab:
		return str(s["target"])
	if tab in VALLEY_ONLY:
		return ValleyRules.coach_id(tab) if current_tab == "valley" else CoachTarget.tab_id("valley")
	return CoachTarget.tab_id(tab)
