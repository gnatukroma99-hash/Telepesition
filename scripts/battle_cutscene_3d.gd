class_name BattleCutscene3D
extends RefCounted
## Honkai: Star Rail-style ultimate cutscene director for the 5 Supreme Legends.
## Drives bespoke 5-7 s timelines (letterbox, sky/world mood, slow-mo, close-up charge,
## 2D art cut-in, wide release, multi-hit impact FX + radial blur/chromatic split, finale).
## Step-based timeline so skip_cutscene() and free() always leave a 100% clean state.

const LETTERBOX_FRAC: float = 0.095
const ULT_KEY_BY_ID: Dictionary = {
	"u_eclipse": "8_9_4",
	"u_carnival": "0_8_4",
	"u_supernova": "0_3_4",
	"u_army": "2_6_4",
	"u_chrono": "4_7_4",
}

var _stage: BattleStage3D = null
var _bar_top: ColorRect = null
var _bar_bot: ColorRect = null
var _trim_top: ColorRect = null
var _trim_bot: ColorRect = null
var _cutin: UltCutin = null

var _active: bool = false
var _elapsed: float = 0.0
var _end_time: float = 0.0
var _spd: float = 1.0
var _side: String = "pl"
var _target: String = "en"
var _ult_id: String = ""
var _legend_key: String = ""
var _col: Color = Color("#7c5cff")
var _elem: int = -1
var _events: Array[Dictionary] = []
var _ev_idx: int = 0

var _letterbox_cur: float = 0.0
var _letterbox_tgt: float = 0.0
var _dim_cur: float = 0.0
var _dim_tgt: float = 0.0
var _desat_cur: float = 0.0
var _desat_tgt: float = 0.0
var _mood_cur: float = 0.0
var _mood_tgt: float = 0.0
var _flash_cur: float = 0.0
var _blur_cur: float = 0.0
var _chrom_cur: float = 0.0
var _shock_t: float = 0.0
var _shock_active: bool = false
var _shock_strength: float = 0.0

var _caster_lift: float = 0.0
var _caster_lift_tgt: float = 0.0
var _caster_base_pos: Vector3 = Vector3.ZERO

var _slowmo_active: bool = false
var _slowmo_saved: float = 1.0
var _slowmo_end_usec: int = 0
var _kb_tw: Tween = null


func _init(stage: BattleStage3D) -> void:
	_stage = stage


func attach_overlays(parent: Control) -> void:
	if _cutin != null:
		return
	_cutin = UltCutin.new()
	_cutin.name = "UltCutin"
	parent.add_child(_cutin)

	_bar_top = _make_bar("LetterboxTop")
	_bar_bot = _make_bar("LetterboxBot")
	_trim_top = _make_trim("LetterboxTrimTop")
	_trim_bot = _make_trim("LetterboxTrimBot")
	_bar_top.add_child(_trim_top)
	_bar_bot.add_child(_trim_bot)
	parent.add_child(_bar_top)
	parent.add_child(_bar_bot)
	_layout_letterbox()


func cutscene_active() -> bool:
	return _active


func play_ult(side: String, ult: Dictionary, hits: int) -> Dictionary:
	if _active:
		skip_cutscene()
	_stage.prepare_for_cutscene()

	_spd = _stage.spd()
	_side = side
	_target = _stage.other_side(side)
	_ult_id = str(ult.get("id", "u_eclipse"))
	_legend_key = _resolve_legend_key(side, _ult_id)
	_col = Color(str(ult.get("col", "#7c5cff")))
	var els: Array = ult.get("els", [-1])
	_elem = int(els[0]) if not els.is_empty() else -1

	_caster_base_pos = _stage.slot_pos(side, _stage.active_index(side))
	_caster_lift = 0.0
	_caster_lift_tgt = 0.0

	var plan: Dictionary = _build_plan(_ult_id, maxi(1, hits), ult)
	_events = plan["events"]
	_ev_idx = 0
	_elapsed = 0.0
	_end_time = float(plan["end"])
	_active = true
	_reset_fx_curves()
	_set_trim_color(_col)
	_fire_due_events()
	return {"hit_times": plan["hit_times"], "end": _end_time}


func skip_cutscene() -> void:
	if not _active:
		_restore_slowmo()
		return
	_active = false
	_events.clear()
	_ev_idx = 0
	_kill_kb_tween()
	_restore_slowmo()
	if _cutin != null and is_instance_valid(_cutin):
		_cutin.stop()
	_reset_fx_curves()
	_layout_letterbox()
	_restore_world_and_fighters()
	var cam: BattleCamera3D = _stage.camera_3d()
	if cam != null:
		cam.play_overview(0.18)


func cleanup() -> void:
	_active = false
	_events.clear()
	_ev_idx = 0
	_kill_kb_tween()
	_restore_slowmo()
	if _cutin != null and is_instance_valid(_cutin):
		_cutin.stop()
	_reset_fx_curves()
	_layout_letterbox()


func step(delta: float) -> void:
	if _slowmo_active and Time.get_ticks_usec() >= _slowmo_end_usec:
		_restore_slowmo()
	if not _active:
		if _letterbox_cur > 0.001:
			_letterbox_cur = move_toward(_letterbox_cur, 0.0, minf(delta, 0.05) * 4.5)
			_layout_letterbox()
		return

	var dt_real: float = minf(delta / maxf(Engine.time_scale, 0.05), 0.05)
	_elapsed += delta
	_fire_due_events()
	_step_fx(dt_real)
	_step_caster_lift(dt_real)

	if _elapsed >= _end_time:
		_finish_cutscene()


func _build_plan(ult_id: String, hits: int, ult: Dictionary) -> Dictionary:
	var s: float = _spd
	var profile: Dictionary = _ult_profile(ult_id)
	var cutin_at: float = float(profile["cutin_at"]) / s
	var cutin_dur: float = float(profile["cutin_dur"]) / s
	var release_at: float = cutin_at + cutin_dur
	var first_hit: float = float(profile["first_hit"]) / s
	var hit_step: float = float(profile["hit_step"]) / s
	var finale_pad: float = float(profile["finale_pad"]) / s

	var hit_times: Array = []
	for i in hits:
		hit_times.append(first_hit + hit_step * float(i))
	var last_hit: float = float(hit_times[hit_times.size() - 1])
	var finale_at: float = last_hit + 0.55 / s
	var end_t: float = last_hit + finale_pad

	var evs: Array[Dictionary] = []
	evs.append({"t": 0.0, "op": "charge", "dur": cutin_at, "prof": profile})
	evs.append({"t": cutin_at, "op": "cutin", "dur": cutin_dur, "ult": ult, "prof": profile})
	evs.append({
		"t": release_at, "op": "release",
		"dur": maxf(0.35 / s, first_hit - release_at), "prof": profile,
	})
	for idx in hits:
		evs.append({
			"t": float(hit_times[idx]), "op": "hit",
			"idx": idx, "total": hits, "prof": profile,
		})
	evs.append({
		"t": finale_at, "op": "finale",
		"dur": maxf(0.45 / s, end_t - finale_at), "prof": profile,
	})
	evs.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["t"]) < float(b["t"])
	)
	return {"hit_times": hit_times, "end": end_t, "events": evs}


func _fire_due_events() -> void:
	while _ev_idx < _events.size() and float(_events[_ev_idx]["t"]) <= _elapsed + 0.0005:
		var ev: Dictionary = _events[_ev_idx]
		_ev_idx += 1
		_run_event(ev)


func _run_event(ev: Dictionary) -> void:
	if not _stage.is_inside_tree():
		return
	var op: String = str(ev["op"])
	var prof: Dictionary = ev.get("prof", {})
	match op:
		"charge":
			_ev_charge(float(ev["dur"]), prof)
		"cutin":
			_ev_cutin(float(ev["dur"]), ev["ult"] as Dictionary, prof)
		"release":
			_ev_release(float(ev["dur"]), prof)
		"hit":
			_ev_hit(int(ev["idx"]), int(ev["total"]), prof)
		"finale":
			_ev_finale(float(ev["dur"]), prof)


func _ev_charge(dur: float, prof: Dictionary) -> void:
	var caster: Tubby3D = _stage.active_fighter(_side)
	var target: Tubby3D = _stage.active_fighter(_target)
	var vfx: BattleVFX3D = _stage.vfx_3d()
	var cam: BattleCamera3D = _stage.camera_3d()

	_letterbox_tgt = 1.0
	_dim_tgt = float(prof["charge_dim"])
	_desat_tgt = float(prof["charge_desat"])
	_mood_tgt = 0.85
	_caster_lift_tgt = float(prof["lift"])

	_stage.set_post_param("tint_color", _col)
	_stage.set_post_param("tint_strength", 0.28)
	_stage.set_post_param("contrast_boost", 0.16)
	_start_slowmo(0.55, 0.24 / _spd)

	if caster != null:
		BattleChoreo3D.play_legend_clip(caster, "ult_charge", 0.10, _spd)
		BattleChoreo3D.set_legend_eye_glow(caster, 1.0)
		BattleChoreo3D.set_legend_wind(caster, float(prof["wind_charge"]), Vector3.BACK)
		caster.set_glow(0.88)
	if float(prof["charge_trauma"]) > 0.0:
		_stage.add_trauma(float(prof["charge_trauma"]))

	var sgn: float = 1.0 if _side == "pl" else -1.0
	var roll: float = float(prof["charge_roll"]) * sgn
	var charge_keys: Array = _charge_camera_keys(caster, dur, roll, prof)
	cam.play_shot(charge_keys, "ult")

	if vfx != null and caster != null:
		vfx.legend_aura(caster, _col, dur + 1.2 / _spd)
		vfx.ult_effect(_ult_id, "charge", caster, target, dur)


func _ev_cutin(dur: float, ult: Dictionary, prof: Dictionary) -> void:
	_restore_slowmo()
	_dim_tgt = float(prof["charge_dim"]) + 0.12
	_stage.add_trauma(0.18)
	if _cutin != null and is_instance_valid(_cutin):
		_cutin.play(ult, _legend_key, _side, dur)
	var caster: Tubby3D = _stage.active_fighter(_side)
	if caster != null:
		BattleChoreo3D.set_legend_wind(caster, float(prof["wind_charge"]) * 1.2, Vector3.BACK)


func _ev_release(dur: float, prof: Dictionary) -> void:
	var caster: Tubby3D = _stage.active_fighter(_side)
	var target: Tubby3D = _stage.active_fighter(_target)
	var vfx: BattleVFX3D = _stage.vfx_3d()
	var cam: BattleCamera3D = _stage.camera_3d()

	_mood_tgt = 0.96
	_dim_tgt = float(prof["release_dim"])
	_desat_tgt = float(prof["release_desat"])
	_flash_cur = 0.28
	_blur_cur = 0.30
	_stage.set_post_param("flash_color", _col.lerp(Color.WHITE, 0.70))

	if caster != null:
		BattleChoreo3D.play_legend_clip(caster, "ult_release", 0.08, _spd)
		BattleChoreo3D.set_legend_eye_glow(caster, 1.0)
		BattleChoreo3D.set_legend_wind(caster, float(prof["wind_release"]), Vector3.BACK)
		caster.set_glow(1.0)
	_stage.add_trauma(0.30)

	var sgn: float = 1.0 if _side == "pl" else -1.0
	var hero: Vector3 = _caster_base_pos
	var foe: Vector3 = _stage.slot_pos(_target, _stage.active_index(_target))
	var hero_h: float = 1.75
	if caster != null and caster.is_inside_tree():
		hero_h = float(BattleCamera3D.hero_frame_info(caster)["height"])
	var mid: Vector3 = hero.lerp(foe, 0.44)
	var wide_pos := Vector3(sgn * -0.55, maxf(float(prof["release_cam_y"]), hero_h * 1.12), 6.85)
	var push_pos := Vector3(sgn * 0.25, maxf(1.75, hero_h * 0.98), 5.55)
	var keys: Array = [
		{
			"pos": wide_pos, "look": mid + Vector3(0.0, hero_h * 0.56, 0.0),
			"fov": 43.0, "roll": -float(prof["charge_roll"]) * 0.45 * sgn,
			"ease": "expo_out", "dur": 0.24 / _spd,
		},
		{
			"pos": push_pos, "look": hero.lerp(foe, 0.62) + Vector3(0.0, hero_h * 0.48, 0.0),
			"fov": 38.0, "roll": 0.0,
			"ease": "cubic", "dur": maxf(0.25, dur - 0.24 / _spd),
		},
	]
	cam.play_shot(keys, "ult")

	if vfx != null and caster != null:
		vfx.ult_effect(_ult_id, "release", caster, target, dur)


func _ev_hit(idx: int, total: int, _prof: Dictionary) -> void:
	var is_final: bool = idx >= total - 1
	var caster: Tubby3D = _stage.active_fighter(_side)
	var target: Tubby3D = _stage.active_fighter(_target)
	var t_h: Node3D = _stage.active_holder(_target)
	var vfx: BattleVFX3D = _stage.vfx_3d()
	var cam: BattleCamera3D = _stage.camera_3d()

	var foe: Vector3 = _stage.slot_pos(_target, _stage.active_index(_target))
	var impact_pt: Vector3 = (
		target.anchor_position("body") if target != null else foe + Vector3(0.0, 0.55, 0.0)
	)
	var uv_pt: Vector2 = _stage.stage_uv_for(impact_pt)
	_stage.set_post_param("focal_point", uv_pt)

	if target != null:
		BattleChoreo3D.play_legend_clip(target, "hit", 0.05, _spd)
	if t_h != null:
		var flat: Vector3 = _caster_base_pos.direction_to(foe)
		flat.y = 0.0
		if flat.length_squared() < 0.001:
			flat = Vector3.RIGHT
		var kb: float = 0.34 if is_final else 0.18
		_kill_kb_tween()
		_kb_tw = _stage.create_tween()
		_kb_tw.tween_property(t_h, "position", foe + flat.normalized() * kb, 0.06 / _spd)
		_kb_tw.tween_property(t_h, "position", foe, 0.24 / _spd).set_trans(Tween.TRANS_BACK)

	# Crisp, saturated, readable impact: short white flash (<= 2-3 frames), NO desaturation,
	# brief edge radial blur (<= 0.12 s), subtle chromatic fringe, expanding shockwave ring.
	_desat_cur = 0.0
	_desat_tgt = 0.0
	_dim_tgt = 0.10
	_dim_cur = minf(_dim_cur, 0.14)
	_stage.set_post_param(
		"flash_color", Color.WHITE if is_final else _col.lerp(Color.WHITE, 0.55)
	)
	_flash_cur = 0.30 if is_final else 0.18
	_blur_cur = 0.50 if is_final else 0.32
	_chrom_cur = 0.48 if is_final else 0.30
	_shock_active = true
	_shock_t = 0.04
	_shock_strength = 0.88 if is_final else 0.55
	_stage.add_trauma(0.76 if is_final else (0.45 + float(idx) * 0.10))

	# Pull back and elevate impact camera well outside VFX volumes so target + effects read clearly
	var cam_shot: Dictionary = _impact_camera_key(foe, idx, is_final)
	cam.play_shot([cam_shot], "impact")
	if is_final:
		_start_slowmo(0.30, 0.38 / _spd)

	if vfx != null:
		vfx.impact(impact_pt, _elem, 2)
		vfx.ult_effect(_ult_id, "hit", caster, target, 0.65 / _spd)


func _charge_camera_keys(
	caster: Tubby3D, dur: float, roll: float, prof: Dictionary
) -> Array:
	var sgn: float = 1.0 if _side == "pl" else -1.0
	var fov_end: float = clampf(float(prof["charge_fov"]) + 8.0, 32.0, 38.0)
	if caster != null and caster.is_inside_tree():
		var f_a: Dictionary = BattleCamera3D.hero_front_shot(caster, {
			"fov": fov_end + 2.0, "lift": _caster_lift_tgt * 0.5,
			"letterbox": true, "full_body": false,
			"yaw_bias": 0.26, "pitch_drop": 0.16, "dist_scale": 1.04,
		})
		var f_b: Dictionary = BattleCamera3D.hero_front_shot(caster, {
			"fov": fov_end, "lift": _caster_lift_tgt,
			"letterbox": true, "full_body": false,
			"yaw_bias": 0.38, "pitch_drop": 0.10, "dist_scale": 0.98,
		})
		return [
			{
				"pos": f_a["pos"], "look": f_a["look"], "fov": float(f_a["fov"]),
				"roll": roll, "ease": "out", "unscaled": true, "dur": 0.38 / _spd,
			},
			{
				"pos": f_b["pos"], "look": f_b["look"], "fov": float(f_b["fov"]),
				"roll": roll * 0.60, "ease": "cubic", "unscaled": true,
				"dur": maxf(0.3, dur - 0.38 / _spd),
			},
		]
	var hero: Vector3 = _caster_base_pos
	var low_y: float = float(prof["charge_cam_y"]) + 0.35
	var look_y: float = 1.18 + _caster_lift_tgt * 0.85
	return [
		{
			"pos": hero + Vector3(sgn * 2.15, low_y, 2.85),
			"look": hero + Vector3(0.0, look_y, 0.0),
			"fov": 36.0, "roll": roll, "ease": "out", "unscaled": true, "dur": 0.38 / _spd,
		},
		{
			"pos": hero + Vector3(sgn * 2.35, low_y + 0.16, 2.65),
			"look": hero + Vector3(0.0, look_y + 0.08, 0.0),
			"fov": fov_end, "roll": roll * 0.60, "ease": "cubic", "unscaled": true,
			"dur": maxf(0.3, dur - 0.38 / _spd),
		},
	]


func _impact_camera_key(foe: Vector3, idx: int, is_final: bool) -> Dictionary:
	var alt: float = 1.0 if (idx % 2 == 0) else -1.0
	var sgn: float = 1.0 if _target == "en" else -1.0
	var off := Vector3(-sgn * 1.35 * alt, 1.75, 4.25)
	var look := foe + Vector3(0.0, 0.65, 0.0)
	var fov_v: float = 36.0 if is_final else 38.0
	var roll_v: float = 0.035 if is_final else 0.045 * alt
	match _ult_id:
		"u_eclipse":
			off = Vector3(-sgn * 1.45, 1.78, 4.20)
			look = foe + Vector3(0.0, 0.72, 0.0)
			fov_v = 36.0
		"u_carnival":
			off = Vector3(-sgn * (1.40 if is_final else 1.65 * alt), 1.85, 4.30)
			look = foe + Vector3(0.0, 0.70, 0.0)
			fov_v = 37.0
		"u_supernova":
			off = Vector3(-sgn * 1.35, 1.95, 4.70)
			look = foe + Vector3(0.0, 0.72, 0.0)
			fov_v = 38.5
		"u_army":
			off = Vector3(-sgn * (1.85 if is_final else 1.70 * alt), 2.60, 5.20)
			look = foe + Vector3(-sgn * 0.40, 0.58, 0.0)
			fov_v = 40.5
		"u_chrono":
			off = Vector3(-sgn * 1.45, 1.85, 4.45)
			look = foe + Vector3(0.0, 0.72, 0.0)
			fov_v = 37.5
	return {
		"pos": foe + off,
		"look": look,
		"fov": fov_v,
		"roll": roll_v,
		"ease": "expo_out",
		"unscaled": true,
		"dur": 0.12 / _spd,
	}


func _ev_finale(dur: float, _prof: Dictionary) -> void:
	_restore_slowmo()
	var caster: Tubby3D = _stage.active_fighter(_side)
	var target: Tubby3D = _stage.active_fighter(_target)
	var vfx: BattleVFX3D = _stage.vfx_3d()

	_caster_lift_tgt = 0.0
	_dim_tgt = 0.0
	_desat_tgt = 0.0
	_mood_tgt = 0.0
	_letterbox_tgt = 0.0

	if caster != null:
		BattleChoreo3D.set_legend_eye_glow(caster, 0.25)
		BattleChoreo3D.set_legend_wind(caster, 0.25, Vector3.BACK)
		caster.set_glow(0.35)

	var cam: BattleCamera3D = _stage.camera_3d()
	if caster != null and caster.is_inside_tree():
		var pose_a: Dictionary = BattleCamera3D.hero_front_shot(caster, {
			"fov": 36.0, "letterbox": false, "full_body": true,
			"yaw_bias": 0.32, "pitch_drop": 0.14, "dist_scale": 1.04,
		})
		var pose_b: Dictionary = BattleCamera3D.hero_front_shot(caster, {
			"fov": 37.5, "letterbox": false, "full_body": true,
			"yaw_bias": 0.42, "pitch_drop": 0.08, "dist_scale": 1.12,
		})
		cam.play_shot(
			[
				{
					"pos": pose_a["pos"], "look": pose_a["look"],
					"fov": float(pose_a["fov"]), "roll": 0.0,
					"ease": "out", "dur": dur * 0.26,
				},
				{
					"pos": pose_b["pos"], "look": pose_b["look"],
					"fov": float(pose_b["fov"]), "roll": 0.0,
					"ease": "linear", "dur": dur * 0.38,
				},
				{
					"pos": BattleCamera3D.OVERVIEW_POS, "look": BattleCamera3D.OVERVIEW_LOOK,
					"fov": BattleCamera3D.OVERVIEW_FOV, "roll": 0.0,
					"ease": "cubic", "dur": dur * 0.36,
				},
			],
			"ult", "overview"
		)
	else:
		cam.play_shot(
			[
				{
					"pos": BattleCamera3D.OVERVIEW_POS + Vector3(0.0, 0.22, 0.45),
					"look": BattleCamera3D.OVERVIEW_LOOK,
					"fov": 40.0, "roll": 0.0, "ease": "out", "dur": dur * 0.45,
				},
				{
					"pos": BattleCamera3D.OVERVIEW_POS, "look": BattleCamera3D.OVERVIEW_LOOK,
					"fov": BattleCamera3D.OVERVIEW_FOV, "roll": 0.0,
					"ease": "cubic", "dur": dur * 0.55,
				},
			],
			"ult", "overview"
		)

	if vfx != null and caster != null:
		vfx.ult_effect(_ult_id, "finale", caster, target, dur)


func _finish_cutscene() -> void:
	_active = false
	_events.clear()
	_ev_idx = 0
	_kill_kb_tween()
	_restore_slowmo()
	if _cutin != null and is_instance_valid(_cutin):
		_cutin.stop()
	_reset_fx_curves()
	_layout_letterbox()
	_restore_world_and_fighters()
	var cam: BattleCamera3D = _stage.camera_3d()
	if cam != null and cam.shot_name() != "overview":
		cam.play_overview(0.25)


func _restore_world_and_fighters() -> void:
	_stage.reset_post_fx()
	var world: BattleWorld3D = _stage.world_3d()
	if world != null:
		world.set_cutscene_mood(0.0, _col)
	for side: String in ["pl", "en"]:
		var h: Node3D = _stage.active_holder(side)
		if h != null:
			h.position = _stage.slot_pos(side, _stage.active_index(side))
			h.scale = Vector3.ONE * _stage.slot_scale(side, _stage.active_index(side))
		var f: Tubby3D = _stage.active_fighter(side)
		if f != null:
			BattleChoreo3D.set_legend_eye_glow(f, 0.0)
			BattleChoreo3D.set_legend_wind(f, 0.0)
			f.set_glow(0.0)
	_stage.update_gaze()


func _step_fx(dt_real: float) -> void:
	_letterbox_cur = move_toward(_letterbox_cur, _letterbox_tgt, dt_real * 4.2)
	_dim_cur = move_toward(_dim_cur, _dim_tgt, dt_real * 2.8)
	_desat_cur = move_toward(_desat_cur, _desat_tgt, dt_real * 2.6)
	_mood_cur = move_toward(_mood_cur, _mood_tgt, dt_real * 2.4)
	_flash_cur = move_toward(_flash_cur, 0.0, dt_real * 8.5)
	_blur_cur = move_toward(_blur_cur, 0.0, dt_real * 4.8)
	_chrom_cur = move_toward(_chrom_cur, 0.0, dt_real * 3.8)

	if _shock_active:
		_shock_t += dt_real * 2.35
		if _shock_t >= 1.0:
			_shock_active = false
			_shock_t = 0.0
			_shock_strength = 0.0

	_layout_letterbox()
	_stage.set_post_param("dim_amount", _dim_cur)
	_stage.set_post_param("desaturate", _desat_cur)
	_stage.set_post_param("tint_strength", _mood_cur * 0.26)
	_stage.set_post_param("contrast_boost", _mood_cur * 0.16)
	_stage.set_post_param("flash_amount", _flash_cur)
	_stage.set_post_param("radial_blur", _blur_cur)
	_stage.set_post_param("chromatic", _chrom_cur)
	_stage.set_post_param("shockwave_progress", _shock_t)
	_stage.set_post_param("shockwave_strength", _shock_strength)
	var world: BattleWorld3D = _stage.world_3d()
	if world != null:
		world.set_cutscene_mood(_mood_cur, _col)


func _step_caster_lift(dt_real: float) -> void:
	_caster_lift = lerpf(_caster_lift, _caster_lift_tgt, minf(1.0, dt_real * 5.0))
	var h: Node3D = _stage.active_holder(_side)
	if h != null:
		h.position = _caster_base_pos + Vector3(0.0, _caster_lift, 0.0)


func _start_slowmo(scale: float, real_dur: float) -> void:
	if real_dur <= 0.0 or not _stage.is_inside_tree():
		return
	if not _slowmo_active:
		_slowmo_saved = Engine.time_scale
		_slowmo_active = true
	Engine.time_scale = clampf(scale, 0.1, 1.0)
	var end_u: int = Time.get_ticks_usec() + int(real_dur * 1000000.0)
	if end_u > _slowmo_end_usec:
		_slowmo_end_usec = end_u
	_stage.get_tree().create_timer(real_dur, true, false, true).timeout.connect(func() -> void:
		if _slowmo_active and Time.get_ticks_usec() >= _slowmo_end_usec:
			_restore_slowmo()
	)


func _restore_slowmo() -> void:
	if not _slowmo_active:
		return
	_slowmo_active = false
	_slowmo_end_usec = 0
	Engine.time_scale = _slowmo_saved


func _kill_kb_tween() -> void:
	if _kb_tw != null and _kb_tw.is_valid():
		_kb_tw.kill()
	_kb_tw = null


func _reset_fx_curves() -> void:
	_letterbox_cur = 0.0
	_letterbox_tgt = 0.0
	_dim_cur = 0.0
	_dim_tgt = 0.0
	_desat_cur = 0.0
	_desat_tgt = 0.0
	_mood_cur = 0.0
	_mood_tgt = 0.0
	_flash_cur = 0.0
	_blur_cur = 0.0
	_chrom_cur = 0.0
	_shock_t = 0.0
	_shock_active = false
	_shock_strength = 0.0
	_caster_lift = 0.0
	_caster_lift_tgt = 0.0


func _layout_letterbox() -> void:
	if _bar_top == null or not is_instance_valid(_bar_top):
		return
	var sz: Vector2 = _stage.size
	var h: float = sz.y * LETTERBOX_FRAC * _letterbox_cur
	var show_bars: bool = h > 0.5
	_bar_top.visible = show_bars
	_bar_bot.visible = show_bars
	if not show_bars:
		return
	_bar_top.position = Vector2.ZERO
	_bar_top.size = Vector2(sz.x, h)
	_bar_bot.position = Vector2(0.0, sz.y - h)
	_bar_bot.size = Vector2(sz.x, h)
	_trim_top.position = Vector2(0.0, maxf(0.0, h - 2.0))
	_trim_top.size = Vector2(sz.x, 2.0)
	_trim_bot.position = Vector2.ZERO
	_trim_bot.size = Vector2(sz.x, 2.0)


func _set_trim_color(col: Color) -> void:
	var c: Color = col.lerp(Color.WHITE, 0.38)
	c.a = 0.90
	if _trim_top != null:
		_trim_top.color = c
	if _trim_bot != null:
		_trim_bot.color = c


func _resolve_legend_key(side: String, ult_id: String) -> String:
	var by_id: String = str(ULT_KEY_BY_ID.get(ult_id, ""))
	if by_id != "":
		return by_id
	var key: String = _stage.legend_key(side)
	return key if key != "" else "8_9_4"


static func _make_bar(bname: String) -> ColorRect:
	var r := ColorRect.new()
	r.name = bname
	r.color = Color(0.03, 0.02, 0.07, 0.96)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.visible = false
	return r


static func _make_trim(tname: String) -> ColorRect:
	var r := ColorRect.new()
	r.name = tname
	r.color = Color(0.85, 0.78, 1.0, 0.90)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


static func _ult_profile(ult_id: String) -> Dictionary:
	match ult_id:
		"u_eclipse":
			return {
				"cutin_at": 1.50, "cutin_dur": 1.10, "first_hit": 3.90, "hit_step": 0.45,
				"finale_pad": 1.85, "lift": 0.18, "charge_dim": 0.40, "charge_desat": 0.52,
				"release_dim": 0.34, "release_desat": 0.38, "charge_fov": 27.0,
				"charge_roll": -0.06, "charge_cam_y": 0.62, "release_cam_y": 2.35,
				"wind_charge": 1.4, "wind_release": 2.3, "charge_trauma": 0.14,
			}
		"u_carnival":
			return {
				"cutin_at": 1.40, "cutin_dur": 1.00, "first_hit": 3.35, "hit_step": 0.56,
				"finale_pad": 1.70, "lift": 0.06, "charge_dim": 0.34, "charge_desat": 0.25,
				"release_dim": 0.28, "release_desat": 0.18, "charge_fov": 27.5,
				"charge_roll": 0.07, "charge_cam_y": 0.56, "release_cam_y": 2.15,
				"wind_charge": 1.6, "wind_release": 2.5, "charge_trauma": 0.22,
			}
		"u_supernova":
			return {
				"cutin_at": 1.55, "cutin_dur": 1.10, "first_hit": 3.95, "hit_step": 0.45,
				"finale_pad": 1.90, "lift": 0.20, "charge_dim": 0.24, "charge_desat": 0.18,
				"release_dim": 0.18, "release_desat": 0.10, "charge_fov": 27.0,
				"charge_roll": -0.045, "charge_cam_y": 0.58, "release_cam_y": 2.05,
				"wind_charge": 1.5, "wind_release": 2.4, "charge_trauma": 0.12,
			}
		"u_army":
			return {
				"cutin_at": 1.35, "cutin_dur": 1.00, "first_hit": 3.25, "hit_step": 0.45,
				"finale_pad": 1.70, "lift": 0.0, "charge_dim": 0.36, "charge_desat": 0.34,
				"release_dim": 0.30, "release_desat": 0.24, "charge_fov": 28.0,
				"charge_roll": -0.06, "charge_cam_y": 0.48, "release_cam_y": 1.95,
				"wind_charge": 1.7, "wind_release": 2.6, "charge_trauma": 0.30,
			}
		"u_chrono":
			return {
				"cutin_at": 1.60, "cutin_dur": 1.15, "first_hit": 4.10, "hit_step": 0.45,
				"finale_pad": 1.90, "lift": 0.16, "charge_dim": 0.32, "charge_desat": 0.78,
				"release_dim": 0.28, "release_desat": 0.82, "charge_fov": 26.5,
				"charge_roll": -0.035, "charge_cam_y": 0.68, "release_cam_y": 2.30,
				"wind_charge": 1.3, "wind_release": 2.1, "charge_trauma": 0.08,
			}
	return {
		"cutin_at": 1.45, "cutin_dur": 1.05, "first_hit": 3.70, "hit_step": 0.45,
		"finale_pad": 1.75, "lift": 0.20, "charge_dim": 0.34, "charge_desat": 0.40,
		"release_dim": 0.28, "release_desat": 0.25, "charge_fov": 27.0,
		"charge_roll": -0.06, "charge_cam_y": 0.60, "release_cam_y": 2.0,
		"wind_charge": 1.4, "wind_release": 2.2, "charge_trauma": 0.16,
	}
