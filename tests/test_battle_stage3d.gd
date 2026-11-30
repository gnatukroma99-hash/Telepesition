extends "res://tests/test_case.gd"
## 3D battle stage: layout (player bottom-left, enemy upper-right), API durations, KO and swap,
## statuses, and safety when the stage is freed in the middle of an action.

const SHOTS: Array[String] = [
	"intro", "overview", "attack_pl", "attack_en", "impact", "ko", "swap", "victory",
]
const OUTCOMES: Array[String] = ["hit", "miss", "dodge", "absorb"]


func _stage() -> BattleStage3D:
	var st := BattleStage3D.new()
	add_child(st)
	st.position = Vector2(20, 120)
	st.size = Vector2(1240, 420)
	return st


func _teams(st: BattleStage3D, n_pl: int = 3, n_en: int = 3) -> void:
	var pl: Array = []
	var en: Array = []
	for i in n_pl:
		pl.append(founder(i))
	for i in n_en:
		en.append(founder(9 - i))
	st.setup_battle(pl, en, 0, 0)


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout


func _inside(st: BattleStage3D, p: Vector2) -> bool:
	return Rect2(st.global_position, st.size).grow(-4.0).has_point(p)


func test_layout_player_bottom_left_enemy_top_right() -> void:
	var st: BattleStage3D = _stage()
	await get_tree().process_frame
	_teams(st)
	await _wait(0.1)
	eq(st.fighter_count("pl"), 3, "three player fighters on the field")
	eq(st.fighter_count("en"), 3, "three enemy fighters on the field")
	ok(st.active_fighter("pl") is Tubby3D, "player active fighter is a Tubby3D")
	ok(st.active_fighter("en") is Tubby3D, "enemy active fighter is a Tubby3D")
	var p: Vector2 = st.screen_point("pl")
	var e: Vector2 = st.screen_point("en")
	var mid_x: float = st.global_position.x + st.size.x * 0.5
	ok(_inside(st, p), "player head inside the stage (%s)" % p)
	ok(_inside(st, e), "enemy head inside the stage (%s)" % e)
	ok(p.x < mid_x and e.x > mid_x, "player left / enemy right (%s / %s)" % [p, e])
	ok(p.y > e.y, "player lower than the enemy (%s / %s)" % [p, e])
	ok(st.screen_point("pl", "feet").y > st.screen_point("pl", "head").y, "feet below head on screen")
	var pf: Vector3 = st.active_fighter("pl").global_transform.basis.z.normalized()
	var ef: Vector3 = st.active_fighter("en").global_transform.basis.z.normalized()
	ok(pf.x > 0.3 and ef.x < -0.3, "fighters face each other (pl %s, en %s)" % [pf, ef])
	ok(pf.z > -0.1 and ef.z > -0.1, "faces turned towards the camera (pl %s, en %s)" % [pf, ef])
	ok(st.camera_shot() in SHOTS, "camera shot name is known: " + st.camera_shot())
	var it: float = st.intro_time()
	ok(it >= 0.0 and it < 3.0, "intro is short (%.2f s)" % it)
	st.queue_free()


func test_attack_durations_and_speed() -> void:
	var st: BattleStage3D = _stage()
	await get_tree().process_frame
	_teams(st)
	await _wait(0.1)
	for sk_id: String in ["hoof", "fire_hit", "star_hit", "bolt_hit"]:
		for outcome: String in OUTCOMES:
			var actor: String = "pl" if outcome != "miss" else "en"
			var d: float = st.play_attack(actor, skill(sk_id), outcome, outcome == "hit", false)
			ok(d > 0.05 and d < 1.5, "%s/%s: impact in %.2f s" % [sk_id, outcome, d])
			eq(st.intro_time(), 0.0, "an action cuts the intro")
			var r: float = st.impact_recover_time()
			ok(r > 0.05 and r < 1.5, "%s/%s: recover %.2f s" % [sk_id, outcome, r])
			await _wait(d + r + 0.05)
	await _wait(0.3)
	eq(Engine.time_scale, 1.0, "time scale restored after hits")
	var d1: float = st.play_attack("pl", skill("water_hit"), "hit")
	await _wait(1.6)
	st.speed = 2.0
	var d2: float = st.play_attack("pl", skill("water_hit"), "hit")
	ok(d2 < d1 * 0.75, "speed x2 shortens the action (%.2f -> %.2f)" % [d1, d2])
	await _wait(1.0)
	st.queue_free()


func test_ko_then_next_fighter_takes_the_platform() -> void:
	var st: BattleStage3D = _stage()
	await get_tree().process_frame
	_teams(st)
	await _wait(0.1)
	var first: Tubby3D = st.active_fighter("en")
	var d_ko: float = st.play_ko("en")
	ok(d_ko > 0.2 and d_ko <= 2.5, "KO takes %.2f s" % d_ko)
	await _wait(d_ko + 0.3)
	ok(not first.is_visible_in_tree(), "fainted fighter disappears after the KO")
	var d_sw: float = st.set_active("en", 1)
	ok(d_sw > 0.1 and d_sw <= 1.5, "swap-in takes %.2f s" % d_sw)
	await _wait(d_sw + 0.2)
	var nxt: Tubby3D = st.active_fighter("en")
	ok(nxt != null and nxt != first, "the next enemy is active")
	eq(st.fighter_count("en"), 2, "two enemies left on the field")
	if nxt != null:
		var slot: Vector3 = BattleStage3D.SLOTS["en"][0]
		var dist: float = Vector2(nxt.global_position.x, nxt.global_position.z).distance_to(
			Vector2(slot.x, slot.z)
		)
		ok(dist < 0.35, "newcomer stands on the active platform (%.2f m away)" % dist)
	var right_half: bool = st.screen_point("en").x > st.global_position.x + st.size.x * 0.5
	ok(right_half, "new enemy still on the right")
	st.queue_free()


func test_every_presentation_call_returns_a_sane_duration() -> void:
	var st: BattleStage3D = _stage()
	await get_tree().process_frame
	_teams(st)
	await _wait(0.1)
	var durs: Dictionary = {
		"heal skill": st.play_heal("pl", true),
		"heal after hit": st.play_heal("en", false),
		"drain": st.play_drain("pl"),
		"thorns": st.play_thorns("en"),
		"skip freeze": st.play_skip("pl", "freeze"),
		"skip stun": st.play_skip("en", "stun"),
		"dot burn": st.play_dot("pl", "burn"),
		"dot curse": st.play_dot("en", "curse"),
		"regen": st.play_regen("pl"),
		"revive": st.play_revive("en"),
		"break": st.play_break("en"),
		"mega": st.play_mega("pl", "m_summon", Color("#3b82f6")),
	}
	for st_id: String in ["burn", "stun", "freeze", "curse"]:
		durs["status " + st_id] = st.play_status_applied("en", st_id)
	for k: String in durs:
		var d: float = durs[k]
		ok(d > 0.0 and d < 3.0, "%s duration %.2f s" % [k, d])
	for st_id: String in ["burn", "freeze", "freeze", "stun", "curse", ""]:
		st.set_status_visual("pl", st_id)
		st.set_status_visual("en", st_id)
		await get_tree().process_frame
	st.add_trauma(1.0)
	var dv: float = st.play_victory("pl")
	ok(dv > 0.0 and dv < 4.0, "victory %.2f s" % dv)
	await _wait(1.2)
	st.queue_free()


func test_rebuild_and_legends_practice() -> void:
	var st: BattleStage3D = _stage()
	await get_tree().process_frame
	_teams(st)
	await _wait(0.1)
	st.setup_battle(
		[GameData.make_supreme_demo("2_6_4")],
		[GameData.make_supreme_demo("2_6_4"), GameData.make_supreme_demo("8_9_4")]
	)
	await _wait(0.1)
	eq(st.fighter_count("pl"), 1, "practice: one legend")
	eq(st.fighter_count("en"), 2, "practice: two legends against")
	var n: int = 0
	for node in find_tubbies(st):
		if is_instance_valid(node) and not node.is_queued_for_deletion():
			n += 1
	eq(n, 3, "old fighters removed on rebuild")
	var d: float = st.play_attack("pl", skill("star_hit"), "hit", true, true)
	await _wait(d + st.impact_recover_time() + 0.3)
	eq(Engine.time_scale, 1.0, "time scale restored after a crit")
	st.queue_free()


func test_freeing_the_stage_mid_action_is_safe() -> void:
	for when: float in [0.0, 0.12, 0.3, 0.5]:
		var st: BattleStage3D = _stage()
		await get_tree().process_frame
		_teams(st)
		var d: float = st.play_attack("en", skill("star_hit"), "hit", true, true)
		st.play_ko("pl")
		st.set_status_visual("pl", "burn")
		await _wait(minf(when, d))
		st.queue_free()
		await _wait(0.4)
		eq(Engine.time_scale, 1.0, "time scale restored when freed at %.2f s" % when)
	var st2: BattleStage3D = _stage()
	await get_tree().process_frame
	_teams(st2)
	st2.play_victory("en")
	remove_child(st2)
	st2.free()
	await _wait(0.3)
	eq(Engine.time_scale, 1.0, "time scale fine after free()")


func test_ultimate_timing_skip_and_free() -> void:
	var st: BattleStage3D = _stage()
	await get_tree().process_frame
	st.setup_battle(
		[GameData.make_supreme_demo("2_6_4")],
		[GameData.make_supreme_demo("8_9_4"), founder(3)]
	)
	await _wait(0.1)
	for key: String in GameData.ULTS:
		var ult: Dictionary = GameData.ULTS[key]
		var hits: int = int(ult["hits"])
		var r: Dictionary = st.play_ult("pl", ult, hits)
		var times: Array = r.get("hit_times", [])
		eq(times.size(), hits, "%s: one time per hit" % key)
		var last: float = 0.0
		for t_v in times:
			ok(float(t_v) > last, "%s: hit times increase (%s)" % [key, str(times)])
			last = float(t_v)
		var end: float = float(r.get("end", 0.0))
		ok(end >= last and end < 12.0, "%s: ends after the last hit, under 12 s (%.2f)" % [key, end])
		ok(typeof(st.cutscene_active()) == TYPE_BOOL, "cutscene_active is a bool")
		await _wait(minf(1.0, last * 0.5))
		st.skip_cutscene()
		await _wait(0.4)
		ok(not st.cutscene_active(), "%s: skip ends the cutscene" % key)
		eq(Engine.time_scale, 1.0, "%s: time scale restored after skip" % key)
	st.play_ult("en", GameData.ULTS["8_9_4"], 1)
	await _wait(0.5)
	st.queue_free()
	await _wait(0.4)
	eq(Engine.time_scale, 1.0, "time scale restored when freed mid-ultimate")


func find_tubbies(root: Node) -> Array:
	var out: Array = []
	for c in root.get_children():
		if c is Tubby3D:
			out.append(c)
		out.append_array(find_tubbies(c))
	return out
