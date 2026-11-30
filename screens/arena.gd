extends ScreenBase
## Арена screen: BattleArena per battle, result panel, empty-team notice, trials and practice.

var arena: BattleArena
var result_panel: Control
var last_trial_idx: int = -1
var last_practice_key: String = ""

@onready var _content: VBoxContainer = $Content


func _ready() -> void:
	screen_id = "arena"
	if not GameData.progress_reset.is_connected(_on_progress_reset):
		GameData.progress_reset.connect(_on_progress_reset)


func _exit_tree() -> void:
	if GameData.progress_reset.is_connected(_on_progress_reset):
		GameData.progress_reset.disconnect(_on_progress_reset)


func mark_shown() -> void:
	_is_shown = true
	_dirty = false
	_refresh_queued = false


func on_show() -> void:
	_is_shown = true
	_dirty = false
	_refresh_queued = false
	if not is_instance_valid(arena) and not is_instance_valid(result_panel):
		start_normal_battle()


func on_hide() -> void:
	_is_shown = false
	clear_arena()


func clear_arena() -> void:
	arena = null
	result_panel = null
	if _content == null:
		return
	for c in _content.get_children():
		_content.remove_child(c)
		c.queue_free()


func start_normal_battle() -> void:
	clear_arena()
	last_trial_idx = -1
	last_practice_key = ""
	var my_team: Array = GameData.team_units()
	if my_team.is_empty():
		_render_empty_team_notice()
		return
	var enemies: Array = GameData.generate_enemies(my_team)
	launch_battle(my_team, enemies, false, -1)


func start_trial(trial_idx: int) -> void:
	clear_arena()
	var my_team: Array = GameData.team_units()
	if my_team.is_empty():
		_render_empty_team_notice()
		return
	last_trial_idx = trial_idx
	last_practice_key = ""
	launch_battle(my_team, GameData.trial_enemies(trial_idx), false, trial_idx)


func start_practice(sup_k: String) -> void:
	clear_arena()
	last_trial_idx = -1
	last_practice_key = sup_k
	launch_battle(
		[GameData.make_supreme_demo(sup_k)],
		[GameData.make_supreme_demo("2_6_4"), GameData.make_supreme_demo("8_9_4")],
		true, -1
	)


func launch_battle(
	my_team: Array, enemies: Array, practice: bool = false, trial_idx: int = -1
) -> void:
	arena = BattleArena.new()
	_content.add_child(arena)
	arena.init_arena(fx)
	if not arena.battle_finished.is_connected(_on_battle_finished):
		arena.battle_finished.connect(_on_battle_finished)
	arena.start_battle(my_team, enemies, practice, trial_idx)


func _on_progress_reset() -> void:
	clear_arena()


func _on_battle_finished(won: bool, _reward: int) -> void:
	if not _is_shown or not is_instance_valid(arena):
		return
	_show_battle_result(won)


func _render_empty_team_notice() -> void:
	var card: PanelContainer = _make_card_panel(Color("#f59e0b"))
	_content.add_child(card)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	card.add_child(vb)

	var msg := Label.new()
	msg.text = "Команда пуста — добавь персонажей в Супердоме"
	msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	msg.add_theme_font_size_override("font_size", 20)
	vb.add_child(msg)

	var home_b: Button = _make_btn("В Супердом", Vector2(0, 52))
	home_b.add_theme_font_size_override("font_size", 18)
	home_b.pressed.connect(func() -> void: navigate_requested.emit("home"))
	vb.add_child(home_b)


func _show_battle_result(won: bool) -> void:
	if is_instance_valid(result_panel):
		_content.remove_child(result_panel)
		result_panel.queue_free()
	var card: PanelContainer = _make_card_panel(Color("#22c55e") if won else Color("#ef4444"))
	result_panel = card
	_content.add_child(card)
	_content.move_child(card, 0)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	card.add_child(vb)

	var res: Dictionary = arena.last_result
	var is_prac: bool = arena.is_practice or res.is_empty()

	var hdr := Label.new()
	if is_prac:
		hdr.text = "Победа в тренировочном бою!" if won else "Тренировочный бой завершён"
	else:
		hdr.text = "Победа!" if won else "Поражение"
	hdr.add_theme_font_size_override("font_size", 22)
	hdr.add_theme_color_override("font_color", Color("#4ade80") if won else Color("#fca5a5"))
	vb.add_child(hdr)

	if is_prac:
		vb.add_child(_make_lbl("Тренировочный бой — без наград и опыта."))
	else:
		var got_c: int = int(res.get("custard", 0))
		var got_xp: int = int(res.get("xp", 0))
		vb.add_child(_make_lbl(
			"Награда: +%d пузи-крема · Опыт каждому бойцу: +%d" % [got_c, got_xp],
			0, Color("#ffd23f"), true
		))
		var t_idx: int = int(res.get("trial_index", -1))
		if t_idx >= 0:
			var passed: bool = bool(res.get("trial_passed", false))
			var t_txt: String = (
				("Испытание %d пройдено впервые!" if bool(res.get("first_clear", false))
				else "Испытание %d пройдено!") if passed else "Испытание %d не пройдено."
			) % (t_idx + 1)
			vb.add_child(_make_lbl(t_txt, 0, Color("#4ade80") if passed else Color("#fca5a5")))
		var lvl_ups: Array = res.get("level_ups", [])
		if not lvl_ups.is_empty():
			var lu_parts: PackedStringArray = PackedStringArray()
			for lu_v in lvl_ups:
				var lu: Dictionary = lu_v
				var cu: Dictionary = GameData.get_by_uid(int(lu["uid"]))
				lu_parts.append("%s: ур. %d!" % [str(cu.get("name", "Персонаж")), int(lu["to"])])
			vb.add_child(_make_lbl(
				"Повышение уровня: " + ", ".join(lu_parts), 0, Color("#7dd3fc"), true
			))

	var btns := HBoxContainer.new()
	btns.add_theme_constant_override("separation", 10)
	vb.add_child(btns)

	var again_b: Button = _make_btn("Ещё бой", Vector2(0, 48), true)
	var retry_trial: int = last_trial_idx
	var retry_prac: String = last_practice_key
	again_b.pressed.connect(func() -> void:
		if retry_prac != "":
			start_practice(retry_prac)
		elif retry_trial >= 0:
			start_trial(retry_trial)
		else:
			start_normal_battle()
	)
	btns.add_child(again_b)

	var home_b: Button = _make_btn("В Супердом", Vector2(0, 48), true)
	home_b.pressed.connect(func() -> void: navigate_requested.emit("home"))
	btns.add_child(home_b)


func _make_lbl(
	txt: String, sz: int = 0, col: Color = Color.TRANSPARENT, wrap: bool = false
) -> Label:
	var lbl := Label.new()
	lbl.text = txt
	if sz > 0:
		lbl.add_theme_font_size_override("font_size", sz)
	if col.a > 0.0:
		lbl.add_theme_color_override("font_color", col)
	if wrap:
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return lbl


func _make_btn(txt: String, min_size: Vector2, expand: bool = false) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = min_size
	if expand:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return b


func _make_box(
	bg: Color, radius: int, border: Color = Color.TRANSPARENT, bw: int = 0
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	if bw > 0:
		sb.border_color = border
		sb.set_border_width_all(bw)
	return sb


func _make_card_panel(border_col: Color) -> PanelContainer:
	var pc := PanelContainer.new()
	var sb: StyleBoxFlat = _make_box(Color(0.12, 0.08, 0.22, 0.88), 20, border_col, 3)
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 14
	sb.content_margin_bottom = 14
	pc.add_theme_stylebox_override("panel", sb)
	return pc
