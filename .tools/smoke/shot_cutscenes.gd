extends "res://__smoke/smoke_base.gd"
## Stage 3D-3 cutscene & graphics-mode review (real GL Compatibility renderer):
## Captures overview on low/medium/high/ultra, legend entrance, legend normal attack,
## and all 5 Supreme Legend ultimates across charge / cut-in / release / impact / finale.

const ULT_SPECS: Array = [
	{"key": "8_9_4", "opp": "2_6_4", "cutin_at": 1.50, "cutin_dur": 1.10},
	{"key": "0_8_4", "opp": "4_7_4", "cutin_at": 1.40, "cutin_dur": 1.00},
	{"key": "0_3_4", "opp": "8_9_4", "cutin_at": 1.55, "cutin_dur": 1.10},
	{"key": "2_6_4", "opp": "0_3_4", "cutin_at": 1.35, "cutin_dur": 1.00},
	{"key": "4_7_4", "opp": "0_8_4", "cutin_at": 1.60, "cutin_dur": 1.15},
]

var out_dir: String = ""
var stage: BattleStage3D = null


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			out_dir = a.substr(8)
	Settings.set_graphics_3d(true)
	Settings.set_quality("high")
	GameData.night_mode = false
	await frames(2)

	var bg := ColorRect.new()
	bg.color = Color("#0c081a")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	stage = BattleStage3D.new()
	stage.position = Vector2(20.0, 120.0)
	stage.size = Vector2(1240.0, 480.0)
	add_child(stage)
	await frames(2)

	# 1. Overview across all 4 graphics modes
	var pl_team: Array = [
		GameData.make_supreme_demo("8_9_4"),
		GameData.make_supreme_demo("0_3_4"),
		GameData.make_founder_instance(GameData.FOUNDERS[1]),
	]
	var en_team: Array = [
		GameData.make_supreme_demo("2_6_4"),
		GameData.make_supreme_demo("0_8_4"),
		GameData.make_founder_instance(GameData.FOUNDERS[4]),
	]
	stage.setup_battle(pl_team, en_team, 0, 0)
	await wait(2.2)
	for q: String in ["low", "medium", "high", "ultra"]:
		Settings.set_quality(q)
		await wait(0.35)
		await shot("cut_quality_" + q)
	Settings.set_quality("high")
	await wait(0.25)

	# 2. Legend entrance
	stage.setup_battle(
		[GameData.make_supreme_demo("0_3_4"), GameData.make_founder_instance(GameData.FOUNDERS[0])],
		[GameData.make_supreme_demo("2_6_4"), GameData.make_founder_instance(GameData.FOUNDERS[3])],
		0, 0
	)
	await wait(0.50)
	await shot("cut_entrance")
	await wait(1.7)

	# 3. Legend normal attack mini-cinematic
	var star_sk: Dictionary = _find_skill("star_hit")
	var atk_imp: float = stage.play_attack("pl", star_sk, "hit", true, true)
	await _wait_scaled(0.32)
	await shot("cut_legend_atk_closeup")
	await _wait_scaled(maxf(0.05, atk_imp - 0.30))
	await shot("cut_legend_atk_impact")
	await _wait_scaled(stage.impact_recover_time() + 0.45)

	# 4. All 5 bespoke ultimate cutscenes (player side)
	for sp: Dictionary in ULT_SPECS:
		await _capture_ult(sp, "pl")

	# 5. Enemy-side ultimate check (verify reserves never block & 3/4 front works on "en")
	await _capture_ult(ULT_SPECS[0], "en")
	await _capture_ult(ULT_SPECS[1], "en")

	Settings.set_quality("high")
	await frames(2)
	finish()


func _capture_ult(sp: Dictionary, side: String = "pl") -> void:
	var key: String = str(sp["key"])
	var opp: String = str(sp["opp"])
	var ult: Dictionary = GameData.ULTS[key]
	var uid: String = str(ult["id"])
	var hits: int = int(ult["hits"])
	var prefix: String = "cut_%s" % uid if side == "pl" else "cut_en_%s" % uid

	var hero_team: Array = [
		GameData.make_supreme_demo(key),
		GameData.make_founder_instance(GameData.FOUNDERS[0]),
		GameData.make_founder_instance(GameData.FOUNDERS[2]),
	]
	var foe_team: Array = [
		GameData.make_supreme_demo(opp),
		GameData.make_founder_instance(GameData.FOUNDERS[5]),
		GameData.make_founder_instance(GameData.FOUNDERS[7]),
	]
	if side == "pl":
		stage.setup_battle(hero_team, foe_team, 0, 0)
	else:
		stage.setup_battle(foe_team, hero_team, 0, 0)
	await wait(0.25)

	var r: Dictionary = stage.play_ult(side, ult, hits)
	var times: Array = r.get("hit_times", [])
	var last_hit: float = float(times[times.size() - 1]) if not times.is_empty() else 3.8
	var cutin_at: float = float(sp["cutin_at"])
	var cutin_dur: float = float(sp["cutin_dur"])

	var t_charge: float = 0.85
	var t_cutin: float = cutin_at + cutin_dur * 0.45
	var t_release: float = cutin_at + cutin_dur + 0.45

	var cursor: float = 0.0
	var pre_marks: Array = [
		[t_charge, "charge"],
		[t_cutin, "cutin"],
		[t_release, "release"],
		[last_hit, ""],
	]
	for m: Array in pre_marks:
		var target_t: float = float(m[0])
		var phase_name: String = str(m[1])
		var step: float = maxf(0.01, target_t - cursor)
		await _wait_scaled(step)
		cursor = target_t
		if phase_name != "":
			await shot("%s_%s" % [prefix, phase_name])

	if side == "pl":
		# Capture 3 real-time impact frames (+0.03 s, +0.12 s, +0.30 s after hit)
		var real_cursor: float = 0.0
		var imp_marks: Array = [
			[0.03, "impact_03"],
			[0.12, "impact_12"],
			[0.30, "impact_30"],
		]
		for im: Array in imp_marks:
			var rt: float = float(im[0])
			await _wait_real(maxf(0.01, rt - real_cursor))
			real_cursor = rt
			await shot("%s_%s" % [prefix, str(im[1])])
		# Capture finale right in the hero pose window (~0.35 s into finale)
		await _wait_scaled(0.82)
		await shot("%s_finale" % prefix)
	else:
		await _wait_real(0.12)
		await shot("%s_impact_12" % prefix)
		await _wait_scaled(0.85)
		await shot("%s_finale" % prefix)

	stage.skip_cutscene()
	await wait(0.25)


func _wait_scaled(sec: float) -> void:
	await get_tree().create_timer(sec).timeout


func _wait_real(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout


func _find_skill(sk_id: String) -> Dictionary:
	for s: Dictionary in GameData.SKILLS:
		if str(s["id"]) == sk_id:
			return s
	return GameData.SKILLS[0]


func shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	img.save_png(out_dir.path_join(shot_name + ".png"))
	print("SMOKE pass: shot ", shot_name)
