extends "res://__smoke/smoke_base.gd"
## Visual contact sheets + performance benchmark for the Portraits autoload.
## Captures 20 diverse creatures (founders, hybrids tiers 1-4, all 5 legends)
## in 3D and 2D on Night and Day themes, plus a 50-pet home-grid frame-time check.

const SUPREME_KEYS: Array[String] = [
	"8_9_4", "0_8_4", "0_3_4", "2_6_4", "4_7_4",
]

var _out_dir: String = ""
var _stage: Control
var _bg_rect: ColorRect
var _content: Control
var _theme_night: Theme
var _theme_day: Theme
var _ready_this_frame: int = 0
var _max_ready_per_frame: int = 0


func _ready() -> void:
	await get_tree().process_frame
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			_out_dir = a.substr(8)

	_theme_night = load("res://ui/theme.tres") as Theme
	_theme_day = load("res://ui/theme_light.tres") as Theme
	check(Portraits.is_supported(), "Portraits.is_supported() is true in windowed renderer")

	_stage = Control.new()
	_stage.set_anchors_preset(Control.PRESET_FULL_RECT)
	get_tree().root.add_child(_stage)

	_bg_rect = ColorRect.new()
	_bg_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = load("res://shaders/bg_sky.gdshader")
	_bg_rect.material = sky_mat
	_stage.add_child(_bg_rect)

	_content = Control.new()
	_content.set_anchors_preset(Control.PRESET_FULL_RECT)
	_stage.add_child(_content)

	Portraits.portrait_ready.connect(_on_portrait_ready)

	var pets: Array[Dictionary] = _build_showcase_roster()
	var prev_3d: bool = Settings.graphics_3d
	var prev_q: String = Settings.quality
	Settings.quality = "high"

	# 1. 3D portraits (Night & Day)
	Settings.graphics_3d = true
	Portraits.clear()
	Portraits.reset_stats()
	_max_ready_per_frame = 0
	await _render_sheet(
		pets,
		true,
		"3D · Ночь (20 существ: основатели, гибриды I–IV, 5 легенд)",
		"portraits_3d_night",
	)
	var bake_3d_ms: float = Portraits.avg_bake_ms()
	var setup_3d_ms: float = Portraits.avg_setup_ms()
	var read_3d_ms: float = Portraits.avg_readback_ms()
	var count_3d: int = Portraits.bake_count()
	check(_max_ready_per_frame <= 1, "3D budget <= 1 bake/frame (max=%d)" % _max_ready_per_frame)
	print(
		"SMOKE pass: 3D portraits baked=%d avg_bake_ms=%.2f (setup=%.2f readback+finalize=%.2f)"
		% [count_3d, bake_3d_ms, setup_3d_ms, read_3d_ms]
	)

	# Day uses the already-baked 3D cache -> also tests transparent edges on light cards
	await _render_sheet(pets, false, "3D · День (кэш + проверка прозрачных краёв)", "portraits_3d_day")

	# Legends zoom sheet (Night & Day side-by-side)
	await _render_legends_zoom(pets)

	# 2. 2D portraits (Night & Day)
	Settings.graphics_3d = false
	Portraits.clear()
	Portraits.reset_stats()
	_max_ready_per_frame = 0
	await _render_sheet(pets, true, "2D · Ночь (20 существ: TubbyRig)", "portraits_2d_night")
	var bake_2d_ms: float = Portraits.avg_bake_ms()
	var setup_2d_ms: float = Portraits.avg_setup_ms()
	var read_2d_ms: float = Portraits.avg_readback_ms()
	var count_2d: int = Portraits.bake_count()
	check(_max_ready_per_frame <= 1, "2D budget <= 1 bake/frame (max=%d)" % _max_ready_per_frame)
	print(
		"SMOKE pass: 2D portraits baked=%d avg_bake_ms=%.2f (setup=%.2f readback+finalize=%.2f)"
		% [count_2d, bake_2d_ms, setup_2d_ms, read_2d_ms]
	)
	await _render_sheet(pets, false, "2D · День (кэш + проверка прозрачных краёв)", "portraits_2d_day")

	# 3. 50-pet Home benchmark (3D mode, after all 50 baked)
	Settings.graphics_3d = true
	Portraits.clear()
	Portraits.reset_stats()
	await _benchmark_50_pets_home()

	Portraits.portrait_ready.disconnect(_on_portrait_ready)
	Settings.graphics_3d = prev_3d
	Settings.quality = prev_q
	Portraits.clear()
	_stage.queue_free()
	finish()


func _process(_delta: float) -> void:
	if _ready_this_frame > _max_ready_per_frame:
		_max_ready_per_frame = _ready_this_frame
	_ready_this_frame = 0


func _on_portrait_ready(_key: String) -> void:
	_ready_this_frame += 1


func _build_showcase_roster() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	# 6 diverse founders: Po, Mi-Mi, Dipsy (hat), Laa-Laa (curly), Yeti (no ant), Shadow (spooky)
	for fi: int in [0, 1, 2, 3, 4, 8]:
		var f: Dictionary = GameData.make_founder_instance(GameData.FOUNDERS[fi])
		f["uid"] = 100 + out.size()
		out.append(f)

	# 9 hybrids spanning tiers 1..4, rarities 1..4, mutations, hats, ears
	var specs: Array = [
		[0, 1, 1, 1, 0, ["horns"], 1, false, "classic", "none", "circle"],
		[2, 3, 1, 2, 1, ["eyes3"], 2, false, "wave", "none", "bolt"],
		[4, 5, 2, 2, 2, ["crystal_spikes"], 3, false, "aurora", "none", "arrow"],
		[6, 7, 2, 3, 3, ["claws", "twin_tail"], 0, true, "heart", "none", "cross"],
		[8, 0, 3, 3, 4, ["wings_bat"], 1, false, "cracked_fire", "bat_flame", "moon"],
		[9, 1, 3, 4, 5, ["halo_glitch", "pumpkin"], 2, false, "galaxy", "cosmic", "star"],
		[3, 7, 3, 4, 2, ["custard_aura"], 3, false, "heart", "radiant", "heart"],
		[2, 6, 4, 4, 1, ["tentacles", "horns"], 0, true, "cracked_red", "emerald", "crown"],
		[4, 9, 4, 4, 6, ["halo_glitch"], 2, false, "aurora", "aurora", "twin"],
	]
	for s in specs:
		var e1: int = int(s[0])
		var e2: int = int(s[1])
		var f1: Dictionary = GameData.FOUNDERS[e1]
		var f2: Dictionary = GameData.FOUNDERS[e2]
		var fur_c: Color = Color(str(f1["fur"])).lerp(Color(str(f2["fur"])), 0.35)
		out.append({
			"uid": 200 + out.size(),
			"name": "Т%d-%s" % [int(s[2]), str(GameData.ELEMENTS[e1]["head"])],
			"e1": e1,
			"e2": e2,
			"tier": int(s[2]),
			"rar": int(s[3]),
			"v": int(s[4]),
			"lvl": 15 + int(s[2]) * 8,
			"fur": "#" + fur_c.to_html(false),
			"fur2": str(f2["fur"]),
			"hair": str(f2["hair"]),
			"eye": str(f1["eye"]),
			"skin": str(f1["skin"]),
			"ant": str(s[10]),
			"hat": bool(s[7]),
			"spooky": int(s[4]) in [3, 5],
			"tv": str(s[8]),
			"wings": str(s[9]),
			"ear_type": int(s[6]),
			"pat": int(s[2]),
			"art": "",
			"supreme": false,
			"muts": (s[5] as Array).duplicate(),
		})

	# All 5 Supreme Legends
	for key: String in SUPREME_KEYS:
		var leg: Dictionary = GameData.make_supreme_demo(key)
		leg["uid"] = 300 + out.size()
		out.append(leg)
	return out


func _set_mode_theme(is_night: bool) -> void:
	get_tree().root.theme = _theme_night if is_night else _theme_day
	var mat: ShaderMaterial = _bg_rect.material as ShaderMaterial
	mat.set_shader_parameter("night_mode", 1.0 if is_night else 0.0)
	mat.set_shader_parameter("top_col", UiTokens.col("sky_top", is_night))
	mat.set_shader_parameter("bot_col", UiTokens.col("sky_bottom", is_night))


func _clear_content() -> void:
	for c in _content.get_children():
		c.queue_free()


func _render_sheet(
	pets: Array[Dictionary], is_night: bool, title: String, shot_name: String
) -> void:
	_clear_content()
	_set_mode_theme(is_night)

	var m := MarginContainer.new()
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	m.add_theme_constant_override("margin_left", 16)
	m.add_theme_constant_override("margin_right", 16)
	m.add_theme_constant_override("margin_top", 12)
	m.add_theme_constant_override("margin_bottom", 12)
	_content.add_child(m)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	m.add_child(vb)

	var hdr := Label.new()
	hdr.text = title
	hdr.theme_type_variation = &"SubtitleLabel"
	vb.add_child(hdr)

	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(grid)

	var rects: Array[TextureRect] = []
	for p: Dictionary in pets:
		var rar: int = clampi(int(p.get("rar", 1)), 1, 5)
		var card := PanelContainer.new()
		card.theme_type_variation = StringName("CardPanelR%d" % rar)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		grid.add_child(card)

		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 4)
		cv.alignment = BoxContainer.ALIGNMENT_CENTER
		card.add_child(cv)

		var imgs := HBoxContainer.new()
		imgs.alignment = BoxContainer.ALIGNMENT_CENTER
		imgs.add_theme_constant_override("separation", 8)
		cv.add_child(imgs)

		var big := _portrait_rect(108)
		var small := _portrait_rect(64)
		imgs.add_child(big)
		imgs.add_child(small)
		Portraits.bind_portrait(big, p, 128)
		Portraits.bind_portrait(small, p, 128)
		rects.append(big)
		rects.append(small)

		var lbl := Label.new()
		var tier_txt: String = "Л" if bool(p.get("supreme", false)) else "Т%d" % int(p.get("tier", 0))
		lbl.text = "%s (%s)" % [str(p.get("name", "")), tier_txt]
		lbl.theme_type_variation = StringName("NameLabelR%d" % rar)
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		lbl.add_theme_font_size_override("font_size", 16)
		cv.add_child(lbl)

	await _wait_portraits_done(240)
	await frames(14)
	for tr: TextureRect in rects:
		check(tr.texture != null, "portrait bound on %s" % shot_name)
	await _shot(shot_name)


func _render_legends_zoom(pets: Array[Dictionary]) -> void:
	_clear_content()
	_set_mode_theme(true)
	var legends: Array[Dictionary] = []
	for p: Dictionary in pets:
		if bool(p.get("supreme", false)):
			legends.append(p)

	var m := MarginContainer.new()
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	m.add_theme_constant_override("margin_left", 20)
	m.add_theme_constant_override("margin_right", 20)
	m.add_theme_constant_override("margin_top", 16)
	m.add_theme_constant_override("margin_bottom", 16)
	_content.add_child(m)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 16)
	m.add_child(vb)

	var hdr := Label.new()
	hdr.text = "5 Высших легенд — 128 px и 64 px на тёмном и светлом фоне"
	hdr.theme_type_variation = &"TitleLabel"
	vb.add_child(hdr)

	for is_night: bool in [true, false]:
		var strip := PanelContainer.new()
		strip.theme = _theme_night if is_night else _theme_day
		strip.theme_type_variation = &"CardPanel"
		vb.add_child(strip)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		strip.add_child(row)

		for leg: Dictionary in legends:
			var card := PanelContainer.new()
			card.theme_type_variation = &"CardPanelR5"
			card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(card)
			var cv := VBoxContainer.new()
			cv.alignment = BoxContainer.ALIGNMENT_CENTER
			cv.add_theme_constant_override("separation", 8)
			card.add_child(cv)
			var pair := HBoxContainer.new()
			pair.alignment = BoxContainer.ALIGNMENT_CENTER
			pair.add_theme_constant_override("separation", 10)
			cv.add_child(pair)
			var r128 := _portrait_rect(128)
			var r64 := _portrait_rect(64)
			pair.add_child(r128)
			pair.add_child(r64)
			Portraits.bind_portrait(r128, leg, 128)
			Portraits.bind_portrait(r64, leg, 128)
			var l := Label.new()
			l.text = str(leg.get("name", ""))
			l.theme_type_variation = &"NameLabelR5"
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			l.add_theme_font_size_override("font_size", 16)
			cv.add_child(l)

	await _wait_portraits_done(60)
	await frames(12)
	await _shot("portraits_legends_zoom")


func _benchmark_50_pets_home() -> void:
	_clear_content()
	_set_mode_theme(true)

	# Build 50 unique pets (founders + hybrids + legends)
	var roster50: Array[Dictionary] = []
	for i in range(50):
		var f1: Dictionary = GameData.FOUNDERS[i % 10]
		var f2: Dictionary = GameData.FOUNDERS[(i * 3 + 1) % 10]
		var p: Dictionary = GameData.make_founder_instance(f1)
		p["uid"] = 5000 + i
		p["e2"] = int(f2["e"])
		p["tier"] = i % 5
		p["rar"] = 1 + (i % 4)
		p["fur2"] = str(f2["fur"])
		p["ear_type"] = i % 4
		p["hat"] = (i % 7) == 0
		if i < 5:
			p = GameData.make_supreme_demo(SUPREME_KEYS[i])
			p["uid"] = 5000 + i
		roster50.append(p)

	# Home-like split: left live CreatureView (40%) + right scrollable grid of 50 cards
	var split := HBoxContainer.new()
	split.set_anchors_preset(Control.PRESET_FULL_RECT)
	split.add_theme_constant_override("separation", 12)
	_content.add_child(split)

	var left := PanelContainer.new()
	left.theme_type_variation = &"ShowcasePanel"
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 0.38
	split.add_child(left)
	var cv := CreatureView.new()
	cv.set_anchors_preset(Control.PRESET_FULL_RECT)
	left.add_child(cv)
	cv.show_creature(roster50[0], 1.0)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_stretch_ratio = 0.62
	split.add_child(scroll)

	var grid := GridContainer.new()
	grid.columns = 5
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	scroll.add_child(grid)

	for p: Dictionary in roster50:
		var rar: int = clampi(int(p.get("rar", 1)), 1, 5)
		var card := PanelContainer.new()
		card.theme_type_variation = StringName("CardPanelR%d" % rar)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(card)
		var box := VBoxContainer.new()
		box.alignment = BoxContainer.ALIGNMENT_CENTER
		card.add_child(box)
		var pr := _portrait_rect(88)
		box.add_child(pr)
		Portraits.bind_portrait(pr, p, 128)
		var lbl := Label.new()
		lbl.text = str(p.get("name", ""))
		lbl.theme_type_variation = StringName("NameLabelR%d" % rar)
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.clip_text = true
		box.add_child(lbl)

	await _wait_portraits_done(240)
	var avg50_bake: float = Portraits.avg_bake_ms()
	var avg50_setup: float = Portraits.avg_setup_ms()
	var avg50_read: float = Portraits.avg_readback_ms()
	check(Portraits.cache_size() == 50, "all 50 portraits cached (got %d)" % Portraits.cache_size())
	await frames(15)

	# Measure 60 unthrottled frames after all 50 portraits are baked (VSync and the 60 fps cap off
	# during the window)
	var prev_vsync: DisplayServer.VSyncMode = DisplayServer.window_get_vsync_mode()
	var prev_cap: int = Engine.max_fps
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	await frames(4)
	var frame_ms: Array[float] = []
	var cpu_ms_sum: float = 0.0
	var prev_us: int = Time.get_ticks_usec()
	for _i in range(60):
		await get_tree().process_frame
		var now_us: int = Time.get_ticks_usec()
		frame_ms.append(float(now_us - prev_us) / 1000.0)
		cpu_ms_sum += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
		prev_us = now_us
	DisplayServer.window_set_vsync_mode(prev_vsync)
	Engine.max_fps = prev_cap

	var sum_ms: float = 0.0
	var max_ms: float = 0.0
	for dt: float in frame_ms:
		sum_ms += dt
		if dt > max_ms:
			max_ms = dt
	var mean_ms: float = sum_ms / float(frame_ms.size())
	var mean_cpu_ms: float = cpu_ms_sum / float(frame_ms.size())
	frame_ms.sort()
	var p95_ms: float = frame_ms[int(frame_ms.size() * 0.95)]
	print(
		(
			"SMOKE pass: 50-pet home avg_bake_ms=%.2f (setup=%.2f readback+finalize=%.2f)"
			+ " mean_frame_ms=%.2f p95_ms=%.2f max_ms=%.2f cpu_ms=%.2f"
		)
		% [avg50_bake, avg50_setup, avg50_read, mean_ms, p95_ms, max_ms, mean_cpu_ms]
	)
	check(mean_ms < 16.6, "50-pet home mean frame time %.2f ms < 16.6 ms" % mean_ms)


func _portrait_rect(px: int) -> TextureRect:
	var tr := TextureRect.new()
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.custom_minimum_size = Vector2(px, px)
	tr.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	tr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return tr


func _wait_portraits_done(max_frames: int) -> void:
	for _i in range(max_frames):
		if Portraits.pending_count() == 0:
			return
		await get_tree().process_frame


func _shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	img.save_png(_out_dir.path_join(shot_name + ".png"))
	print("SMOKE pass: shot ", shot_name)
