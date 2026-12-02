# gdlint: disable=max-public-methods
class_name BattleStage3D
extends SubViewportContainer
## 3D battle stage (2.5D like Honkai: Star Rail) shown inside BattleArena.stage.
## Pure presentation: the arena reports what happened, the stage plays it and returns durations.
## The arena never awaits the stage, so the stage may be freed at any moment.

const SH_VIGNETTE_PATH: String = "res://shaders/stage_vignette.gdshader"
const SH_POST_PATH: String = "res://shaders/stage_post.gdshader"

const SLOTS: Dictionary = {
	"pl": [Vector3(-1.55, 0.0, 0.65), Vector3(-2.55, 0.0, -0.50), Vector3(-2.95, 0.0, 0.60)],
	"en": [Vector3(1.55, 0.0, -0.65), Vector3(2.65, 0.0, -1.70), Vector3(2.95, 0.0, -0.65)],
}
const PLATFORM_TOP: float = 0.12
const RESERVE_SCALE: float = 0.72
const RESERVE_PAD_SCALE: float = 0.88
const LEGEND_SCALE: float = 1.12
const CAM_POS: Vector3 = BattleCamera3D.OVERVIEW_POS
const CAM_LOOK: Vector3 = BattleCamera3D.OVERVIEW_LOOK
const CAM_FOV: float = BattleCamera3D.OVERVIEW_FOV

const STATUS_TINTS: Dictionary = {
	"burn": [Color("#ff7a3c"), 0.35],
	"freeze": [Color("#7fd8ff"), 0.42],
	"stun": [Color("#ffe45e"), 0.22],
	"curse": [Color("#9b5cff"), 0.38],
}

static var _sh_vignette: Shader = null
static var _sh_post: Shader = null

var speed: float = 1.0

var _viewport: SubViewport = null
var _world: BattleWorld3D = null
var _camera: BattleCamera3D = null
var _vfx: BattleVFX3D = null
var _shadow_root: Node3D = null
var _vignette: ColorRect = null
var _vignette_mat: ShaderMaterial = null
var _post_mat: ShaderMaterial = null
var _choreo: BattleChoreo3D = null
var _cutscene: BattleCutscene3D = null

var _units: Dictionary = {"pl": [], "en": []}
var _holders: Dictionary = {"pl": [], "en": []}
var _fighters: Dictionary = {"pl": [], "en": []}
var _shadows: Dictionary = {"pl": [], "en": []}
var _active: Dictionary = {"pl": 0, "en": 0}
var _status: Dictionary = {"pl": "", "en": ""}
var _status_loops: Dictionary = {"pl": null, "en": null}

var _intro_remaining: float = 0.0
var _vig_flash_tw: Tween = null


func _init() -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_choreo = BattleChoreo3D.new(self)
	_cutscene = BattleCutscene3D.new(self)


func _ready() -> void:
	_ensure_viewport()
	if not tree_exiting.is_connected(_on_tree_exiting):
		tree_exiting.connect(_on_tree_exiting)
	if not Settings.changed.is_connected(_on_setting_changed):
		Settings.changed.connect(_on_setting_changed)
	_apply_quality()


func _enter_tree() -> void:
	if _world != null and is_instance_valid(_world):
		_world.restore_prim_meshes()


func _exit_tree() -> void:
	if Settings.changed.is_connected(_on_setting_changed):
		Settings.changed.disconnect(_on_setting_changed)
	if _cutscene != null:
		_cutscene.cleanup()
	if _choreo != null:
		_choreo.end_hitstop()
		_choreo.cancel_all()
	_kill_vig_tween()
	reset_post_fx()


func _on_tree_exiting() -> void:
	if _world != null and is_instance_valid(_world):
		_world.clear_prim_meshes()


func setup_battle(pl_units: Array, en_units: Array, pi: int = 0, ei: int = 0) -> void:
	_ensure_viewport()
	_cutscene.cleanup()
	_choreo.end_hitstop()
	_choreo.cancel_all()
	_kill_vig_tween()
	reset_post_fx()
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
	_world.set_cutscene_mood(0.0, Color.WHITE)
	_world.set_elements(active_element("pl"), active_element("en"), true)
	_world.snap_night_mode()
	_apply_quality()
	update_gaze()
	_sync_blob_shadows()

	var spd_val: float = spd()
	if is_legend_unit("pl"):
		_intro_remaining = _choreo.play_legend_entrance("pl", spd_val)
	elif is_legend_unit("en"):
		_intro_remaining = _choreo.play_legend_entrance("en", spd_val)
	else:
		_intro_remaining = _camera.play_intro(spd_val)


func intro_time() -> float:
	return maxf(0.0, _intro_remaining)


func set_active(side: String, idx: int) -> float:
	_intro_remaining = 0.0
	if _cutscene.cutscene_active():
		_cutscene.skip_cutscene()
	_stop_status_loop(side)
	_active[side] = idx
	_status[side] = ""
	return _choreo.play_swap(side, idx)


func play_attack(
	actor: String, skill: Dictionary, outcome: String, crit: bool = false, big: bool = false
) -> float:
	_intro_remaining = 0.0
	if _cutscene.cutscene_active():
		_cutscene.skip_cutscene()
	return _choreo.play_attack(actor, skill, outcome, crit, big)


func play_ult(side: String, ult: Dictionary, hits: int) -> Dictionary:
	_intro_remaining = 0.0
	return _cutscene.play_ult(side, ult, hits)


func skip_cutscene() -> void:
	_cutscene.skip_cutscene()


func cutscene_active() -> bool:
	return _cutscene.cutscene_active()


func impact_recover_time() -> float:
	return _choreo.impact_recover_time()


func hitstop_active() -> bool:
	return _choreo.is_hitstop_active()


func last_hitstop_dur() -> float:
	return _choreo.last_hitstop_dur()


func play_heal(side: String, from_skill: bool) -> float:
	_intro_remaining = 0.0
	return _choreo.play_simple("heal", side, from_skill)


func play_drain(to_side: String) -> float:
	_intro_remaining = 0.0
	return _choreo.play_simple("drain", to_side)


func play_thorns(side: String) -> float:
	_intro_remaining = 0.0
	return _choreo.play_simple("thorns", side)


func play_skip(side: String, reason: String) -> float:
	_intro_remaining = 0.0
	return _choreo.play_simple("skip", side, reason)


func play_dot(side: String, status_id: String) -> float:
	_intro_remaining = 0.0
	return _choreo.play_simple("dot", side, status_id)


func play_regen(side: String) -> float:
	_intro_remaining = 0.0
	return _choreo.play_simple("regen", side)


func play_revive(side: String) -> float:
	_intro_remaining = 0.0
	return _choreo.play_simple("revive", side)


func play_break(side: String) -> float:
	_intro_remaining = 0.0
	return _choreo.play_simple("break", side)


func play_status_applied(side: String, status_id: String) -> float:
	_intro_remaining = 0.0
	return _choreo.play_simple("status", side, status_id)


func set_status_visual(side: String, status_id: String) -> void:
	if str(_status[side]) == status_id:
		return
	_stop_status_loop(side)
	_status[side] = status_id
	var f: Tubby3D = active_fighter(side)
	if f == null:
		return
	f.set_status_look(status_id)
	if STATUS_TINTS.has(status_id) and _vfx != null:
		_status_loops[side] = _vfx.status_loop(f, status_id)


func play_mega(side: String, _mega_id: String, col: Color) -> float:
	_intro_remaining = 0.0
	return _choreo.play_simple("mega", side, col)


func play_ko(side: String) -> float:
	_intro_remaining = 0.0
	if _cutscene.cutscene_active():
		_cutscene.skip_cutscene()
	_stop_status_loop(side)
	_status[side] = ""
	return _choreo.play_ko(side)


func play_victory(side: String, level_up_indices: Array = []) -> float:
	_intro_remaining = 0.0
	if _cutscene.cutscene_active():
		_cutscene.skip_cutscene()
	return _choreo.play_victory(side, level_up_indices)


func play_level_up(indices: Array) -> float:
	_intro_remaining = 0.0
	if _cutscene.cutscene_active():
		_cutscene.skip_cutscene()
	return _choreo.play_level_up(indices)


func screen_point(side: String, anchor: String = "head") -> Vector2:
	var world_pt: Vector3 = slot_pos(side, int(_active[side])) + Vector3(0.0, 0.8, 0.0)
	var f: Tubby3D = active_fighter(side)
	if f != null and f.is_inside_tree():
		world_pt = f.anchor_position(anchor)
	if _camera == null or _viewport == null or not _camera.is_inside_tree():
		return global_position + size * 0.5
	var vp_sz: Vector2 = Vector2(_viewport.size)
	if vp_sz.x <= 0.0 or vp_sz.y <= 0.0 or size.x <= 0.0 or size.y <= 0.0:
		return global_position + size * 0.5
	var local_pt: Vector2 = _camera.unproject_position(world_pt) * (size / vp_sz)
	local_pt.x = clampf(local_pt.x, 24.0, maxf(24.0, size.x - 24.0))
	local_pt.y = clampf(local_pt.y, 24.0, maxf(24.0, size.y - 24.0))
	return global_position + local_pt


func overview_project(world_pt: Vector3) -> Vector2:
	if size.x <= 0.0 or size.y <= 0.0:
		return Vector2.ZERO
	var cam_xf: Transform3D = Transform3D().looking_at(CAM_LOOK - CAM_POS, Vector3.UP)
	cam_xf.origin = CAM_POS
	var local_pt: Vector3 = cam_xf.affine_inverse() * world_pt
	var depth: float = maxf(0.1, -local_pt.z)
	var half_h: float = depth * tan(deg_to_rad(CAM_FOV * 0.5))
	var half_w: float = half_h * (size.x / size.y)
	var nx: float = (local_pt.x / half_w) * 0.5 + 0.5
	var ny: float = 0.5 - (local_pt.y / half_h) * 0.5
	return Vector2(nx * size.x, ny * size.y)


func overview_fighter_rect(side: String) -> Rect2:
	if size.x <= 0.0 or size.y <= 0.0:
		return Rect2()
	return _overview_slot_rect(side, active_index(side))


func overview_reserves_rect(side: String) -> Rect2:
	if size.x <= 0.0 or size.y <= 0.0:
		return Rect2()
	var act: int = active_index(side)
	var list: Array = _units.get(side, [])
	var combined := Rect2()
	for i in range(act + 1, list.size()):
		var r: Rect2 = _overview_slot_rect(side, i)
		if r.size.x <= 0.0 or r.size.y <= 0.0:
			continue
		combined = r if combined.size.x <= 0.0 else combined.merge(r)
	return combined


func _overview_slot_rect(side: String, idx: int) -> Rect2:
	var base: Vector3 = slot_pos(side, idx)
	var sc: float = slot_scale(side, idx)
	var hw: float = 0.54 * sc
	var hd: float = 0.42 * sc
	var hh: float = (1.40 if is_legend_unit(side, idx) else 1.22) * sc
	var min_pt := Vector2(INF, INF)
	var max_pt := Vector2(-INF, -INF)
	for sx: float in [-hw, hw]:
		for sy: float in [0.0, hh]:
			for sz: float in [-hd, hd]:
				var pt: Vector2 = overview_project(base + Vector3(sx, sy, sz))
				min_pt.x = minf(min_pt.x, pt.x)
				min_pt.y = minf(min_pt.y, pt.y)
				max_pt.x = maxf(max_pt.x, pt.x)
				max_pt.y = maxf(max_pt.y, pt.y)
	return Rect2(min_pt, (max_pt - min_pt).max(Vector2.ZERO))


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


func world_3d() -> BattleWorld3D:
	return _world


func vfx_3d() -> BattleVFX3D:
	return _vfx


func active_holder(side: String) -> Node3D:
	var list: Array = _holders.get(side, [])
	var idx: int = int(_active.get(side, 0))
	if idx < 0 or idx >= list.size() or not is_instance_valid(list[idx]):
		return null
	return list[idx] as Node3D


func active_index(side: String) -> int:
	return int(_active.get(side, 0))


func side_holders(side: String) -> Array:
	return _holders.get(side, [])


func side_fighters(side: String) -> Array:
	return _fighters.get(side, [])


func active_element(side: String) -> int:
	var list: Array = _units.get(side, [])
	var idx: int = int(_active.get(side, 0))
	if idx < 0 or idx >= list.size():
		return -1
	return int((list[idx] as Dictionary).get("e1", -1))


func is_legend_unit(side: String, idx: int = -1) -> bool:
	var i: int = active_index(side) if idx < 0 else idx
	var flist: Array = _fighters.get(side, [])
	if i >= 0 and i < flist.size() and is_instance_valid(flist[i]) and flist[i] is Legend3D:
		return true
	return legend_key(side, i) != ""


func legend_key(side: String, idx: int = -1) -> String:
	var i: int = active_index(side) if idx < 0 else idx
	var list: Array = _units.get(side, [])
	if i < 0 or i >= list.size():
		return ""
	return GameData.supreme_key(list[i] as Dictionary)


func slot_pos(side: String, idx: int) -> Vector3:
	var slots: Array = SLOTS[side]
	var rank: int = idx - int(_active.get(side, 0))
	var base: Vector3 = slots[0]
	if rank >= 1:
		base = slots[1 + ((rank - 1) % 2)]
		if rank > 2:
			base += Vector3(-0.6 if side == "pl" else 0.6, 0.0, 0.0)
	return base + Vector3(0.0, PLATFORM_TOP, 0.0)


func slot_scale(side: String, idx: int) -> float:
	var base: float = 1.0 if idx == int(_active.get(side, 0)) else RESERVE_SCALE
	return base * (LEGEND_SCALE if is_legend_unit(side, idx) else 1.0)


func other_side(side: String) -> String:
	return "en" if side == "pl" else "pl"


func spd() -> float:
	return maxf(speed, 0.1)


func prepare_for_cutscene() -> void:
	_choreo.end_hitstop()
	_choreo.reset_fighter_motion()
	_kill_vig_tween()
	reset_post_fx()


func set_post_param(param: String, value: Variant) -> void:
	if _post_mat != null:
		_post_mat.set_shader_parameter(param, value)


func reset_post_fx() -> void:
	if _post_mat == null:
		return
	_post_mat.set_shader_parameter("dim_amount", 0.0)
	_post_mat.set_shader_parameter("desaturate", 0.0)
	_post_mat.set_shader_parameter("tint_strength", 0.0)
	_post_mat.set_shader_parameter("radial_blur", 0.0)
	_post_mat.set_shader_parameter("chromatic", 0.0)
	_post_mat.set_shader_parameter("shockwave_progress", 0.0)
	_post_mat.set_shader_parameter("shockwave_strength", 0.0)
	_post_mat.set_shader_parameter("flash_amount", 0.0)
	_post_mat.set_shader_parameter("contrast_boost", 0.0)


func stage_uv_for(world_pt: Vector3) -> Vector2:
	if _camera == null or _viewport == null or not _camera.is_inside_tree():
		return Vector2(0.5, 0.5)
	var vp_sz: Vector2 = Vector2(_viewport.size)
	if vp_sz.x <= 0.0 or vp_sz.y <= 0.0:
		return Vector2(0.5, 0.5)
	var p: Vector2 = _camera.unproject_position(world_pt) / vp_sz
	return Vector2(clampf(p.x, 0.1, 0.9), clampf(p.y, 0.1, 0.9))


func flash_vignette(col: Color, alpha: float, dur: float) -> void:
	if _vignette_mat == null:
		return
	_kill_vig_tween()
	_vignette_mat.set_shader_parameter("flash_color", col)
	_vignette_mat.set_shader_parameter("flash_alpha", alpha)
	_vig_flash_tw = create_tween()
	_vig_flash_tw.tween_method(func(v: float) -> void:
		if _vignette_mat != null:
			_vignette_mat.set_shader_parameter("flash_alpha", v),
		alpha, 0.0, dur
	).set_trans(Tween.TRANS_QUAD)


func update_gaze(focus_side: String = "") -> void:
	var pl_f: Tubby3D = active_fighter("pl")
	var en_f: Tubby3D = active_fighter("en")
	var pl_h: Vector3 = (
		pl_f.anchor_position("head") if pl_f != null else slot_pos("pl", 0) + Vector3(0, 0.8, 0)
	)
	var en_h: Vector3 = (
		en_f.anchor_position("head") if en_f != null else slot_pos("en", 0) + Vector3(0, 0.8, 0)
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


func face_all() -> void:
	for side: String in ["pl", "en"]:
		var holders: Array = _holders[side]
		var extra_deg: float = 22.0 if side == "pl" else 8.0
		for i in holders.size():
			if not is_instance_valid(holders[i]):
				continue
			var d: Vector3 = slot_pos(other_side(side), 0) - slot_pos(side, i)
			(holders[i] as Node3D).rotation.y = (
				atan2(d.x, d.z) + _turn_sign(side, i) * deg_to_rad(extra_deg)
			)


func return_to_overview(dur: float) -> void:
	if not is_inside_tree() or _camera == null or _cutscene.cutscene_active():
		return
	if _camera.shot_name() != "victory" and _camera.shot_name() != "ko":
		_camera.play_overview(dur)
		update_gaze()


func _process(delta: float) -> void:
	_choreo.step(delta)
	_cutscene.step(delta)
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
	if _sh_post == null:
		_sh_post = load(SH_POST_PATH) as Shader
	if _sh_post != null:
		_post_mat = ShaderMaterial.new()
		_post_mat.shader = _sh_post
		_post_mat.set_shader_parameter("post_level", GraphicsQuality.post_level())
		material = _post_mat

	_viewport = SubViewport.new()
	_viewport.own_world_3d = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	_viewport.handle_input_locally = false
	add_child(_viewport)
	GraphicsQuality.apply_to_viewport(_viewport)

	_world = BattleWorld3D.new()
	_viewport.add_child(_world)
	_world.build()
	_sync_reserve_platforms()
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

	_cutscene.attach_overlays(self)


func _on_setting_changed(key: String) -> void:
	if key == "quality":
		_apply_quality()


func _apply_quality() -> void:
	if _viewport != null:
		GraphicsQuality.apply_to_viewport(_viewport)
	if _world != null:
		_world.apply_quality()
	if _post_mat != null:
		_post_mat.set_shader_parameter("post_level", GraphicsQuality.post_level())
	if _shadow_root != null:
		_shadow_root.visible = not GraphicsQuality.shadows()


func _spawn_side(side: String, units: Array) -> void:
	for i in units.size():
		var holder := Node3D.new()
		holder.name = "Fighter_%s_%d" % [side, i]
		_world.add_child(holder)
		var unit_d: Dictionary = units[i] as Dictionary
		var t: Tubby3D = Legend3D.spawn(unit_d)
		holder.add_child(t)
		t.setup(unit_d, 1.0, _turn_sign(side, i))
		holder.position = slot_pos(side, i)
		holder.scale = Vector3.ONE * slot_scale(side, i)
		holder.visible = i >= int(_active[side])

		var sh: MeshInstance3D = _world.create_blob_shadow(
			_shadow_root, 0.44 if i == int(_active[side]) else 0.32
		)
		sh.visible = holder.visible
		sh.position = Vector3(holder.position.x, PLATFORM_TOP + 0.008, holder.position.z)
		_holders[side].append(holder)
		_fighters[side].append(t)
		_shadows[side].append(sh)
	face_all()


func _sync_blob_shadows() -> void:
	if _shadow_root == null or not _shadow_root.visible:
		return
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
			var base_r: float = 0.88 if i == int(_active[side]) else 0.64
			var sc: float = base_r * clampf(1.0 - lift * 0.35, 0.45, 1.0)
			sh.position = Vector3(h.position.x, PLATFORM_TOP + 0.008, h.position.z)
			sh.scale = Vector3(sc, sc, 1.0)


func _sync_reserve_platforms() -> void:
	if _world == null:
		return
	for side: String in ["pl", "en"]:
		var slots: Array = SLOTS[side]
		for i in range(1, slots.size()):
			var pad: Node = _world.find_child("platform_%s_%d" % [side, i], true, false)
			if pad is Node3D:
				var p3: Node3D = pad as Node3D
				var s: Vector3 = slots[i] as Vector3
				p3.position = Vector3(s.x, PLATFORM_TOP, s.z)
				p3.scale = Vector3(RESERVE_PAD_SCALE, 1.0, RESERVE_PAD_SCALE)


func _stop_status_loop(side: String) -> void:
	var handle: Variant = _status_loops.get(side, null)
	if is_instance_valid(handle) and handle is Node3D and _vfx != null:
		_vfx.stop_loop(handle as Node3D)
	_status_loops[side] = null


func _kill_vig_tween() -> void:
	if _vig_flash_tw != null and _vig_flash_tw.is_valid():
		_vig_flash_tw.kill()
	_vig_flash_tw = null


func _turn_sign(side: String, idx: int) -> float:
	var from: Vector3 = slot_pos(side, idx)
	var d: Vector3 = slot_pos(other_side(side), 0) - from
	var to_cam: Vector3 = CAM_POS - from
	var diff: float = wrapf(atan2(to_cam.x, to_cam.z) - atan2(d.x, d.z), -PI, PI)
	return 1.0 if diff >= 0.0 else -1.0
