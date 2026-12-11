class_name DailyGiftDialog
extends PanelContainer
## Claim-only shell modal; its reward transaction belongs to GameData.

signal claimed(origin: Vector2)

const ICON_PRIORITY: Array[String] = ["star_scroll", "scroll", "crystal", "custard", "exp"]

var _safe: Vector4i = Vector4i.ZERO
var _compact: bool = false

@onready var claim_button: Button = %ClaimButton
@onready var _card: PanelContainer = %GiftCard
@onready var _safe_pad: MarginContainer = $SafePad
@onready var _streak: Label = %StreakLabel
@onready var _strip: StreakStrip = %StreakStrip
@onready var _reward: CurrencyRow = %RewardLine
@onready var _cup: TextureRect = %GiftIcon
@onready var _medal: Control = %GiftMedal
@onready var _medal_frame: TextureRect = %MedalFrame


func _ready() -> void:
	_medal_frame.texture = UiKit.tex("medal_empty")
	_cup.texture = UiIcons.get_icon("chest")
	_reward.alignment = BoxContainer.ALIGNMENT_BEGIN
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
	_reward.set_reward(reward)
	_reward.set_icon_px(22.0 if _compact else 26.0)
	_reward.set_short(_compact or Platform.is_phone())
	_cup.texture = _icon_for_reward(reward)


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
	_compact = on
	claim_button.custom_minimum_size = Vector2(220.0 if on else 250.0, 56.0)
	_strip.set_compact(on)
	_reward.set_icon_px(22.0 if on else 26.0)
	_reward.set_short(on or Platform.is_phone())
	_medal.custom_minimum_size = Vector2(58.0, 58.0) if on else Vector2(76.0, 76.0)
	_cup.custom_minimum_size = Vector2(36.0, 36.0) if on else Vector2(46.0, 46.0)
	%Body.add_theme_constant_override("separation", 8 if on else 12)
	%TitleLabel.theme_type_variation = (
		&"BannerTitleCompactLabel" if on else &"BannerTitleLabel"
	)


func _icon_for_reward(reward: Dictionary) -> Texture2D:
	for id: String in ICON_PRIORITY:
		if int(reward.get(id, 0)) > 0:
			return UiIcons.get_icon(str(AfkRules.ICONS[id]))
	return UiIcons.get_icon("chest")


func _fit_card() -> void:
	var available: float = get_viewport_rect().size.x - float(_safe.x + _safe.z)
	_card.custom_minimum_size.x = clampf(available - 32.0, 200.0, 960.0)


func _claim() -> void:
	if not visible:
		return
	var origin: Vector2 = _cup.get_global_rect().get_center()
	hide()
	claimed.emit(origin)
