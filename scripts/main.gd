extends Control

# Main Controller for Телепузтопия (Godot 4 / Xogot for iPad)
# Touch-friendly tabs: Супердом, Лаборатория, Арена, Высш. леги

var sky_rect: ColorRect
var fx: FXManager
var custard_lbl: Label
var gfx_btn: Button
var quality_btn: OptionButton
var theme_btn: Button
var content_box: Control
var current_tab: String = "home"
var hero_idx: int = 0
var show_art_mode: bool = false
var use_mutagen: bool = true

var holo_mat: ShaderMaterial
var hero_view: CreatureView
var arena: BattleArena
var result_panel: Control
var last_trial_idx: int = -1
var last_practice_key: String = ""

func _ready() -> void:
	_setup_shaders()
	_build_root_layout()
	if not Settings.changed.is_connected(_on_settings_changed):
		Settings.changed.connect(_on_settings_changed)
	_show_tab("home")

func _exit_tree() -> void:
	if Settings.changed.is_connected(_on_settings_changed):
		Settings.changed.disconnect(_on_settings_changed)

func _input(event: InputEvent) -> void:
	if current_tab == "home" and event is InputEventMouseMotion:
		if is_instance_valid(hero_view):
			var mm: InputEventMouseMotion = event
			hero_view.look_at_screen_point(mm.global_position)

func _setup_shaders() -> void:
	var holo_sh := load("res://shaders/holo_foil.gdshader")
	holo_mat = ShaderMaterial.new()
	holo_mat.shader = holo_sh

func _build_root_layout() -> void:
	# Animated GPU sky background
	sky_rect = ColorRect.new()
	sky_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = load("res://shaders/bg_sky.gdshader")
	sky_rect.material = sky_mat
	add_child(sky_rect)

	var vbox := VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	vbox.add_theme_constant_override("separation", 8)
	add_child(vbox)

	# Top Bar
	var top := PanelContainer.new()
	var tsb := StyleBoxFlat.new()
	tsb.bg_color = Color("#5b21b6")
	tsb.content_margin_left = 18; tsb.content_margin_right = 18
	tsb.content_margin_top = 10; tsb.content_margin_bottom = 10
	top.add_theme_stylebox_override("panel", tsb)
	vbox.add_child(top)

	var th := HBoxContainer.new()
	th.add_theme_constant_override("separation", 12)
	top.add_child(th)

	var title := Label.new()
	title.text = "✨ Телепузтопия"
	title.add_theme_font_size_override("font_size", 22)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	th.add_child(title)

	custard_lbl = Label.new()
	custard_lbl.add_theme_font_size_override("font_size", 20)
	custard_lbl.add_theme_color_override("font_color", Color("#ffd23f"))
	th.add_child(custard_lbl)

	gfx_btn = Button.new()
	gfx_btn.custom_minimum_size = Vector2(60, 42)
	gfx_btn.pressed.connect(_toggle_graphics)
	th.add_child(gfx_btn)

	quality_btn = OptionButton.new()
	quality_btn.custom_minimum_size = Vector2(184, 42)
	for q: String in Settings.QUALITY_LEVELS:
		quality_btn.add_item("Графика: " + GraphicsQuality.display_name(q))
	quality_btn.item_selected.connect(_on_quality_selected)
	th.add_child(quality_btn)

	theme_btn = Button.new()
	theme_btn.custom_minimum_size = Vector2(74, 42)
	theme_btn.pressed.connect(_toggle_night)
	th.add_child(theme_btn)

	# Main Scroll Content Area
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(scroll)

	var pad := MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.add_theme_constant_override("margin_left", 18)
	pad.add_theme_constant_override("margin_right", 18)
	pad.add_theme_constant_override("margin_top", 10)
	pad.add_theme_constant_override("margin_bottom", 18)
	scroll.add_child(pad)

	content_box = VBoxContainer.new()
	content_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content_box.add_theme_constant_override("separation", 14)
	pad.add_child(content_box)

	# Bottom Touch Navigation Bar (iPad friendly!)
	var nav := HBoxContainer.new()
	nav.add_theme_constant_override("separation", 8)
	vbox.add_child(nav)
	var nav_items: Array = [
		["home", "🏠 Супердом"], ["lab", "🧪 Лаборатория"],
		["arena", "⚔️ Арена"], ["supremes", "👑 Высш. леги"],
	]
	for item: Array in nav_items:
		var b := _make_btn(item[1], Vector2(0, 56), true)
		b.add_theme_font_size_override("font_size", 18)
		b.pressed.connect(_show_tab.bind(item[0]))
		nav.add_child(b)

	# Global VFX overlay
	fx = FXManager.new()
	fx.set_anchors_preset(Control.PRESET_FULL_RECT)
	fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fx)

	_apply_sky()
	_update_gfx_btn()
	_update_hud()

func _apply_sky() -> void:
	if sky_rect and sky_rect.material is ShaderMaterial:
		var m: ShaderMaterial = sky_rect.material
		m.set_shader_parameter("night_mode", 1.0 if GameData.night_mode else 0.0)
		m.set_shader_parameter("top_col", Color("#1b113d") if GameData.night_mode else Color("#5bc8ff"))
		m.set_shader_parameter("bot_col", Color("#442470") if GameData.night_mode else Color("#c2f0b8"))
	if theme_btn:
		theme_btn.text = "🌙 Ночь" if GameData.night_mode else "☀️ День"

func _update_gfx_btn() -> void:
	if gfx_btn:
		gfx_btn.text = "3D" if Settings.graphics_3d else "2D"
	_update_quality_btn()

func _update_quality_btn() -> void:
	if not is_instance_valid(quality_btn):
		return
	var idx: int = Settings.QUALITY_LEVELS.find(Settings.quality)
	if idx >= 0 and quality_btn.selected != idx:
		quality_btn.select(idx)
	quality_btn.visible = Settings.graphics_3d
	quality_btn.disabled = not Settings.graphics_3d

func _on_quality_selected(idx: int) -> void:
	if idx >= 0 and idx < Settings.QUALITY_LEVELS.size():
		Settings.set_quality(Settings.QUALITY_LEVELS[idx])

func _toggle_graphics() -> void:
	Settings.set_graphics_3d(not Settings.graphics_3d)
	_update_gfx_btn()
	if current_tab == "arena" and is_instance_valid(arena):
		return  # the running battle switches its visuals itself
	_show_tab(current_tab)

func _on_settings_changed(key: String) -> void:
	if key == "graphics_3d":
		_update_gfx_btn()
	elif key == "quality":
		_update_quality_btn()

func _toggle_night() -> void:
	GameData.night_mode = not GameData.night_mode
	GameData.save_game()
	_apply_sky()

func _update_hud() -> void:
	custard_lbl.text = "🥤 %d пузи-крема" % GameData.custard

func _clear_content() -> void:
	hero_view = null
	arena = null
	result_panel = null
	for c in content_box.get_children():
		c.queue_free()

func _show_tab(tab: String) -> void:
	current_tab = tab
	_clear_content()
	_update_hud()
	if tab == "home":
		_render_home()
	elif tab == "lab":
		_render_lab()
	elif tab == "arena":
		_render_arena()
	elif tab == "supremes":
		_render_supremes()

# ---------------- TAB 1: СУПЕРДОМ ----------------
func _render_home() -> void:
	if GameData.roster.is_empty():
		return
	hero_idx = clampi(hero_idx, 0, GameData.roster.size() - 1)
	var p: Dictionary = GameData.roster[hero_idx]
	var p_uid: int = int(p["uid"])
	var rar_cfg: Dictionary = GameData.RARITIES[int(p["rar"])]

	var hero_card := _make_card_panel(Color(rar_cfg["c"]))
	content_box.add_child(hero_card)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 18)
	hero_card.add_child(hbox)

	# Animated Rig or Holo Art Stage
	var stage_holder := Control.new()
	stage_holder.custom_minimum_size = Vector2(260, 260)
	hbox.add_child(stage_holder)
	if show_art_mode and p.get("art", "") != "":
		_add_art_rect(stage_holder, str(p["art"]))
	else:
		hero_view = _add_creature_view(stage_holder, Vector2(260, 260), p, 1.0)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 6)
	hbox.add_child(info)

	var nm := Label.new()
	nm.text = "%s  [%s · Ур.%d]" % [p["name"], rar_cfg["n"], p["lvl"]]
	nm.add_theme_font_size_override("font_size", 24)
	info.add_child(nm)

	# Level & XP progress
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

	var st := GameData.calc_stats(p)
	var sl := Label.new()
	sl.text = "HP %d · Сила %d · Защ %d · Маг %d · Скор %d" % [st[0], st[1], st[2], st[3], st[4]]
	sl.add_theme_color_override("font_color", Color("#ffd23f"))
	info.add_child(sl)

	var bio := Label.new()
	bio.text = p.get("bio", "")
	bio.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_child(bio)

	# Mutations + Passives summary
	info.add_child(_build_passives_label(p))

	var acts := HBoxContainer.new()
	acts.add_theme_constant_override("separation", 8)
	info.add_child(acts)

	var prev_b := _make_btn("◀", Vector2(54, 48))
	prev_b.pressed.connect(func():
		var cnt: int = GameData.roster.size()
		hero_idx = (hero_idx - 1 + cnt) % cnt
		_show_tab("home")
	)
	acts.add_child(prev_b)

	var next_b := _make_btn("▶", Vector2(54, 48))
	next_b.pressed.connect(func():
		hero_idx = (hero_idx + 1) % GameData.roster.size()
		_show_tab("home")
	)
	acts.add_child(next_b)

	var mut_b := _make_btn("🧬 Мутировать (30)", Vector2(0, 48))
	mut_b.pressed.connect(func():
		var mn := GameData.mutate_existing(p)
		if mn != "":
			fx.burst(
				stage_holder.global_position + Vector2(130, 130),
				Color("#a855f7"), 30, 240.0
			)
			fx.pop_text(
				stage_holder.global_position + Vector2(130, 80),
				"🧬 " + mn, Color("#a8ff60"), true
			)
			_show_tab("home")
	)
	acts.add_child(mut_b)

	if p.get("art", "") != "":
		var art_b := _make_btn("🎨 Модель / Арт", Vector2(0, 48))
		art_b.pressed.connect(func(): show_art_mode = not show_art_mode; _show_tab("home"))
		acts.add_child(art_b)

	# Team toggle & Release controls
	var acts2 := HBoxContainer.new()
	acts2.add_theme_constant_override("separation", 8)
	info.add_child(acts2)

	var in_team: bool = GameData.is_in_team(p_uid)
	var team_b := Button.new()
	team_b.custom_minimum_size = Vector2(0, 48)
	if in_team:
		team_b.text = "Убрать из команды"
		team_b.pressed.connect(func():
			GameData.team_remove(p_uid)
			_show_tab("home")
		)
	elif GameData.team_units().size() >= GameData.TEAM_SIZE:
		team_b.text = "Команда полная"
		team_b.disabled = true
	else:
		team_b.text = "В команду"
		team_b.pressed.connect(func():
			GameData.team_add(p_uid)
			_show_tab("home")
		)
	acts2.add_child(team_b)

	var rel_b := Button.new()
	rel_b.custom_minimum_size = Vector2(0, 48)
	if GameData.can_release(p_uid):
		var refund: int = GameData.release_refund(p)
		rel_b.text = "Отпустить (+%d)" % refund
		rel_b.pressed.connect(func(): _confirm_release(p))
	else:
		rel_b.disabled = true
		if in_team:
			rel_b.text = "Отпустить (в команде)"
			rel_b.tooltip_text = "Сначала убери персонажа из команды"
		else:
			rel_b.text = "Отпустить (последний)"
			rel_b.tooltip_text = "Нельзя отпустить последнего персонажа"
	acts2.add_child(rel_b)

	# Team block above creature list
	content_box.add_child(_build_team_block())

	# Roster grid
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	content_box.add_child(grid)
	for i in range(GameData.roster.size()):
		var u: Dictionary = GameData.roster[i]
		var u_uid: int = int(u["uid"])
		var rc: Dictionary = GameData.RARITIES[int(u["rar"])]
		var b := Button.new()
		b.custom_minimum_size = Vector2(0, 64)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var mut_tag: String = " 🧬×%d" % u["muts"].size() if not u["muts"].is_empty() else ""
		var team_tag: String = " · в команде" if GameData.is_in_team(u_uid) else ""
		b.text = "%s\n%s · Ур.%d%s%s" % [u["name"], rc["n"], u["lvl"], mut_tag, team_tag]
		var idx := i
		b.pressed.connect(func(): hero_idx = idx; _show_tab("home"))
		grid.add_child(b)

func _build_team_block() -> PanelContainer:
	var t_units: Array = GameData.team_units()
	var card := _make_card_panel(Color("#38bdf8"))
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
		var slot_card := _make_inner_panel()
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
			sel_b.pressed.connect(func():
				for r_i in range(GameData.roster.size()):
					if int(GameData.roster[r_i]["uid"]) == t_uid:
						hero_idx = r_i
						break
				_show_tab("home")
			)
			svb.add_child(sel_b)

			var ctrl := HBoxContainer.new()
			ctrl.add_theme_constant_override("separation", 6)
			svb.add_child(ctrl)

			var prev_slot_b := _make_btn("Раньше", Vector2(0, 48), true)
			prev_slot_b.disabled = slot_i == 0
			prev_slot_b.pressed.connect(func(): GameData.team_move(t_uid, -1); _show_tab("home"))
			ctrl.add_child(prev_slot_b)

			var next_slot_b := _make_btn("Позже", Vector2(0, 48), true)
			next_slot_b.disabled = slot_i >= t_units.size() - 1
			next_slot_b.pressed.connect(func(): GameData.team_move(t_uid, 1); _show_tab("home"))
			ctrl.add_child(next_slot_b)

			var rem_b := _make_btn("Убрать", Vector2(0, 48), true)
			rem_b.pressed.connect(func(): GameData.team_remove(t_uid); _show_tab("home"))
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
	dlg.confirmed.connect(func():
		var got: int = GameData.release(uid)
		dlg.queue_free()
		if got > 0:
			hero_idx = clampi(hero_idx, 0, maxi(0, GameData.roster.size() - 1))
			fx.pop_text(get_viewport_rect().size * 0.5, "+%d пузи-крема" % got, Color("#ffd23f"))
			_show_tab("home")
	)
	dlg.canceled.connect(dlg.queue_free)
	add_child(dlg)
	dlg.popup_centered()

func _style_xp_bar(bar: ProgressBar) -> void:
	bar.add_theme_stylebox_override("background", _make_box(Color(0.07, 0.04, 0.14, 0.9), 6))
	bar.add_theme_stylebox_override("fill", _make_box(Color("#38bdf8"), 6))

func _make_inner_panel() -> PanelContainer:
	var pc := PanelContainer.new()
	var sb: StyleBoxFlat = _make_box(
		Color(0.08, 0.05, 0.16, 0.85), 14, Color(0.35, 0.25, 0.55, 0.7), 2
	)
	sb.content_margin_left = 10; sb.content_margin_right = 10
	sb.content_margin_top = 8; sb.content_margin_bottom = 8
	pc.add_theme_stylebox_override("panel", sb)
	return pc

# ---------------- TAB 2: ЛАБОРАТОРИЯ ----------------
func _render_lab() -> void:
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

	var panel := _make_card_panel(Color("#a855f7"))
	content_box.add_child(panel)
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
		var sb := VBoxContainer.new()
		sb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(sb)
		var holder := Control.new()
		holder.custom_minimum_size = Vector2(200, 210)
		sb.add_child(holder)
		_add_creature_view(holder, Vector2(200, 210), par, 1.0 if slot == 0 else -1.0)
		var btn := Button.new()
		btn.text = "%s (Ступ.%d) · Сменить" % [par["name"], par["tier"]]
		btn.custom_minimum_size = Vector2(0, 48)
		btn.disabled = GameData.roster.size() < 2
		var sl_i: int = slot
		var par_uid: int = int(par["uid"])
		btn.pressed.connect(func():
			var cnt: int = GameData.roster.size()
			var cur_i: int = 0
			for r_i in range(cnt):
				if int(GameData.roster[r_i]["uid"]) == par_uid:
					cur_i = r_i
					break
			for step in range(1, cnt):
				var cand: Dictionary = GameData.roster[(cur_i + step) % cnt]
				if GameData.set_lab_slot(sl_i, int(cand["uid"])):
					_show_tab("lab")
					break
		)
		sb.add_child(btn)

	var chk := CheckBox.new()
	chk.text = "🧬 Добавить Пузи-мутаген (+15 · 78% шанс мутации + выше шанс Леги)"
	chk.button_pressed = use_mutagen
	chk.toggled.connect(func(v: bool): use_mutagen = v; _show_tab("lab"))
	vb.add_child(chk)

	if can_pair:
		vb.add_child(_build_lab_preview(a, b, use_mutagen))
	else:
		var warn := Label.new()
		warn.text = "Для скрещивания нужно минимум два разных персонажа."
		warn.add_theme_color_override("font_color", Color("#fbbf24"))
		vb.add_child(warn)

	var cost := GameData.BREED_COST + (GameData.MUTAGEN_COST if use_mutagen else 0)
	var go_b := Button.new()
	go_b.text = "✨ Скрестить (%d пузи-крема)" % cost
	go_b.custom_minimum_size = Vector2(0, 58)
	go_b.add_theme_font_size_override("font_size", 20)
	go_b.disabled = not can_pair
	go_b.pressed.connect(func():
		var child := GameData.breed(a, b, use_mutagen)
		if not child.is_empty():
			fx.burst(get_viewport_rect().size * 0.5, Color("#ffd23f"), 48, 320.0)
			if child.get("supreme", false):
				fx.show_mega_seal("ВЫСШАЯ ЛЕГА: " + child["name"] + "!", Color("#ec4899"))
			elif child["rar"] == 4:
				fx.show_mega_seal("ЛЕГЕНДАРКА: " + child["name"] + "!", Color("#f59e0b"))
			else:
				fx.pop_text(
					get_viewport_rect().size * 0.5,
					"Родился: " + child["name"], Color("#a8ff60"), true
				)
			hero_idx = GameData.roster.size() - 1
			_show_tab("home")
	)
	vb.add_child(go_b)

func _build_lab_preview(a: Dictionary, b: Dictionary, mutagen: bool) -> PanelContainer:
	var prev: Dictionary = GameData.breed_preview(a, b, mutagen)
	var pc := _make_inner_panel()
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

	var roman: Array = ["0", "I", "II", "III", "IV"]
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

# ---------------- TAB 3: АРЕНА ----------------
func _connect_arena_signals() -> void:
	if arena and not arena.battle_finished.is_connected(_on_battle_finished):
		arena.battle_finished.connect(_on_battle_finished)

func _on_battle_finished(won: bool, _reward: int) -> void:
	_update_hud()
	if current_tab != "arena" or not is_instance_valid(arena):
		return
	_show_battle_result(won)

func _launch_arena_battle(
	my_team: Array, enemies: Array, practice: bool = false, trial_idx: int = -1
) -> void:
	arena = BattleArena.new()
	content_box.add_child(arena)
	arena.init_arena(fx)
	_connect_arena_signals()
	arena.start_battle(my_team, enemies, practice, trial_idx)

func _render_empty_team_notice() -> void:
	var card := _make_card_panel(Color("#f59e0b"))
	content_box.add_child(card)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	card.add_child(vb)

	var msg := Label.new()
	msg.text = "Команда пуста — добавь персонажей в Супердоме"
	msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	msg.add_theme_font_size_override("font_size", 20)
	vb.add_child(msg)

	var home_b := _make_btn("В Супердом", Vector2(0, 52))
	home_b.add_theme_font_size_override("font_size", 18)
	home_b.pressed.connect(_show_tab.bind("home"))
	vb.add_child(home_b)

func _render_arena() -> void:
	last_trial_idx = -1
	last_practice_key = ""
	var my_team: Array = GameData.team_units()
	if my_team.is_empty():
		_render_empty_team_notice()
		return
	var enemies: Array = GameData.generate_enemies(my_team)
	_launch_arena_battle(my_team, enemies, false, -1)

func _start_trial(trial_idx: int) -> void:
	current_tab = "arena"
	_clear_content()
	_update_hud()
	var my_team: Array = GameData.team_units()
	if my_team.is_empty():
		_render_empty_team_notice()
		return
	last_trial_idx = trial_idx
	last_practice_key = ""
	_launch_arena_battle(my_team, GameData.trial_enemies(trial_idx), false, trial_idx)

func _start_practice(sup_k: String) -> void:
	current_tab = "arena"
	_clear_content()
	_update_hud()
	last_trial_idx = -1
	last_practice_key = sup_k
	_launch_arena_battle(
		[GameData.make_supreme_demo(sup_k)],
		[GameData.make_supreme_demo("2_6_4"), GameData.make_supreme_demo("8_9_4")],
		true, -1
	)

func _show_battle_result(won: bool) -> void:
	if is_instance_valid(result_panel):
		result_panel.queue_free()
	var card := _make_card_panel(Color("#22c55e") if won else Color("#ef4444"))
	result_panel = card
	content_box.add_child(card)
	content_box.move_child(card, 0)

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
			vb.add_child(_make_lbl("Повышение уровня: " + ", ".join(lu_parts), 0, Color("#7dd3fc"), true))

	var btns := HBoxContainer.new()
	btns.add_theme_constant_override("separation", 10)
	vb.add_child(btns)

	var again_b := _make_btn("Ещё бой", Vector2(0, 48), true)
	var retry_trial: int = last_trial_idx
	var retry_prac: String = last_practice_key
	again_b.pressed.connect(func():
		if retry_prac != "":
			_start_practice(retry_prac)
		elif retry_trial >= 0:
			_start_trial(retry_trial)
		else:
			_show_tab("arena")
	)
	btns.add_child(again_b)

	var home_b := _make_btn("В Супердом", Vector2(0, 48), true)
	home_b.pressed.connect(_show_tab.bind("home"))
	btns.add_child(home_b)

# ---------------- TAB 4: ВЫСШИЕ ЛЕГЕНДЫ ----------------
func _render_supremes() -> void:
	var h := Label.new()
	h.text = "👑 Высшие Легенды (Высш. леги) — Анимированные 2D-модели + Аниме-арты"
	h.add_theme_font_size_override("font_size", 22)
	content_box.add_child(h)

	content_box.add_child(_build_trials_ladder())

	var mode_txt: String = "Сейчас Аниме-арт" if show_art_mode else "Сейчас Живая 2D-модель"
	var toggle_b := _make_btn("🔄 Переключить вид: " + mode_txt, Vector2(0, 48))
	toggle_b.pressed.connect(func(): show_art_mode = not show_art_mode; _show_tab("supremes"))
	content_box.add_child(toggle_b)

	for key in GameData.SUPREME_LEGENDS.keys():
		var demo := GameData.make_supreme_demo(key)
		var card := _make_card_panel(Color("#ec4899"))
		content_box.add_child(card)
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

		inf.add_child(_make_lbl("👑 %s  [Высш. лега]" % demo["name"], 20))
		inf.add_child(_make_lbl("Рецепт: " + demo["recipe"], 0, Color("#ffd23f")))
		inf.add_child(_build_passives_label(demo))

		var ult_cfg: Dictionary = GameData.ULTS.get(key, {})
		if not ult_cfg.is_empty():
			var ucol: Color = Color(str(ult_cfg.get("col", "#f472b6"))).lightened(0.28)
			inf.add_child(_make_lbl(
				"Ульта: %s — %s" % [str(ult_cfg["n"]), str(ult_cfg["d"])], 15, ucol, true
			))

		var test_b := _make_btn("⚔️ Тест-бой за %s!" % demo["name"], Vector2(0, 48))
		var sup_k: String = key
		test_b.pressed.connect(func(): _start_practice(sup_k))
		inf.add_child(test_b)

func _build_trials_ladder() -> PanelContainer:
	var card := _make_card_panel(Color("#f59e0b"))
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

		var row_card := _make_inner_panel()
		vb.add_child(row_card)
		var hrow := HBoxContainer.new()
		hrow.add_theme_constant_override("separation", 12)
		row_card.add_child(hrow)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 2)
		hrow.add_child(info)

		var t_nm := Label.new()
		t_nm.text = "Испытание %d: %s" % [i + 1, leg_name]
		t_nm.add_theme_font_size_override("font_size", 18)
		info.add_child(t_nm)

		var req := Label.new()
		req.text = "Рекомендуемый уровень: %d · Награда: %d пузи-крема" % [t_lvl, t_rew]
		req.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		req.add_theme_color_override("font_color", Color("#ffd23f"))
		info.add_child(req)

		var st_lbl := Label.new()
		if is_done:
			st_lbl.text = "Статус: Пройдено"
			st_lbl.add_theme_color_override("font_color", Color("#4ade80"))
		elif is_open:
			st_lbl.text = "Статус: Доступно"
			st_lbl.add_theme_color_override("font_color", Color("#38bdf8"))
		else:
			st_lbl.text = "Статус: Закрыто — пройди предыдущее"
			st_lbl.add_theme_color_override("font_color", Color("#94a3b8"))
		info.add_child(st_lbl)

		var start_b := Button.new()
		start_b.text = "Начать испытание"
		start_b.custom_minimum_size = Vector2(200, 48)
		start_b.disabled = not is_open
		var tr_i: int = i
		start_b.pressed.connect(func(): _start_trial(tr_i))
		hrow.add_child(start_b)

	return card

func _build_passives_label(p: Dictionary) -> Label:
	var ps: Dictionary = p.get("pass", {})
	var lines := []
	if not p.get("muts", []).is_empty():
		var mns := []
		for mid in p["muts"]:
			var md := GameData.get_mut(mid)
			if not md.is_empty(): mns.append(md["n"])
		lines.append("🧬 Мутации: " + ", ".join(mns))
	if ps.get("m", "") != "":
		var m := GameData.get_pass_mega(ps["m"])
		if not m.is_empty():
			lines.append("👑 МЕГА: %s — %s (%s)" % [m["n"], m["d"], m["wk"]])
	if not ps.get("u", []).is_empty():
		var uns := []
		for uid in ps["u"]:
			var u := GameData.get_pass_uniq(uid)
			if not u.is_empty(): uns.append(u["n"])
		lines.append("⚡ Уникальные: " + ", ".join(uns))
	if not ps.get("st", []).is_empty():
		var sns := []
		for sid in ps["st"]:
			var s := GameData.get_pass_stat(sid)
			if not s.is_empty(): sns.append("%s (%s)" % [s["n"], s["d"]])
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
	sb.content_margin_left = 16; sb.content_margin_right = 16
	sb.content_margin_top = 14; sb.content_margin_bottom = 14
	pc.add_theme_stylebox_override("panel", sb)
	return pc
