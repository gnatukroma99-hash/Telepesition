class_name ChestDialog
extends PanelContainer
## Idle chest modal («Добыча похода», R12): big painted cupcake chest (assets/afk/valley/chest.png),
## UiKit gold fill bar «Копится 7 ч 42 мин из 12 ч», pending loot via CurrencyRow, hourly rates
## with UiKit icons, «Забрать» (big gold) and «Быстрый поход 1/1». Used from both Поход & Valley.

signal claimed(reward: Dictionary, origin: Vector2)
signal closed

const CHEST_ART: Texture2D = preload("res://assets/afk/valley/chest.png")

var _safe: Vector4i = Vector4i.ZERO
var _compact: bool = false
var _pop_tween: Tween = null
var _rate_labels: Dictionary = {}
var _fill_ratio: float = 0.0
var _fill_full: bool = false
var _bar_empty: NinePatchRect
var _bar_clip: Control
var _bar_fill: NinePatchRect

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
	_ribbon.set_piece("plate_winged")
	_ribbon.set_text("Добыча похода")
	_ribbon.set_tone("gold")
	_close_btn.icon = UltButton.sized_icon(UiIcons.get_icon("close"), 22)
	_close_btn.pressed.connect(_close)
	_chest_icon.texture = CHEST_ART
	_fast_btn.icon = UltButton.sized_icon(UiIcons.get_icon("hourglass"), 22)
	_fast_btn.pressed.connect(_on_fast_pressed)
	_claim_btn.pressed.connect(_on_claim_pressed)
	_art_canvas.draw.connect(_draw_chest_glow)
	_build_kit_bar()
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
	_update_kit_bar.call_deferred()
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
		_fill_lbl.text = "Копится %s из 12 ч" % dur_txt
		_fill_lbl.theme_type_variation = &"SubtitleLabel"
	_update_kit_bar()
	_art_canvas.queue_redraw()

	_loot_row.set_icon_px(24.0 if _compact else 28.0)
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
	var art_sz: float = 104.0 if on else 140.0
	var ic_sz: float = 88.0 if on else 124.0
	_art_canvas.custom_minimum_size = Vector2(art_sz, art_sz)
	_chest_icon.custom_minimum_size = Vector2(ic_sz, ic_sz)
	_fill_bar.custom_minimum_size = Vector2(0.0, 20.0 if on else 26.0)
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


func _build_kit_bar() -> void:
	_bar_empty = UiKit.nine("bar_empty", 0.42)
	_bar_empty.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fill_bar.add_child(_bar_empty)

	_bar_clip = Control.new()
	_bar_clip.clip_contents = true
	_bar_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fill_bar.add_child(_bar_clip)

	_bar_fill = UiKit.nine("bar_fill", 0.42)
	_bar_clip.add_child(_bar_fill)
	_fill_bar.resized.connect(_update_kit_bar)


func _update_kit_bar() -> void:
	if not is_instance_valid(_fill_bar) or not is_instance_valid(_bar_clip):
		return
	var w: float = _fill_bar.size.x
	var h: float = _fill_bar.size.y
	if w < 12.0 or h < 6.0:
		return
	_bar_clip.visible = _fill_ratio > 0.005
	_bar_clip.position = Vector2.ZERO
	_bar_clip.size = Vector2(maxf(18.0, w * _fill_ratio), h)
	_bar_fill.position = Vector2.ZERO
	_bar_fill.size = Vector2(w, h)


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
	var free_left: int = int(info.get("free_left", 0))
	var left: int = free_left + int(info.get("paid_left", 0))
	var total: int = AfkRules.fast_per_day()
	if cost < 0 or left <= 0:
		_fast_btn.text = "Быстрый поход 0/%d" % total
		_fast_btn.disabled = true
		_fast_sub_lbl.text = "Сегодня использовано всё"
		_fast_sub_lbl.theme_type_variation = &"DimLabel"
		return
	if cost == 0:
		_fast_btn.text = "Быстрый поход %d/%d · Бесплатно" % [free_left, AfkRules.FAST_FREE_PER_DAY]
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
	var target_w: float = 680.0 if _compact else 704.0
	_card.custom_minimum_size.x = minf(avail_w, target_w)
	_update_kit_bar.call_deferred()


func _build_rates_row() -> void:
	var order: Array[String] = ["custard", "exp", "crystal", "scroll"]
	for id: String in order:
		var pill := HBoxContainer.new()
		pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pill.add_theme_constant_override("separation", 4)
		var ic := TextureRect.new()
		ic.custom_minimum_size = Vector2(24.0, 24.0)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var kit_ic: Texture2D = UiKit.currency_icon(id)
		ic.texture = kit_ic if kit_ic != null else UiIcons.get_icon(str(AfkRules.ICONS[id]))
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
	var r: float = minf(sz.x, sz.y) * 0.49
	var dark: bool = GameData.night_mode
	var bg_col: Color = Color("#2e1d4a") if dark else Color("#f7ebd0")
	_art_canvas.draw_circle(c, r, bg_col, true, -1.0, true)
	_art_canvas.draw_circle(c, r * 0.86, Color(1.0, 0.85, 0.38, 0.28))
	_art_canvas.draw_circle(c, r * 0.60, Color(1.0, 0.95, 0.72, 0.32))
	_art_canvas.draw_arc(c, r, 0.0, TAU, 48, Color("#e8b24c"), 2.6, true)
	for side: float in [-1.0, 1.0]:
		_draw_sparkle(c + Vector2(side * (r * 0.86), -r * 0.48), 7.0, Color("#fff2b2"))
		_draw_sparkle(c + Vector2(side * (r * 0.74), r * 0.46), 4.6, Color("#ffd23f"))


func _draw_sparkle(c: Vector2, r: float, tint: Color) -> void:
	_art_canvas.draw_colored_polygon(PackedVector2Array([
		c + Vector2(0.0, -r), c + Vector2(r * 0.24, -r * 0.24),
		c + Vector2(r, 0.0), c + Vector2(r * 0.24, r * 0.24),
		c + Vector2(0.0, r), c + Vector2(-r * 0.24, r * 0.24),
		c + Vector2(-r, 0.0), c + Vector2(-r * 0.24, -r * 0.24),
	]), tint)
