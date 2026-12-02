extends "res://__smoke/smoke_base.gd"
## Stage 4 Agent E visual verification shots (saved to --shots=<dir> as fx2d_*.png):
## - HP plate ghost bar, color thresholds, low-HP pulse, heal flash (night & day)
## - All 7 floating number kinds over dark backdrop & pure white hit flash + stacked numbers
## - Mega-passive cut-ins from both sides (supreme legend art + non-supreme portrait),
##   night, day, and compact (853x547 logical)
## - All 10 element particle presets in a labeled 5x2 showcase (night & day)
## - Flying custard cups arcing from BattleResult to TopBar (normal & compact)

const HP_PLATE_SCENE: PackedScene = preload("res://ui/battle/hp_plate.tscn")
const TOP_BAR_SCENE: PackedScene = preload("res://ui/top_bar.tscn")
const RESULT_SCENE: PackedScene = preload("res://ui/battle_result.tscn")

var _out_dir: String = ""
var _stage: Control = null
var _bg: ColorRect = null
var _board: Control = null
var _fx: FXManager = null
var _theme_night: Theme = null
var _theme_day: Theme = null


func _ready() -> void:
	await get_tree().process_frame
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			_out_dir = a.substr(8)

	_theme_night = load("res://ui/theme.tres") as Theme
	_theme_day = load("res://ui/theme_light.tres") as Theme
	Settings.set_graphics_3d(true)
	Settings.set_quality("high")

	_build_stage()
	await _apply_mode(true, Vector2i(1280, 820), 1.0, false)

	await _shot_hp_plates("fx2d_hp_ghost_night", true)
	await _shot_hp_plates("fx2d_hp_ghost_day", false)

	await _shot_numbers("fx2d_numbers_night", true)
	await _shot_numbers("fx2d_numbers_day", false)
	await _shot_numbers_compact_battle()

	await _shot_cutins()
	await _shot_elements("fx2d_elements_night", true)
	await _shot_elements("fx2d_elements_day", false)
	await _shot_custard_flight()

	UiFx.cancel_custard_flights()
	_fx.clear_cutins()
	_fx.clear_particles()
	UiWindow.clear_override()
	GameData.night_mode = true
	DisplayServer.window_set_size(Vector2i(1280, 820))
	Portraits.clear()
	ParticlePresets.clear_caches()
	_stage.queue_free()
	await frames(4)
	finish()


func _build_stage() -> void:
	_stage = Control.new()
	_stage.name = "Fx2dStage"
	_stage.set_anchors_preset(Control.PRESET_FULL_RECT)
	get_tree().root.add_child(_stage)

	_bg = ColorRect.new()
	_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = load("res://shaders/bg_sky.gdshader")
	_bg.material = sky_mat
	_stage.add_child(_bg)

	_board = Control.new()
	_board.name = "Board"
	_board.set_anchors_preset(Control.PRESET_FULL_RECT)
	_stage.add_child(_board)

	_fx = FXManager.new()
	_fx.name = "FXOverlay"
	_fx.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(_fx)


func _clear_board() -> void:
	for c in _board.get_children():
		c.queue_free()
	for n: FloatingNumber in _fx.get_active_numbers():
		n.deactivate()
	_fx.clear_cutins()
	_fx.clear_particles()
	UiFx.cancel_custard_flights()
	await frames(2)


func _apply_mode(night: bool, win_sz: Vector2i, scale_f: float, compact: bool) -> void:
	GameData.night_mode = night
	UiWindow.set_override(compact, scale_f)
	DisplayServer.window_set_size(win_sz)
	_stage.theme = _theme_night if night else _theme_day
	if _bg.material is ShaderMaterial:
		var m: ShaderMaterial = _bg.material as ShaderMaterial
		m.set_shader_parameter("night_mode", 1.0 if night else 0.0)
		m.set_shader_parameter("top_col", UiTokens.col("sky_top", night))
		m.set_shader_parameter("bot_col", UiTokens.col("sky_bottom", night))
	await frames(5)


func _shot_hp_plates(tag: String, night: bool) -> void:
	await _clear_board()
	await _apply_mode(night, Vector2i(1280, 820), 1.0, false)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 40)
	grid.add_theme_constant_override("v_separation", 36)
	grid.position = Vector2(220.0, 150.0)
	_board.add_child(grid)

	var captions: Array[String] = [
		"Высокое HP (> 50 %)",
		"Урон + призрачная полоса (жёлтая)",
		"Критическое HP (< 25 %, пульсация)",
		"Исцеление (зелёная вспышка)",
	]
	var plates: Array[HpPlate] = []
	var fighters: Array[Dictionary] = []
	for i in range(4):
		var col_box := VBoxContainer.new()
		col_box.add_theme_constant_override("separation", 10)
		var cap := Label.new()
		cap.theme_type_variation = &"OutlinedLabel"
		cap.text = captions[i]
		col_box.add_child(cap)
		var pl: HpPlate = HP_PLATE_SCENE.instantiate() as HpPlate
		col_box.add_child(pl)
		grid.add_child(col_box)
		plates.append(pl)
		var pet: Dictionary = GameData.make_founder_instance(GameData.FOUNDERS[i])
		pet["lvl"] = 14 + i
		fighters.append({"p": pet, "max": 200, "hp": 200, "status": "", "status_turns": 0})

	await frames(2)
	# Initialize all 4
	plates[0].update_fighter(fighters[0], 172, [fighters[0], fighters[1]], 0)
	plates[1].update_fighter(fighters[1], 185, [fighters[1], fighters[2]], 0)
	plates[2].update_fighter(fighters[2], 140, [fighters[2], fighters[3]], 0)
	plates[3].update_fighter(fighters[3], 64, [fighters[3], fighters[0]], 0)
	await frames(2)

	# Trigger damage on plates 1 and 2, heal on plate 3
	fighters[1]["hp"] = 84
	plates[1].update_fighter(fighters[1], 84, [fighters[1], fighters[2]], 0)
	fighters[2]["hp"] = 36
	fighters[2]["status"] = "burn"
	fighters[2]["status_turns"] = 2
	plates[2].update_fighter(fighters[2], 36, [fighters[2], fighters[3]], 0)
	fighters[3]["hp"] = 152
	plates[3].update_fighter(fighters[3], 152, [fighters[3], fighters[0]], 0)

	# Wait 0.24 s so damage bar is mid-drop, ghost bar is clearly trailing, and heal flash glows
	await wait(0.24)
	check(plates[1].get_ghost_hp() > plates[1].get_display_hp() + 20.0, tag + ": ghost trails HP")
	check(plates[2].is_low_hp_pulsing(), tag + ": low HP pulses")
	check(plates[3].get_heal_flash() > 0.1, tag + ": heal flash visible")
	await _shot(tag)


func _shot_numbers(tag: String, night: bool) -> void:
	await _clear_board()
	await _apply_mode(night, Vector2i(1280, 820), 1.0, false)

	# Pure white hit-flash test strip on the right half to prove readability over white flash
	var flash_bg := ColorRect.new()
	flash_bg.color = Color.WHITE
	flash_bg.position = Vector2(648.0, 82.0)
	flash_bg.size = Vector2(588.0, 310.0)
	_board.add_child(flash_bg)

	var lbl_l := Label.new()
	lbl_l.theme_type_variation = &"OutlinedLabel"
	lbl_l.text = "На фоне арены — все 7 типов"
	lbl_l.position = Vector2(64.0, 38.0)
	_board.add_child(lbl_l)

	var lbl_r := Label.new()
	lbl_r.theme_type_variation = &"OutlinedLabel"
	lbl_r.text = "Поверх белой вспышки попадания"
	lbl_r.position = Vector2(660.0, 38.0)
	_board.add_child(lbl_r)

	var lbl_b := Label.new()
	lbl_b.theme_type_variation = &"OutlinedLabel"
	lbl_b.text = "Серия из 5 чисел в одной точке (без наложения)"
	lbl_b.position = Vector2(36.0, 442.0)
	_board.add_child(lbl_b)

	await frames(2)

	var kinds: Array = [
		["-56", "damage", false],
		["-148", "crit", true],
		["+62", "heal", false],
		["", "miss", false],
		["-94", "effective", true],
		["-18", "weak", false],
		["Ожог", "status", false],
	]
	var offsets_x: Array[float] = [92.0, 232.0, 382.0, 514.0, 152.0, 360.0, 510.0]
	var offsets_y: Array[float] = [174.0, 184.0, 174.0, 174.0, 326.0, 326.0, 326.0]
	for i in range(kinds.size()):
		var pt_l := Vector2(offsets_x[i], offsets_y[i])
		var pt_r := Vector2(616.0 + offsets_x[i], offsets_y[i])
		_fx.pop_number(
			func() -> Vector2: return pt_l, str(kinds[i][0]), str(kinds[i][1]), bool(kinds[i][2])
		)
		_fx.pop_number(
			func() -> Vector2: return pt_r, str(kinds[i][0]), str(kinds[i][1]), bool(kinds[i][2])
		)

	# 5 stacked numbers on the exact same anchor (spaced cleanly in bottom half)
	var stack_pt := Vector2(680.0, 784.0)
	var stack_fn := func() -> Vector2: return stack_pt
	_fx.pop_number(stack_fn, "-45", "damage", false)
	_fx.pop_number(stack_fn, "-112", "crit", true)
	_fx.pop_number(stack_fn, "-88", "effective", true)
	_fx.pop_number(stack_fn, "+32", "heal", false)
	_fx.pop_number(stack_fn, "Ожог", "status", false)

	await wait(0.18)
	await _shot(tag)


func _shot_numbers_compact_battle() -> void:
	await _clear_board()
	await _apply_mode(true, Vector2i(1280, 820), 1.5, true)

	var st3d := BattleStage3D.new()
	st3d.set_anchors_preset(Control.PRESET_FULL_RECT)
	_board.add_child(st3d)
	var pl_team: Array = [
		{"p": GameData.make_founder_instance(GameData.FOUNDERS[0]), "max": 120, "hp": 96},
		{"p": GameData.make_founder_instance(GameData.FOUNDERS[1]), "max": 120, "hp": 120},
	]
	var en_team: Array = [
		{"p": GameData.make_founder_instance(GameData.FOUNDERS[2]), "max": 120, "hp": 52},
		{"p": GameData.make_founder_instance(GameData.FOUNDERS[3]), "max": 120, "hp": 120},
	]
	st3d.setup_battle(pl_team, en_team, 0, 0)
	await frames(6)

	var pl_fn := func() -> Vector2: return st3d.screen_point("pl", "head")
	var en_fn := func() -> Vector2: return st3d.screen_point("en", "head")
	_fx.pop_number(pl_fn, "+38", "heal", false)
	_fx.pop_number(pl_fn, "-54", "damage", false)
	_fx.pop_number(en_fn, "-142", "crit", true)
	_fx.pop_number(en_fn, "-86", "effective", true)
	_fx.pop_number(en_fn, "-18", "weak", false)

	await wait(0.18)
	var vp_rect: Rect2 = _stage.get_viewport_rect()
	for n: FloatingNumber in _fx.get_active_numbers():
		var nr: Rect2 = n.get_visual_rect()
		check(
			nr.position.x >= -2.0 and nr.end.x <= vp_rect.size.x + 2.0 and nr.position.y >= -2.0,
			"compact 3D battle number %s fits inside viewport (%s in %s)"
			% [n.get_main_text(), nr, vp_rect.size]
		)
	await _shot("fx2d_numbers_compact_battle")


func _shot_cutins() -> void:
	var sup: Dictionary = GameData.make_supreme_demo("0_8_4")
	var founder_p: Dictionary = GameData.make_founder_instance(GameData.FOUNDERS[1])
	# Pre-bake portrait for founder_p so it renders crisply in cut-in
	Portraits.get_portrait(founder_p, 256)
	var guard: int = 0
	while Portraits.pending_count() > 0 and guard < 120:
		await get_tree().process_frame
		guard += 1

	# 1) Supreme Legend art from left ("pl") — Night 1280x820
	await _clear_board()
	await _apply_mode(true, Vector2i(1280, 820), 1.0, false)
	_fx.play_mega_cutin("pl", sup, "Королевское Затмение: двойной удар!", Color("#f59e0b"))
	await frames(2)
	var cutin: MegaCutin = _fx.get_mega_cutin()
	cutin.seek_for_preview(0.45)
	await frames(2)
	await _shot("fx2d_cutin_pl_art_night")

	# 2) Non-supreme baked portrait from right ("en") — Night 1280x820
	await _clear_board()
	_fx.play_mega_cutin("en", founder_p, "Щит Прилива: отражение урона!", Color("#38bdf8"))
	await frames(2)
	cutin = _fx.get_mega_cutin()
	cutin.seek_for_preview(0.45)
	await frames(2)
	await _shot("fx2d_cutin_en_portrait_night")

	# 3) Day + Compact (1280x820 x1.5 = 853x547 logical)
	await _clear_board()
	await _apply_mode(false, Vector2i(1280, 820), 1.5, true)
	var sup2: Dictionary = GameData.make_supreme_demo("8_9_4")
	_fx.play_mega_cutin("pl", sup2, "Звёздный Резонанс: щит команды!", Color("#ec4899"))
	await frames(2)
	cutin = _fx.get_mega_cutin()
	cutin.seek_for_preview(0.45)
	await frames(2)
	await _shot("fx2d_cutin_day_compact")


func _shot_elements(tag: String, night: bool) -> void:
	await _clear_board()
	await _apply_mode(night, Vector2i(1280, 820), 1.0, false)

	var positions: Array[Vector2] = []
	for el in range(10):
		var col_i: int = el % 5
		var row_i: int = int(el / 5)
		var cx: float = 150.0 + float(col_i) * 245.0
		var cy: float = 230.0 + float(row_i) * 355.0
		positions.append(Vector2(cx, cy))

		var card := PanelContainer.new()
		card.theme_type_variation = &"HudPanel"
		card.position = Vector2(cx - 105.0, cy - 125.0)
		card.size = Vector2(210.0, 260.0)
		_board.add_child(card)

		var lbl := Label.new()
		lbl.theme_type_variation = &"OutlinedLabel"
		lbl.text = str(GameData.ELEMENTS[el]["n"])
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.position = Vector2(cx - 95.0, cy + 92.0)
		lbl.size = Vector2(190.0, 32.0)
		lbl.add_theme_color_override("font_color", UiTokens.element_color(el).lerp(Color.WHITE, 0.25))
		_board.add_child(lbl)

	await frames(2)
	for el in range(10):
		_fx.burst_element(positions[el], el)

	await wait(0.18)
	await _shot(tag)


func _shot_custard_flight() -> void:
	# Normal 1280x820 night
	await _clear_board()
	await _apply_mode(true, Vector2i(1280, 820), 1.0, false)
	await _build_custard_scene(false)
	await _shot("fx2d_custard_flight_night")

	# Compact 1280x820 x1.5 (853x547 logical)
	await _clear_board()
	await _apply_mode(true, Vector2i(1280, 820), 1.5, true)
	await _build_custard_scene(true)
	await _shot("fx2d_custard_flight_compact")


func _build_custard_scene(compact: bool) -> void:
	var vb := VBoxContainer.new()
	vb.set_anchors_preset(Control.PRESET_FULL_RECT)
	vb.add_theme_constant_override("separation", 18)
	_board.add_child(vb)

	var bar: TopBar = TOP_BAR_SCENE.instantiate() as TopBar
	bar.set_compact(compact)
	vb.add_child(bar)

	var pad := MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pad.add_theme_constant_override("margin_left", 48 if not compact else 16)
	pad.add_theme_constant_override("margin_right", 48 if not compact else 16)
	pad.add_theme_constant_override("margin_top", 24 if not compact else 8)
	vb.add_child(pad)

	var card: BattleResult = RESULT_SCENE.instantiate() as BattleResult
	card.set_compact(compact)
	pad.add_child(card)
	await frames(2)

	GameData.custard = 685
	bar.hold_custard_at(600)
	var f0: Dictionary = GameData.roster[0]
	card.bind({
		"won": true,
		"is_practice": false,
		"result": {
			"custard": 85,
			"trial_index": -1,
			"fighters": [{
				"uid": int(f0["uid"]),
				"name": GameData.display_name(f0),
				"xp_gain": 42,
				"lvl_from": 4,
				"xp_from": 10,
				"lvl_to": 5,
				"xp_to": 14,
			}],
		},
	})
	# Wait 0.28 s so cups are gracefully mid-arc toward TopBar
	await wait(0.28)
	check(UiFx.get_active_cup_count() > 0, "custard cups visible mid-flight")


func _shot(tag: String) -> void:
	if _out_dir.is_empty():
		return
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	var path: String = _out_dir.path_join(tag + ".png")
	var err: Error = img.save_png(path)
	check(err == OK, "saved " + tag + ".png")
