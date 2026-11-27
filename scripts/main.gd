extends Control

# Main Controller for Телепузтопия (Godot 4 / Xogot for iPad)
# Touch-friendly tabs: Супердом, Лаборатория, Арена, Высш. леги

var sky_rect: ColorRect
var fx: FXManager
var custard_lbl: Label
var theme_btn: Button
var content_box: Control
var current_tab: String = "home"
var hero_idx: int = 0
var show_art_mode: bool = false
var use_mutagen: bool = true

var holo_mat: ShaderMaterial
var arena: BattleArena

func _ready() -> void:
	_setup_shaders()
	_build_root_layout()
	_show_tab("home")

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
		["home", "🏠 Супердом"],
		["lab", "🧪 Лаборатория"],
		["arena", "⚔️ Арена"],
		["supremes", "👑 Высш. леги"],
	]
	for item: Array in nav_items:
		var b := Button.new()
		b.text = item[1]
		b.custom_minimum_size = Vector2(0, 56)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 18)
		b.pressed.connect(_show_tab.bind(item[0]))
		nav.add_child(b)

	# Global VFX overlay
	fx = FXManager.new()
	fx.set_anchors_preset(Control.PRESET_FULL_RECT)
	fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fx)

	_apply_sky()
	_update_hud()

func _apply_sky() -> void:
	if sky_rect and sky_rect.material is ShaderMaterial:
		var m: ShaderMaterial = sky_rect.material
		m.set_shader_parameter("night_mode", 1.0 if GameData.night_mode else 0.0)
		m.set_shader_parameter("top_col", Color("#1b113d") if GameData.night_mode else Color("#5bc8ff"))
		m.set_shader_parameter("bot_col", Color("#442470") if GameData.night_mode else Color("#c2f0b8"))
	if theme_btn:
		theme_btn.text = "🌙 Ночь" if GameData.night_mode else "☀️ День"

func _toggle_night() -> void:
	GameData.night_mode = not GameData.night_mode
	GameData.save_game()
	_apply_sky()

func _update_hud() -> void:
	custard_lbl.text = "🥤 %d пузи-крема" % GameData.custard

func _clear_content() -> void:
	arena = null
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
		var tr := TextureRect.new()
		tr.texture = load(p["art"])
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tr.set_anchors_preset(Control.PRESET_FULL_RECT)
		tr.material = holo_mat
		stage_holder.add_child(tr)
	else:
		var rig := TubbyRig.new()
		rig.position = Vector2(130, 140)
		rig.setup(p, 1.15, 1.0)
		stage_holder.add_child(rig)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 6)
	hbox.add_child(info)

	var nm := Label.new()
	nm.text = "%s  [%s · Ур.%d]" % [p["name"], rar_cfg["n"], p["lvl"]]
	nm.add_theme_font_size_override("font_size", 24)
	info.add_child(nm)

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

	var prev_b := Button.new(); prev_b.text = "◀"; prev_b.custom_minimum_size = Vector2(54, 46)
	prev_b.pressed.connect(func():
		var cnt: int = GameData.roster.size()
		hero_idx = (hero_idx - 1 + cnt) % cnt
		_show_tab("home")
	)
	acts.add_child(prev_b)

	var next_b := Button.new(); next_b.text = "▶"; next_b.custom_minimum_size = Vector2(54, 46)
	next_b.pressed.connect(func():
		hero_idx = (hero_idx + 1) % GameData.roster.size()
		_show_tab("home")
	)
	acts.add_child(next_b)

	var mut_b := Button.new(); mut_b.text = "🧬 Мутировать (30)"
	mut_b.custom_minimum_size = Vector2(0, 46)
	mut_b.pressed.connect(func():
		var mn := GameData.mutate_existing(p)
		if mn != "":
			fx.burst(stage_holder.global_position + Vector2(130, 130), Color("#a855f7"), 30, 240.0)
			fx.pop_text(stage_holder.global_position + Vector2(130, 80), "🧬 " + mn, Color("#a8ff60"), true)
			_show_tab("home")
	)
	acts.add_child(mut_b)

	if p.get("art", "") != "":
		var art_b := Button.new()
		art_b.text = "🎨 Модель / Арт"
		art_b.custom_minimum_size = Vector2(0, 46)
		art_b.pressed.connect(func(): show_art_mode = not show_art_mode; _show_tab("home"))
		acts.add_child(art_b)

	# Roster grid
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	content_box.add_child(grid)
	for i in range(GameData.roster.size()):
		var u: Dictionary = GameData.roster[i]
		var rc: Dictionary = GameData.RARITIES[int(u["rar"])]
		var b := Button.new()
		b.custom_minimum_size = Vector2(0, 62)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var mut_tag: String = " 🧬×%d" % u["muts"].size() if not u["muts"].is_empty() else ""
		b.text = "%s\n%s · Ур.%d%s" % [u["name"], rc["n"], u["lvl"], mut_tag]
		var idx := i
		b.pressed.connect(func(): hero_idx = idx; _show_tab("home"))
		grid.add_child(b)

# ---------------- TAB 2: ЛАБОРАТОРИЯ ----------------
func _render_lab() -> void:
	var a := GameData.get_by_uid(int(GameData.lab_pair[0]))
	var b := GameData.get_by_uid(int(GameData.lab_pair[1]))
	if a.is_empty(): a = GameData.roster[0]
	if b.is_empty(): b = GameData.roster[mini(1, GameData.roster.size() - 1)]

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

	for slot: int in [0, 1]:
		var par: Dictionary = a if slot == 0 else b
		var sb := VBoxContainer.new()
		sb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(sb)
		var holder := Control.new()
		holder.custom_minimum_size = Vector2(200, 210)
		sb.add_child(holder)
		var rig := TubbyRig.new()
		rig.position = Vector2(120, 115)
		rig.setup(par, 0.9, 1.0 if slot == 0 else -1.0)
		holder.add_child(rig)
		var btn := Button.new()
		btn.text = "%s (Ступ.%d) · Сменить" % [par["name"], par["tier"]]
		btn.custom_minimum_size = Vector2(0, 48)
		var sl_i: int = slot
		btn.pressed.connect(func():
			var cur_i := GameData.roster.find(par)
			var nxt: Dictionary = GameData.roster[(cur_i + 1) % GameData.roster.size()]
			GameData.lab_pair[sl_i] = nxt["uid"]
			_show_tab("lab")
		)
		sb.add_child(btn)

	var chk := CheckBox.new()
	chk.text = "🧬 Добавить Пузи-мутаген (+15 · 78% шанс мутации + выше шанс Леги)"
	chk.button_pressed = use_mutagen
	chk.toggled.connect(func(v: bool): use_mutagen = v; _show_tab("lab"))
	vb.add_child(chk)

	var cost := GameData.BREED_COST + (GameData.MUTAGEN_COST if use_mutagen else 0)
	var go_b := Button.new()
	go_b.text = "✨ Скрестить (%d пузи-крема)" % cost
	go_b.custom_minimum_size = Vector2(0, 58)
	go_b.add_theme_font_size_override("font_size", 20)
	go_b.pressed.connect(func():
		var child := GameData.breed(a, b, use_mutagen)
		if not child.is_empty():
			fx.burst(get_viewport_rect().size * 0.5, Color("#ffd23f"), 48, 320.0)
			if child.get("supreme", false):
				fx.show_mega_seal("ВЫСШАЯ ЛЕГА: " + child["name"] + "!", Color("#ec4899"))
			elif child["rar"] == 4:
				fx.show_mega_seal("ЛЕГЕНДАРКА: " + child["name"] + "!", Color("#f59e0b"))
			else:
				fx.pop_text(get_viewport_rect().size * 0.5, "Родился: " + child["name"], Color("#a8ff60"), true)
			hero_idx = GameData.roster.size() - 1
			_show_tab("home")
	)
	vb.add_child(go_b)

# ---------------- TAB 3: АРЕНА ----------------
func _connect_arena_signals() -> void:
	if arena and not arena.battle_finished.is_connected(_on_battle_finished):
		arena.battle_finished.connect(_on_battle_finished)

func _on_battle_finished(_won: bool, _reward: int) -> void:
	_update_hud()

func _render_arena() -> void:
	arena = BattleArena.new()
	content_box.add_child(arena)
	arena.init_arena(fx)
	_connect_arena_signals()
	var my_team := []
	for uid in GameData.team:
		var u := GameData.get_by_uid(int(uid))
		if not u.is_empty():
			my_team.append(u)
	if my_team.is_empty():
		my_team = GameData.roster.slice(0, mini(3, GameData.roster.size()))
	var enemies := [
		GameData.make_founder_instance(GameData.FOUNDERS[randi() % 10]),
		GameData.make_founder_instance(GameData.FOUNDERS[randi() % 10]),
		GameData.make_supreme_demo("0_8_4"),
	]
	arena.start_battle(my_team, enemies)

# ---------------- TAB 4: ВЫСШИЕ ЛЕГЕНДЫ ----------------
func _render_supremes() -> void:
	var h := Label.new()
	h.text = "👑 Высшие Легенды (Высш. леги) — Анимированные 2D-модели + Аниме-арты"
	h.add_theme_font_size_override("font_size", 22)
	content_box.add_child(h)

	var toggle_b := Button.new()
	var mode_txt: String = "Сейчас Аниме-арт" if show_art_mode else "Сейчас Живая 2D-модель"
	toggle_b.text = "🔄 Переключить вид: " + mode_txt
	toggle_b.custom_minimum_size = Vector2(0, 48)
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
			var tr := TextureRect.new()
			tr.texture = load(demo["art"])
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			tr.set_anchors_preset(Control.PRESET_FULL_RECT)
			tr.material = holo_mat
			holder.add_child(tr)
		else:
			var rig := TubbyRig.new()
			rig.position = Vector2(110, 120)
			rig.setup(demo, 0.95, 1.0)
			holder.add_child(rig)

		var inf := VBoxContainer.new()
		inf.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		inf.add_theme_constant_override("separation", 6)
		row.add_child(inf)

		var nm := Label.new()
		nm.text = "👑 %s  [Высш. лега]" % demo["name"]
		nm.add_theme_font_size_override("font_size", 20)
		inf.add_child(nm)

		var rec := Label.new()
		rec.text = "Рецепт: " + demo["recipe"]
		rec.add_theme_color_override("font_color", Color("#ffd23f"))
		inf.add_child(rec)

		inf.add_child(_build_passives_label(demo))

		var test_b := Button.new()
		test_b.text = "⚔️ Тест-бой за %s!" % demo["name"]
		test_b.custom_minimum_size = Vector2(0, 46)
		var sup_k: String = key
		test_b.pressed.connect(func():
			current_tab = "arena"
			_clear_content()
			arena = BattleArena.new()
			content_box.add_child(arena)
			arena.init_arena(fx)
			_connect_arena_signals()
			arena.start_battle(
				[GameData.make_supreme_demo(sup_k)],
				[GameData.make_supreme_demo("2_6_4"), GameData.make_supreme_demo("8_9_4")],
				true
			)
		)
		inf.add_child(test_b)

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

func _make_card_panel(border_col: Color) -> PanelContainer:
	var pc := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.12, 0.08, 0.22, 0.88)
	sb.border_color = border_col
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(20)
	sb.content_margin_left = 16; sb.content_margin_right = 16
	sb.content_margin_top = 14; sb.content_margin_bottom = 14
	pc.add_theme_stylebox_override("panel", sb)
	return pc
