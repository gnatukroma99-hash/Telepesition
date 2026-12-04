class_name OfflineDialog
extends PanelContainer
## Claim-only modal. The shell owns eligibility, saves and crediting currency.

signal claimed(origin: Vector2)

var _safe: Vector4i = Vector4i.ZERO

@onready var claim_button: Button = %ClaimButton
@onready var _safe_pad: MarginContainer = $SafePad
@onready var _card: PanelContainer = %ReturnCard
@onready var _badge: Control = %Badge
@onready var _cup: TextureRect = %CustardIcon
@onready var _body: Label = %BodyLabel

func _ready() -> void:
	_cup.texture = UiIcons.get_icon("custard")
	_badge.draw.connect(_draw_badge)
	_badge.resized.connect(refresh_art)
	claim_button.pressed.connect(_claim)
	resized.connect(_fit_card)
	set_safe_margins(UiWindow.safe_margins)
	set_compact(UiWindow.compact)


func open_dialog(amount: int) -> void:
	set_amount(amount)
	show()
	claim_button.grab_focus()


func set_amount(amount: int) -> void:
	_body.text = "Супердом накопил %d пузи-крема" % amount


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
	_badge.custom_minimum_size.y = 80.0 if on else 108.0


func refresh_art() -> void:
	_badge.queue_redraw()


func _fit_card() -> void:
	var available: float = get_viewport_rect().size.x - float(_safe.x + _safe.z)
	_card.custom_minimum_size.x = clampf(available - 32.0, 200.0, 404.0)


func _claim() -> void:
	if not visible:
		return
	var origin: Vector2 = _cup.get_global_rect().get_center()
	hide()
	claimed.emit(origin)


func _draw_badge() -> void:
	var c: Vector2 = _badge.size * 0.5
	var radius: float = _badge.size.y * 0.44
	var dark: bool = GameData.night_mode
	var gold: Color = Color("#ffe398") if dark else Color("#9b4d93")
	var rim: Color = Color("#7755a7") if dark else Color("#b390c8")
	var field: Color = Color("#2b1e51") if dark else Color("#f1e1fa")
	_badge.draw_circle(c, radius, field, true, -1.0, true)
	_badge.draw_arc(c, radius, 0.0, TAU, 64, rim, 1.0, true)
	for side: float in [-1.0, 1.0]:
		_sparkle(c + Vector2(side * (radius + 23.0), side * 9.0), 8.0, gold)
		_sparkle(c + Vector2(side * (radius + 42.0), -side * 18.0), 3.0, rim)
		_badge.draw_circle(c + Vector2(side * (radius + 8.0), -side * 22.0), 1.7, rim)


func _sparkle(c: Vector2, r: float, tint: Color) -> void:
	_badge.draw_colored_polygon(PackedVector2Array([
		c + Vector2(0.0, -r), c + Vector2(r * 0.24, -r * 0.24),
		c + Vector2(r, 0.0), c + Vector2(r * 0.24, r * 0.24),
		c + Vector2(0.0, r), c + Vector2(-r * 0.24, r * 0.24),
		c + Vector2(-r, 0.0), c + Vector2(-r * 0.24, -r * 0.24),
	]), tint)
