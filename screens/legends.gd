extends ScreenBase
## Высшие легенды screen: trials ladder, model/art toggle, supreme legend cards.

signal trial_requested(trial_idx: int)
signal practice_requested(sup_key: String)

var show_art_mode: bool = false

@onready var _content: VBoxContainer = $Content


func _ready() -> void:
	screen_id = "supremes"
	if not GameData.roster_changed.is_connected(_on_data_changed):
		GameData.roster_changed.connect(_on_data_changed)
	if not GameData.progress_reset.is_connected(_on_data_changed):
		GameData.progress_reset.connect(_on_data_changed)


func _exit_tree() -> void:
	if GameData.roster_changed.is_connected(_on_data_changed):
		GameData.roster_changed.disconnect(_on_data_changed)
	if GameData.progress_reset.is_connected(_on_data_changed):
		GameData.progress_reset.disconnect(_on_data_changed)


func refresh() -> void:
	_clear_content()
	var h := Label.new()
	h.text = "👑 Высшие Легенды (Высш. леги) — Анимированные 2D-модели + Аниме-арты"
	h.add_theme_font_size_override("font_size", 22)
	_content.add_child(h)

	_content.add_child(_build_trials_ladder())

	var mode_txt: String = "Сейчас Аниме-арт" if show_art_mode else "Сейчас Живая 2D-модель"
	var toggle_b: Button = _make_btn("🔄 Переключить вид: " + mode_txt, Vector2(0, 48))
	toggle_b.pressed.connect(func() -> void:
		show_art_mode = not show_art_mode
		request_refresh()
	)
	_content.add_child(toggle_b)

	for key_v in GameData.SUPREME_LEGENDS.keys():
		var key: String = str(key_v)
		_content.add_child(_build_legend_card(key))


func _on_data_changed() -> void:
	request_refresh()


func _clear_content() -> void:
	if _content == null:
		return
	for c in _content.get_children():
		_content.remove_child(c)
		c.queue_free()


func _build_legend_card(key: String) -> PanelContainer:
	var demo: Dictionary = GameData.make_supreme_demo(key)
	var card: PanelContainer = _make_card_panel(Color("#ec4899"))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	card.add_child(row)

	var holder := Control.new()
	holder.custom_minimum_size = Vector2(220, 220)
	row.add_child(holder)
	if show_art_mode:
		_add_art_rect(holder, str(demo["art"]))
	else:
		_add_creature_view(holder, Vector2(220, 220), demo, 1.0)

	var inf := VBoxContainer.new()
	inf.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inf.add_theme_constant_override("separation", 6)
	row.add_child(inf)

	inf.add_child(_make_lbl("👑 %s  [Высш. лега]" % str(demo["name"]), 20))
	inf.add_child(_make_lbl("Рецепт: " + str(demo["recipe"]), 0, Color("#ffd23f")))
	inf.add_child(_build_passives_label(demo))

	var ult_cfg: Dictionary = GameData.ULTS.get(key, {})
	if not ult_cfg.is_empty():
		var ucol: Color = Color(str(ult_cfg.get("col", "#f472b6"))).lightened(0.28)
		inf.add_child(_make_lbl(
			"Ульта: %s — %s" % [str(ult_cfg["n"]), str(ult_cfg["d"])], 15, ucol, true
		))

	var test_b: Button = _make_btn("⚔️ Тест-бой за %s!" % str(demo["name"]), Vector2(0, 48))
	var sup_k: String = key
	test_b.pressed.connect(func() -> void: practice_requested.emit(sup_k))
	inf.add_child(test_b)
	return card


func _build_trials_ladder() -> PanelContainer:
	var card: PanelContainer = _make_card_panel(Color("#f59e0b"))
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	card.add_child(vb)

	var title := Label.new()
	title.text = "Испытания — лестница Высших легенд"
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", Color("#ffd23f"))
	vb.add_child(title)

	for i in range(GameData.TRIALS.size()):
		var tr_cfg: Dictionary = GameData.TRIALS[i]
		var t_key: String = str(tr_cfg["key"])
		var t_lvl: int = int(tr_cfg["lvl"])
		var t_rew: int = int(tr_cfg["reward"])
		var leg_cfg: Dictionary = GameData.SUPREME_LEGENDS.get(t_key, {})
		var leg_name: String = str(leg_cfg.get("name", t_key))
		var is_done: bool = GameData.trials_done.has(i)
		var is_open: bool = GameData.trial_unlocked(i)

		var row_card: PanelContainer = _make_inner_panel()
		vb.add_child(row_card)
		var hrow := HBoxContainer.new()
		hrow.add_theme_constant_override("separation", 12)
		row_card.add_child(hrow)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 2)
		hrow.add_child(info)

		info.add_child(_make_lbl("Испытание %d: %s" % [i + 1, leg_name], 18))
		info.add_child(_make_lbl(
			"Рекомендуемый уровень: %d · Награда: %d пузи-крема" % [t_lvl, t_rew],
			0, Color("#ffd23f"), true
		))
		var st_txt: String = (
			"Статус: Пройдено" if is_done else (
				"Статус: Доступно" if is_open else "Статус: Закрыто — пройди предыдущее"
			)
		)
		var st_col: Color = Color("#4ade80") if is_done else (
			Color("#38bdf8") if is_open else Color("#94a3b8")
		)
		info.add_child(_make_lbl(st_txt, 0, st_col))

		var start_b := Button.new()
		start_b.text = "Начать испытание"
		start_b.custom_minimum_size = Vector2(200, 48)
		start_b.disabled = not is_open
		var tr_i: int = i
		start_b.pressed.connect(func() -> void: trial_requested.emit(tr_i))
		hrow.add_child(start_b)

	return card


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
