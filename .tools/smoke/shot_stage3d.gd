extends "res://__smoke/smoke_base.gd"
## 3D-2 battle stage visual review (real GL Compatibility renderer).
## Captures day/night overviews, melee dash, magic mid-flight, impact, KO + swap,
## victory, and enemy element tints into --shots=<dir>.

var out_dir: String = ""
var stage: BattleStage3D = null
var root_bg: ColorRect = null


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			out_dir = a.substr(8)
	await frames(2)

	root_bg = ColorRect.new()
	root_bg.color = Color("#181028")
	root_bg.size = Vector2(1280, 820)
	get_tree().root.add_child(root_bg)

	stage = BattleStage3D.new()
	stage.position = Vector2(20, 90)
	stage.size = Vector2(1240, 420)
	root_bg.add_child(stage)

	var pl: Array = [
		GameData.make_founder_instance(GameData.FOUNDERS[0]),  # По (fire)
		GameData.make_founder_instance(GameData.FOUNDERS[1]),  # Ми-Ми (water)
		GameData.make_founder_instance(GameData.FOUNDERS[2]),  # Дипси (leaf)
	]
	var en: Array = [
		GameData.make_founder_instance(GameData.FOUNDERS[9]),  # Тинки-Винки (star)
		GameData.make_founder_instance(GameData.FOUNDERS[8]),  # Тенепузик (shadow)
		GameData.make_founder_instance(GameData.FOUNDERS[3]),  # Ляля (bolt)
	]

	# 1. Overview day
	GameData.night_mode = false
	stage.setup_battle(pl, en, 0, 0)
	await wait(1.55)
	await shot("stage3d_overview_day")
	_log_perf("overview_day")

	# 2. Overview night (live 0.5 s blend)
	GameData.night_mode = true
	await wait(0.75)
	await shot("stage3d_overview_night")

	# Back to day for crisp action shots
	GameData.night_mode = false
	await wait(0.65)

	# 3. Melee attack mid-dash
	var sk_melee: Dictionary = _find_skill("fire_hit")
	stage.play_attack("pl", sk_melee, "hit", false, false)
	await wait(0.22)
	await shot("stage3d_melee_dash")
	await wait(0.85)

	# 4. Magic attack mid-flight
	var sk_magic: Dictionary = _find_skill("water_hit")
	stage.play_attack("pl", sk_magic, "hit", false, false)
	await wait(0.42)
	await shot("stage3d_magic_flight")
	await wait(0.75)

	# 5. Impact moment (crit)
	var sk_star: Dictionary = _find_skill("star_hit")
	var d_imp: float = stage.play_attack("en", sk_star, "hit", true, true)
	await wait(d_imp + 0.02)
	await shot("stage3d_impact")
	await wait(0.95)

	# 6. KO dissolve + swap leap
	var d_ko: float = stage.play_ko("en")
	await wait(0.45)
	await shot("stage3d_ko")
	await wait(d_ko - 0.35 + 0.15)
	var d_sw: float = stage.set_active("en", 1)
	await wait(0.22)
	await shot("stage3d_swap")
	await wait(d_sw + 0.45)

	# 7. Enemy element tints (fire=0, water=1, shadow=8, star=9) before victory confetti
	GameData.night_mode = false
	var elem_cases: Array = [
		["fire", 0],
		["water", 1],
		["shadow", 8],
		["star", 9],
	]
	for pair_v in elem_cases:
		var pair: Array = pair_v
		var ename: String = str(pair[0])
		var eidx: int = int(pair[1])
		var foe: Array = [
			GameData.make_founder_instance(GameData.FOUNDERS[eidx]),
			GameData.make_founder_instance(GameData.FOUNDERS[3]),
			GameData.make_founder_instance(GameData.FOUNDERS[4]),
		]
		stage.setup_battle(pl, foe, 0, 0)
		stage.camera_3d().play_overview(0.0)
		await frames(4)
		await shot("stage3d_elem_" + ename)

	# 8. Victory celebration (front-side orbit framing smiling winners + confetti)
	stage.setup_battle(pl, en, 0, 1)
	stage.camera_3d().play_overview(0.0)
	await frames(2)
	stage.play_victory("pl")
	await wait(0.65)
	await shot("stage3d_victory")
	await wait(0.35)

	root_bg.queue_free()
	await frames(2)
	finish()


func _find_skill(sk_id: String) -> Dictionary:
	for s in GameData.SKILLS:
		if str(s["id"]) == sk_id:
			return s
	return GameData.SKILLS[0]


func _log_perf(tag: String) -> void:
	var dc: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var prims: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	var objs: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME))
	print("SMOKE pass: perf[%s] draw_calls=%d primitives=%d objects=%d" % [tag, dc, prims, objs])


func shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	if out_dir != "":
		img.save_png(out_dir.path_join(shot_name + ".png"))
	print("SMOKE pass: shot ", shot_name)
