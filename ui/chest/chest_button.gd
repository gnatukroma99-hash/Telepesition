class_name ChestButton
extends Button
## Idle chest button (bottom-left on the Поход map, R09): shows the chest icon, elapsed time or
## «Сундук полон!», fill progress bar, and a red notification dot when >= 1 hour of loot or a
## free fast loot is ready. Refreshes once a minute via Timer (never _process).

const FONT_BOLD: Font = preload("res://assets/fonts/Nunito-ExtraBold.ttf")

var _compact: bool = false
var _minutes: float = 0.0
var _full: bool = false
var _show_dot: bool = false
var _has_loot: bool = false

var _timer: Timer
var _icon_rect: TextureRect
var _time_lbl: Label


func _ready() -> void:
	theme_type_variation = &"GhostButton"
	text = ""
	tooltip_text = "Добыча похода — сундук копит ресурсы до 12 часов"
	CoachTarget.tag(self, "chest")
	_build_children()
	_timer = Timer.new()
	_timer.wait_time = 60.0
	_timer.one_shot = false
	_timer.autostart = true
	_timer.timeout.connect(refresh)
	add_child(_timer)
	if not GameData.chest_changed.is_connected(refresh):
		GameData.chest_changed.connect(refresh)
	if not GameData.campaign_changed.is_connected(refresh):
		GameData.campaign_changed.connect(refresh)
	if not GameData.progress_reset.is_connected(refresh):
		GameData.progress_reset.connect(refresh)
	_apply_compact()
	refresh()


func _exit_tree() -> void:
	if GameData.chest_changed.is_connected(refresh):
		GameData.chest_changed.disconnect(refresh)
	if GameData.campaign_changed.is_connected(refresh):
		GameData.campaign_changed.disconnect(refresh)
	if GameData.progress_reset.is_connected(refresh):
		GameData.progress_reset.disconnect(refresh)


func set_compact(on: bool) -> void:
	if _compact == on:
		return
	_compact = on
	if is_node_ready():
		_apply_compact()
		queue_redraw()


func refresh() -> void:
	var pending: Dictionary = GameData.chest_pending()
	var fast: Dictionary = GameData.fast_loot_info()
	_minutes = float(pending.get("minutes", 0.0))
	_full = bool(pending.get("full", false))
	_has_loot = _has_whole_loot(pending)
	_show_dot = _minutes >= 60.0 or int(fast.get("free_left", 0)) > 0
	if is_instance_valid(_time_lbl):
		_time_lbl.text = format_duration(_minutes, _full)
	queue_redraw()


func has_red_dot() -> bool:
	return _show_dot


func displayed_text() -> String:
	return _time_lbl.text if is_instance_valid(_time_lbl) else ""


## «7 ч 42 мин», «45 мин», «Сундук полон!», «Пока пусто».
static func format_duration(minutes: float, is_full: bool = false) -> String:
	var total: int = int(floor(maxf(0.0, minutes)))
	if is_full or total >= AfkRules.CHEST_CAP_MIN:
		return "Сундук полон!"
	if total <= 0:
		return "Пока пусто"
	var h: int = total / 60
	var m: int = total % 60
	if h > 0 and m > 0:
		return "%d ч %d мин" % [h, m]
	if h > 0:
		return "%d ч" % h
	return "%d мин" % m


static func _has_whole_loot(pending: Dictionary) -> bool:
	for id: String in AfkRules.CURRENCIES:
		if int(pending.get(id, 0)) > 0:
			return true
	return false


func _build_children() -> void:
	var pad := MarginContainer.new()
	pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_theme_constant_override("margin_left", 10)
	pad.add_theme_constant_override("margin_right", 14)
	pad.add_theme_constant_override("margin_top", 6)
	pad.add_theme_constant_override("margin_bottom", 8)
	add_child(pad)

	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 8)
	pad.add_child(row)

	_icon_rect = TextureRect.new()
	_icon_rect.texture = UiIcons.get_icon("chest")
	_icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon_rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_icon_rect)

	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 18)
	row.add_child(col)

	_time_lbl = Label.new()
	_time_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_time_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_time_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ls := LabelSettings.new()
	ls.font = FONT_BOLD
	ls.font_size = 16
	ls.font_color = Color("#fff6d6")
	ls.outline_size = 4
	ls.outline_color = Color("#2b150a")
	_time_lbl.label_settings = ls
	col.add_child(_time_lbl)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0.0, 2.0)
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(spacer)


func _apply_compact() -> void:
	custom_minimum_size = Vector2(204.0, 56.0) if _compact else Vector2(236.0, 72.0)
	var px: float = 40.0 if _compact else 52.0
	if is_instance_valid(_icon_rect):
		_icon_rect.custom_minimum_size = Vector2(px, px)


func _draw() -> void:
	var w: float = size.x
	var h: float = size.y
	if w < 40.0 or h < 30.0:
		return
	var r: float = 14.0
	# Drop shadow
	_draw_round_rect(Rect2(2.0, 5.0, w - 4.0, h - 5.0), r, Color(0.06, 0.02, 0.10, 0.48))
	# Warm chocolate wood plaque + gold border (R09 style)
	var body := Rect2(2.0, 2.0, w - 4.0, h - 6.0)
	_draw_round_rect(body, r, Color("#422515"))
	_draw_round_rect(
		Rect2(body.position.x + 3.0, body.position.y + 3.0, body.size.x - 6.0, body.size.y * 0.45),
		r - 2.0, Color("#5c351e")
	)
	_draw_round_outline(body.grow(-2.0), r - 2.0, Color("#e8b24c"), 2.4)
	_draw_round_outline(body, r, Color("#231338"), 2.4)

	# Warm glow behind chest icon when loot waits
	if _has_loot:
		var ic_c := Vector2(34.0 if _compact else 38.0, h * 0.48)
		draw_circle(ic_c, 26.0, Color(1.0, 0.85, 0.35, 0.22))
		draw_circle(ic_c, 16.0, Color(1.0, 0.92, 0.55, 0.28))

	# Recessed fill bar under time text
	var bar_l: float = 64.0 if _compact else 72.0
	var bar_r: float = w - 16.0
	var bar_h: float = 11.0
	var bar_y: float = h - 22.0
	var bar_rect := Rect2(bar_l, bar_y, maxf(24.0, bar_r - bar_l), bar_h)
	_draw_round_rect(bar_rect, 5.5, Color("#23130a"))
	var frac: float = clampf(_minutes / float(AfkRules.CHEST_CAP_MIN), 0.0, 1.0)
	if frac > 0.01:
		var fill_w: float = maxf(10.0, bar_rect.size.x * frac)
		var fill_col: Color = Color("#ffd23f") if _full else Color("#4ade80")
		var hi_col: Color = Color("#fff6b8") if _full else Color("#a7f3d0")
		var fill_r := Rect2(bar_rect.position.x, bar_rect.position.y, fill_w, bar_h)
		_draw_round_rect(fill_r, 5.5, fill_col)
		_draw_round_rect(Rect2(fill_r.position.x + 2.0, fill_r.position.y + 1.5,
			maxf(4.0, fill_w - 4.0), bar_h * 0.38), 3.0, hi_col)
	_draw_round_outline(bar_rect, 5.5, Color("#c99438"), 1.6)

	# Red notification dot top-right
	if _show_dot:
		var dot_c := Vector2(w - 10.0, 10.0)
		draw_circle(dot_c, 9.5, Color("#231338"))
		draw_circle(dot_c, 7.6, Color("#fff5f5"))
		draw_circle(dot_c, 5.8, Color("#ef4444"))


func _draw_round_rect(rect: Rect2, radius: float, col: Color) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(int(radius))
	draw_style_box(sb, rect)


func _draw_round_outline(rect: Rect2, radius: float, col: Color, width: float) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.0, 0.0, 0.0, 0.0)
	sb.border_color = col
	sb.set_border_width_all(int(ceilf(width)))
	sb.set_corner_radius_all(int(radius))
	draw_style_box(sb, rect)
