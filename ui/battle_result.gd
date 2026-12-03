class_name BattleResult
extends PanelContainer
## Themed post-battle summary card: outcome header («Победа!» / «Поражение» / «Тренировка»),
## custard reward counting up over ~0.6 s, trial clear line, per-fighter XP bars animating
## through level-ups with «Новый уровень!» badge, and «Ещё бой» / «В Супердом» actions.

signal again_pressed
signal home_pressed
signal back_pressed

const COUNT_DURATION: float = 0.5
const XP_SEG_DURATION: float = 0.55
const XP_LEVEL_STEP_DURATION: float = 0.35

var _compact: bool = false
var _tweens: Array[Tween] = []
var _fighter_rows: Array[Dictionary] = []
var _target_custard: int = 0
var _flight_pending: bool = false
var _last_fighters: Array = []

@onready var _header_icon: TextureRect = $VBox/HeaderRow/HeaderIcon
@onready var _header_lbl: Label = $VBox/HeaderRow/HeaderLabel
@onready var _status_badge: Label = $VBox/HeaderRow/StatusBadge
@onready var _practice_lbl: Label = $VBox/DetailsPanel/DetailsVBox/PracticeLabel
@onready var _reward_row: HBoxContainer = $VBox/DetailsPanel/DetailsVBox/RewardRow
@onready var _custard_icon: TextureRect = $VBox/DetailsPanel/DetailsVBox/RewardRow/CustardIcon
@onready var _custard_lbl: Label = $VBox/DetailsPanel/DetailsVBox/RewardRow/CustardLabel
@onready var _trial_row: HBoxContainer = $VBox/DetailsPanel/DetailsVBox/TrialRow
@onready var _trial_icon: TextureRect = $VBox/DetailsPanel/DetailsVBox/TrialRow/TrialIcon
@onready var _trial_lbl: Label = $VBox/DetailsPanel/DetailsVBox/TrialRow/TrialLabel
@onready var _fighters_section: VBoxContainer = $VBox/FightersSection
@onready var _fighters_vbox: VBoxContainer = $VBox/FightersSection/FightersVBox
@onready var _again_btn: Button = $VBox/ButtonsRow/AgainBtn
@onready var _home_btn: Button = $VBox/ButtonsRow/HomeBtn


func _ready() -> void:
	_custard_icon.texture = UiIcons.get_icon("custard")
	_again_btn.icon = UltButton.sized_icon(UiIcons.get_icon("retry"), 24)
	_home_btn.icon = UltButton.sized_icon(UiIcons.get_icon("tab_home"), 24)
	_again_btn.pressed.connect(func() -> void: again_pressed.emit())
	_home_btn.pressed.connect(func() -> void: home_pressed.emit())
	_apply_compact()


func _exit_tree() -> void:
	_kill_tweens()
	if _flight_pending:
		_flight_pending = false
		UiFx.cancel_reserved_custard_flight()


func bind(data: Dictionary) -> void:
	_kill_tweens()
	var won: bool = bool(data.get("won", false))
	Sfx.play("victory" if won else "defeat")
	var res: Dictionary = data.get("result", {})
	var is_prac: bool = bool(data.get("is_practice", false)) or res.is_empty()

	if is_prac:
		theme_type_variation = &"CardPanelR2"
		_header_icon.texture = UiIcons.get_icon("swords")
		_header_lbl.theme_type_variation = &"TitleLabel"
		_header_lbl.text = "Тренировка"
		_status_badge.visible = false
		_practice_lbl.text = (
			"Победа в тренировочном бою — без наград и опыта." if won
			else "Тренировочный бой завершён — без наград и опыта."
		)
	else:
		theme_type_variation = &"CardPanelR4" if won else &"CardPanel"
		_header_icon.texture = UiIcons.get_icon("trophy" if won else "warning")
		_header_lbl.theme_type_variation = &"TitleLabel"
		_header_lbl.text = "Победа!" if won else "Поражение"
		_status_badge.visible = false

	_practice_lbl.visible = is_prac
	_reward_row.visible = not is_prac
	_trial_row.visible = false
	_fighters_section.visible = false
	_target_custard = 0
	_last_fighters = []
	if is_prac:
		return

	_target_custard = maxi(0, int(res.get("custard", 0)))
	_start_custard_count(_target_custard)
	if _target_custard > 0 and is_inside_tree():
		_flight_pending = true
		UiFx.reserve_custard_flight(_target_custard)
		call_deferred("_launch_custard_flight", _target_custard)

	var t_idx: int = int(res.get("trial_index", -1))
	if t_idx >= 0:
		var passed: bool = bool(res.get("trial_passed", false))
		var first_c: bool = bool(res.get("first_clear", false))
		_status_badge.visible = true
		_status_badge.theme_type_variation = &"TagGoodLabel" if passed else &"TagBadLabel"
		_status_badge.text = "Испытание %d" % (t_idx + 1)
		if passed and first_c and t_idx < GameData.TRIALS.size():
			var bonus: int = int(GameData.TRIALS[t_idx]["reward"])
			_trial_lbl.text = "Испытание %d пройдено впервые! Бонус +%d пузи-крема" % [
				t_idx + 1, bonus
			]
		elif passed:
			_trial_lbl.text = "Испытание %d пройдено!" % (t_idx + 1)
		else:
			_trial_lbl.text = "Испытание %d не пройдено." % (t_idx + 1)
		_trial_lbl.theme_type_variation = &"SuccessLabel" if passed else &"DangerLabel"
		_trial_icon.texture = UiIcons.get_icon("check" if passed else "warning")
		_trial_row.visible = true

	var fighters: Array = res.get("fighters", [])
	_last_fighters = fighters
	_bind_fighters(fighters)


func finish_animations() -> void:
	_kill_tweens()
	if _flight_pending:
		_flight_pending = false
		UiFx.cancel_reserved_custard_flight()
	_set_custard_display(_target_custard)
	for i in range(_last_fighters.size()):
		if i < _fighter_rows.size():
			_snap_fighter_final(_fighter_rows[i], _last_fighters[i])


func handle_back() -> bool:
	if not visible:
		return false
	finish_animations()
	back_pressed.emit()
	return true


func set_compact(on: bool) -> void:
	if _compact == on:
		return
	_compact = on
	_apply_compact()


func _kill_tweens() -> void:
	for tw: Tween in _tweens:
		if tw != null and tw.is_valid():
			tw.kill()
	_tweens.clear()


func _start_custard_count(target: int) -> void:
	_set_custard_display(0)
	if target <= 0 or not is_inside_tree():
		_set_custard_display(target)
		return
	var tw: Tween = create_tween()
	tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_method(_set_custard_display, 0, target, COUNT_DURATION)
	tw.tween_callback(_pulse_custard_icon)
	_tweens.append(tw)


func _set_custard_display(val: int) -> void:
	if is_instance_valid(_custard_lbl):
		_custard_lbl.text = "+%d пузи-крема" % val


func _pulse_custard_icon() -> void:
	if is_instance_valid(_custard_icon) and _custard_icon.is_visible_in_tree():
		_custard_icon.pivot_offset = _custard_icon.size * 0.5
		_custard_icon.scale = Vector2.ONE
		TweenFX.pulsate(_custard_icon, 0.22, 1.18)


func _launch_custard_flight(amount: int) -> void:
	if not _flight_pending:
		return
	_flight_pending = false
	if amount <= 0 or not is_inside_tree():
		UiFx.cancel_reserved_custard_flight()
		return
	var origin: Vector2 = get_viewport_rect().size * 0.5
	if is_instance_valid(_custard_icon) and _custard_icon.size.x > 0.0:
		origin = _custard_icon.get_global_rect().get_center()
	elif size.x > 0.0:
		origin = get_global_rect().get_center()
	UiFx.fly_custard(origin, amount)


func _bind_fighters(fighters: Array) -> void:
	var n: int = fighters.size()
	_fighters_section.visible = n > 0
	if n == 0:
		return

	while _fighter_rows.size() < n:
		var entry: Dictionary = _create_fighter_row()
		var root_p: PanelContainer = entry["root"]
		_fighters_vbox.add_child(root_p)
		_fighter_rows.append(entry)

	for i in range(_fighter_rows.size()):
		var entry: Dictionary = _fighter_rows[i]
		var root_p: PanelContainer = entry["root"]
		if i < n:
			root_p.visible = true
			_animate_fighter_row(entry, fighters[i])
		else:
			root_p.visible = false


func _animate_fighter_row(entry: Dictionary, f: Dictionary) -> void:
	var uid: int = int(f.get("uid", -1))
	var unit: Dictionary = GameData.get_by_uid(uid)
	var rar: int = clampi(int(unit.get("rar", 1)), 1, 5)
	var nm: String = str(f.get("name", GameData.display_name(unit)))
	var xp_gain: int = maxi(0, int(f.get("xp_gain", 0)))
	var lvl_from: int = clampi(int(f.get("lvl_from", 1)), 1, GameData.MAX_LVL)
	var xp_from: int = maxi(0, int(f.get("xp_from", 0)))
	var lvl_to: int = clampi(int(f.get("lvl_to", lvl_from)), lvl_from, GameData.MAX_LVL)
	var xp_to: int = maxi(0, int(f.get("xp_to", xp_from)))

	var portrait: TextureRect = entry["portrait"]
	var p_sz: float = 44.0 if _compact else 52.0
	portrait.custom_minimum_size = Vector2(p_sz, p_sz)
	if not unit.is_empty():
		Portraits.bind_portrait(portrait, unit, 128)
	else:
		portrait.texture = UiIcons.get_icon("xp")

	var name_lbl: Label = entry["name_lbl"]
	name_lbl.theme_type_variation = StringName("NameLabelR%d" % rar)
	name_lbl.text = nm

	var lvl_lbl: Label = entry["lvl_lbl"]
	lvl_lbl.text = "Ур. %d" % lvl_from

	var lvl_badge: Label = entry["lvl_badge"]
	lvl_badge.visible = false
	lvl_badge.scale = Vector2.ONE

	var gain_lbl: Label = entry["gain_lbl"]
	gain_lbl.text = "+%d опыта" % xp_gain

	var xp_bar: ProgressBar = entry["xp_bar"]
	var xp_num_lbl: Label = entry["xp_num_lbl"]

	if lvl_from >= GameData.MAX_LVL:
		xp_bar.max_value = 1.0
		xp_bar.value = 1.0
		xp_num_lbl.text = "Макс."
		return

	var need0: int = maxi(1, GameData.xp_to_next(lvl_from))
	xp_bar.max_value = float(need0)
	xp_bar.value = clampf(float(xp_from), 0.0, float(need0))
	xp_num_lbl.text = "%d / %d" % [xp_from, need0]

	if not is_inside_tree() or (lvl_to == lvl_from and xp_to <= xp_from):
		_snap_fighter_final(entry, f)
		return

	var tw: Tween = create_tween()
	tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	if lvl_to == lvl_from:
		tw.tween_method(
			func(v: float) -> void: _update_bar_value(xp_bar, xp_num_lbl, v, need0),
			float(xp_from),
			float(xp_to),
			XP_SEG_DURATION
		)
	else:
		var first_need: int = need0
		tw.tween_method(
			func(v: float) -> void: _update_bar_value(xp_bar, xp_num_lbl, v, first_need),
			float(xp_from),
			float(first_need),
			XP_LEVEL_STEP_DURATION
		)
		for cur_lvl in range(lvl_from + 1, lvl_to + 1):
			var reached_lvl: int = cur_lvl
			tw.tween_callback(func() -> void: _on_fighter_level_up(entry, reached_lvl))
			if reached_lvl >= GameData.MAX_LVL:
				break
			var next_need: int = maxi(1, GameData.xp_to_next(reached_lvl))
			var seg_end: float = float(xp_to) if reached_lvl == lvl_to else float(next_need)
			var seg_dur: float = (
				XP_LEVEL_STEP_DURATION if reached_lvl == lvl_to else 0.22
			)
			if seg_end > 0.0:
				tw.tween_method(
					func(v: float) -> void: _update_bar_value(xp_bar, xp_num_lbl, v, next_need),
					0.0,
					seg_end,
					seg_dur
				)

	_tweens.append(tw)


func _on_fighter_level_up(entry: Dictionary, new_lvl: int) -> void:
	var lvl_lbl: Label = entry["lvl_lbl"]
	var lvl_badge: Label = entry["lvl_badge"]
	var xp_bar: ProgressBar = entry["xp_bar"]
	var xp_num_lbl: Label = entry["xp_num_lbl"]
	lvl_lbl.text = "Ур. %d" % new_lvl
	if not lvl_badge.visible:
		lvl_badge.visible = true
		lvl_badge.pivot_offset = lvl_badge.size * 0.5
		lvl_badge.scale = Vector2(0.7, 0.7)
		var pop_tw: Tween = create_tween()
		pop_tw.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		pop_tw.tween_property(lvl_badge, "scale", Vector2.ONE, 0.22)
		_tweens.append(pop_tw)
	if new_lvl >= GameData.MAX_LVL:
		xp_bar.max_value = 1.0
		xp_bar.value = 1.0
		xp_num_lbl.text = "Макс."
	else:
		var need: int = maxi(1, GameData.xp_to_next(new_lvl))
		xp_bar.max_value = float(need)
		xp_bar.value = 0.0
		xp_num_lbl.text = "0 / %d" % need


func _snap_fighter_final(entry: Dictionary, f: Dictionary) -> void:
	var lvl_from: int = clampi(int(f.get("lvl_from", 1)), 1, GameData.MAX_LVL)
	var lvl_to: int = clampi(int(f.get("lvl_to", lvl_from)), lvl_from, GameData.MAX_LVL)
	var xp_to: int = maxi(0, int(f.get("xp_to", 0)))
	var lvl_lbl: Label = entry["lvl_lbl"]
	var lvl_badge: Label = entry["lvl_badge"]
	var xp_bar: ProgressBar = entry["xp_bar"]
	var xp_num_lbl: Label = entry["xp_num_lbl"]
	lvl_lbl.text = "Ур. %d" % lvl_to
	lvl_badge.visible = lvl_to > lvl_from
	lvl_badge.scale = Vector2.ONE
	if lvl_to >= GameData.MAX_LVL:
		xp_bar.max_value = 1.0
		xp_bar.value = 1.0
		xp_num_lbl.text = "Макс."
	else:
		var need: int = maxi(1, GameData.xp_to_next(lvl_to))
		xp_bar.max_value = float(need)
		xp_bar.value = clampf(float(xp_to), 0.0, float(need))
		xp_num_lbl.text = "%d / %d" % [xp_to, need]


func _update_bar_value(bar: ProgressBar, lbl: Label, val: float, need: int) -> void:
	if not is_instance_valid(bar) or not is_instance_valid(lbl):
		return
	bar.max_value = float(need)
	bar.value = clampf(val, 0.0, float(need))
	lbl.text = "%d / %d" % [int(round(val)), need]


func _create_fighter_row() -> Dictionary:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.theme_type_variation = &"InnerPanel"

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 12)
	panel.add_child(hbox)

	var portrait := TextureRect.new()
	portrait.custom_minimum_size = Vector2(52.0, 52.0)
	portrait.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(portrait)

	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	vb.add_theme_constant_override("separation", 6)
	hbox.add_child(vb)

	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 8)
	vb.add_child(top_row)

	var name_lbl := Label.new()
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top_row.add_child(name_lbl)

	var lvl_lbl := Label.new()
	lvl_lbl.theme_type_variation = &"ChipLabel"
	lvl_lbl.text = "Ур. 1"
	lvl_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top_row.add_child(lvl_lbl)

	var lvl_badge := Label.new()
	lvl_badge.theme_type_variation = &"TagGoodLabel"
	lvl_badge.text = "Новый уровень!"
	lvl_badge.visible = false
	lvl_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top_row.add_child(lvl_badge)

	var gain_lbl := Label.new()
	gain_lbl.theme_type_variation = &"InfoLabel"
	gain_lbl.text = "+0 опыта"
	gain_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top_row.add_child(gain_lbl)

	var bar_row := HBoxContainer.new()
	bar_row.add_theme_constant_override("separation", 10)
	vb.add_child(bar_row)

	var xp_bar := ProgressBar.new()
	xp_bar.theme_type_variation = &"XpBar"
	xp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	xp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	xp_bar.custom_minimum_size = Vector2(0.0, 16.0)
	xp_bar.show_percentage = false
	bar_row.add_child(xp_bar)

	var xp_num_lbl := Label.new()
	xp_num_lbl.theme_type_variation = &"DimLabel"
	xp_num_lbl.text = "0 / 22"
	xp_num_lbl.custom_minimum_size = Vector2(92.0, 0.0)
	xp_num_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	xp_num_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bar_row.add_child(xp_num_lbl)

	return {
		"root": panel,
		"portrait": portrait,
		"name_lbl": name_lbl,
		"lvl_lbl": lvl_lbl,
		"lvl_badge": lvl_badge,
		"gain_lbl": gain_lbl,
		"xp_bar": xp_bar,
		"xp_num_lbl": xp_num_lbl,
	}


func _apply_compact() -> void:
	var h: float = float(UiTokens.TOUCH_MIN_COMPACT if _compact else 52)
	if is_instance_valid(_again_btn):
		_again_btn.custom_minimum_size = Vector2(0.0, h)
	if is_instance_valid(_home_btn):
		_home_btn.custom_minimum_size = Vector2(0.0, h)
	var p_sz: float = 44.0 if _compact else 52.0
	for entry: Dictionary in _fighter_rows:
		var portrait: TextureRect = entry["portrait"]
		portrait.custom_minimum_size = Vector2(p_sz, p_sz)
