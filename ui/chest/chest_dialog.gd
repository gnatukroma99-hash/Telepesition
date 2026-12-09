class_name ChestDialog
extends PanelContainer
## Idle chest modal («Добыча похода», R12): large glowing chest art, fill bar, pending loot via
## CurrencyRow, hourly rates, «Забрать» and «Быстрый поход» (free once/day, then crystals).
## Self-contained OverlayPanel usable from both ArenaScreen and main.gd (ShellModals).

signal claimed(reward: Dictionary, origin: Vector2)
signal closed

const FONT_BOLD: Font = preload("res://assets/fonts/Nunito-ExtraBold.ttf")

var _safe: Vector4i = Vector4i.ZERO
var _compact: bool = false
var _pop_tween: Tween = null
var _rate_labels: Dictionary = {}
var _fill_ratio: float = 0.0
var _fill_full: bool = false

@onready var _safe_pad: MarginContainer = $SafePad
@onready var _card: PanelContainer = %ChestCard
@onready var _ribbon: CampaignRibbon = %HeaderRibbon
@onready var _close_btn: Button = %CloseButton
@onready var _top_flow: BoxContainer = %TopFlow
@onready var _art_canvas: Control = %ChestArt
@onready var _chest_icon: TextureRect = %ChestIcon
@onready var _fill_lbl: Label = %FillLabel
@onready var _fill_bar: Control = %FillBar
@onready var _loot_row: CurrencyRow = %LootRow
@onready var _empty_lbl: Label = %EmptyLabel
@onready var _rates_box: HBoxContainer = %RatesBox
@onready var _pop_lbl: Label = %PopLabel
@onready var _fast_btn: Button = %FastButton
@onready var _fast_sub_lbl: Label = %FastSubLabel
@onready var _claim_btn: Button = %ClaimButton
@onready var _claim_sub_lbl: Label = %ClaimSubLabel


func _ready() -> void:
	_ribbon.set_text("Добыча похода")
	_ribbon.set_tone("gold")
	_close_btn.icon = UltButton.sized_icon(UiIcons.get_icon("close"), 22)
	_close_btn.pressed.connect(_close)
	_chest_icon.texture = UiIcons.get_icon("chest")
	_fast_btn.icon = UltButton.sized_icon(UiIcons.get_icon("hourglass"), 22)
	_fast_btn.pressed.connect(_on_fast_pressed)
	_claim_btn.pressed.connect(_on_claim_pressed)
	_art_canvas.draw.connect(_draw_chest_glow)
	_fill_bar.draw.connect(_draw_fill_bar)
	_build_rates_row()
	_pop_lbl.visible = false
	resized.connect(_fit_card)
	if not GameData.night_mode_changed.is_connected(_on_night_changed):
		GameData.night_mode_changed.connect(_on_night_changed)
	if not GameData.chest_changed.is_connected(_on_data_changed):
		GameData.chest_changed.connect(_on_data_changed)
	if not GameData.currency_changed.is_connected(_on_currency_changed):
		GameData.currency_changed.connect(_on_currency_changed)
	set_safe_margins(UiWindow.safe_margins)
	set_compact(UiWindow.compact)
	_sync_theme()


func _exit_tree() -> void:
	if _pop_tween != null and _pop_tween.is_valid():
		_pop_tween.kill()
	if GameData.night_mode_changed.is_connected(_on_night_changed):
		GameData.night_mode_changed.disconnect(_on_night_changed)
	if GameData.chest_changed.is_connected(_on_data_changed):
		GameData.chest_changed.disconnect(_on_data_changed)
	if GameData.currency_changed.is_connected(_on_currency_changed):
		GameData.currency_changed.disconnect(_on_currency_changed)


func _gui_input(event: InputEvent) -> void:
	if not visible:
		return
	var tapped: bool = false
	var pos: Vector2 = Vector2.ZERO
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			tapped = true
			pos = mb.global_position
	elif event is InputEventScreenTouch:
		var st: InputEventScreenTouch = event
		if st.pressed:
			tapped = true
			pos = st.position
	if tapped and is_instance_valid(_card) and not _card.get_global_rect().has_point(pos):
		_close()
		accept_event()


func open_dialog() -> void:
	_sync_theme()
	refresh()
	show()
	_fit_card()
	if not _claim_btn.disabled:
		_claim_btn.grab_focus()
	elif not _fast_btn.disabled:
		_fast_btn.grab_focus()
	else:
		_close_btn.grab_focus()


func refresh() -> void:
	if not is_node_ready():
		return
	var pending: Dictionary = GameData.chest_pending()
	var mins: float = float(pending.get("minutes", 0.0))
	_fill_full = bool(pending.get("full", false))
	_fill_ratio = clampf(mins / float(AfkRules.CHEST_CAP_MIN), 0.0, 1.0)
	var dur_txt: String = _format_elapsed(mins)
	if _fill_full:
		_fill_lbl.text = "Сундук полон! 12 ч из 12 ч"
		_fill_lbl.theme_type_variation = &"GoldLabel"
	else:
		_fill_lbl.text = "Добыча за %s из 12 ч" % dur_txt
		_fill_lbl.theme_type_variation = &"SubtitleLabel"
	_fill_bar.queue_redraw()
	_art_canvas.queue_redraw()

	_loot_row.set_icon_px(22.0 if _compact else 26.0)
	_loot_row.set_short(_compact)
	_loot_row.set_reward(pending)
	var has_loot: bool = not _loot_row.is_empty()
	_loot_row.visible = has_loot
	_empty_lbl.visible = not has_loot

	_claim_btn.disabled = not has_loot
	_claim_btn.text = "Забрать" if has_loot else "Пока пусто"
	_claim_sub_lbl.text = "Копится до 12 ч" if has_loot else "Подожди немного"

	_refresh_rates()
	_refresh_fast_loot()


func handle_back() -> bool:
	if not visible:
		return false
	_close()
	return true


func set_compact(on: bool) -> void:
	_compact = on
	if not is_node_ready():
		return
	_ribbon.set_compact(on)
	var btn_h: float = float(UiTokens.TOUCH_MIN_COMPACT if on else UiTokens.TOUCH_MIN)
	_close_btn.custom_minimum_size = Vector2(btn_h, btn_h)
	_claim_btn.custom_minimum_size = Vector2(0.0, btn_h)
	_fast_btn.custom_minimum_size = Vector2(0.0, btn_h)
	_top_flow.vertical = not on
	var art_sz: float = 82.0 if on else 104.0
	var ic_sz: float = 60.0 if on else 82.0
	_art_canvas.custom_minimum_size = Vector2(art_sz, art_sz)
	_chest_icon.custom_minimum_size = Vector2(ic_sz, ic_sz)
	_fill_bar.custom_minimum_size = Vector2(0.0, 18.0 if on else 22.0)
	%Body.add_theme_constant_override("separation", 8 if on else 12)
	_fit_card()
	refresh()


func set_safe_margins(margins: Vector4i) -> void:
	_safe = margins
	if is_instance_valid(_safe_pad):
		_safe_pad.add_theme_constant_override("margin_left", _safe.x)
		_safe_pad.add_theme_constant_override("margin_top", _safe.y)
		_safe_pad.add_theme_constant_override("margin_right", _safe.z)
		_safe_pad.add_theme_constant_override("margin_bottom", _safe.w)
	_fit_card()


func _refresh_rates() -> void:
	var rates: Dictionary = GameData.chest_rates()
	var c_hr: String = CurrencyRow.format_amount(int(rates.get("custard", 0)), _compact)
	var e_hr: String = CurrencyRow.format_amount(int(rates.get("exp", 0)), _compact)
	var cr_hr: String = CurrencyRow.format_amount(int(rates.get("crystal", 0)), _compact)
	var sc_h: int = maxi(1, int(rates.get("scroll_minutes", 360)) / 60)
	(_rate_labels["custard"] as Label).text = "+%s в час" % c_hr
	(_rate_labels["exp"] as Label).text = "+%s в час" % e_hr
	(_rate_labels["crystal"] as Label).text = "+%s в час" % cr_hr
	(_rate_labels["scroll"] as Label).text = (
		"1 за %d ч" % sc_h if _compact else "1 свиток за %d ч" % sc_h
	)


func _refresh_fast_loot() -> void:
	var info: Dictionary = GameData.fast_loot_info()
	var cost: int = int(info.get("cost", -1))
	var left: int = int(info.get("free_left", 0)) + int(info.get("paid_left", 0))
	var total: int = AfkRules.fast_per_day()
	if cost < 0 or left <= 0:
		_fast_btn.text = "Быстрый поход"
		_fast_btn.disabled = true
		_fast_sub_lbl.text = "Сегодня использовано всё"
		_fast_sub_lbl.theme_type_variation = &"DimLabel"
		return
	if cost == 0:
		_fast_btn.text = "Быстрый поход · Бесплатно"
		_fast_btn.disabled = false
		_fast_sub_lbl.text = "2 ч добычи · осталось %d из %d сегодня" % [left, total]
		_fast_sub_lbl.theme_type_variation = &"SuccessLabel"
		return
	var can_pay: bool = GameData.currency("crystal") >= cost
	_fast_btn.text = "Быстрый поход · %s крист." % CurrencyRow.format_amount(cost)
	_fast_btn.disabled = not can_pay
	_fast_sub_lbl.text = (
		"2 ч добычи · осталось %d из %d сегодня" % [left, total] if can_pay
		else "Не хватает кристаллов (%d из %d)" % [left, total]
	)
	_fast_sub_lbl.theme_type_variation = &"DimLabel" if can_pay else &"DangerLabel"


func _on_claim_pressed() -> void:
	var got: Dictionary = GameData.claim_chest()
	if got.is_empty():
		refresh()
		return
	var origin: Vector2 = _chest_origin()
	_play_reward_burst(got, origin)
	claimed.emit(got, origin)
	refresh()


func _on_fast_pressed() -> void:
	var got: Dictionary = GameData.fast_loot()
	if got.is_empty():
		refresh()
		return
	var origin: Vector2 = _fast_btn.get_global_rect().get_center()
	_play_reward_burst(got, origin)
	claimed.emit(got, origin)
	refresh()


func _play_reward_burst(got: Dictionary, origin: Vector2) -> void:
	Sfx.play("coins")
	var cust: int = int(got.get("custard", 0))
	if cust > 0 and is_inside_tree():
		UiFx.fly_custard(origin, cust)
	var parts: PackedStringArray = PackedStringArray()
	for id: String in AfkRules.CURRENCIES:
		var v: int = int(got.get(id, 0))
		if v > 0:
			parts.append("+%s %s" % [CurrencyRow.format_amount(v), AfkRules.currency_name(id)])
	if parts.is_empty():
		return
	_pop_lbl.text = "Получено: " + ", ".join(parts)
	_pop_lbl.visible = true
	_pop_lbl.modulate.a = 1.0
	_pop_lbl.scale = Vector2(0.85, 0.85)
	_pop_lbl.pivot_offset = _pop_lbl.size * 0.5
	if _pop_tween != null and _pop_tween.is_valid():
		_pop_tween.kill()
	if is_inside_tree():
		_pop_tween = create_tween()
		_pop_tween.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_pop_tween.tween_property(_pop_lbl, "scale", Vector2.ONE, 0.22)
		_pop_tween.tween_interval(1.6)
		_pop_tween.tween_property(_pop_lbl, "modulate:a", 0.0, 0.35)
		_pop_tween.tween_callback(func() -> void: _pop_lbl.visible = false)


func _chest_origin() -> Vector2:
	if is_instance_valid(_chest_icon) and _chest_icon.size.x > 0.0:
		return _chest_icon.get_global_rect().get_center()
	return get_viewport_rect().size * 0.5


func _close() -> void:
	if not visible:
		return
	hide()
	closed.emit()


func _fit_card() -> void:
	if not is_instance_valid(_card):
		return
	var vp_w: float = get_viewport_rect().size.x
	var avail_w: float = maxf(300.0, vp_w - float(_safe.x + _safe.z) - 32.0)
	var target_w: float = 660.0 if _compact else 620.0
	_card.custom_minimum_size.x = minf(avail_w, target_w)


func _build_rates_row() -> void:
	var order: Array[String] = ["custard", "exp", "crystal", "scroll"]
	for id: String in order:
		var pill := HBoxContainer.new()
		pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pill.add_theme_constant_override("separation", 4)
		var ic := TextureRect.new()
		ic.custom_minimum_size = Vector2(22.0, 22.0)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ic.texture = UiIcons.get_icon(str(AfkRules.ICONS[id]))
		pill.add_child(ic)
		var lbl := Label.new()
		lbl.theme_type_variation = &"DimLabel"
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.tooltip_text = AfkRules.currency_name(id)
		pill.add_child(lbl)
		_rates_box.add_child(pill)
		_rate_labels[id] = lbl


func _sync_theme() -> void:
	var th: Theme = UiWindow.get_theme_for_mode(GameData.night_mode)
	if th != null:
		theme = th
	if is_instance_valid(_art_canvas):
		_art_canvas.queue_redraw()
	if is_instance_valid(_fill_bar):
		_fill_bar.queue_redraw()


func _on_night_changed(_night: bool) -> void:
	_sync_theme()


func _on_data_changed() -> void:
	if visible:
		refresh()


func _on_currency_changed(id: String, _value: int) -> void:
	if visible and id == "crystal":
		_refresh_fast_loot()


static func _format_elapsed(minutes: float) -> String:
	var total: int = int(floor(maxf(0.0, minutes)))
	if total <= 0:
		return "0 мин"
	var h: int = total / 60
	var m: int = total % 60
	if h > 0 and m > 0:
		return "%d ч %d мин" % [h, m]
	if h > 0:
		return "%d ч" % h
	return "%d мин" % m


func _draw_chest_glow() -> void:
	var sz: Vector2 = _art_canvas.size
	var c: Vector2 = sz * 0.5
	var r: float = minf(sz.x, sz.y) * 0.48
	var dark: bool = GameData.night_mode
	var bg_col: Color = Color("#2e1e52") if dark else Color("#f7ebd2")
	var rim_col: Color = Color("#e8b24c")
	_art_canvas.draw_circle(c, r, bg_col, true, -1.0, true)
	_art_canvas.draw_circle(c, r * 0.82, Color(1.0, 0.86, 0.42, 0.24))
	_art_canvas.draw_circle(c, r * 0.56, Color(1.0, 0.94, 0.68, 0.28))
	_art_canvas.draw_arc(c, r, 0.0, TAU, 48, rim_col, 2.4, true)
	for side: float in [-1.0, 1.0]:
		_draw_sparkle(c + Vector2(side * (r * 0.86), -r * 0.46), 6.0, Color("#ffe398"))
		_draw_sparkle(c + Vector2(side * (r * 0.72), r * 0.48), 4.2, Color("#ffd23f"))


func _draw_sparkle(c: Vector2, r: float, tint: Color) -> void:
	_art_canvas.draw_colored_polygon(PackedVector2Array([
		c + Vector2(0.0, -r), c + Vector2(r * 0.24, -r * 0.24),
		c + Vector2(r, 0.0), c + Vector2(r * 0.24, r * 0.24),
		c + Vector2(0.0, r), c + Vector2(-r * 0.24, r * 0.24),
		c + Vector2(-r, 0.0), c + Vector2(-r * 0.24, -r * 0.24),
	]), tint)


func _draw_fill_bar() -> void:
	var rect := Rect2(Vector2.ZERO, _fill_bar.size)
	if rect.size.x < 12.0 or rect.size.y < 8.0:
		return
	var sb_bg := StyleBoxFlat.new()
	sb_bg.bg_color = Color("#24150d")
	sb_bg.border_color = Color("#c99438")
	sb_bg.set_border_width_all(2)
	sb_bg.set_corner_radius_all(int(rect.size.y * 0.5))
	_fill_bar.draw_style_box(sb_bg, rect)

	if _fill_ratio > 0.005:
		var inner := rect.grow(-2.0)
		inner.size.x = maxf(inner.size.y, inner.size.x * _fill_ratio)
		var sb_fill := StyleBoxFlat.new()
		sb_fill.bg_color = Color("#ffd23f") if _fill_full else Color("#34d399")
		sb_fill.set_corner_radius_all(int(inner.size.y * 0.5))
		_fill_bar.draw_style_box(sb_fill, inner)
		var hi := Rect2(
			inner.position.x + 3.0, inner.position.y + 2.0,
			maxf(4.0, inner.size.x - 6.0), inner.size.y * 0.36
		)
		var sb_hi := StyleBoxFlat.new()
		sb_hi.bg_color = Color(1.0, 1.0, 1.0, 0.38)
		sb_hi.set_corner_radius_all(4)
		_fill_bar.draw_style_box(sb_hi, hi)
