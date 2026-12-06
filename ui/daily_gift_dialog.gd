class_name DailyGiftDialog
extends PanelContainer
## Claim-only shell modal; its reward transaction belongs to GameData.

signal claimed(origin: Vector2)

var _safe: Vector4i = Vector4i.ZERO

@onready var claim_button: Button = %ClaimButton
@onready var _card: PanelContainer = %GiftCard
@onready var _safe_pad: MarginContainer = $SafePad
@onready var _streak: Label = %StreakLabel
@onready var _strip: StreakStrip = %StreakStrip
@onready var _reward: RewardLine = %RewardLine
@onready var _cup: TextureRect = %GiftIcon


func _ready() -> void:
	_cup.texture = UiIcons.get_icon("custard")
	claim_button.pressed.connect(_claim)
	resized.connect(_fit_card)
	set_safe_margins(UiWindow.safe_margins)
	set_compact(UiWindow.compact)


func open_dialog() -> void:
	if not GameData.daily_gift_ready():
		return
	refresh()
	show()
	claim_button.grab_focus()


func refresh() -> void:
	var streak: int = GameData.login_streak()
	_streak.text = "Серия входов: " + RuPlural.count(streak, "день", "дня", "дней")
	_strip.set_state(streak, GameData.daily_gift_ready())
	var reward: Dictionary = GameData.daily_gift()
	_reward.set_reward(int(reward.get("custard", 0)), int(reward.get("mutagen", 0)))


func handle_back() -> bool:
	if not visible:
		return false
	_claim()
	return true


func set_safe_margins(margins: Vector4i) -> void:
	_safe = margins
	_safe_pad.add_theme_constant_override("margin_left", _safe.x)
	_safe_pad.add_theme_constant_override("margin_top", _safe.y)
	_safe_pad.add_theme_constant_override("margin_right", _safe.z)
	_safe_pad.add_theme_constant_override("margin_bottom", _safe.w)
	_fit_card()


func set_compact(on: bool) -> void:
	claim_button.custom_minimum_size.y = UiTokens.TOUCH_MIN_COMPACT if on else UiTokens.TOUCH_MIN
	_strip.set_compact(on)
	_reward.set_compact(on)
	_cup.custom_minimum_size = Vector2(44, 44) if on else Vector2(64, 64)
	%Body.add_theme_constant_override("separation", 8 if on else 14)
	%TitleLabel.theme_type_variation = &"SubtitleLabel" if on else &"TitleLabel"


func _fit_card() -> void:
	var available: float = get_viewport_rect().size.x - float(_safe.x + _safe.z)
	_card.custom_minimum_size.x = clampf(available - 32.0, 200.0, 960.0)


func _claim() -> void:
	if not visible:
		return
	var origin: Vector2 = _cup.get_global_rect().get_center()
	hide()
	claimed.emit(origin)
