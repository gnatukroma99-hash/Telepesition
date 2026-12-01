extends "res://__smoke/smoke_base.gd"
## Visual gallery of every base control and theme variation on Night and Day themes.
## Saves PNGs into --shots=<dir> as theme_*.png.

const ELEMENT_NAMES: Array[String] = [
	"Пламя", "Вода", "Флора", "Молния", "Лёд",
	"Ветер", "Земля", "Свет", "Тень", "Космос",
]
const RARITY_NAMES: Array[String] = [
	"Обычная", "Редкая", "Эпическая", "Легендарная", "Высш. лега",
]

var _out_dir: String = ""
var _stage: Control
var _bg_rect: ColorRect
var _content_holder: Control
var _theme_night: Theme
var _theme_day: Theme


func _ready() -> void:
	await get_tree().process_frame
	get_tree().root.gui_embed_subwindows = true
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			_out_dir = a.substr(8)
	_theme_night = load("res://ui/theme.tres") as Theme
	_theme_day = load("res://ui/theme_light.tres") as Theme
	check(_theme_night != null, "night theme loaded")
	check(_theme_day != null, "day theme loaded")

	_stage = Control.new()
	_stage.set_anchors_preset(Control.PRESET_FULL_RECT)
	get_tree().root.add_child(_stage)

	_bg_rect = ColorRect.new()
	_bg_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = load("res://shaders/bg_sky.gdshader")
	_bg_rect.material = sky_mat
	_stage.add_child(_bg_rect)

	_content_holder = Control.new()
	_content_holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	_stage.add_child(_content_holder)

	await _capture_mode(true, "night")
	await _capture_mode(false, "day")

	_stage.queue_free()
	finish()


func _capture_mode(is_night: bool, tag: String) -> void:
	get_tree().root.theme = _theme_night if is_night else _theme_day
	var mat: ShaderMaterial = _bg_rect.material as ShaderMaterial
	mat.set_shader_parameter("night_mode", 1.0 if is_night else 0.0)
	mat.set_shader_parameter("top_col", UiTokens.col("sky_top", is_night))
	mat.set_shader_parameter("bot_col", UiTokens.col("sky_bottom", is_night))

	_clear_holder()
	_build_controls_page(is_night)
	await frames(4)
	await _shot("theme_%s_controls" % tag)

	_clear_holder()
	_build_cards_page(is_night)
	await frames(4)
	await _shot("theme_%s_cards" % tag)

	_clear_holder()
	_build_popup_page(is_night)
	await frames(4)
	await _shot("theme_%s_popup" % tag)

	_clear_holder()
	_build_stage3_page(is_night)
	await frames(4)
	await _shot("theme_%s_stage3" % tag)


func _clear_holder() -> void:
	for c in _content_holder.get_children():
		c.queue_free()


func _shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	img.save_png(_out_dir.path_join(shot_name + ".png"))
	print("SMOKE pass: shot ", shot_name)


func _lbl(txt: String, variation: String = "") -> Label:
	var l := Label.new()
	l.text = txt
	if variation != "":
		l.theme_type_variation = StringName(variation)
	return l


func _btn(
	txt: String,
	variation: String = "",
	toggled: bool = false,
	dis: bool = false,
	min_sz: Vector2 = Vector2.ZERO
) -> Button:
	var b := Button.new()
	b.text = txt
	if variation != "":
		b.theme_type_variation = StringName(variation)
	if toggled:
		b.toggle_mode = true
		b.button_pressed = true
	b.disabled = dis
	if min_sz != Vector2.ZERO:
		b.custom_minimum_size = min_sz
	return b


func _build_controls_page(is_night: bool) -> void:
	var root_vb := VBoxContainer.new()
	root_vb.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_vb.add_theme_constant_override("separation", 10)
	_content_holder.add_child(root_vb)

	# TopBarPanel
	var top := PanelContainer.new()
	top.theme_type_variation = &"TopBarPanel"
	root_vb.add_child(top)
	var top_hb := HBoxContainer.new()
	top_hb.add_theme_constant_override("separation", 16)
	top.add_child(top_hb)
	top_hb.add_child(_lbl("Телепузтопия · Ёё", "TitleLabel"))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_hb.add_child(sp)
	var gold_chip := PanelContainer.new()
	gold_chip.theme_type_variation = &"ChipPanel"
	gold_chip.add_child(_lbl("1 250 крема", "GoldLabel"))
	top_hb.add_child(gold_chip)
	top_hb.add_child(_lbl("Режим: Ночь" if is_night else "Режим: День", "SubtitleLabel"))
	top_hb.add_child(_btn("Д", "IconButton", false, false, Vector2(48, 48)))
	top_hb.add_child(_btn("Н", "IconButton", true, false, Vector2(48, 48)))

	# Middle 3 columns
	var mid_m := MarginContainer.new()
	mid_m.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid_m.add_theme_constant_override("margin_left", 16)
	mid_m.add_theme_constant_override("margin_right", 16)
	root_vb.add_child(mid_m)

	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 16)
	mid_m.add_child(cols)

	# Column 1: Typography & Labels
	var c1 := PanelContainer.new()
	c1.theme_type_variation = &"CardPanel"
	c1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(c1)
	var v1 := VBoxContainer.new()
	v1.add_theme_constant_override("separation", 6)
	c1.add_child(v1)
	v1.add_child(_lbl("Заголовок 34", "HeadingLabel"))
	v1.add_child(_lbl("Титул 26 · Ёжик", "TitleLabel"))
	v1.add_child(_lbl("Подзаголовок 20", "SubtitleLabel"))
	v1.add_child(_lbl("Обычный текст 16 (Nunito Regular)"))
	v1.add_child(_lbl("Приглушённый текст DimLabel", "DimLabel"))
	v1.add_child(HSeparator.new())
	var sem_grid := GridContainer.new()
	sem_grid.columns = 2
	sem_grid.add_theme_constant_override("h_separation", 12)
	sem_grid.add_theme_constant_override("v_separation", 6)
	v1.add_child(sem_grid)
	sem_grid.add_child(_lbl("Золото: +450", "GoldLabel"))
	sem_grid.add_child(_lbl("Успех: Победа!", "SuccessLabel"))
	sem_grid.add_child(_lbl("Опасно: Пораж.", "DangerLabel"))
	sem_grid.add_child(_lbl("Внимание: Мало", "WarningLabel"))
	sem_grid.add_child(_lbl("Инфо: Шанс 15%", "InfoLabel"))
	var badge_row := HBoxContainer.new()
	badge_row.add_theme_constant_override("separation", 8)
	var chip_p := PanelContainer.new()
	chip_p.theme_type_variation = &"ChipPanel"
	chip_p.add_child(_lbl("Чип-метка", "ChipLabel"))
	badge_row.add_child(chip_p)
	var bdg_p := PanelContainer.new()
	bdg_p.theme_type_variation = &"InnerPanel"
	bdg_p.add_child(_lbl("14px [Q]", "BadgeLabel"))
	badge_row.add_child(bdg_p)
	sem_grid.add_child(badge_row)

	v1.add_child(HSeparator.new())
	var rtl := RichTextLabel.new()
	rtl.bbcode_enabled = true
	rtl.fit_content = true
	rtl.text = "RichText: [b]Жирный Ёё[/b] и обычный текст, 16px минимум."
	v1.add_child(rtl)

	var tip := PanelContainer.new()
	tip.theme_type_variation = &"TooltipPanel"
	var tip_l := _lbl("Подсказка TooltipPanel: +15% урона стихией Пламя.", "TooltipLabel")
	tip_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip.add_child(tip_l)
	v1.add_child(tip)

	# Column 2: Buttons, Toggles, Inputs
	var c2 := PanelContainer.new()
	c2.theme_type_variation = &"CardPanel"
	c2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(c2)
	var v2 := VBoxContainer.new()
	v2.add_theme_constant_override("separation", 8)
	c2.add_child(v2)
	v2.add_child(_lbl("Кнопки и состояния", "SubtitleLabel"))

	var b_row1 := HBoxContainer.new()
	b_row1.add_theme_constant_override("separation", 8)
	var focus_btn: Button = _btn("В фокусе", "PrimaryButton")
	b_row1.add_child(focus_btn)
	b_row1.add_child(_btn("Выключена", "PrimaryButton", false, true))
	v2.add_child(b_row1)

	var b_row2 := HBoxContainer.new()
	b_row2.add_theme_constant_override("separation", 8)
	b_row2.add_child(_btn("Обычная"))
	b_row2.add_child(_btn("Опасная", "DangerButton"))
	b_row2.add_child(_btn("Призрак", "GhostButton"))
	v2.add_child(b_row2)

	var seg_row := HBoxContainer.new()
	seg_row.add_theme_constant_override("separation", 6)
	seg_row.add_child(_btn("Скорость ×1", "SegmentButton", true))
	seg_row.add_child(_btn("Скорость ×2", "SegmentButton", false))
	seg_row.add_child(_btn("Откл.", "SegmentButton", false, true))
	v2.add_child(seg_row)

	v2.add_child(HSeparator.new())
	var chk_row := HBoxContainer.new()
	chk_row.add_theme_constant_override("separation", 12)
	var cb1 := CheckBox.new()
	cb1.text = "Звук"
	cb1.button_pressed = true
	var cb2 := CheckBox.new()
	cb2.text = "Тряска"
	var cb3 := CheckBox.new()
	cb3.text = "Выкл"
	cb3.disabled = true
	chk_row.add_child(cb1)
	chk_row.add_child(cb2)
	chk_row.add_child(cb3)
	v2.add_child(chk_row)

	var tog_row := HBoxContainer.new()
	tog_row.add_theme_constant_override("separation", 12)
	var tb1 := CheckButton.new()
	tb1.text = "Мутаген"
	tb1.button_pressed = true
	var tb2 := CheckButton.new()
	tb2.text = "Вибрация"
	tog_row.add_child(tb1)
	tog_row.add_child(tb2)
	v2.add_child(tog_row)

	var opt := OptionButton.new()
	opt.add_item("Графика: Высокая")
	opt.add_item("Графика: Средняя")
	opt.add_item("Графика: Ультра")
	v2.add_child(opt)

	var inp_row := HBoxContainer.new()
	inp_row.add_theme_constant_override("separation", 8)
	var le1 := LineEdit.new()
	le1.text = "Имя: По-Ёжик"
	le1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var le2 := LineEdit.new()
	le2.placeholder_text = "Только чтение"
	le2.editable = false
	le2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inp_row.add_child(le1)
	inp_row.add_child(le2)
	v2.add_child(inp_row)

	var hs := HScrollBar.new()
	hs.max_value = 100.0
	hs.page = 35.0
	hs.value = 30.0
	hs.custom_minimum_size = Vector2(0, 14)
	v2.add_child(hs)

	# Column 3: Bars, Panels, HUD over bright 3D mock
	var c3 := PanelContainer.new()
	c3.theme_type_variation = &"CardPanel"
	c3.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(c3)
	var v3 := VBoxContainer.new()
	v3.add_theme_constant_override("separation", 8)
	c3.add_child(v3)
	v3.add_child(_lbl("Полосы и контейнеры", "SubtitleLabel"))
	var bar_specs: Array = [
		["XpBar", 68.0],
		["HpBarPlayer", 82.0],
		["HpBarEnemy", 44.0],
		["EnergyBar", 75.0],
		["StatBar", 60.0],
	]
	for spec in bar_specs:
		var pb := ProgressBar.new()
		pb.theme_type_variation = StringName(str(spec[0]))
		pb.value = float(spec[1])
		pb.custom_minimum_size = Vector2(0, 24)
		v3.add_child(pb)

	var inner := PanelContainer.new()
	inner.theme_type_variation = &"InnerPanel"
	var inner_l := _lbl("InnerPanel — вложенная область предпросмотра", "DimLabel")
	inner_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	inner.add_child(inner_l)
	v3.add_child(inner)

	var show_p := PanelContainer.new()
	show_p.theme_type_variation = &"ShowcasePanel"
	show_p.custom_minimum_size = Vector2(0, 64)
	var show_sel := Panel.new()
	show_sel.theme_type_variation = &"SelectionFrame"
	show_sel.set_anchors_preset(Control.PRESET_FULL_RECT)
	var show_lbl := _lbl("ShowcasePanel + SelectionFrame", "SubtitleLabel")
	show_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	show_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	show_p.add_child(show_lbl)
	show_p.add_child(show_sel)
	v3.add_child(show_p)

	# Bright backdrop to prove HudPanel + OutlinedLabel legibility over 3D
	var bright_mock := ColorRect.new()
	bright_mock.color = Color("#9be3ff")
	bright_mock.custom_minimum_size = Vector2(0, 118)
	v3.add_child(bright_mock)
	var hud_m := MarginContainer.new()
	hud_m.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud_m.add_theme_constant_override("margin_left", 10)
	hud_m.add_theme_constant_override("margin_right", 10)
	hud_m.add_theme_constant_override("margin_top", 8)
	hud_m.add_theme_constant_override("margin_bottom", 8)
	bright_mock.add_child(hud_m)
	var hud_vb := VBoxContainer.new()
	hud_vb.add_theme_constant_override("separation", 6)
	hud_m.add_child(hud_vb)
	hud_vb.add_child(_lbl("OutlinedLabel на яркой 3D-сцене!", "OutlinedLabel"))
	var hud_p := PanelContainer.new()
	hud_p.theme_type_variation = &"HudPanel"
	var hud_inner := VBoxContainer.new()
	hud_inner.add_theme_constant_override("separation", 4)
	hud_inner.add_child(_lbl("HudPanel · Инферно-По · 240/300 HP", "ChipLabel"))
	var hud_hp := ProgressBar.new()
	hud_hp.theme_type_variation = &"HpBarPlayer"
	hud_hp.value = 80.0
	hud_hp.show_percentage = false
	hud_hp.custom_minimum_size = Vector2(0, 12)
	hud_inner.add_child(hud_hp)
	hud_p.add_child(hud_inner)
	hud_vb.add_child(hud_p)

	var vs := VScrollBar.new()
	vs.max_value = 100.0
	vs.page = 35.0
	vs.value = 25.0
	vs.custom_minimum_size = Vector2(14, 0)
	cols.add_child(vs)

	# NavBarPanel at bottom
	var nav := PanelContainer.new()
	nav.theme_type_variation = &"NavBarPanel"
	root_vb.add_child(nav)
	var nav_hb := HBoxContainer.new()
	nav_hb.add_theme_constant_override("separation", 12)
	nav.add_child(nav_hb)
	var tabs: Array[String] = ["Супердом", "Лаборатория", "Арена", "Высш. леги"]
	for i in range(tabs.size()):
		var nb := _btn(tabs[i], "NavButton", i == 0, false, Vector2(0, 52))
		nb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nav_hb.add_child(nb)

	focus_btn.grab_focus()


func _build_cards_page(is_night: bool) -> void:
	var m := MarginContainer.new()
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	m.add_theme_constant_override("margin_left", 20)
	m.add_theme_constant_override("margin_right", 20)
	m.add_theme_constant_override("margin_top", 16)
	m.add_theme_constant_override("margin_bottom", 16)
	_content_holder.add_child(m)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	m.add_child(vb)

	var mode_txt: String = "Ночь" if is_night else "День"
	vb.add_child(_lbl("Карточки редкостей R1–R5, чипы и кнопки стихий (%s)" % mode_txt, "TitleLabel"))

	# Row 1: CardPanelR1..R5
	var r1 := HBoxContainer.new()
	r1.add_theme_constant_override("separation", 14)
	vb.add_child(r1)
	for rar in range(1, 6):
		var cp := PanelContainer.new()
		cp.theme_type_variation = StringName("CardPanelR%d" % rar)
		cp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r1.add_child(cp)
		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 6)
		cp.add_child(cv)
		cv.add_child(_lbl("По-%d Ёё" % rar, "NameLabelR%d" % rar))
		var pl := PanelContainer.new()
		pl.theme_type_variation = StringName("RarityPlateR%d" % rar)
		pl.add_child(_lbl(RARITY_NAMES[rar - 1], "ChipLabel"))
		cv.add_child(pl)
		cv.add_child(_lbl("Ур. %d · CardPanelR%d" % [rar * 5, rar], "DimLabel"))
		var sb := ProgressBar.new()
		sb.theme_type_variation = &"StatBar"
		sb.value = float(35 + rar * 12)
		sb.show_percentage = false
		sb.custom_minimum_size = Vector2(0, 12)
		cv.add_child(sb)

	# Row 2: CardButtonR1..R5 normal vs selected
	var r2 := HBoxContainer.new()
	r2.add_theme_constant_override("separation", 14)
	vb.add_child(r2)
	for rar in range(1, 6):
		var cb := _btn(
			"CardButtonR%d\nОбычная" % rar, "CardButtonR%d" % rar, false, false, Vector2(0, 96)
		)
		cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r2.add_child(cb)

	var r3 := HBoxContainer.new()
	r3.add_theme_constant_override("separation", 14)
	vb.add_child(r3)
	for rar in range(1, 6):
		var is_dis: bool = rar == 1
		var lbl_txt: String = "CardButtonR1\nВыключена" if is_dis else "CardButtonR%d\nВыбрана!" % rar
		var cb := _btn(
			lbl_txt, "CardButtonR%d" % rar, not is_dis, is_dis, Vector2(0, 96)
		)
		cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r3.add_child(cb)

	# Row 4: ElementChip_x (10 elements)
	var chip_row := HFlowContainer.new()
	chip_row.add_theme_constant_override("h_separation", 8)
	chip_row.add_theme_constant_override("v_separation", 8)
	vb.add_child(chip_row)
	for i in range(10):
		var eid: String = UiTokens.element_id(i)
		var ec := PanelContainer.new()
		ec.theme_type_variation = StringName("ElementChip_%s" % eid)
		ec.add_child(_lbl(ELEMENT_NAMES[i], "ChipLabel"))
		chip_row.add_child(ec)

	# Row 5: SkillButton_x (10 elements, 2x5 grid)
	var sk_grid := GridContainer.new()
	sk_grid.columns = 5
	sk_grid.add_theme_constant_override("h_separation", 12)
	sk_grid.add_theme_constant_override("v_separation", 12)
	vb.add_child(sk_grid)
	for i in range(10):
		var eid: String = UiTokens.element_id(i)
		var sb := _btn(
			"%s · Удар" % ELEMENT_NAMES[i],
			"SkillButton_%s" % eid,
			false,
			i == 9,
			Vector2(0, 56)
		)
		sb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sk_grid.add_child(sb)


func _build_popup_page(_is_night: bool) -> void:
	var ov := PanelContainer.new()
	ov.theme_type_variation = &"OverlayPanel"
	ov.set_anchors_preset(Control.PRESET_FULL_RECT)
	_content_holder.add_child(ov)

	var dlg := PanelContainer.new()
	dlg.theme_type_variation = &"CardPanelR3"
	dlg.position = Vector2(120, 140)
	dlg.custom_minimum_size = Vector2(520, 0)
	_content_holder.add_child(dlg)

	var dv := VBoxContainer.new()
	dv.add_theme_constant_override("separation", 14)
	dlg.add_child(dv)
	dv.add_child(_lbl("Сбросить прогресс?", "TitleLabel"))
	var desc := _lbl("Все персонажи, команда и пузи-крем будут удалены без возврата.", "DimLabel")
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dv.add_child(desc)
	dv.add_child(HSeparator.new())

	var btn_hb := HBoxContainer.new()
	btn_hb.alignment = BoxContainer.ALIGNMENT_END
	btn_hb.add_theme_constant_override("separation", 12)
	btn_hb.add_child(_btn("Отмена", "GhostButton", false, false, Vector2(120, 48)))
	btn_hb.add_child(_btn("Сбросить", "DangerButton", false, false, Vector2(140, 48)))
	dv.add_child(btn_hb)

	var native_dlg := ConfirmationDialog.new()
	native_dlg.title = "Подтверждение · Ёё"
	native_dlg.dialog_text = "Отпустить персонажа и получить +60 пузи-крема?"
	native_dlg.ok_button_text = "Отпустить"
	native_dlg.cancel_button_text = "Оставить"
	_content_holder.add_child(native_dlg)
	native_dlg.popup(Rect2i(700, 160, 460, 180))

	var pm := PopupMenu.new()
	pm.add_item("Графика: Низкая")
	pm.add_check_item("Графика: Высокая")
	pm.set_item_checked(1, true)
	pm.add_separator("Опции")
	pm.add_radio_check_item("Модели 3D")
	pm.set_item_checked(3, true)
	pm.add_item("Недоступно")
	pm.set_item_disabled(4, true)
	_content_holder.add_child(pm)
	pm.popup(Rect2i(700, 420, 280, 210))


func _build_stage3_page(is_night: bool) -> void:
	var m := MarginContainer.new()
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	m.add_theme_constant_override("margin_left", 20)
	m.add_theme_constant_override("margin_right", 20)
	m.add_theme_constant_override("margin_top", 16)
	m.add_theme_constant_override("margin_bottom", 16)
	_content_holder.add_child(m)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	m.add_child(vb)

	var mode_txt: String = "Ночь" if is_night else "День"
	vb.add_child(_lbl("Этап 3 — новые вариации темы (%s)" % mode_txt, "TitleLabel"))

	var top_cols := HBoxContainer.new()
	top_cols.add_theme_constant_override("separation", 16)
	vb.add_child(top_cols)

	# HP bars + turn chips + reserve dots
	var c1 := PanelContainer.new()
	c1.theme_type_variation = &"CardPanel"
	c1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_cols.add_child(c1)
	var v1 := VBoxContainer.new()
	v1.add_theme_constant_override("separation", 10)
	c1.add_child(v1)
	v1.add_child(_lbl("HP-полосы, индикатор хода и точки запаса", "SubtitleLabel"))
	for spec in [["HpBarHigh", 78.0], ["HpBarMid", 36.0], ["HpBarLow", 14.0]]:
		var pb := ProgressBar.new()
		pb.theme_type_variation = StringName(str(spec[0]))
		pb.value = float(spec[1])
		pb.custom_minimum_size = Vector2(0, 24)
		v1.add_child(pb)

	var turn_row := HBoxContainer.new()
	turn_row.add_theme_constant_override("separation", 12)
	v1.add_child(turn_row)
	var tp := PanelContainer.new()
	tp.theme_type_variation = &"TurnPlayerChip"
	tp.add_child(_lbl("Твой ход", "ChipLabel"))
	turn_row.add_child(tp)
	var te := PanelContainer.new()
	te.theme_type_variation = &"TurnEnemyChip"
	te.add_child(_lbl("Ход соперника", "ChipLabel"))
	turn_row.add_child(te)

	var dot_hud := PanelContainer.new()
	dot_hud.theme_type_variation = &"HudPanel"
	v1.add_child(dot_hud)
	var dot_hb := HBoxContainer.new()
	dot_hb.add_theme_constant_override("separation", 10)
	dot_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	dot_hud.add_child(dot_hb)
	dot_hb.add_child(_lbl("Запас команды:", "ChipLabel"))
	for dvar in ["ReserveDotActive", "ReserveDotAlive", "ReserveDotFainted"]:
		var d := Panel.new()
		d.theme_type_variation = StringName(dvar)
		d.custom_minimum_size = Vector2(14, 14)
		d.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		dot_hb.add_child(d)

	# Effectiveness tags standalone and on skill buttons
	var c2 := PanelContainer.new()
	c2.theme_type_variation = &"CardPanel"
	c2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_cols.add_child(c2)
	var v2 := VBoxContainer.new()
	v2.add_theme_constant_override("separation", 10)
	c2.add_child(v2)
	v2.add_child(_lbl("Метки эффективности и чип-кнопки", "SubtitleLabel"))
	var tag_row := HBoxContainer.new()
	tag_row.add_theme_constant_override("separation", 10)
	v2.add_child(tag_row)
	tag_row.add_child(_lbl("×2", "TagGoodLabel"))
	tag_row.add_child(_lbl("×4", "TagGoodLabel"))
	tag_row.add_child(_lbl("×0.5", "TagBadLabel"))
	tag_row.add_child(_lbl("×0.25", "TagBadLabel"))
	tag_row.add_child(_lbl("×0", "TagBadLabel"))

	var sk_row := HBoxContainer.new()
	sk_row.add_theme_constant_override("separation", 10)
	v2.add_child(sk_row)
	var sk1 := _btn("Огненный шар", "SkillButton_fire", false, false, Vector2(0, 56))
	sk1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var t1 := _lbl("×2", "TagGoodLabel")
	t1.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	t1.offset_left = -42
	t1.offset_top = 4
	t1.offset_right = -6
	sk1.add_child(t1)
	sk_row.add_child(sk1)
	var sk2 := _btn("Водная волна", "SkillButton_water", false, false, Vector2(0, 56))
	sk2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var t2 := _lbl("×0.5", "TagBadLabel")
	t2.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	t2.offset_left = -56
	t2.offset_top = 4
	t2.offset_right = -6
	sk2.add_child(t2)
	sk_row.add_child(sk2)

	var chip_row := HBoxContainer.new()
	chip_row.add_theme_constant_override("separation", 8)
	v2.add_child(chip_row)
	chip_row.add_child(_btn("ChipButton", "ChipButton", false, false, Vector2(0, 40)))
	chip_row.add_child(_btn("Активный", "ChipButton", true, false, Vector2(0, 40)))
	chip_row.add_child(_btn("Откл.", "ChipButton", false, true, Vector2(0, 40)))

	# Bottom row: ToggleCardButton & SlotButton
	var bot := PanelContainer.new()
	bot.theme_type_variation = &"CardPanel"
	bot.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(bot)
	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 12)
	bot.add_child(bv)
	bv.add_child(_lbl("ToggleCardButton (Мутаген) и SlotButton (Витрины)", "SubtitleLabel"))
	var bgrid := HBoxContainer.new()
	bgrid.add_theme_constant_override("separation", 14)
	bgrid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bv.add_child(bgrid)
	var tc1 := _btn("ToggleCard\nВыкл", "ToggleCardButton", false, false, Vector2(0, 120))
	tc1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var tc2 := _btn("ToggleCard\nВкл (+glow)", "ToggleCardButton", true, false, Vector2(0, 120))
	tc2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var tc3 := _btn("ToggleCard\nОткл.", "ToggleCardButton", false, true, Vector2(0, 120))
	tc3.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sl1 := _btn("SlotButton\nОбычный", "SlotButton", false, false, Vector2(0, 120))
	sl1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sl2 := _btn("SlotButton\nВ фокусе", "SlotButton", false, false, Vector2(0, 120))
	sl2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sl3 := _btn("SlotButton\nОткл.", "SlotButton", false, true, Vector2(0, 120))
	sl3.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for b in [tc1, tc2, tc3, sl1, sl2, sl3]:
		bgrid.add_child(b)
	sl2.grab_focus()
