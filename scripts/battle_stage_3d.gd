# gdlint: disable=max-public-methods,max-file-lines
class_name BattleStage3D
extends SubViewportContainer
## 3D battle stage (2.5D like Honkai: Star Rail) shown inside BattleArena.stage.
## Pure presentation: the arena reports what happened, the stage plays it and returns durations.
## The arena never awaits the stage, so the stage may be freed at any moment.

const TUBBY_3D_SCENE: PackedScene = preload("res://scenes/tubby_3d.tscn")
const SH_VIGNETTE_PATH: String = "res://shaders/stage_vignette.gdshader"

const SLOTS: Dictionary = {
	"pl": [Vector3(-1.55, 0.0, 0.65), Vector3(-2.85, 0.0, 0.05), Vector3(-2.75, 0.0, 1.45)],
	"en": [Vector3(1.55, 0.0, -0.65), Vector3(2.85, 0.0, -1.35), Vector3(2.95, 0.0, 0.0)],
}
const PLATFORM_TOP: float = 0.12
const RESERVE_SCALE: float = 0.82
const CAM_POS: Vector3 = BattleCamera3D.OVERVIEW_POS
const CAM_LOOK: Vector3 = BattleCamera3D.OVERVIEW_LOOK
const CAM_FOV: float = BattleCamera3D.OVERVIEW_FOV

const FAST_SKILLS: Array[String] = ["dash", "wind_hit"]
const STATUS_TINTS: Dictionary = {
	"burn": [Color("#ff7a3c"), 0.35],
	"freeze": [Color("#7fd8ff"), 0.42],
	"stun": [Color("#ffe45e"), 0.22],
	"curse": [Color("#9b5cff"), 0.38],
}

static var _sh_vignette: Shader = null

var speed: float = 1.0

var _viewport: SubViewport = null
var _world: BattleWorld3D = null
var _camera: BattleCamera3D = null
var _vfx: BattleVFX3D = null
var _shadow_root: Node3D = null
var _vignette: ColorRect = null
var _vignette_mat: ShaderMaterial = null

var _units: Dictionary = {"pl": [], "en": []}
var _holders: Dictionary = {"pl": [], "en": []}
var _fighters: Dictionary = {"pl": [], "en": []}
var _shadows: Dictionary = {"pl": [], "en": []}
var _active: Dictionary = {"pl": 0, "en": 0}
var _status: Dictionary = {"pl": "", "en": ""}
var _status_loops: Dictionary = {"pl": null, "en": null}

var _intro_remaining: float = 0.0
var _last_recover: float = 0.42
var _action_tweens: Array[Tween] = []
var _vig_flash_tw: Tween = null

var _hitstop_active: bool = false
var _hitstop_saved_scale: float = 1.0
var _hitstop_end_usec: int = 0


func _init() -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	_ensure_viewport()
	if not tree_exiting.is_connected(_on_tree_exiting):
		tree_exiting.connect(_on_tree_exiting)


func _enter_tree() -> void:
	if _world != null and is_instance_valid(_world):
		_world.restore_prim_meshes()


func _exit_tree() -> void:
	_end_hitstop()
	_kill_action_tweens()


func _on_tree_exiting() -> void:
	if _world != null and is_instance_valid(_world):
		_world.clear_prim_meshes()


func setup_battle(pl_units: Array, en_units: Array, pi: int = 0, ei: int = 0) -> void:
	_ensure_viewport()
	_end_hitstop()
	_kill_action_tweens()
	_stop_status_loop("pl")
	_stop_status_loop("en")

	for side: String in ["pl", "en"]:
		for arr: Array in [_holders[side], _shadows[side]]:
			for node_v in arr:
				if is_instance_valid(node_v):
					var n: Node = node_v as Node
					if n.get_parent() != null:
						n.get_parent().remove_child(n)
					n.queue_free()
		_units[side] = []
		_holders[side] = []
		_fighters[side] = []
		_shadows[side] = []
		_status[side] = ""

	_active["pl"] = pi
	_active["en"] = ei
	_units["pl"] = pl_units.duplicate()
	_units["en"] = en_units.duplicate()

	_spawn_side("pl", pl_units)
	_spawn_side("en", en_units)
	_world.set_elements(_active_element("pl"), _active_element("en"), true)
	_world.snap_night_mode()
	_update_gaze()
	_sync_blob_shadows()
	_intro_remaining = _camera.play_intro(maxf(speed, 0.1))


func intro_time() -> float:
	return maxf(0.0, _intro_remaining)


func set_active(side: String, idx: int) -> float:
	_intro_remaining = 0.0
	_stop_status_loop(side)
	_active[side] = idx
	_status[side] = ""

	var spd: float = _spd()
	var dur: float = 0.45 / spd
	var holders: Array = _holders[side]
	var fighters: Array = _fighters[side]
	for i in holders.size():
		if not is_instance_valid(holders[i]):
			continue
		var h: Node3D = holders[i] as Node3D
		if i < idx:
			h.visible = false
			continue
		h.visible = true
		if i < fighters.size() and is_instance_valid(fighters[i]):
			(fighters[i] as Tubby3D).reset_dissolve()
		var tgt_p: Vector3 = _slot_pos(side, i)
		var tgt_s: Vector3 = Vector3.ONE * _slot_scale(side, i)
		if i == idx:
			_leap_holder(h, tgt_p, tgt_s, 0.85, dur)
		else:
			var tw: Tween = _track_tween()
			tw.set_parallel(true)
			tw.tween_property(h, "position", tgt_p, dur).set_trans(Tween.TRANS_CUBIC)
			tw.tween_property(h, "scale", tgt_s, dur).set_trans(Tween.TRANS_CUBIC)

	_face_all()
	if _world != null:
		_world.set_elements(_active_element("pl"), _active_element("en"), false)
	_camera.play_swap_shot(side, spd)
	var cam_tw: Tween = _track_tween()
	cam_tw.tween_interval(0.55 / spd)
	cam_tw.tween_callback(_return_to_overview.bind(0.35 / spd))
	return 0.52 / spd


func play_attack(
	actor: String, skill: Dictionary, outcome: String, crit: bool = false, big: bool = false
) -> float:
	_intro_remaining = 0.0
	_cancel_attack_motion()
	var spd: float = _spd()
	var target: String = _other(actor)
	var kind: String = str(skill.get("k", "p"))
	var skill_id: String = str(skill.get("id", ""))
	var elem: int = int(skill.get("e", -1))
	_camera.play_attack_shot(actor, spd)
	_update_gaze(target)
	if kind == "p":
		return _play_physical_attack(actor, target, skill_id, elem, outcome, crit, big, spd)
	return _play_magic_attack(actor, target, skill_id, elem, outcome, crit, big, spd)


## Ultimate of side's active legend. Returns {"hit_times": [seconds from now...], "end": seconds}.
## Orchestrator skeleton: a strong attack per hit; owner C builds the real cutscene.
func play_ult(side: String, ult: Dictionary, hits: int) -> Dictionary:
	var els: Array = ult.get("els", [-1])
	var skill: Dictionary = {
		"id": str(ult.get("id", "")), "e": int(els[0]), "k": str(ult.get("k", "m")),
	}
	var first: float = play_attack(side, skill, "hit", true, true)
	var times: Array = []
	for i in maxi(1, hits):
		times.append(first + 0.25 * float(i) / speed)
	return {"hit_times": times, "end": float(times[times.size() - 1]) + impact_recover_time()}


func skip_cutscene() -> void:
	_kill_action_tweens()


func cutscene_active() -> bool:
	return false


func impact_recover_time() -> float:
	return _last_recover


func play_heal(side: String, from_skill: bool) -> float:
	_intro_remaining = 0.0
	var spd: float = _spd()
	var f: Tubby3D = active_fighter(side)
	var h: Node3D = _active_holder(side)
	if f != null:
		if from_skill and h != null:
			_hop_holder(h, f, _slot_pos(side, int(_active[side])), 0.18, 0.36 / spd)
		_vfx.heal(f.anchor_position("body"))
		_pulse_glow(f, 0.78, 0.45 / spd)
	return (0.55 if from_skill else 0.28) / spd


func play_drain(to_side: String) -> float:
	_intro_remaining = 0.0
	var spd: float = _spd()
	var src: Tubby3D = active_fighter(_other(to_side))
	var dst: Tubby3D = active_fighter(to_side)
	var travel: float = 0.35 / spd
	if src != null and dst != null:
		_vfx.drain(src.anchor_position("body"), dst.anchor_position("body"), travel)
		var tw: Tween = _track_tween()
		tw.tween_interval(travel * 0.65)
		tw.tween_callback(_pulse_glow.bind(dst, 0.65, 0.32 / spd))
	return 0.35 / spd


func play_thorns(side: String) -> float:
	_intro_remaining = 0.0
	var spd: float = _spd()
	var f: Tubby3D = active_fighter(side)
	if f != null:
		f.play_hit()
		_vfx.impact(f.anchor_position("body"), 6, 0)
		_recoil_holder(side, 0.10, 0.22 / spd)
		add_trauma(0.18)
	return 0.28 / spd


func play_skip(side: String, reason: String) -> float:
	_intro_remaining = 0.0
	var spd: float = _spd()
	var f: Tubby3D = active_fighter(side)
	var h: Node3D = _active_holder(side)
	if f != null:
		f.set_expression("hurt", 0.45 / spd)
		_vfx.status_burst(f.anchor_position("head" if reason == "stun" else "body"), reason)
	if h != null:
		var base_pos: Vector3 = _slot_pos(side, int(_active[side]))
		var amp: float = 0.05 if reason == "freeze" else 0.08
		var tw: Tween = _track_tween()
		tw.tween_property(h, "position", base_pos + Vector3(amp, 0.0, 0.0), 0.06 / spd)
		tw.tween_property(h, "position", base_pos - Vector3(amp, 0.0, 0.0), 0.08 / spd)
		tw.tween_property(h, "position", base_pos + Vector3(amp * 0.5, 0.0, 0.0), 0.08 / spd)
		tw.tween_property(h, "position", base_pos, 0.10 / spd)
	return 0.45 / spd


func play_dot(side: String, status_id: String) -> float:
	_intro_remaining = 0.0
	var spd: float = _spd()
	var f: Tubby3D = active_fighter(side)
	if f != null:
		f.play_hit()
		_vfx.status_burst(f.anchor_position("body"), status_id)
		_recoil_holder(side, 0.08, 0.22 / spd)
		add_trauma(0.15)
	return 0.30 / spd


func play_regen(side: String) -> float:
	_intro_remaining = 0.0
	var spd: float = _spd()
	var f: Tubby3D = active_fighter(side)
	if f != null:
		_vfx.heal(f.anchor_position("body"))
		_pulse_glow(f, 0.50, 0.30 / spd)
	return 0.25 / spd


func play_revive(side: String) -> float:
	_intro_remaining = 0.0
	var spd: float = _spd()
	var f: Tubby3D = active_fighter(side)
	var h: Node3D = _active_holder(side)
	if h != null:
		h.visible = true
	if f != null:
		f.reset_dissolve()
		if h != null:
			_hop_holder(h, f, _slot_pos(side, int(_active[side])), 0.22, 0.40 / spd)
		_vfx.revive(f.anchor_position("body"))
		_pulse_glow(f, 0.95, 0.55 / spd)
		add_trauma(0.22)
	return 0.45 / spd


func play_break(side: String) -> float:
	_intro_remaining = 0.0
	var spd: float = _spd()
	var f: Tubby3D = active_fighter(side)
	var h: Node3D = _active_holder(side)
	if f != null:
		_vfx.debuff(f.anchor_position("head"))
		f.set_expression("hurt", 0.35 / spd)
	if h != null:
		var base_sc: Vector3 = Vector3.ONE * _slot_scale(side, int(_active[side]))
		var tw: Tween = _track_tween()
		tw.tween_property(h, "scale", base_sc * Vector3(1.10, 0.86, 1.10), 0.10 / spd)
		tw.tween_property(h, "scale", base_sc, 0.16 / spd).set_trans(Tween.TRANS_BACK)
	return 0.30 / spd


func play_status_applied(side: String, status_id: String) -> float:
	_intro_remaining = 0.0
	var spd: float = _spd()
	var f: Tubby3D = active_fighter(side)
	if f != null:
		_vfx.status_burst(f.anchor_position("body"), status_id)
		f.set_expression("hurt", 0.35 / spd)
	return 0.28 / spd


func set_status_visual(side: String, status_id: String) -> void:
	if str(_status[side]) == status_id:
		return
	_stop_status_loop(side)
	_status[side] = status_id
	var f: Tubby3D = active_fighter(side)
	if f == null:
		return
	if STATUS_TINTS.has(status_id):
		var spec: Array = STATUS_TINTS[status_id]
		f.set_status_tint(spec[0] as Color, float(spec[1]))
		if _vfx != null:
			_status_loops[side] = _vfx.status_loop(f, status_id)
	else:
		f.set_status_tint(Color.WHITE, 0.0)
	f.set_idle_paused(status_id == "freeze")


func play_mega(side: String, _mega_id: String, col: Color) -> float:
	_intro_remaining = 0.0
	var spd: float = _spd()
	var f: Tubby3D = active_fighter(side)
	if f != null:
		f.play_cast(0.32 / spd)
		_vfx.mega_aura(f.anchor_position("body"), col)
		_pulse_glow(f, 0.90, 0.45 / spd)
		add_trauma(0.26)
		_flash_vignette(col, 0.24, 0.38 / spd)
	return 0.50 / spd


func play_ko(side: String) -> float:
	_intro_remaining = 0.0
	_stop_status_loop(side)
	_status[side] = ""
	var spd: float = _spd()
	var f: Tubby3D = active_fighter(side)
	var h: Node3D = _active_holder(side)
	_camera.play_ko_shot(_slot_pos(side, int(_active[side])), spd)
	if f == null:
		return 0.25 / spd
	f.set_status_tint(Color.WHITE, 0.0)
	f.set_idle_paused(false)
	f.play_ko()
	add_trauma(0.24)
	var tw: Tween = create_tween()
	tw.tween_interval(0.35 / spd)
	tw.tween_callback(_begin_ko_dissolve.bind(f, h, spd))
	return 0.92 / spd


func play_victory(side: String) -> float:
	_intro_remaining = 0.0
	_end_hitstop()
	_kill_action_tweens()
	var spd: float = _spd()
	var center: Vector3 = _slot_pos(side, int(_active[side]))
	_camera.play_victory_orbit(center, spd)
	var holders: Array = _holders[side]
	var fighters: Array = _fighters[side]
	var delay: float = 0.0
	for i in range(int(_active[side]), mini(holders.size(), fighters.size())):
		if not is_instance_valid(holders[i]) or not is_instance_valid(fighters[i]):
			continue
		var h: Node3D = holders[i] as Node3D
		var f: Tubby3D = fighters[i] as Tubby3D
		if not f.is_visible_in_tree():
			continue
		_schedule_victory_hops(h, f, _slot_pos(side, i), delay, spd)
		delay += 0.14 / spd
	if _vfx != null:
		_vfx.confetti(center + Vector3(0.0, 1.35, 0.0))
		var tw: Tween = _track_tween()
		tw.tween_interval(0.60 / spd)
		tw.tween_callback(func() -> void:
			if _vfx != null and is_inside_tree():
				_vfx.confetti(center + Vector3(0.0, 1.45, 0.0))
		)
	return 1.6 / spd


func screen_point(side: String, anchor: String = "head") -> Vector2:
	var world_pt: Vector3 = _slot_pos(side, int(_active[side])) + Vector3(0.0, 0.8, 0.0)
	var f: Tubby3D = active_fighter(side)
	if f != null and f.is_inside_tree():
		world_pt = f.anchor_position(anchor)
	if _camera == null or _viewport == null or not _camera.is_inside_tree():
		return global_position + size * 0.5
	var vp_sz: Vector2 = Vector2(_viewport.size)
	if vp_sz.x <= 0.0 or vp_sz.y <= 0.0 or size.x <= 0.0 or size.y <= 0.0:
		return global_position + size * 0.5
	return global_position + _camera.unproject_position(world_pt) * (size / vp_sz)


func add_trauma(amount: float) -> void:
	if _camera != null:
		_camera.add_trauma(amount)


func active_fighter(side: String) -> Tubby3D:
	var list: Array = _fighters.get(side, [])
	var idx: int = int(_active.get(side, 0))
	if idx < 0 or idx >= list.size() or not is_instance_valid(list[idx]):
		return null
	return list[idx] as Tubby3D


func fighter_count(side: String) -> int:
	var n: int = 0
	var list: Array = _fighters.get(side, [])
	var act: int = int(_active.get(side, 0))
	for i in list.size():
		if i >= act and is_instance_valid(list[i]):
			n += 1
	return n


func camera_shot() -> String:
	return _camera.shot_name() if _camera != null else "overview"


func camera_3d() -> BattleCamera3D:
	return _camera


func _process(delta: float) -> void:
	if _hitstop_active and Time.get_ticks_usec() >= _hitstop_end_usec:
		_end_hitstop()
	if _intro_remaining > 0.0:
		_intro_remaining = maxf(0.0, _intro_remaining - minf(delta, 0.05))
	_sync_blob_shadows()
	if _vignette_mat != null and _world != null:
		var n: float = _world.current_night_mix()
		_vignette_mat.set_shader_parameter(
			"vignette_color", Color(0.10, 0.14, 0.26).lerp(Color(0.06, 0.03, 0.16), n)
		)
		_vignette_mat.set_shader_parameter("intensity", lerpf(0.16, 0.30, n))


func _ensure_viewport() -> void:
	if _viewport != null:
		return
	_viewport = SubViewport.new()
	_viewport.own_world_3d = true
	_viewport.msaa_3d = Viewport.MSAA_2X
	_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	_viewport.handle_input_locally = false
	add_child(_viewport)
	_world = BattleWorld3D.new()
	_viewport.add_child(_world)
	_world.build()
	_shadow_root = Node3D.new()
	_shadow_root.name = "BlobShadows"
	_world.add_child(_shadow_root)
	_camera = BattleCamera3D.new()
	_world.add_child(_camera)
	_vfx = BattleVFX3D.new()
	_world.add_child(_vfx)
	if _sh_vignette == null:
		_sh_vignette = load(SH_VIGNETTE_PATH) as Shader
	_vignette = ColorRect.new()
	_vignette.name = "StageVignette"
	_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vignette_mat = ShaderMaterial.new()
	_vignette_mat.shader = _sh_vignette
	_vignette_mat.set_shader_parameter("intensity", 0.22)
	_vignette_mat.set_shader_parameter("softness", 0.60)
	_vignette.material = _vignette_mat
	add_child(_vignette)


func _spawn_side(side: String, units: Array) -> void:
	for i in units.size():
		var holder := Node3D.new()
		holder.name = "Fighter_%s_%d" % [side, i]
		_world.add_child(holder)
		var t: Tubby3D = TUBBY_3D_SCENE.instantiate() as Tubby3D
		holder.add_child(t)
		t.setup(units[i], 1.0, _turn_sign(side, i))
		holder.position = _slot_pos(side, i)
		holder.scale = Vector3.ONE * _slot_scale(side, i)
		holder.visible = i >= int(_active[side])

		var sh: MeshInstance3D = _world.create_blob_shadow(
			_shadow_root, 0.44 if i == int(_active[side]) else 0.36
		)
		sh.visible = holder.visible
		sh.position = Vector3(holder.position.x, PLATFORM_TOP + 0.008, holder.position.z)
		_holders[side].append(holder)
		_fighters[side].append(t)
		_shadows[side].append(sh)
	_face_all()


func _play_physical_attack(
	actor: String, target: String, skill_id: String, elem: int,
	outcome: String, crit: bool, big: bool, spd: float
) -> float:
	var fast: bool = skill_id in FAST_SKILLS
	var windup: float = (0.11 if fast else 0.14) / spd
	var dash: float = (0.13 if fast else 0.16) / spd
	var hold: float = 0.08 / spd
	var ret: float = 0.28 / spd
	var impact_t: float = windup + dash
	_last_recover = hold + ret + 0.08 / spd

	var h: Node3D = _active_holder(actor)
	var a: Tubby3D = active_fighter(actor)
	var home: Vector3 = _slot_pos(actor, int(_active[actor]))
	var tgt_pos: Vector3 = _slot_pos(target, int(_active[target]))
	var flat_dir: Vector3 = _flat_dir(home, tgt_pos)
	var side_dir: Vector3 = Vector3(-flat_dir.z, 0.0, flat_dir.x)
	var strike_pos: Vector3 = tgt_pos - flat_dir * 0.75
	if outcome == "miss":
		strike_pos += side_dir * 0.48

	if h != null:
		var base_sc: Vector3 = Vector3.ONE * _slot_scale(actor, int(_active[actor]))
		var back_pos: Vector3 = home - flat_dir * 0.22
		var tw: Tween = _track_tween()
		tw.set_parallel(true)
		tw.tween_property(h, "position", back_pos, windup).set_trans(Tween.TRANS_QUAD)
		tw.tween_property(h, "scale", base_sc * Vector3(1.10, 0.90, 1.10), windup)
		tw.chain().tween_callback(
			_on_dash_start.bind(a, h, skill_id, elem, home, strike_pos, dash)
		)
		tw.set_parallel(true)
		tw.tween_method(_arc_pos.bind(h, back_pos, strike_pos, 0.22), 0.0, 1.0, dash).set_trans(
			Tween.TRANS_CUBIC
		).set_ease(Tween.EASE_IN)
		tw.tween_property(h, "scale", base_sc * Vector3(0.94, 1.06, 1.06), dash)
		tw.chain().tween_callback(
			_on_impact.bind(actor, target, elem, outcome, crit, big, flat_dir)
		)
		tw.tween_interval(hold)
		tw.chain().set_parallel(true)
		tw.tween_method(_arc_pos.bind(h, strike_pos, home, 0.36), 0.0, 1.0, ret).set_trans(
			Tween.TRANS_QUAD
		).set_ease(Tween.EASE_OUT)
		tw.tween_property(h, "scale", base_sc, ret).set_trans(Tween.TRANS_BACK)
		tw.chain().tween_callback(_return_to_overview.bind(0.32 / spd))
	else:
		var ftw: Tween = _track_tween()
		ftw.tween_interval(impact_t)
		ftw.tween_callback(_on_impact.bind(actor, target, elem, outcome, crit, big, flat_dir))
		ftw.tween_interval(hold + ret)
		ftw.tween_callback(_return_to_overview.bind(0.30 / spd))
	return impact_t


func _play_magic_attack(
	actor: String, target: String, skill_id: String, elem: int,
	outcome: String, crit: bool, big: bool, spd: float
) -> float:
	var charge_t: float = 0.30 / spd
	var travel_t: float = (
		0.34 if skill_id == "star_hit"
		else (0.25 if skill_id in ["bolt_hit", "light_hit"] else 0.28)
	) / spd
	_last_recover = 0.40 / spd
	var a: Tubby3D = active_fighter(actor)
	var t_f: Tubby3D = active_fighter(target)
	var home: Vector3 = _slot_pos(actor, int(_active[actor]))
	var tgt_pos: Vector3 = _slot_pos(target, int(_active[target]))
	var flat_dir: Vector3 = _flat_dir(home, tgt_pos)
	var side_dir: Vector3 = Vector3(-flat_dir.z, 0.0, flat_dir.x)
	var from_pos: Vector3 = (
		a.anchor_position("head" if skill_id == "bolt_hit" else "body")
		if a != null else home + Vector3(0.0, 0.55, 0.0)
	)
	var to_pos: Vector3 = (
		t_f.anchor_position("body") if t_f != null else tgt_pos + Vector3(0.0, 0.48, 0.0)
	)
	if outcome == "miss":
		to_pos += side_dir * 0.65 + Vector3(0.0, 0.12, 0.0)
	if a != null:
		a.play_cast(charge_t)
		_pulse_glow(a, 0.72, charge_t + 0.16 / spd)
	if _vfx != null:
		_vfx.charge(from_pos, elem, charge_t)
	var tw: Tween = _track_tween()
	tw.tween_interval(charge_t)
	tw.tween_callback(func() -> void:
		if _vfx != null and is_inside_tree():
			_vfx.skill_effect(skill_id, elem, from_pos, to_pos, travel_t)
	)
	tw.tween_interval(travel_t)
	tw.tween_callback(_on_impact.bind(actor, target, elem, outcome, crit, big, flat_dir))
	tw.tween_interval(0.32 / spd)
	tw.tween_callback(_return_to_overview.bind(0.34 / spd))
	return charge_t + travel_t


func _on_dash_start(
	a_v: Variant, h_v: Variant, skill_id: String, elem: int,
	from_pos: Vector3, to_pos: Vector3, dash_dur: float
) -> void:
	if is_instance_valid(a_v):
		(a_v as Tubby3D).play_attack()
	if _vfx != null and is_instance_valid(h_v):
		_vfx.dash_trail(h_v as Node3D, elem, dash_dur)
		_vfx.skill_effect(
			skill_id, elem,
			from_pos + Vector3(0.0, 0.42, 0.0), to_pos + Vector3(0.0, 0.42, 0.0), dash_dur
		)


func _on_impact(
	actor: String, target: String, elem: int, outcome: String,
	crit: bool, big: bool, flat_dir: Vector3
) -> void:
	if not is_inside_tree():
		return
	var spd: float = _spd()
	var t_f: Tubby3D = active_fighter(target)
	var t_h: Node3D = _active_holder(target)
	var strong: bool = crit or big
	var impact_pt: Vector3 = (
		t_f.anchor_position("body")
		if t_f != null
		else _slot_pos(target, int(_active[target])) + Vector3(0.0, 0.45, 0.0)
	)

	if outcome == "hit":
		_camera.play_impact_shot(target, strong, spd)
		if t_f != null:
			t_f.play_hit()
		if _vfx != null:
			_vfx.impact(impact_pt, elem, 2 if strong else 1)
		add_trauma(0.58 if crit else (0.45 if big else 0.28))
		if strong:
			_flash_vignette(BattleWorld3D.element_color(elem), 0.24 if crit else 0.16, 0.28 / spd)
		if t_h != null:
			var kb: float = 0.22 if strong else 0.15
			var home: Vector3 = _slot_pos(target, int(_active[target]))
			var kb_tw: Tween = _track_tween()
			kb_tw.tween_property(t_h, "position", home + flat_dir * kb, 0.06 / spd)
			kb_tw.tween_property(t_h, "position", home, 0.20 / spd).set_trans(Tween.TRANS_BACK)
		var hs_dur: float = 0.120 if crit else (0.095 if big else 0.070)
		_start_hitstop(hs_dur / spd)
		_reserves_flinch(target, spd)
		if crit:
			_reserves_cheer(actor, spd)
	elif outcome == "dodge":
		if t_h != null:
			var side_dir: Vector3 = Vector3(-flat_dir.z, 0.0, flat_dir.x)
			var home: Vector3 = _slot_pos(target, int(_active[target]))
			var dg_tw: Tween = _track_tween()
			dg_tw.tween_property(t_h, "position", home + side_dir * 0.28, 0.08 / spd)
			dg_tw.tween_interval(0.10 / spd)
			dg_tw.tween_property(t_h, "position", home, 0.16 / spd)
		if _vfx != null:
			_vfx.landing_dust(_slot_pos(target, int(_active[target])))
	elif outcome == "absorb":
		_camera.play_impact_shot(target, false, spd)
		if _vfx != null:
			_vfx.shield(impact_pt, Color("#7c3aed"))
		if t_f != null:
			_pulse_glow(t_f, 0.65, 0.30 / spd)
		add_trauma(0.14)
	else:
		var side_dir: Vector3 = Vector3(-flat_dir.z, 0.0, flat_dir.x)
		if _vfx != null:
			_vfx.impact(impact_pt + side_dir * 0.55, elem, 0)


func _start_hitstop(dur_sec: float) -> void:
	if dur_sec <= 0.0 or not is_inside_tree():
		return
	if not _hitstop_active:
		_hitstop_saved_scale = Engine.time_scale
		_hitstop_active = true
		Engine.time_scale = 0.05
	var end_usec: int = Time.get_ticks_usec() + int(dur_sec * 1000000.0)
	if end_usec > _hitstop_end_usec:
		_hitstop_end_usec = end_usec
	get_tree().create_timer(dur_sec, true, false, true).timeout.connect(func() -> void:
		if _hitstop_active and Time.get_ticks_usec() >= _hitstop_end_usec:
			_end_hitstop()
	)


func _end_hitstop() -> void:
	if not _hitstop_active:
		return
	_hitstop_active = false
	_hitstop_end_usec = 0
	Engine.time_scale = _hitstop_saved_scale


func _leap_holder(
	h: Node3D, target_pos: Vector3, target_sc: Vector3, arc_h: float, dur: float
) -> void:
	var start_pos: Vector3 = h.position
	var tw: Tween = _track_tween()
	tw.set_parallel(true)
	tw.tween_method(_arc_pos.bind(h, start_pos, target_pos, arc_h), 0.0, 1.0, dur).set_trans(
		Tween.TRANS_SINE
	).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(h, "scale", target_sc, dur).set_trans(Tween.TRANS_QUAD)
	tw.chain().tween_callback(_on_swap_landed.bind(h, target_pos, target_sc))


func _on_swap_landed(h_v: Variant, land_pos: Vector3, base_sc: Vector3) -> void:
	if not is_inside_tree():
		return
	if _vfx != null:
		_vfx.landing_dust(land_pos)
	add_trauma(0.14)
	if is_instance_valid(h_v):
		var h: Node3D = h_v as Node3D
		var spd: float = _spd()
		var tw: Tween = _track_tween()
		tw.tween_property(h, "scale", base_sc * Vector3(1.14, 0.86, 1.14), 0.06 / spd)
		tw.tween_property(h, "scale", base_sc, 0.14 / spd).set_trans(Tween.TRANS_BACK)
	_update_gaze()


func _begin_ko_dissolve(f_v: Variant, h_v: Variant, spd: float) -> void:
	if not is_inside_tree() or not is_instance_valid(f_v):
		return
	var f: Tubby3D = f_v as Tubby3D
	if _vfx != null:
		_vfx.ko_stars(f.anchor_position("body"))
	f.play_dissolve(0.50 / spd)
	var tw: Tween = create_tween()
	tw.tween_interval(0.52 / spd)
	tw.tween_callback(func() -> void:
		if is_instance_valid(h_v):
			(h_v as Node3D).visible = false
	)


func _schedule_victory_hops(
	h: Node3D, f: Tubby3D, home: Vector3, delay: float, spd: float
) -> void:
	f.set_expression("happy", 99.0)
	var tw: Tween = _track_tween()
	if delay > 0.001:
		tw.tween_interval(delay)
	for hop in 3:
		if hop > 0:
			tw.tween_interval(0.46 / spd)
		tw.tween_callback(_hop_holder.bind(h, f, home, 0.24, 0.34 / spd))


func _hop_holder(
	h_v: Variant, f_v: Variant, home: Vector3, height: float, dur: float
) -> void:
	if not is_instance_valid(h_v):
		return
	var h: Node3D = h_v as Node3D
	if is_instance_valid(f_v):
		(f_v as Tubby3D).set_expression("happy", 1.1)
	var base_sc: Vector3 = h.scale
	var tw: Tween = _track_tween()
	tw.tween_property(h, "scale", base_sc * Vector3(1.12, 0.88, 1.12), dur * 0.20)
	tw.chain().tween_method(_arc_pos.bind(h, home, home, height), 0.0, 1.0, dur * 0.60)
	tw.parallel().tween_property(h, "scale", base_sc * Vector3(0.94, 1.10, 0.94), dur * 0.30)
	tw.chain().tween_property(h, "scale", base_sc, dur * 0.20).set_trans(Tween.TRANS_BACK)


func _reserves_flinch(side: String, spd: float) -> void:
	var holders: Array = _holders[side]
	for i in range(int(_active[side]) + 1, holders.size()):
		if not is_instance_valid(holders[i]) or not (holders[i] as Node3D).visible:
			continue
		var h: Node3D = holders[i] as Node3D
		var sc: Vector3 = Vector3.ONE * _slot_scale(side, i)
		var tw: Tween = _track_tween()
		tw.tween_property(h, "scale", sc * Vector3(1.08, 0.90, 1.08), 0.07 / spd)
		tw.tween_property(h, "scale", sc, 0.16 / spd).set_trans(Tween.TRANS_BACK)


func _reserves_cheer(side: String, spd: float) -> void:
	var holders: Array = _holders[side]
	var fighters: Array = _fighters[side]
	var delay: float = 0.06 / spd
	for i in range(int(_active[side]) + 1, mini(holders.size(), fighters.size())):
		if not is_instance_valid(holders[i]) or not is_instance_valid(fighters[i]):
			continue
		if not (fighters[i] as Tubby3D).is_visible_in_tree():
			continue
		var tw: Tween = _track_tween()
		tw.tween_interval(delay)
		tw.tween_callback(
			_hop_holder.bind(holders[i], fighters[i], _slot_pos(side, i), 0.18, 0.32 / spd)
		)
		delay += 0.08 / spd


func _recoil_holder(side: String, dist: float, dur: float) -> void:
	var h: Node3D = _active_holder(side)
	if h == null:
		return
	var home: Vector3 = _slot_pos(side, int(_active[side]))
	var back: Vector3 = (Vector3(-1.0, 0.0, 0.4) if side == "pl" else Vector3(1.0, 0.0, -0.4))
	var tw: Tween = _track_tween()
	tw.tween_property(h, "position", home + back.normalized() * dist, dur * 0.35)
	tw.tween_property(h, "position", home, dur * 0.65).set_trans(Tween.TRANS_BACK)


func _pulse_glow(f_v: Variant, peak: float, dur: float) -> void:
	if not is_instance_valid(f_v):
		return
	var setter := func(v: float) -> void:
		if is_instance_valid(f_v):
			(f_v as Tubby3D).set_glow(v)
	var tw: Tween = _track_tween()
	tw.tween_method(setter, 0.0, peak, dur * 0.25)
	tw.tween_method(setter, peak, 0.0, dur * 0.75)


func _flash_vignette(col: Color, alpha: float, dur: float) -> void:
	if _vignette_mat == null:
		return
	if _vig_flash_tw != null and _vig_flash_tw.is_valid():
		_vig_flash_tw.kill()
	_vignette_mat.set_shader_parameter("flash_color", col)
	_vignette_mat.set_shader_parameter("flash_alpha", alpha)
	_vig_flash_tw = create_tween()
	_vig_flash_tw.tween_method(func(v: float) -> void:
		if _vignette_mat != null:
			_vignette_mat.set_shader_parameter("flash_alpha", v),
		alpha, 0.0, dur
	).set_trans(Tween.TRANS_QUAD)


func _sync_blob_shadows() -> void:
	for side: String in ["pl", "en"]:
		var holders: Array = _holders[side]
		var fighters: Array = _fighters[side]
		var shadows: Array = _shadows[side]
		for i in mini(holders.size(), shadows.size()):
			if not is_instance_valid(holders[i]) or not is_instance_valid(shadows[i]):
				continue
			var h: Node3D = holders[i] as Node3D
			var sh: MeshInstance3D = shadows[i] as MeshInstance3D
			var f_vis: bool = (
				i < fighters.size()
				and is_instance_valid(fighters[i])
				and (fighters[i] as Tubby3D).is_visible_in_tree()
			)
			sh.visible = h.visible and f_vis
			if not sh.visible:
				continue
			var lift: float = maxf(0.0, h.position.y - PLATFORM_TOP)
			var base_r: float = 0.88 if i == int(_active[side]) else 0.72
			var sc: float = base_r * clampf(1.0 - lift * 0.35, 0.45, 1.0)
			sh.position = Vector3(h.position.x, PLATFORM_TOP + 0.008, h.position.z)
			sh.scale = Vector3(sc, sc, 1.0)


func _active_element(side: String) -> int:
	var list: Array = _units.get(side, [])
	var idx: int = int(_active.get(side, 0))
	if idx < 0 or idx >= list.size():
		return -1
	return int((list[idx] as Dictionary).get("e1", -1))


func _update_gaze(focus_side: String = "") -> void:
	var pl_f: Tubby3D = active_fighter("pl")
	var en_f: Tubby3D = active_fighter("en")
	var pl_h: Vector3 = (
		pl_f.anchor_position("head") if pl_f != null else _slot_pos("pl", 0) + Vector3(0, 0.8, 0)
	)
	var en_h: Vector3 = (
		en_f.anchor_position("head") if en_f != null else _slot_pos("en", 0) + Vector3(0, 0.8, 0)
	)
	if pl_f != null:
		pl_f.look_at_point(en_h)
	if en_f != null:
		en_f.look_at_point(pl_h)
	var reserve_pt: Vector3 = (
		pl_h if focus_side == "pl" else (en_h if focus_side == "en" else pl_h.lerp(en_h, 0.5))
	)
	for side: String in ["pl", "en"]:
		var list: Array = _fighters[side]
		for i in range(int(_active[side]) + 1, list.size()):
			if is_instance_valid(list[i]):
				(list[i] as Tubby3D).look_at_point(reserve_pt)


func _return_to_overview(dur: float) -> void:
	if not is_inside_tree() or _camera == null:
		return
	if _camera.shot_name() != "victory" and _camera.shot_name() != "ko":
		_camera.play_overview(dur)
		_update_gaze()


func _cancel_attack_motion() -> void:
	_kill_action_tweens()
	for side: String in ["pl", "en"]:
		var holders: Array = _holders[side]
		for i in range(int(_active[side]), holders.size()):
			if is_instance_valid(holders[i]):
				var h: Node3D = holders[i] as Node3D
				h.position = _slot_pos(side, i)
				h.scale = Vector3.ONE * _slot_scale(side, i)


func _track_tween() -> Tween:
	var kept: Array[Tween] = []
	for tw: Tween in _action_tweens:
		if tw != null and tw.is_valid():
			kept.append(tw)
	_action_tweens = kept
	var new_tw: Tween = create_tween()
	_action_tweens.append(new_tw)
	return new_tw


func _kill_action_tweens() -> void:
	for tw: Tween in _action_tweens:
		if tw != null and tw.is_valid():
			tw.kill()
	_action_tweens.clear()
	if _vig_flash_tw != null and _vig_flash_tw.is_valid():
		_vig_flash_tw.kill()
	_vig_flash_tw = null


func _stop_status_loop(side: String) -> void:
	var handle: Variant = _status_loops.get(side, null)
	if is_instance_valid(handle) and handle is Node3D and _vfx != null:
		_vfx.stop_loop(handle as Node3D)
	_status_loops[side] = null


func _active_holder(side: String) -> Node3D:
	var list: Array = _holders.get(side, [])
	var idx: int = int(_active.get(side, 0))
	if idx < 0 or idx >= list.size() or not is_instance_valid(list[idx]):
		return null
	return list[idx] as Node3D


func _turn_sign(side: String, idx: int) -> float:
	var from: Vector3 = _slot_pos(side, idx)
	var d: Vector3 = _slot_pos(_other(side), 0) - from
	var to_cam: Vector3 = CAM_POS - from
	var diff: float = wrapf(atan2(to_cam.x, to_cam.z) - atan2(d.x, d.z), -PI, PI)
	return 1.0 if diff >= 0.0 else -1.0


func _face_all() -> void:
	for side: String in ["pl", "en"]:
		var holders: Array = _holders[side]
		var extra_deg: float = 22.0 if side == "pl" else 8.0
		for i in holders.size():
			if not is_instance_valid(holders[i]):
				continue
			var d: Vector3 = _slot_pos(_other(side), 0) - _slot_pos(side, i)
			(holders[i] as Node3D).rotation.y = (
				atan2(d.x, d.z) + _turn_sign(side, i) * deg_to_rad(extra_deg)
			)


func _slot_pos(side: String, idx: int) -> Vector3:
	var slots: Array = SLOTS[side]
	var rank: int = idx - int(_active.get(side, 0))
	var base: Vector3 = slots[0]
	if rank >= 1:
		base = slots[1 + ((rank - 1) % 2)]
		if rank > 2:
			base += Vector3(-0.6 if side == "pl" else 0.6, 0.0, 0.0)
	return base + Vector3(0.0, PLATFORM_TOP, 0.0)


func _slot_scale(side: String, idx: int) -> float:
	return 1.0 if idx == int(_active.get(side, 0)) else RESERVE_SCALE


func _other(side: String) -> String:
	return "en" if side == "pl" else "pl"


func _spd() -> float:
	return maxf(speed, 0.1)


func _arc_pos(t: float, node_v: Variant, p0: Vector3, p1: Vector3, arc_h: float) -> void:
	if is_instance_valid(node_v):
		(node_v as Node3D).position = p0.lerp(p1, t) + Vector3(0.0, sin(t * PI) * arc_h, 0.0)


static func _flat_dir(from: Vector3, to: Vector3) -> Vector3:
	var d: Vector3 = Vector3(to.x - from.x, 0.0, to.z - from.z)
	return d.normalized() if d.length_squared() > 0.001 else Vector3.RIGHT
