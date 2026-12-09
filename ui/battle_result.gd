class_name BattleResult
extends PanelContainer
## AFK post-battle summary card (R11 idea): cheering team pets (bouncing on win, dim on loss),
## ornate gold ribbon («Победа!» / «Поражение» / «Тренировка»), animated 3-star breakdown,
## CurrencyRow reward with count-up + custard flight, chapter-unlock celebration banner, and
## AFK action buttons («Дальше · X-Y», «На карту», «Улучшить», «Ещё раз»).

signal next_stage_pressed
signal again_pressed
signal home_pressed
signal back_pressed

const COUNT_DURATION: float = 0.5

var _compact: bool = false
var _tweens: Array[Tween] = []
var _target_reward: Dictionary = {}
var _flight_pending: bool = false
var _star_icons: Array[TextureRect] = []
var _star_labels: Array[Label] = []
var _star_particles: Array[CPUParticles2D] = []
var _star_flags: Array[bool] = [false, false, false]
var _pet_frames: Array[PanelContainer] = []
var _pet_portraits: Array[TextureRect] = []
var _last_won: bool = false
var _last_stage_lbl: String = ""
var _last_is_practice: bool = false

@onready var _vbox: VBoxContainer = $VBox
@onready var _team_row: HBoxContainer = %TeamRow
@onready var _ribbon: CampaignRibbon = %HeaderRibbon
@onready var _stars_box: HBoxContainer = %StarsRow
@onready var _details_panel: PanelContainer = %DetailsPanel
@onready var _practice_lbl: Label = %PracticeLabel
@onready var _loss_hint_lbl: Label = %LossHintLabel
@onready var _reward_box: VBoxContainer = %RewardBox
@onready var _reward_row: CurrencyRow = %RewardRow
@onready var _chapter_banner: PanelContainer = %ChapterBanner
@onready var _chapter_icon: TextureRect = %ChapterIcon
@onready var _chapter_lbl: Label = %ChapterLabel
@onready var _buttons_row: HBoxContainer = %ButtonsRow
@onready var _next_btn: Button = %NextBtn
@onready var _upgrade_btn: Button = %UpgradeBtn
@onready var _again_btn: Button = %AgainBtn
@onready var _map_btn: Button = %MapBtn


func _ready() -> void:
	_chapter_icon.texture = UiIcons.get_icon("trophy")
	_next_btn.icon = UltButton.sized_icon(UiIcons.get_icon("swords"), 24)
	_upgrade_btn.icon = UltButton.sized_icon(UiIcons.get_icon("tab_home"), 24)
	_again_btn.icon = UltButton.sized_icon(UiIcons.get_icon("retry"), 24)
	_map_btn.icon = UltButton.sized_icon(UiIcons.get_icon("tab_arena"), 24)
	_next_btn.pressed.connect(func() -> void: next_stage_pressed.emit())
	_upgrade_btn.pressed.connect(func() -> void: home_pressed.emit())
	_again_btn.pressed.connect(func() -> void: again_pressed.emit())
	_map_btn.pressed.connect(func() -> void: back_pressed.emit())
	_build_team_slots()
	_build_stars()
	_apply_compact()


func _exit_tree() -> void:
	_kill_tweens()
	if _flight_pending:
		_flight_pending = false
		UiFx.cancel_reserved_custard_flight()


func bind(data: Dictionary) -> void:
	_kill_tweens()
	if _flight_pending:
		_flight_pending = false
		UiFx.cancel_reserved_custard_flight()

	var won: bool = bool(data.get("won", false))
	Sfx.play("victory" if won else "defeat")
	var res: Dictionary = data.get("result", {})
	var is_prac: bool = bool(data.get("is_practice", false)) or res.is_empty()
	var st_lbl: String = str(res.get("label", ""))
	_last_won = won
	_last_stage_lbl = st_lbl
	_last_is_practice = is_prac

	_target_reward = {}
	_practice_lbl.visible = false
	_loss_hint_lbl.visible = false
	_reward_box.visible = false
	_chapter_banner.visible = false

	var team_arr: Array = data.get("team", [])
	if team_arr.is_empty():
		team_arr = GameData.team_units()
	_bind_team_showcase(team_arr, won)

	if is_prac:
		theme_type_variation = &"CardPanelR2"
		_ribbon.set_tone("sky")
		_apply_ribbon_text()
		_practice_lbl.visible = true
		_practice_lbl.text = (
			"Победа в тренировочном бою — без наград." if won
			else "Тренировочный бой завершён — без наград."
		)
		_bind_stars(res, true)
		_configure_buttons(false, false, true)
		return

	if won:
		theme_type_variation = &"CardPanelR4"
		_ribbon.set_tone("gold")
		_apply_ribbon_text()
		_bind_stars(res, false)
		_bind_win_reward(res)
		_bind_chapter_banner(res)
		var next_lbl: String = str(res.get("next_label", ""))
		_configure_buttons(true, not next_lbl.is_empty(), false, next_lbl)
	else:
		theme_type_variation = &"CardPanel"
		_ribbon.set_tone("slate")
		_apply_ribbon_text()
		_bind_stars(res, true)
		_loss_hint_lbl.visible = true
		_loss_hint_lbl.text = "Улучши питомцев или поменяй команду"
		_configure_buttons(false, false, false)


func finish_animations() -> void:
	_kill_tweens()
	for i in range(_star_icons.size()):
		_set_star(i, _star_flags[i])
		_star_particles[i].emitting = false
	for frame: PanelContainer in _pet_frames:
		frame.scale = Vector2.ONE
	if _flight_pending:
		_flight_pending = false
		UiFx.cancel_reserved_custard_flight()
	if not _target_reward.is_empty():
		_reward_row.set_reward(_target_reward)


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
	if is_node_ready():
		_apply_compact()
		_apply_ribbon_text()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			finish_animations()
	elif event is InputEventScreenTouch:
		var st: InputEventScreenTouch = event
		if st.pressed:
			finish_animations()


func _apply_ribbon_text() -> void:
	if not is_instance_valid(_ribbon):
		return
	if _last_is_practice:
		_ribbon.set_text("Тренировка", "" if _compact else ("Победа!" if _last_won else ""))
		return
	var title: String = "Победа!" if _last_won else "Поражение"
	if _last_stage_lbl.is_empty():
		_ribbon.set_text(title)
	elif _compact:
		_ribbon.set_text("%s · %s" % [title, _last_stage_lbl])
	else:
		_ribbon.set_text(title, "Этап %s" % _last_stage_lbl)


func _build_team_slots() -> void:
	for i in range(GameData.TEAM_SIZE):
		var frame := PanelContainer.new()
		frame.size_flags_vertical = Control.SIZE_SHRINK_END
		frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var port := TextureRect.new()
		port.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		port.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		port.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.add_child(port)
		_team_row.add_child(frame)
		_pet_frames.append(frame)
		_pet_portraits.append(port)


func _bind_team_showcase(team_units: Array, won: bool) -> void:
	var n: int = mini(team_units.size(), _pet_frames.size())
	_team_row.visible = n > 0
	if n == 0:
		return
	# Center the team leader (index 0) between the two teammates when 3 pets are shown.
	var ordered: Array = []
	if n == 3:
		ordered = [team_units[1], team_units[0], team_units[2]]
	else:
		for i in range(n):
			ordered.append(team_units[i])
	var leader_slot: int = 1 if n == 3 else 0
	for i in range(_pet_frames.size()):
		var frame: PanelContainer = _pet_frames[i]
		if i >= ordered.size():
			frame.visible = false
			continue
		frame.visible = true
		var p: Dictionary = ordered[i]
		var is_leader: bool = i == leader_slot
		var rar: int = AfkRules.rarity_of(p)
		frame.theme_type_variation = StringName("CardPanelR%d" % (4 if won and is_leader else rar))
		var port: TextureRect = _pet_portraits[i]
		var sz: float = _pet_portrait_size(is_leader)
		port.custom_minimum_size = Vector2(sz, sz)
		Portraits.bind_portrait(port, p, 128)
		frame.scale = Vector2.ONE
		frame.rotation = 0.0
		if won:
			frame.modulate = Color.WHITE
			_animate_happy_pet(frame, i)
		else:
			frame.modulate = Color(0.70, 0.66, 0.80, 0.84)
			frame.rotation = deg_to_rad(-3.0 if i == 0 else (3.0 if i == 2 else -1.5))


func _pet_portrait_size(is_leader: bool) -> float:
	if _compact:
		return 50.0 if is_leader else 40.0
	return 88.0 if is_leader else 72.0


func _animate_happy_pet(frame: PanelContainer, slot_idx: int) -> void:
	if not is_inside_tree():
		return
	frame.pivot_offset = frame.get_combined_minimum_size() * 0.5
	var tw: Tween = create_tween()
	tw.tween_interval(0.06 + float(slot_idx) * 0.09)
	for _hop in range(2):
		tw.tween_property(frame, "scale", Vector2(1.08, 1.08), 0.16).set_trans(
			Tween.TRANS_BACK
		).set_ease(Tween.EASE_OUT)
		tw.tween_property(frame, "scale", Vector2.ONE, 0.18).set_trans(
			Tween.TRANS_SINE
		).set_ease(Tween.EASE_IN_OUT)
	_tweens.append(tw)


func _bind_win_reward(res: Dictionary) -> void:
	var raw_rew: Dictionary = res.get("reward", {})
	_target_reward = raw_rew.duplicate()
	_reward_row.set_icon_px(22.0 if _compact else 28.0)
	_reward_row.set_short(_compact)
	var has_any: bool = false
	for id: String in AfkRules.CURRENCIES:
		if int(_target_reward.get(id, 0)) > 0:
			has_any = true
			break
	_reward_box.visible = has_any
	if not has_any:
		return
	_start_reward_count(_target_reward)
	var cust: int = maxi(0, int(_target_reward.get("custard", 0)))
	if cust > 0 and is_inside_tree():
		_flight_pending = true
		UiFx.reserve_custard_flight(cust)
		call_deferred("_launch_custard_flight", cust)


func _bind_chapter_banner(res: Dictionary) -> void:
	if not bool(res.get("chapter_done", false)):
		return
	var stage: int = int(res.get("stage", 0))
	var ch: int = CampaignRules.chapter_of(stage)
	_chapter_banner.visible = true
	if ch < CampaignRules.CHAPTERS:
		var nxt_ch: int = ch + 1
		_chapter_lbl.text = "Открыта глава %d · %s" % [nxt_ch, CampaignRules.chapter_name(nxt_ch)]
	else:
		_chapter_lbl.text = "Весь Поход пройден!"


func _configure_buttons(
	is_win: bool, has_next: bool, is_practice: bool, next_lbl: String = ""
) -> void:
	_next_btn.visible = is_win and has_next
	if _next_btn.visible:
		_next_btn.text = "Дальше · %s" % next_lbl
	_upgrade_btn.visible = not is_win and not is_practice
	_again_btn.visible = not is_win
	_map_btn.visible = true
	_map_btn.theme_type_variation = &"PrimaryButton" if (is_win and not has_next) else &""
	if _next_btn.visible:
		_next_btn.grab_focus()
	elif _upgrade_btn.visible:
		_upgrade_btn.grab_focus()
	elif _again_btn.visible:
		_again_btn.grab_focus()
	else:
		_map_btn.grab_focus()


func _start_reward_count(target: Dictionary) -> void:
	if not is_inside_tree():
		_reward_row.set_reward(target)
		return
	_apply_reward_progress(0.0)
	var tw: Tween = create_tween()
	tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_method(_apply_reward_progress, 0.0, 1.0, COUNT_DURATION)
	tw.tween_callback(func() -> void: _reward_row.set_reward(_target_reward))
	_tweens.append(tw)


func _apply_reward_progress(t: float) -> void:
	var cur: Dictionary = {}
	for id: String in AfkRules.CURRENCIES:
		var v: int = int(_target_reward.get(id, 0))
		if v > 0:
			cur[id] = maxi(1, int(round(float(v) * t))) if t > 0.02 else 1
	_reward_row.set_reward(cur)


func _launch_custard_flight(amount: int) -> void:
	if not _flight_pending:
		return
	_flight_pending = false
	if amount <= 0 or not is_inside_tree():
		UiFx.cancel_reserved_custard_flight()
		return
	var origin: Vector2 = get_viewport_rect().size * 0.5
	if is_instance_valid(_reward_row) and _reward_row.size.x > 0.0:
		origin = _reward_row.get_global_rect().get_center()
	elif size.x > 0.0:
		origin = get_global_rect().get_center()
	UiFx.fly_custard(origin, amount)


func _kill_tweens() -> void:
	for tw: Tween in _tweens:
		if tw != null and tw.is_valid():
			tw.kill()
	_tweens.clear()


func _build_stars() -> void:
	for i in range(BattleStars.MAX_STARS):
		var cell := VBoxContainer.new()
		cell.custom_minimum_size.x = 132.0
		cell.add_theme_constant_override("separation", 2)
		_stars_box.add_child(cell)

		var icon := TextureRect.new()
		icon.custom_minimum_size = Vector2(46.0, 46.0)
		icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.add_child(icon)
		_star_icons.append(icon)

		var label := Label.new()
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.theme_type_variation = &"DimLabel"
		cell.add_child(label)
		_star_labels.append(label)

		var spark := CPUParticles2D.new()
		spark.emitting = false
		spark.one_shot = true
		spark.explosiveness = 1.0
		spark.lifetime = 0.38
		spark.direction = Vector2.UP
		spark.spread = 150.0
		spark.gravity = Vector2(0.0, 45.0)
		spark.initial_velocity_min = 28.0
		spark.initial_velocity_max = 65.0
		spark.scale_amount_min = 1.2
		spark.scale_amount_max = 2.0
		spark.color = Color("#eecb78")
		icon.add_child(spark)
		_star_particles.append(spark)


func _bind_stars(res: Dictionary, hide_stars: bool) -> void:
	_stars_box.visible = not hide_stars
	if hide_stars:
		for i in range(BattleStars.MAX_STARS):
			_star_flags[i] = false
			_star_particles[i].emitting = false
		return
	var star_count: int = clampi(int(res.get("stars", 0)), 0, BattleStars.MAX_STARS)
	var default_flags: Array = [star_count >= 1, star_count >= 2, star_count >= 3]
	var flags: Array = res.get("star_flags", default_flags)
	var labels: Array[String] = BattleStars.labels(int(res.get("en_count", 3)))
	for i in range(BattleStars.MAX_STARS):
		_star_flags[i] = i < flags.size() and bool(flags[i])
		_star_labels[i].text = labels[i]
		_set_star(i, false)
		_star_particles[i].emitting = false
		if _star_flags[i]:
			var tw: Tween = create_tween()
			tw.tween_interval(0.10 + i * 0.16)
			tw.tween_callback(_pop_star.bind(i))
			_tweens.append(tw)


func _set_star(i: int, earned: bool) -> void:
	_star_icons[i].texture = UiIcons.get_icon("star" if earned else "star_empty")
	_star_icons[i].modulate.a = 1.0 if earned else 0.65
	_star_icons[i].scale = Vector2.ONE
	_star_labels[i].theme_type_variation = &"GoldLabel" if earned else &"DimLabel"


func _pop_star(i: int) -> void:
	_set_star(i, true)
	var icon: TextureRect = _star_icons[i]
	icon.pivot_offset = icon.size * 0.5
	icon.scale = Vector2(0.65, 0.65)
	var tw: Tween = create_tween()
	tw.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(icon, "scale", Vector2.ONE, 0.22)
	_tweens.append(tw)
	Sfx.play("tab")
	var spark: CPUParticles2D = _star_particles[i]
	var base_cnt: int = 4 if Platform.is_phone() else 8
	spark.amount = GraphicsQuality.particle_count(base_cnt)
	spark.position = icon.size * 0.5
	spark.restart()
	spark.emitting = true


func _apply_compact() -> void:
	custom_minimum_size.x = 680.0 if _compact else 820.0
	_ribbon.set_compact(_compact)
	_vbox.add_theme_constant_override("separation", 6 if _compact else 14)
	_team_row.add_theme_constant_override("separation", 10 if _compact else 18)
	var vis_n: int = 0
	for frame: PanelContainer in _pet_frames:
		if frame.visible:
			vis_n += 1
	var leader_slot: int = 1 if vis_n == 3 else 0
	for i in range(_pet_portraits.size()):
		var sz: float = _pet_portrait_size(i == leader_slot)
		_pet_portraits[i].custom_minimum_size = Vector2(sz, sz)
	var h: float = float(UiTokens.TOUCH_MIN_COMPACT if _compact else 54)
	for btn: Button in [_next_btn, _upgrade_btn, _again_btn, _map_btn]:
		btn.custom_minimum_size = Vector2(0.0, h)
	var px: float = 32.0 if _compact else 48.0
	for icon: TextureRect in _star_icons:
		icon.custom_minimum_size = Vector2(px, px)
	_stars_box.add_theme_constant_override("separation", 14 if _compact else 24)
	%RewardTitle.visible = not _compact
