extends ScreenBase
## «Цели» tab: daily quests with the login streak, the Пузипедия and achievements (stage 6В).
## Registered by the shell (main.gd TAB_ORDER / NavBar.TABS); agent C builds the content.

@onready var _title: Label = $Content/HeaderRow/TitleLabel


func refresh() -> void:
	_title.text = "Цели"
