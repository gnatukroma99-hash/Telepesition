extends ScreenBase
## Супердом screen: hero showcase, team block, roster grid, release confirmation.

var hero_idx: int = 0
var show_art_mode: bool = false
var hero_view: CreatureView

@onready var _content: VBoxContainer = $Content


func _ready() -> void:
	screen_id = "home"
	if not GameData.custard_changed.is_connected(_on_custard_changed):
		GameData.custard_changed.connect(_on_custard_changed)
	if not GameData.roster_changed.is_connected(_on_data_changed):
		GameData.roster_changed.connect(_on_data_changed)
	if not GameData.team_changed.is_connected(_on_data_changed):
		GameData.team_changed.connect(_on_data_changed)
	if not GameData.progress_reset.is_connected(_on_progress_reset):
		GameData.progress_reset.connect(_on_progress_reset)


func _exit_tree() -> void:
	if GameData.custard_changed.is_connected(_on_custard_changed):
		GameData.custard_changed.disconnect(_on_custard_changed)
	if GameData.roster_changed.is_connected(_on_data_changed):
		GameData.roster_changed.disconnect(_on_data_changed)
	if GameData.team_changed.is_connected(_on_data_changed):
		GameData.team_changed.disconnect(_on_data_changed)
	if GameData.progress_reset.is_connected(_on_progress_reset):
		GameData.progress_reset.disconnect(_on_progress_reset)


func set_hero_idx(idx: int) -> void:
	hero_idx = idx
	request_refresh()


func handle_browse(dir: int) -> bool:
	var cnt: int = GameData.roster.size()
	if cnt <= 1:
		return false
	hero_idx = (hero_idx + dir + cnt) % cnt
	request_refresh()
	return true


func refresh() -> void:
	_clear_content()
	if GameData.roster.is_empty():
		return
	hero_idx = clampi(hero_idx, 0, GameData.roster.size() - 1)
	var p: Dictionary = GameData.roster[hero_idx]
	_content.add_child(_build_hero_card(p))
	_content.add_child(_build_team_block())
	_content.add_child(_build_roster_grid())


func _on_custard_changed(_value: int) -> void:
	request_refresh()


func _on_data_changed() -> void:
	request_refresh()


func _on_progress_reset() -> void:
	hero_idx = 0
	request_refresh()


func _clear_content() -> void:
	hero_view = null
	if _content == null:
		return
	for c in _content.get_children():
		_content.remove_child(c)
		c.queue_free()


func _build_hero_card(p: Dictionary) -> PanelContainer:
	var p_uid: int = int(p["uid"])
	var rar_cfg: Dictionary = GameData.RARITIES[int(p["rar"])]
	var hero_card: PanelContainer = _make_card_panel(Color(str(rar_cfg["c"])))

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 18)
	hero_card.add_child(hbox)

	var stage_holder := Control.new()
	stage_holder.custom_minimum_size = Vector2(260, 260)
	hbox.add_child(stage_holder)
	if show_art_mode and str(p.get("art", "")) != "":
		_add_art_rect(stage_holder, str(p["art"]))
	else:
		hero_view = _add_creature_view(stage_holder, Vector2(260, 260), p, 1.0)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 6)
	hbox.add_child(info)

	var nm := Label.new()
	nm.text = "%s  [%s · Ур.%d]" % [str(p["name"]), str(rar_cfg["n"]), int(p["lvl"])]
	nm.add_theme_font_size_override("font_size", 24)
	info.add_child(nm)

	var lvl: int = int(p.get("lvl", 1))
	var xp: int = int(p.get("xp", 0))
	var need: int = GameData.xp_to_next(lvl)
	var xp_lbl := Label.new()
	if lvl >= GameData.MAX_LVL:
		xp_lbl.text = "Ур. %d · максимум" % lvl
	else:
		xp_lbl.text = "Ур. %d · опыт %d/%d" % [lvl, xp, need]
	xp_lbl.add_theme_color_override("font_color", Color("#7dd3fc"))
	info.add_child(xp_lbl)

	var xp_bar := ProgressBar.new()
	xp_bar.custom_minimum_size = Vector2(0, 14)
	xp_bar.show_percentage = false
	xp_bar.max_value = 1.0 if lvl >= GameData.MAX_LVL else float(maxi(1, need))
	xp_bar.value = 1.0 if lvl >= GameData.MAX_LVL else clampf(float(xp), 0.0, xp_bar.max_value)
	_style_xp_bar(xp_bar)
	info.add_child(xp_bar)

	var st: Array = GameData.calc_stats(p)
	var sl := Label.new()
	sl.text = "HP %d · Сила %d · Защ %d · Маг %d · Скор %d" % [
		int(st[0]), int(st[1]), int(st[2]), int(st[3]), int(st[4])
	]
	sl.add_theme_color_override("font_color", Color("#ffd23f"))
	info.add_child(sl)

	var bio := Label.new()
	bio.text = str(p.get("bio", ""))
	bio.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_child(bio)

	info.add_child(_build_passives_label(p))
	info.add_child(_build_hero_actions(p, stage_holder))
	info.add_child(_build_hero_team_release_actions(p, p_uid))
	return hero_card


func _build_hero_actions(p: Dictionary, stage_holder: Control) -> HBoxContainer:
	var acts := HBoxContainer.new()
	acts.add_theme_constant_override("separation", 8)

	var prev_b: Button = _make_btn("◀", Vector2(54, 48))
	prev_b.pressed.connect(func() -> void:
		var cnt: int = GameData.roster.size()
		hero_idx = (hero_idx - 1 + cnt) % cnt
		request_refresh()
	)
	acts.add_child(prev_b)

	var next_b: Button = _make_btn("▶", Vector2(54, 48))
	next_b.pressed.connect(func() -> void:
		hero_idx = (hero_idx + 1) % GameData.roster.size()
		request_refresh()
	)
	acts.add_child(next_b)

	var mut_b: Button = _make_btn("🧬 Мутировать (30)", Vector2(0, 48))
	mut_b.pressed.connect(func() -> void:
		var pos: Vector2 = stage_holder.global_position
		var mn: String = GameData.mutate_existing(p)
		if mn != "" and is_instance_valid(fx):
			fx.burst(pos + Vector2(130, 130), Color("#a855f7"), 30, 240.0)
			fx.pop_text(pos + Vector2(130, 80), "🧬 " + mn, Color("#a8ff60"), true)
	)
	acts.add_child(mut_b)

	if str(p.get("art", "")) != "":
		var art_b: Button = _make_btn("🎨 Модель / Арт", Vector2(0, 48))
		art_b.pressed.connect(func() -> void:
			show_art_mode = not show_art_mode
			request_refresh()
		)
		acts.add_child(art_b)
	return acts


func _build_hero_team_release_actions(p: Dictionary, p_uid: int) -> HBoxContainer:
	var acts2 := HBoxContainer.new()
	acts2.add_theme_constant_override("separation", 8)

	var in_team: bool = GameData.is_in_team(p_uid)
	var team_b := Button.new()
	team_b.custom_minimum_size = Vector2(0, 48)
	if in_team:
		team_b.text = "Убрать из команды"
		team_b.pressed.connect(func() -> void: GameData.team_remove(p_uid))
	elif GameData.team_units().size() >= GameData.TEAM_SIZE:
		team_b.text = "Команда полная"
		team_b.disabled = true
	else:
		team_b.text = "В команду"
		team_b.pressed.connect(func() -> void: GameData.team_add(p_uid))
	acts2.add_child(team_b)

	var rel_b := Button.new()
	rel_b.custom_minimum_size = Vector2(0, 48)
	if GameData.can_release(p_uid):
		var refund: int = GameData.release_refund(p)
		rel_b.text = "Отпустить (+%d)" % refund
		rel_b.pressed.connect(func() -> void: _confirm_release(p))
	else:
		rel_b.disabled = true
		if in_team:
			rel_b.text = "Отпустить (в команде)"
			rel_b.tooltip_text = "Сначала убери персонажа из команды"
		else:
			rel_b.text = "Отпустить (последний)"
			rel_b.tooltip_text = "Нельзя отпустить последнего персонажа"
	acts2.add_child(rel_b)
	return acts2


func _build_roster_grid() -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	for i in range(GameData.roster.size()):
		var u: Dictionary = GameData.roster[i]
		var u_uid: int = int(u["uid"])
		var rc: Dictionary = GameData.RARITIES[int(u["rar"])]
		var muts: Array = u["muts"]
		var b := Button.new()
		b.custom_minimum_size = Vector2(0, 64)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var mut_tag: String = " 🧬×%d" % muts.size() if not muts.is_empty() else ""
		var team_tag: String = " · в команде" if GameData.is_in_team(u_uid) else ""
		b.text = "%s\n%s · Ур.%d%s%s" % [
			str(u["name"]), str(rc["n"]), int(u["lvl"]), mut_tag, team_tag
		]
		var idx: int = i
		b.pressed.connect(func() -> void:
			hero_idx = idx
			request_refresh()
		)
		grid.add_child(b)
	return grid


func _build_team_block() -> PanelContainer:
	var t_units: Array = GameData.team_units()
	var card: PanelContainer = _make_card_panel(Color("#38bdf8"))
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	card.add_child(vb)

	var hdr := Label.new()
	hdr.text = "Команда (%d/%d) — порядок выхода в бой" % [t_units.size(), GameData.TEAM_SIZE]
	hdr.add_theme_font_size_override("font_size", 18)
	hdr.add_theme_color_override("font_color", Color("#ffd23f"))
	vb.add_child(hdr)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	vb.add_child(row)

	for slot_i in range(GameData.TEAM_SIZE):
		var slot_card: PanelContainer = _make_inner_panel()
		slot_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(slot_card)

		var svb := VBoxContainer.new()
		svb.add_theme_constant_override("separation", 6)
		slot_card.add_child(svb)

		if slot_i < t_units.size():
			var tu: Dictionary = t_units[slot_i]
			var t_uid: int = int(tu["uid"])
			var sel_b := Button.new()
			sel_b.custom_minimum_size = Vector2(0, 48)
			sel_b.text = "%d. %s · Ур. %d" % [slot_i + 1, str(tu["name"]), int(tu["lvl"])]
			sel_b.pressed.connect(func() -> void:
				for r_i in range(GameData.roster.size()):
					if int(GameData.roster[r_i]["uid"]) == t_uid:
						hero_idx = r_i
						break
				request_refresh()
			)
			svb.add_child(sel_b)

			var ctrl := HBoxContainer.new()
			ctrl.add_theme_constant_override("separation", 6)
			svb.add_child(ctrl)

			var prev_slot_b: Button = _make_btn("Раньше", Vector2(0, 48), true)
			prev_slot_b.disabled = slot_i == 0
			prev_slot_b.pressed.connect(func() -> void: GameData.team_move(t_uid, -1))
			ctrl.add_child(prev_slot_b)

			var next_slot_b: Button = _make_btn("Позже", Vector2(0, 48), true)
			next_slot_b.disabled = slot_i >= t_units.size() - 1
			next_slot_b.pressed.connect(func() -> void: GameData.team_move(t_uid, 1))
			ctrl.add_child(next_slot_b)

			var rem_b: Button = _make_btn("Убрать", Vector2(0, 48), true)
			rem_b.pressed.connect(func() -> void: GameData.team_remove(t_uid))
			ctrl.add_child(rem_b)
		else:
			var empty_lbl := Label.new()
			empty_lbl.text = "%d. Пусто" % (slot_i + 1)
			empty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			empty_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			empty_lbl.custom_minimum_size = Vector2(0, 102)
			empty_lbl.add_theme_color_override("font_color", Color("#94a3b8"))
			svb.add_child(empty_lbl)

	return card


func _confirm_release(p: Dictionary) -> void:
	var uid: int = int(p["uid"])
	if not GameData.can_release(uid):
		return
	var refund: int = GameData.release_refund(p)
	var dlg := ConfirmationDialog.new()
	dlg.title = "Отпустить персонажа"
	dlg.dialog_text = "%s уйдёт из Супердома. Вернётся %d пузи-крема." % [str(p["name"]), refund]
	dlg.ok_button_text = "Отпустить"
	dlg.cancel_button_text = "Оставить"
	dlg.confirmed.connect(func() -> void:
		var got: int = GameData.release(uid)
		dlg.queue_free()
		if got > 0:
			hero_idx = clampi(hero_idx, 0, maxi(0, GameData.roster.size() - 1))
			if is_instance_valid(fx):
				fx.pop_text(get_viewport_rect().size * 0.5, "+%d пузи-крема" % got, Color("#ffd23f"))
	)
	dlg.canceled.connect(dlg.queue_free)
	add_child(dlg)
	dlg.popup_centered()


func _style_xp_bar(bar: ProgressBar) -> void:
	bar.add_theme_stylebox_override("background", _make_box(Color(0.07, 0.04, 0.14, 0.9), 6))
	bar.add_theme_stylebox_override("fill", _make_box(Color("#38bdf8"), 6))


func _build_passives_label(p: Dictionary) -> Label:
	var ps: Dictionary = p.get("pass", {})
	var lines: PackedStringArray = PackedStringArray()
	var muts: Array = p.get("muts", [])
	if not muts.is_empty():
		var mns: PackedStringArray = PackedStringArray()
		for mid in muts:
			var md: Dictionary = GameData.get_mut(str(mid))
			if not md.is_empty():
				mns.append(str(md["n"]))
		lines.append("🧬 Мутации: " + ", ".join(mns))
	if str(ps.get("m", "")) != "":
		var m: Dictionary = GameData.get_pass_mega(str(ps["m"]))
		if not m.is_empty():
			lines.append("👑 МЕГА: %s — %s (%s)" % [str(m["n"]), str(m["d"]), str(m["wk"])])
	var u_list: Array = ps.get("u", [])
	if not u_list.is_empty():
		var uns: PackedStringArray = PackedStringArray()
		for uid_s in u_list:
			var u: Dictionary = GameData.get_pass_uniq(str(uid_s))
			if not u.is_empty():
				uns.append(str(u["n"]))
		lines.append("⚡ Уникальные: " + ", ".join(uns))
	var st_list: Array = ps.get("st", [])
	if not st_list.is_empty():
		var sns: PackedStringArray = PackedStringArray()
		for sid in st_list:
			var s: Dictionary = GameData.get_pass_stat(str(sid))
			if not s.is_empty():
				sns.append("%s (%s)" % [str(s["n"]), str(s["d"])])
		lines.append("◆ Стат: " + ", ".join(sns))
	if lines.is_empty():
		lines.append("Обычная редкость — без пассивок.")
	var lbl := Label.new()
	lbl.text = "\n".join(lines)
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.add_theme_font_size_override("font_size", 14)
	return lbl


func _make_btn(txt: String, min_size: Vector2, expand: bool = false) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = min_size
	if expand:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return b


func _add_creature_view(
	holder: Control, min_size: Vector2, p: Dictionary, facing: float
) -> CreatureView:
	var cv := CreatureView.new()
	cv.set_anchors_preset(Control.PRESET_FULL_RECT)
	cv.custom_minimum_size = min_size
	holder.add_child(cv)
	cv.show_creature(p, facing)
	return cv


func _add_art_rect(holder: Control, art_path: String) -> void:
	var tr := TextureRect.new()
	tr.texture = load(art_path)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	tr.set_anchors_preset(Control.PRESET_FULL_RECT)
	tr.material = holo_mat
	holder.add_child(tr)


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


func _make_inner_panel() -> PanelContainer:
	var pc := PanelContainer.new()
	var sb: StyleBoxFlat = _make_box(
		Color(0.08, 0.05, 0.16, 0.85), 14, Color(0.35, 0.25, 0.55, 0.7), 2
	)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	pc.add_theme_stylebox_override("panel", sb)
	return pc
