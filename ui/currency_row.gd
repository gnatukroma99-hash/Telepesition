class_name CurrencyRow
extends HBoxContainer
## AFK-1 shared widget (orchestrator): a row of currency icons with amounts for a resolved reward
## or a price ({"custard", "exp", "scroll", "star_scroll", "crystal"}; other keys and zeros are
## skipped), in AfkRules.CURRENCIES order. Built in code; one slot per currency, reused.
## `set_amounts(d)` shows "1 250", `set_reward(d)` shows "+1 250"; `set_short(true)` shows
## «12,5 тыс.» for big numbers; `set_icon_px(px)`; `short_affordable(cost)` greys amounts the
## wallet cannot pay (prices).

var _slots: Dictionary = {}
var _icon_px: float = 22.0
var _plus: bool = false
var _short: bool = false
var _values: Dictionary = {}
var _check_wallet: bool = false


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	alignment = BoxContainer.ALIGNMENT_CENTER
	add_theme_constant_override("separation", 10)


func _ready() -> void:
	_ensure_slots()
	_apply()


## A reward: "+N" per currency.
func set_reward(reward: Dictionary) -> void:
	_plus = true
	_check_wallet = false
	_values = reward.duplicate()
	_apply()


## Plain amounts ("N"), e.g. a balance.
func set_amounts(amounts: Dictionary) -> void:
	_plus = false
	_check_wallet = false
	_values = amounts.duplicate()
	_apply()


## A price: plain amounts, each one dimmed when the wallet is short of it.
func set_price(cost: Dictionary) -> void:
	_plus = false
	_check_wallet = true
	_values = cost.duplicate()
	_apply()


func set_icon_px(px: float) -> void:
	_icon_px = maxf(12.0, px)
	_apply()


func set_short(on: bool) -> void:
	_short = on
	_apply()


func is_empty() -> bool:
	for id in AfkRules.CURRENCIES:
		if int(_values.get(id, 0)) > 0:
			return false
	return true


## «12 480», «1,2 млн» (short mode only shortens from 10 000).
static func format_amount(v: int, short: bool = false) -> String:
	var n: int = absi(v)
	var sign: String = "-" if v < 0 else ""
	if short and n >= 1_000_000:
		return sign + _one_decimal(float(n) / 1_000_000.0) + " млн"
	if short and n >= 10_000:
		return sign + _one_decimal(float(n) / 1000.0) + " тыс."
	var s: String = str(n)
	var out: String = ""
	while s.length() > 3:
		out = " " + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return sign + s + out


## «14,5» or «14» (one decimal with a comma, a trailing zero dropped).
static func _one_decimal(x: float) -> String:
	var tenths: int = int(round(x * 10.0))
	if tenths % 10 == 0:
		return str(tenths / 10)
	return "%d,%d" % [tenths / 10, tenths % 10]


func _ensure_slots() -> void:
	if not _slots.is_empty():
		return
	for id in AfkRules.CURRENCIES:
		var box := HBoxContainer.new()
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_theme_constant_override("separation", 4)
		var icon := TextureRect.new()
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture = UiIcons.get_icon(str(AfkRules.ICONS[id]))
		var lbl := Label.new()
		lbl.theme_type_variation = &"GoldLabel"
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		box.add_child(icon)
		box.add_child(lbl)
		box.tooltip_text = AfkRules.currency_name(id)
		add_child(box)
		_slots[id] = box


func _apply() -> void:
	if not is_node_ready():
		return
	_ensure_slots()
	for id in AfkRules.CURRENCIES:
		var box: HBoxContainer = _slots[id]
		var v: int = int(_values.get(id, 0))
		box.visible = v > 0
		if v <= 0:
			continue
		var icon: TextureRect = box.get_child(0)
		var lbl: Label = box.get_child(1)
		icon.custom_minimum_size = Vector2(_icon_px, _icon_px)
		lbl.text = ("+" if _plus else "") + format_amount(v, _short)
		var short_of: bool = _check_wallet and GameData.currency(id) < v
		lbl.modulate = Color(1.0, 0.55, 0.55) if short_of else Color.WHITE
