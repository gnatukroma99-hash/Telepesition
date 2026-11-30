extends ScreenBase
## Лаборатория screen: parent selection, mutagen toggle, breeding preview, breed action.

signal creature_bred(uid: int)

var use_mutagen: bool = true

@onready var _content: VBoxContainer = $Content


func _ready() -> void:
	screen_id = "lab"
	if not GameData.custard_changed.is_connected(_on_custard_changed):
		GameData.custard_changed.connect(_on_custard_changed)
	if not GameData.roster_changed.is_connected(_on_data_changed):
		GameData.roster_changed.connect(_on_data_changed)
	if not GameData.progress_reset.is_connected(_on_data_changed):
		GameData.progress_reset.connect(_on_data_changed)


func _exit_tree() -> void:
	if GameData.custard_changed.is_connected(_on_custard_changed):
		GameData.custard_changed.disconnect(_on_custard_changed)
	if GameData.roster_changed.is_connected(_on_data_changed):
		GameData.roster_changed.disconnect(_on_data_changed)
	if GameData.progress_reset.is_connected(_on_data_changed):
		GameData.progress_reset.disconnect(_on_data_changed)


func refresh() -> void:
	_clear_content()
	if GameData.roster.is_empty():
		return
	var a: Dictionary = GameData.get_by_uid(int(GameData.lab_pair[0]))
	var b: Dictionary = GameData.get_by_uid(int(GameData.lab_pair[1]))
	if a.is_empty():
		a = GameData.roster[0]
	if b.is_empty() or int(b["uid"]) == int(a["uid"]):
		for u_d: Dictionary in GameData.roster:
			if int(u_d["uid"]) != int(a["uid"]):
				b = u_d
				break
		if b.is_empty():
			b = a

	var panel: PanelContainer = _make_card_panel(Color("#a855f7"))
	_content.add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	panel.add_child(vb)

	var h := Label.new()
	h.text = "🧪 Пузи-лаборатория: скрести родителей и выведи Высш. легу!"
	h.add_theme_font_size_override("font_size", 22)
	vb.add_child(h)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	vb.add_child(row)

	var can_pair: bool = GameData.roster.size() >= 2 and int(a["uid"]) != int(b["uid"])
	for slot: int in [0, 1]:
		var par: Dictionary = a if slot == 0 else b
		row.add_child(_build_parent_slot(slot, par))

	var chk := CheckBox.new()
	chk.text = "🧬 Добавить Пузи-мутаген (+15 · 78% шанс мутации + выше шанс Леги)"
	chk.button_pressed = use_mutagen
	chk.toggled.connect(func(v: bool) -> void:
		use_mutagen = v
		request_refresh()
	)
	vb.add_child(chk)

	if can_pair:
		vb.add_child(_build_lab_preview(a, b, use_mutagen))
	else:
		var warn := Label.new()
		warn.text = "Для скрещивания нужно минимум два разных персонажа."
		warn.add_theme_color_override("font_color", Color("#fbbf24"))
		vb.add_child(warn)

	var cost: int = GameData.BREED_COST + (GameData.MUTAGEN_COST if use_mutagen else 0)
	var go_b := Button.new()
	go_b.text = "✨ Скрестить (%d пузи-крема)" % cost
	go_b.custom_minimum_size = Vector2(0, 58)
	go_b.add_theme_font_size_override("font_size", 20)
	go_b.disabled = not can_pair
	go_b.pressed.connect(func() -> void: _on_breed_pressed(a, b))
	vb.add_child(go_b)


func _on_custard_changed(_value: int) -> void:
	request_refresh()


func _on_data_changed() -> void:
	request_refresh()


func _clear_content() -> void:
	if _content == null:
		return
	for c in _content.get_children():
		_content.remove_child(c)
		c.queue_free()


func _build_parent_slot(slot: int, par: Dictionary) -> VBoxContainer:
	var sb := VBoxContainer.new()
	sb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(200, 210)
	sb.add_child(holder)
	_add_creature_view(holder, Vector2(200, 210), par, 1.0 if slot == 0 else -1.0)
	var btn := Button.new()
	btn.text = "%s (Ступ.%d) · Сменить" % [str(par["name"]), int(par["tier"])]
	btn.custom_minimum_size = Vector2(0, 48)
	btn.disabled = GameData.roster.size() < 2
	var sl_i: int = slot
	var par_uid: int = int(par["uid"])
	btn.pressed.connect(func() -> void:
		var cnt: int = GameData.roster.size()
		var cur_i: int = 0
		for r_i in range(cnt):
			if int(GameData.roster[r_i]["uid"]) == par_uid:
				cur_i = r_i
				break
		for step in range(1, cnt):
			var cand: Dictionary = GameData.roster[(cur_i + step) % cnt]
			if GameData.set_lab_slot(sl_i, int(cand["uid"])):
				request_refresh()
				break
	)
	sb.add_child(btn)
	return sb


func _on_breed_pressed(a: Dictionary, b: Dictionary) -> void:
	var child: Dictionary = GameData.breed(a, b, use_mutagen)
	if child.is_empty():
		return
	if is_instance_valid(fx):
		fx.burst(get_viewport_rect().size * 0.5, Color("#ffd23f"), 48, 320.0)
		if bool(child.get("supreme", false)):
			fx.show_mega_seal("ВЫСШАЯ ЛЕГА: " + str(child["name"]) + "!", Color("#ec4899"))
		elif int(child["rar"]) == 4:
			fx.show_mega_seal("ЛЕГЕНДАРКА: " + str(child["name"]) + "!", Color("#f59e0b"))
		else:
			fx.pop_text(
				get_viewport_rect().size * 0.5,
				"Родился: " + str(child["name"]), Color("#a8ff60"), true
			)
	creature_bred.emit(int(child["uid"]))
	navigate_requested.emit("home")


func _build_lab_preview(a: Dictionary, b: Dictionary, mutagen: bool) -> PanelContainer:
	var prev: Dictionary = GameData.breed_preview(a, b, mutagen)
	var pc: PanelContainer = _make_inner_panel()
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 5)
	pc.add_child(vb)

	var title := Label.new()
	title.text = "Предпросмотр скрещивания"
	title.add_theme_font_size_override("font_size", 17)
	title.add_theme_color_override("font_color", Color("#ffd23f"))
	vb.add_child(title)

	var pairs: Array = prev.get("pairs", [])
	var pair_names: PackedStringArray = PackedStringArray()
	for pair_v in pairs:
		var pair_arr: Array = pair_v
		var n1: String = str(GameData.ELEMENTS[int(pair_arr[0])]["n"])
		var n2: String = str(GameData.ELEMENTS[int(pair_arr[1])]["n"])
		pair_names.append("%s + %s" % [n1, n2])
	var wild_pct: float = float(prev.get("wild_chance", 0.0)) * 100.0
	var el_lbl := Label.new()
	el_lbl.text = "Стихии: %s (случайная примесь: %.0f%%)" % [", ".join(pair_names), wild_pct]
	el_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(el_lbl)

	var roman: Array[String] = ["0", "I", "II", "III", "IV"]
	var tiers: Dictionary = prev.get("tiers", {})
	var tier_parts: PackedStringArray = PackedStringArray()
	for t_i: int in [1, 2, 3, 4]:
		if tiers.has(t_i) and float(tiers[t_i]) > 0.0001:
			tier_parts.append("%s: %.0f%%" % [roman[t_i], float(tiers[t_i]) * 100.0])
	var tier_lbl := Label.new()
	tier_lbl.text = "Ступень: " + ", ".join(tier_parts)
	vb.add_child(tier_lbl)

	var rar_dict: Dictionary = prev.get("rarity", {})
	var rar_parts: PackedStringArray = PackedStringArray()
	for r_i: int in [1, 2, 3, 4, 5]:
		var r_name: String = str(GameData.RARITIES[r_i]["n"])
		var pct: float = float(rar_dict.get(r_i, 0.0)) * 100.0
		rar_parts.append("%s: %.1f%%" % [r_name, pct])
	var rar_lbl := Label.new()
	rar_lbl.text = "Шансы редкости: " + " · ".join(rar_parts)
	rar_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(rar_lbl)

	var hint: String = str(prev.get("recipe_hint", ""))
	if hint != "":
		var hint_lbl := Label.new()
		hint_lbl.text = hint
		hint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var sup_ch: float = float(prev.get("supreme_chance", 0.0))
		hint_lbl.add_theme_color_override(
			"font_color", Color("#f472b6") if sup_ch > 0.0 else Color("#fbbf24")
		)
		vb.add_child(hint_lbl)

	var pity_left: int = int(prev.get("pity_left", GameData.PITY_EVERY))
	var pity_lbl := Label.new()
	pity_lbl.text = "До гарантированной Легендарной: %d" % pity_left
	pity_lbl.add_theme_color_override("font_color", Color("#93c5fd"))
	vb.add_child(pity_lbl)

	return pc


func _add_creature_view(
	holder: Control, min_size: Vector2, p: Dictionary, facing: float
) -> CreatureView:
	var cv := CreatureView.new()
	cv.set_anchors_preset(Control.PRESET_FULL_RECT)
	cv.custom_minimum_size = min_size
	holder.add_child(cv)
	cv.show_creature(p, facing)
	return cv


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
