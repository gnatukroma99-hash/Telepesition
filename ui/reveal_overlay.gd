class_name RevealOverlay
extends PanelContainer
## Lab breeding reveal sequence (2.5-3.6 s, click/Space skips to the final card):
## 1) parents slide together with heart/DNA emblem;
## 2) on-brand Teletubby TV-egg capsule (antenna + glowing belly screen) wobbles 3 times;
## 3) rarity glow + cracks + additive radial-falloff rays & bloom (+ flash for R4/R5);
## 4) opens into child CreatureView (play happy) or holo art for Supreme Legend.
## Pure _process state machine: zero Tweens, zero coroutines, zero per-frame allocations, 0 leaks.

signal view_creature_requested(uid: int)
signal breed_again_requested
signal closed

enum Phase {
	IDLE,
	CONVERGE,
	WOBBLE,
	GLOW,
	FINAL,
}

const ICON_CHIP_SCENE: PackedScene = preload("res://ui/icon_chip.tscn")
const ROMAN: Array[String] = ["0", "I", "II", "III", "IV"]
const MAX_PARTICLES: int = 36
const PRIMARY_RAYS: int = 10
const SECONDARY_RAYS: int = 10
const EGG_PTS: int = 32
const SKIP_ARM_SEC: float = 0.08
const CONVERGE_DUR: float = 0.82
const WOBBLE_POP_DUR: float = 0.22
const WOBBLE_BEAT_DUR: float = 0.34
const FLASH_IN_DUR: float = 0.10
const FLASH_OUT_DUR: float = 0.36
const CARD_POP_DUR: float = 0.24
const CRACK_VECS: Array = [
	[Vector2(-0.28, -0.24), Vector2(-0.36, -0.38)],
	[Vector2(0.24, -0.24), Vector2(0.40, -0.34)],
	[Vector2(-0.44, 0.18), Vector2(-0.34, 0.16)],
	[Vector2(0.36, 0.44), Vector2(0.30, 0.24)],
]

var holo_mat: ShaderMaterial

var _phase: int = Phase.IDLE
var _phase_t: float = 0.0
var _seq_elapsed: float = 0.0
var _last_wobble_beat: int = -1
var _flash_alpha: float = 0.0
var _flash_fading: bool = false
var _card_pop_t: float = 1.0

var _child: Dictionary = {}
var _parent_a: Dictionary = {}
var _parent_b: Dictionary = {}
var _breed_cost: int = 25
var _rarity: int = 1
var _rarity_col: Color = Color.WHITE
var _compact: bool = false

var _fx_time: float = 0.0
var _aura_strength: float = 0.0
var _aura_radius: float = 160.0
var _rays_alpha: float = 0.0
var _rays_angle: float = 0.0
var _screen_glow: float = 0.35
var _crack_progress: float = 0.0
var _shake_trauma: float = 0.0
var _particles_alive: int = 0

var _p_pos: PackedVector2Array = PackedVector2Array()
var _p_vel: PackedVector2Array = PackedVector2Array()
var _p_life: PackedFloat32Array = PackedFloat32Array()
var _p_max_life: PackedFloat32Array = PackedFloat32Array()
var _p_size: PackedFloat32Array = PackedFloat32Array()
var _p_col: PackedColorArray = PackedColorArray()
var _ray_poly: PackedVector2Array = PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
var _ray_cols: PackedColorArray = PackedColorArray([
	Color.WHITE, Color.TRANSPARENT, Color.TRANSPARENT,
])
var _egg_poly: PackedVector2Array = PackedVector2Array()
var _egg_outline: PackedVector2Array = PackedVector2Array()
var _star_poly: PackedVector2Array = PackedVector2Array()
var _bezel_sb: StyleBoxFlat = StyleBoxFlat.new()
var _scr_sb: StyleBoxFlat = StyleBoxFlat.new()

var _bloom_tex: GradientTexture2D
var _fx_canvas: Control
var _capsule_canvas: Control
var _child_view: CreatureView

var _stage_root: Control
var _stage_backdrop: ColorRect
var _fx_host: Control
var _anim_stage: Control
var _par_a_card: PanelContainer
var _par_a_tex: TextureRect
var _par_b_card: PanelContainer
var _par_b_tex: TextureRect
var _fusion_box: Control
var _dna_icon: TextureRect
var _heart_icon: TextureRect
var _capsule_pivot: Control
var _flash_rect: ColorRect
var _result_center: CenterContainer
var _result_card: PanelContainer
var _celebration_lbl: Label
var _close_btn: Button
var _body_row: HBoxContainer
var _showcase_frame: PanelContainer
var _holder: Control
var _art_rect: TextureRect
var _name_lbl: Label
var _rar_plate: PanelContainer
var _rar_icon: TextureRect
var _rar_lbl: Label
var _stars: RarityStars
var _meta_lbl: Label
var _els_flow: HFlowContainer
var _muts_title: Label
var _muts_flow: HFlowContainer
var _mega_lbl: Label
var _team_btn: Button
var _view_btn: Button
var _again_btn: Button


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_process(false)
	_bind_nodes()
	_init_buffers()
	_bloom_tex = _build_bloom_texture()

	var add_mat := CanvasItemMaterial.new()
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD

	_fx_canvas = _RevealFxCanvas.new()
	_fx_canvas.name = "FxCanvas"
	_fx_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fx_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx_canvas.material = add_mat
	_fx_canvas.owner_overlay = self
	_fx_host.add_child(_fx_canvas)

	_capsule_canvas = _TvEggCapsuleCanvas.new()
	_capsule_canvas.name = "TvEggCapsule"
	_capsule_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_capsule_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_capsule_canvas.owner_overlay = self
	_capsule_pivot.add_child(_capsule_canvas)

	_child_view = CreatureView.new()
	_child_view.name = "ChildView"
	_child_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	_holder.add_child(_child_view)
	_holder.move_child(_child_view, 0)

	_dna_icon.texture = UiIcons.get_icon("dna")
	_heart_icon.texture = UiIcons.get_icon("heart")
	_close_btn.icon = UltButton.sized_icon(UiIcons.get_icon("close"), 22)
	_team_btn.icon = UltButton.sized_icon(UiIcons.get_icon("team"), 22)
	_view_btn.icon = UltButton.sized_icon(UiIcons.get_icon("eye"), 22)
	_again_btn.icon = UltButton.sized_icon(UiIcons.get_icon("retry"), 22)

	_close_btn.pressed.connect(close)
	_team_btn.pressed.connect(_on_team_pressed)
	_view_btn.pressed.connect(_on_view_pressed)
	_again_btn.pressed.connect(_on_again_pressed)
	if not GameData.night_mode_changed.is_connected(_on_night_mode_changed):
		GameData.night_mode_changed.connect(_on_night_mode_changed)
	if not resized.is_connected(_on_resized):
		resized.connect(_on_resized)
	_apply_theme()
	_apply_compact()


func _exit_tree() -> void:
	set_process(false)
	if GameData.night_mode_changed.is_connected(_on_night_mode_changed):
		GameData.night_mode_changed.disconnect(_on_night_mode_changed)


func _bind_nodes() -> void:
	_stage_root = get_node("StageRoot") as Control
	_stage_backdrop = _stage_root.get_node("StageBackdrop") as ColorRect
	_fx_host = _stage_root.get_node("FxHost") as Control
	_anim_stage = _stage_root.get_node("AnimStage") as Control
	_par_a_card = _anim_stage.get_node("ParentAFrame") as PanelContainer
	_par_a_tex = _par_a_card.get_node("Portrait") as TextureRect
	_par_b_card = _anim_stage.get_node("ParentBFrame") as PanelContainer
	_par_b_tex = _par_b_card.get_node("Portrait") as TextureRect
	_fusion_box = _anim_stage.get_node("FusionEmblem") as Control
	_dna_icon = _fusion_box.get_node("DnaIcon") as TextureRect
	_heart_icon = _fusion_box.get_node("HeartIcon") as TextureRect
	_capsule_pivot = _anim_stage.get_node("CapsulePivot") as Control
	_flash_rect = _stage_root.get_node("FlashRect") as ColorRect

	_result_center = _stage_root.get_node("ResultCenter") as CenterContainer
	_result_card = _result_center.get_node("RevealCard") as PanelContainer
	var cvb: Node = _result_card.get_node("CardVBox")
	_celebration_lbl = cvb.get_node("HeaderRow/CelebrationLabel") as Label
	_close_btn = cvb.get_node("HeaderRow/CloseBtn") as Button
	_body_row = cvb.get_node("BodyRow") as HBoxContainer
	_showcase_frame = _body_row.get_node("ShowcaseFrame") as PanelContainer
	_holder = _showcase_frame.get_node("Holder") as Control
	_art_rect = _holder.get_node("SupremeArt") as TextureRect
	var ivb: Node = _body_row.get_node("InfoVBox")
	_name_lbl = ivb.get_node("ChildName") as Label
	_rar_plate = ivb.get_node("RarityRow/RarityPlate") as PanelContainer
	_rar_icon = _rar_plate.get_node("HBox/Icon") as TextureRect
	_rar_lbl = _rar_plate.get_node("HBox/Label") as Label
	_stars = ivb.get_node("RarityRow/Stars") as RarityStars
	_meta_lbl = ivb.get_node("MetaLabel") as Label
	_els_flow = ivb.get_node("ElementsFlow") as HFlowContainer
	_muts_title = ivb.get_node("MutationsTitle") as Label
	_muts_flow = ivb.get_node("MutationsFlow") as HFlowContainer
	_mega_lbl = ivb.get_node("MegaPassiveLabel") as Label
	var acts: Node = cvb.get_node("ActionsRow")
	_team_btn = acts.get_node("AddTeamBtn") as Button
	_view_btn = acts.get_node("ViewBtn") as Button
	_again_btn = acts.get_node("BreedAgainBtn") as Button


func _input(event: InputEvent) -> void:
	if not visible or _seq_elapsed < SKIP_ARM_SEC:
		return
	if _phase != Phase.CONVERGE and _phase != Phase.WOBBLE and _phase != Phase.GLOW:
		return
	var do_skip: bool = false
	if event is InputEventKey:
		var ke: InputEventKey = event
		do_skip = ke.pressed and not ke.echo and (
			ke.keycode == KEY_SPACE or event.is_action_pressed("ui_accept")
		)
	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		do_skip = mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT
	elif event is InputEventScreenTouch:
		var st: InputEventScreenTouch = event
		do_skip = st.pressed and st.device != InputEvent.DEVICE_ID_EMULATION
	if do_skip:
		skip_to_result()
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not visible:
		set_process(false)
		return
	_fx_time += delta
	_seq_elapsed += delta
	_phase_t += delta
	var need_fx: bool = false
	var need_cap: bool = false

	if _phase == Phase.CONVERGE:
		_tick_converge()
		need_fx = true
	elif _phase == Phase.WOBBLE:
		_tick_wobble()
		need_fx = true
		need_cap = true
	elif _phase == Phase.GLOW:
		_tick_glow()
		need_fx = true
		need_cap = true
	elif _phase == Phase.FINAL and _card_pop_t < 1.0:
		_card_pop_t = minf(1.0, _card_pop_t + delta / CARD_POP_DUR)
		var sc: float = _ease_back_out(_card_pop_t, 0.86, 1.0)
		_result_card.pivot_offset = _result_card.size * 0.5
		_result_card.scale = Vector2(sc, sc)
		_result_card.modulate = Color(1.0, 1.0, 1.0, clampf(_card_pop_t / 0.72, 0.0, 1.0))

	if _flash_fading and _flash_alpha > 0.001:
		_flash_alpha = maxf(0.0, _flash_alpha - delta / FLASH_OUT_DUR)
		_flash_rect.modulate = Color(1.0, 1.0, 1.0, _flash_alpha)
		if _flash_alpha <= 0.001:
			_flash_fading = false

	if _rays_alpha > 0.005:
		var spd: float = 0.14 if _phase == Phase.FINAL else (0.44 if _rarity >= 5 else 0.34)
		_rays_angle += delta * spd
		need_fx = true
	if _aura_strength > 0.005:
		need_fx = true

	if _shake_trauma > 0.001:
		_shake_trauma = maxf(0.0, _shake_trauma - delta * 2.4)
		var mag: float = 13.0 * _shake_trauma * _shake_trauma * Settings.shake_scale()
		_stage_root.position = Vector2(sin(_fx_time * 58.0) * mag, cos(_fx_time * 73.0) * mag * 0.7)
	elif _stage_root.position != Vector2.ZERO:
		_stage_root.position = Vector2.ZERO

	if _particles_alive > 0:
		_step_particles(delta)
		need_fx = true

	if need_fx and is_instance_valid(_fx_canvas):
		_fx_canvas.queue_redraw()
	if need_cap and is_instance_valid(_capsule_canvas):
		_capsule_canvas.queue_redraw()

	if (
		_phase == Phase.FINAL and _card_pop_t >= 1.0 and not _flash_fading
		and _particles_alive == 0 and _rays_alpha <= 0.005 and _shake_trauma <= 0.001
	):
		set_process(false)


func show_reveal(
	child: Dictionary,
	parent_a: Dictionary,
	parent_b: Dictionary,
	breed_cost: int,
	instant: bool = false,
) -> void:
	_child = child
	_parent_a = parent_a
	_parent_b = parent_b
	_breed_cost = breed_cost
	_rarity = clampi(int(child.get("rar", 1)), 1, 5)
	_rarity_col = UiTokens.rarity_color(_rarity)

	_apply_theme()
	_clear_particles()
	_stage_root.position = Vector2.ZERO
	_flash_alpha = 0.0
	_flash_fading = false
	_flash_rect.modulate = Color(1.0, 1.0, 1.0, 0.0)
	_rays_alpha = 0.0
	_aura_strength = 0.0
	_screen_glow = 0.35
	_crack_progress = 0.0
	_shake_trauma = 0.0
	_seq_elapsed = 0.0
	_phase_t = 0.0
	_last_wobble_beat = -1
	_populate_result_card()
	_bind_parent_portraits()

	visible = true
	_sync_layout()

	if instant:
		_enter_final(true)
		return

	_stage_backdrop.color = Color(0.03, 0.015, 0.08, 0.56)
	_set_stage_vis(true, true, false)
	_phase = Phase.CONVERGE
	_tick_converge()
	set_process(true)


func skip_to_result() -> void:
	if visible and _phase != Phase.FINAL and _phase != Phase.IDLE:
		_enter_final(false)


func set_shot_phase(phase_name: String) -> void:
	## Deterministic staging for automated screenshots (shot_reveal).
	if not visible:
		return
	_sync_layout()
	var center: Vector2 = _viewport_center()
	_stage_root.position = Vector2.ZERO
	_flash_alpha = 0.0
	_flash_fading = false
	_flash_rect.modulate = Color(1.0, 1.0, 1.0, 0.0)
	_clear_particles()

	if phase_name == "converge":
		_phase = Phase.CONVERGE
		_stage_backdrop.color = Color(0.03, 0.015, 0.08, 0.56)
		_set_stage_vis(true, true, false)
		_par_a_card.modulate = Color.WHITE
		_par_b_card.modulate = Color.WHITE
		_par_a_card.scale = Vector2.ONE
		_par_b_card.scale = Vector2.ONE
		_par_a_card.position = center + Vector2(-152.0, -56.0)
		_par_b_card.position = center + Vector2(40.0, -56.0)
		_fusion_box.scale = Vector2.ONE
		_fusion_box.modulate = Color.WHITE
		_aura_strength = 0.30
		_aura_radius = 150.0
		_rays_alpha = 0.0
	elif phase_name == "wobble":
		_phase = Phase.WOBBLE
		_stage_backdrop.color = Color(0.03, 0.015, 0.08, 0.58)
		_set_stage_vis(true, false, true)
		_capsule_pivot.scale = Vector2(1.06, 0.95)
		_capsule_pivot.rotation_degrees = -14.0
		_screen_glow = 0.65
		_crack_progress = 0.0
		_aura_strength = 0.54
		_aura_radius = 195.0
		_rays_alpha = 0.0
		_spawn_burst(center, 18, 175.0)
		for _step in range(8):
			_step_particles(0.03)
	elif phase_name == "glow":
		_phase = Phase.GLOW
		_stage_backdrop.color = Color(0.025, 0.012, 0.07, 0.68)
		_set_stage_vis(true, false, true)
		_capsule_pivot.scale = Vector2(1.14, 1.14)
		_capsule_pivot.rotation_degrees = 0.0
		_screen_glow = 1.0
		_crack_progress = 0.88
		var soft: float = _soft_factor()
		_aura_strength = (0.95 if _rarity >= 4 else 0.82) * soft
		_aura_radius = 290.0 if _rarity >= 4 else 235.0
		_rays_alpha = (0.72 if _rarity >= 4 else 0.0) * soft
		_rays_angle = 0.35
		_spawn_burst(center, MAX_PARTICLES if _rarity >= 4 else 22, 240.0)
		for _step in range(10):
			_step_particles(0.03)
	else:
		_enter_final(true)
		_spawn_burst(center, 22, 240.0)
		for _step in range(10):
			_step_particles(0.03)
	if is_instance_valid(_capsule_canvas):
		_capsule_canvas.queue_redraw()
	if is_instance_valid(_fx_canvas):
		_fx_canvas.queue_redraw()
	set_process(false)


func close() -> void:
	if not visible:
		return
	_phase = Phase.IDLE
	_clear_particles()
	_stage_root.position = Vector2.ZERO
	_flash_alpha = 0.0
	_flash_fading = false
	_flash_rect.modulate = Color(1.0, 1.0, 1.0, 0.0)
	_rays_alpha = 0.0
	_aura_strength = 0.0
	set_process(false)
	visible = false
	closed.emit()


func is_open() -> bool:
	return visible


func handle_back() -> bool:
	if not visible:
		return false
	close()
	return true


func set_compact(on: bool) -> void:
	if _compact == on:
		return
	_compact = on
	_apply_compact()
	if visible:
		_sync_layout()


func refresh_team_and_custard(breed_cost: int) -> void:
	_breed_cost = breed_cost
	if is_node_ready() and not _child.is_empty():
		_update_action_buttons()


func _set_stage_vis(anim_on: bool, parents_on: bool, capsule_on: bool) -> void:
	_anim_stage.visible = anim_on
	_result_center.visible = not anim_on
	_par_a_card.visible = parents_on
	_par_b_card.visible = parents_on
	_fusion_box.visible = parents_on
	_capsule_pivot.visible = capsule_on


func _tick_converge() -> void:
	var vp: Vector2 = _viewport_size()
	var center: Vector2 = vp * 0.5
	var p_sz: Vector2 = _par_a_card.size
	var offset_x: float = minf(210.0, vp.x * 0.24)
	var t: float = _phase_t

	if t < 0.52:
		var u: float = clampf(t / 0.48, 0.0, 1.0)
		var e: float = 1.0 - pow(1.0 - u, 3.0)
		var a: float = clampf(t / 0.18, 0.0, 1.0)
		var sc: float = lerpf(0.85, 1.0, clampf(t / 0.24, 0.0, 1.0))
		_par_a_card.modulate = Color(1.0, 1.0, 1.0, a)
		_par_b_card.modulate = Color(1.0, 1.0, 1.0, a)
		_par_a_card.scale = Vector2(sc, sc)
		_par_b_card.scale = Vector2(sc, sc)
		_par_a_card.position = Vector2(
			lerpf(center.x - offset_x - p_sz.x * 0.5, center.x - p_sz.x - 36.0, e),
			center.y - p_sz.y * 0.5
		)
		_par_b_card.position = Vector2(
			lerpf(center.x + offset_x - p_sz.x * 0.5, center.x + 36.0, e),
			center.y - p_sz.y * 0.5
		)
		var fu: float = clampf((t - 0.12) / 0.30, 0.0, 1.0)
		var fsc: float = _ease_back_out(fu, 0.2, 1.15)
		_fusion_box.scale = Vector2(fsc, fsc)
		_fusion_box.modulate = Color(1.0, 1.0, 1.0, clampf(fu * 1.4, 0.0, 1.0))
		_aura_strength = 0.25 * fu
		_aura_radius = 150.0
	elif t < CONVERGE_DUR:
		var u: float = clampf((t - 0.52) / (CONVERGE_DUR - 0.52), 0.0, 1.0)
		var e: float = u * u * u
		var cx: float = center.x - p_sz.x * 0.5
		_par_a_card.position = Vector2(lerpf(center.x - p_sz.x - 36.0, cx, e), center.y - p_sz.y * 0.5)
		_par_b_card.position = Vector2(lerpf(center.x + 36.0, cx, e), center.y - p_sz.y * 0.5)
		var a: float = 1.0 - clampf(u * 1.25, 0.0, 1.0)
		_par_a_card.modulate = Color(1.0, 1.0, 1.0, a)
		_par_b_card.modulate = Color(1.0, 1.0, 1.0, a)
		var fsc: float = lerpf(1.15, 1.48, u)
		_fusion_box.scale = Vector2(fsc, fsc)
		_fusion_box.modulate = Color(1.0, 1.0, 1.0, a)
		_aura_strength = lerpf(0.25, 0.42, u)
	else:
		_set_stage_vis(true, false, true)
		_capsule_pivot.scale = Vector2(0.2, 0.2)
		_capsule_pivot.rotation_degrees = 0.0
		_phase = Phase.WOBBLE
		_phase_t = 0.0
		_last_wobble_beat = -1
		_screen_glow = 0.42
		_crack_progress = 0.0
		_spawn_burst(center, 12, 130.0)


func _tick_wobble() -> void:
	var center: Vector2 = _viewport_center()
	var beat_dur: float = WOBBLE_BEAT_DUR if _rarity <= 2 else (WOBBLE_BEAT_DUR + 0.05)
	var total_dur: float = WOBBLE_POP_DUR + beat_dur * 3.0
	var t: float = _phase_t

	if t < WOBBLE_POP_DUR:
		var u: float = clampf(t / WOBBLE_POP_DUR, 0.0, 1.0)
		var sc: float = _ease_back_out(u, 0.2, 1.0)
		_capsule_pivot.scale = Vector2(sc, sc)
		_capsule_pivot.rotation_degrees = 0.0
		_aura_strength = lerpf(0.32, 0.42, u)
		_aura_radius = 165.0
		return

	if t >= total_dur:
		_capsule_pivot.rotation_degrees = 0.0
		_capsule_pivot.scale = Vector2.ONE
		_phase = Phase.GLOW
		_phase_t = 0.0
		var hi_rar: bool = _rarity >= 4
		_flash_rect.color = _rarity_col.lerp(Color.WHITE, 0.65 if hi_rar else 0.45)
		if hi_rar:
			_shake_trauma = 0.68 * Settings.shake_scale()
		_spawn_burst(center, MAX_PARTICLES if hi_rar else 18, 220.0 if hi_rar else 160.0)
		return

	var wt: float = t - WOBBLE_POP_DUR
	var beat: int = mini(2, int(wt / beat_dur))
	var local_u: float = clampf((wt - float(beat) * beat_dur) / beat_dur, 0.0, 1.0)
	if beat != _last_wobble_beat:
		_last_wobble_beat = beat
		if _rarity >= 4:
			_shake_trauma = minf(1.0, (0.26 + float(beat) * 0.14) * Settings.shake_scale())
		_spawn_burst(center, 6 + _rarity * 2, 125.0 + float(beat) * 32.0)

	var base_deg: float = 8.0 + float(_rarity - 1) * 4.2
	var base_stretch: float = 0.035 + float(_rarity - 1) * 0.028
	var mult: float = 0.82 + float(beat) * 0.22
	var deg: float = base_deg * mult * (0.62 if Settings.reduce_shake else 1.0)
	var env: float = sin(local_u * PI)
	var wave: float = sin(local_u * TAU)
	_capsule_pivot.rotation_degrees = -deg * wave * env
	var sx: float = 1.0 + base_stretch * mult * absf(wave) * env
	_capsule_pivot.scale = Vector2(sx, 1.0 / sx)
	_screen_glow = 0.48 + float(beat) * 0.14 + 0.10 * env
	_crack_progress = 0.14 * float(beat) if _rarity >= 3 else 0.0
	_aura_strength = (0.42 + float(beat + 1) * 0.12) * _soft_factor()
	_aura_radius = 180.0 + float(beat) * 24.0


func _tick_glow() -> void:
	var hi_rar: bool = _rarity >= 4
	var glow_dur: float = 0.76 if hi_rar else 0.48
	var soft: float = _soft_factor()
	var t: float = _phase_t

	if t < glow_dur:
		var u: float = clampf(t / glow_dur, 0.0, 1.0)
		var sc: float = lerpf(1.0, 1.22 if hi_rar else 1.14, u * u)
		_capsule_pivot.scale = Vector2(sc, sc)
		_capsule_pivot.rotation_degrees = sin(t * 42.0) * (3.5 if hi_rar else 1.5) * u * soft
		_screen_glow = lerpf(0.75, 1.0, u)
		_crack_progress = lerpf(0.20, 1.0, u)
		_aura_strength = lerpf(0.65, 1.0 if hi_rar else 0.82, u) * soft
		_aura_radius = lerpf(210.0, 310.0 if hi_rar else 240.0, u)
		if hi_rar:
			_rays_alpha = lerpf(0.0, 0.72, clampf(u * 1.3, 0.0, 1.0)) * soft
		return

	var ft: float = t - glow_dur
	var flash_peak: float = (0.82 if hi_rar else 0.34) * (
		Settings.shake_scale() if Settings.reduce_shake else 1.0
	)
	if ft < FLASH_IN_DUR:
		_flash_alpha = lerpf(0.0, flash_peak, clampf(ft / FLASH_IN_DUR, 0.0, 1.0))
		_flash_rect.modulate = Color(1.0, 1.0, 1.0, _flash_alpha)
		return

	_flash_alpha = flash_peak
	_flash_rect.modulate = Color(1.0, 1.0, 1.0, _flash_alpha)
	_enter_final(false)


func _enter_final(instant: bool) -> void:
	_phase = Phase.FINAL
	_phase_t = 0.0
	_set_stage_vis(false, false, false)
	_stage_root.position = Vector2.ZERO
	_stage_backdrop.color = Color(0.03, 0.015, 0.08, 0.42)
	var soft: float = _soft_factor()
	_aura_strength = (0.52 if _rarity >= 4 else 0.28) * soft
	_aura_radius = 270.0 if _rarity >= 4 else 200.0
	_rays_alpha = (0.28 if _rarity >= 5 else (0.22 if _rarity == 4 else 0.0)) * soft

	if _child_view.visible:
		_child_view.show_creature(_child, 1.0)
		_child_view.play("happy")

	if not instant:
		if bool(_child.get("supreme", false)) or _rarity >= 5:
			Settings.vibrate(40)
		_spawn_burst(_viewport_center(), MAX_PARTICLES if _rarity >= 4 else 22, 260.0)
		_flash_fading = _flash_alpha > 0.001
		_card_pop_t = 0.0
		_result_card.pivot_offset = _result_card.size * 0.5
		_result_card.scale = Vector2(0.86, 0.86)
		_result_card.modulate = Color(1.0, 1.0, 1.0, 0.0)
		set_process(true)
	else:
		_flash_alpha = 0.0
		_flash_fading = false
		_flash_rect.modulate = Color(1.0, 1.0, 1.0, 0.0)
		_card_pop_t = 1.0
		_result_card.scale = Vector2.ONE
		_result_card.modulate = Color.WHITE
		set_process(_rays_alpha > 0.005 or _particles_alive > 0)

	if is_instance_valid(_fx_canvas):
		_fx_canvas.queue_redraw()


func _draw_fx(canvas: Control) -> void:
	var sz: Vector2 = canvas.size
	if sz.x <= 4.0 or sz.y <= 4.0:
		return
	var center: Vector2 = sz * 0.5
	var half_diag: float = sz.length() * 0.5

	if _rays_alpha > 0.005:
		var rc: Color = _rarity_col.lerp(Color.WHITE, 0.25)
		_draw_ray_ring(
			canvas, center, PRIMARY_RAYS, half_diag * 0.62, _rays_angle, 0.20,
			rc, _rays_alpha * 0.55
		)
		var rc2: Color = _rarity_col.lerp(Color.WHITE, 0.45)
		_draw_ray_ring(
			canvas, center, SECONDARY_RAYS, half_diag * 0.48, -_rays_angle * 0.65 + 0.16, 0.12,
			rc2, _rays_alpha * 0.38
		)

	if _aura_strength > 0.005 and _bloom_tex != null:
		var pulse: float = 1.0 + 0.04 * sin(_fx_time * 4.5)
		var r_out: float = _aura_radius * pulse
		var out_rect := Rect2(center - Vector2(r_out, r_out), Vector2(r_out * 2.0, r_out * 2.0))
		canvas.draw_texture_rect(
			_bloom_tex, out_rect, false,
			Color(_rarity_col.r, _rarity_col.g, _rarity_col.b, _aura_strength * 0.65)
		)
		var r_in: float = r_out * 0.52
		var in_rect := Rect2(center - Vector2(r_in, r_in), Vector2(r_in * 2.0, r_in * 2.0))
		var core_c: Color = _rarity_col.lerp(Color.WHITE, 0.62)
		core_c.a = _aura_strength * 0.58
		canvas.draw_texture_rect(_bloom_tex, in_rect, false, core_c)

		if _phase == Phase.WOBBLE or _phase == Phase.GLOW:
			var ring_r: float = (84.0 if _compact else 104.0) * pulse
			var ring_col: Color = _rarity_col.lerp(Color.WHITE, 0.42)
			ring_col.a = _aura_strength * 0.55
			canvas.draw_arc(center, ring_r, 0.0, TAU, 48, ring_col, 2.5, true)

	if _particles_alive > 0:
		for i in range(MAX_PARTICLES):
			var life: float = _p_life[i]
			if life <= 0.0:
				continue
			var frac: float = clampf(life / maxf(_p_max_life[i], 0.01), 0.0, 1.0)
			var c: Color = _p_col[i]
			c.a = frac * 0.90
			canvas.draw_circle(_p_pos[i], _p_size[i] * (0.35 + 0.65 * frac), c)


func _draw_ray_ring(
	canvas: Control, center: Vector2, count: int, ray_len: float,
	base_angle: float, width_frac: float, col: Color, peak_alpha: float,
) -> void:
	var half_w: float = (TAU / float(count)) * width_frac
	_ray_cols[0] = Color(col.r, col.g, col.b, peak_alpha)
	_ray_cols[1] = Color(col.r, col.g, col.b, 0.0)
	_ray_cols[2] = Color(col.r, col.g, col.b, 0.0)
	for i in range(count):
		var ang: float = base_angle + TAU * float(i) / float(count)
		_ray_poly[0] = center
		_ray_poly[1] = center + Vector2(cos(ang - half_w), sin(ang - half_w)) * ray_len
		_ray_poly[2] = center + Vector2(cos(ang + half_w), sin(ang + half_w)) * ray_len
		canvas.draw_polygon(_ray_poly, _ray_cols)


func _draw_tv_egg_capsule(canvas: Control) -> void:
	var sz: Vector2 = canvas.size
	if sz.x <= 8.0 or sz.y <= 8.0:
		return
	var cx: float = sz.x * 0.5
	var cy: float = sz.y * 0.58
	var rx: float = sz.x * 0.37
	var ry: float = sz.y * 0.37
	var outline_c: Color = UiTokens.OUTLINE
	var line_w: float = maxf(3.0, sz.x * 0.028)

	# 1) Cute Teletubby loop antenna on top
	var top_y: float = cy - ry * 0.94
	var stem_top := Vector2(cx, top_y - ry * 0.26)
	var loop_c := Vector2(cx, stem_top.y - ry * 0.22)
	var loop_r: float = rx * 0.24
	var ant_fill: Color = Color("#d8c2ff").lerp(_rarity_col, 0.30)
	canvas.draw_line(Vector2(cx, top_y + 4.0), stem_top, outline_c, line_w * 2.1, true)
	canvas.draw_line(Vector2(cx, top_y + 4.0), stem_top, ant_fill, line_w * 1.15, true)
	canvas.draw_circle(loop_c, loop_r + line_w * 0.65, outline_c)
	canvas.draw_circle(loop_c, loop_r, ant_fill)
	canvas.draw_circle(loop_c, loop_r * 0.54, _rarity_col.lerp(Color.WHITE, 0.35 * _screen_glow))

	# 2) Plush side ear-nubs
	var ear_y: float = cy - ry * 0.14
	var ear_r: float = rx * 0.21
	for side: float in [-1.0, 1.0]:
		var ep := Vector2(cx + side * rx * 0.92, ear_y)
		canvas.draw_circle(ep, ear_r + line_w * 0.55, outline_c)
		canvas.draw_circle(ep, ear_r, Color("#d7c4ff"))
		canvas.draw_circle(ep + Vector2(-side * ear_r * 0.15, 0.0), ear_r * 0.55, Color("#f2d0e6"))

	# 3) Rounded egg shell with cel shade + specular highlight + outline
	var shell_col: Color = Color("#efe5ff").lerp(_rarity_col, 0.12 + 0.14 * _screen_glow)
	var shade_col: Color = shell_col.darkened(0.18)
	for i in range(EGG_PTS):
		var a: float = TAU * float(i) / float(EGG_PTS)
		var sy: float = sin(a)
		var wmod: float = 0.88 if sy < 0.0 else 1.04
		var pt := Vector2(cx + cos(a) * rx * wmod, cy + sy * ry)
		_egg_poly[i] = pt
		_egg_outline[i] = pt
	_egg_outline[EGG_PTS] = _egg_poly[0]

	canvas.draw_colored_polygon(_egg_poly, shell_col)
	canvas.draw_arc(
		Vector2(cx + rx * 0.04, cy + ry * 0.05), rx * 0.80, 0.15, 2.35, 20,
		Color(shade_col.r, shade_col.g, shade_col.b, 0.45), rx * 0.22, true
	)
	canvas.draw_circle(Vector2(cx - rx * 0.34, cy - ry * 0.46), rx * 0.16, Color(1, 1, 1, 0.52))
	canvas.draw_circle(Vector2(cx - rx * 0.44, cy - ry * 0.26), rx * 0.07, Color(1, 1, 1, 0.45))
	canvas.draw_polyline(_egg_outline, outline_c, line_w * 1.25, true)

	# 4) Glowing cracks during Phase 3 GLOW
	if _crack_progress > 0.02:
		var glow_c: Color = Color(_rarity_col.r, _rarity_col.g, _rarity_col.b, _crack_progress * 0.55)
		var core_c: Color = _rarity_col.lerp(Color.WHITE, 0.65)
		core_c.a = clampf(_crack_progress * 1.15, 0.0, 1.0)
		for pair_v in CRACK_VECS:
			var pair: Array = pair_v
			var orig: Vector2 = pair[0]
			var dir_v: Vector2 = pair[1]
			var p0 := Vector2(cx + rx * orig.x, cy + ry * orig.y)
			var p1 := Vector2(
				cx + rx * (orig.x + dir_v.x * _crack_progress),
				cy + ry * (orig.y + dir_v.y * _crack_progress)
			)
			canvas.draw_line(p0, p1, glow_c, 6.0, true)
			canvas.draw_line(p0, p1, core_c, 2.8, true)

	# 5) Teletubby Belly TV Screen + glowing rarity window + 4-point star
	var tv_w: float = rx * 1.12
	var tv_h: float = ry * 0.78
	var tv_rect := Rect2(cx - tv_w * 0.5, cy - tv_h * 0.34, tv_w, tv_h)
	_bezel_sb.bg_color = Color("#d4d8eb")
	_bezel_sb.border_color = outline_c
	_bezel_sb.set_border_width_all(int(maxf(2.0, line_w * 0.9)))
	_bezel_sb.set_corner_radius_all(int(tv_h * 0.24))
	_bezel_sb.anti_aliasing = true
	canvas.draw_style_box(_bezel_sb, tv_rect)

	var scr_rect: Rect2 = tv_rect.grow(-maxf(6.0, tv_w * 0.10))
	_scr_sb.bg_color = _rarity_col.lerp(Color.WHITE, 0.22 + 0.55 * _screen_glow)
	_scr_sb.border_color = _rarity_col.darkened(0.28)
	_scr_sb.set_border_width_all(2)
	_scr_sb.set_corner_radius_all(int(scr_rect.size.y * 0.22))
	_scr_sb.anti_aliasing = true
	canvas.draw_style_box(_scr_sb, scr_rect)

	var sc_c: Vector2 = scr_rect.get_center()
	var sr_out: float = minf(scr_rect.size.x, scr_rect.size.y) * (0.32 + 0.08 * _screen_glow)
	for k in range(8):
		var a: float = float(k) * PI * 0.25
		var r: float = sr_out if k % 2 == 0 else sr_out * 0.36
		_star_poly[k] = sc_c + Vector2(cos(a), sin(a)) * r
	canvas.draw_colored_polygon(_star_poly, Color(1.0, 1.0, 1.0, 0.78 + 0.22 * _screen_glow))
	canvas.draw_line(
		scr_rect.position + Vector2(scr_rect.size.x * 0.16, scr_rect.size.y * 0.22),
		scr_rect.position + Vector2(scr_rect.size.x * 0.38, scr_rect.size.y * 0.22),
		Color(1.0, 1.0, 1.0, 0.65), 2.5, true
	)


func _build_bloom_texture() -> GradientTexture2D:
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.24, 0.54, 1.0])
	grad.colors = PackedColorArray([
		Color(1, 1, 1, 1.0), Color(1, 1, 1, 0.52), Color(1, 1, 1, 0.14), Color(1, 1, 1, 0.0),
	])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.width = 128
	tex.height = 128
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	return tex


func _init_buffers() -> void:
	_p_pos.resize(MAX_PARTICLES)
	_p_vel.resize(MAX_PARTICLES)
	_p_life.resize(MAX_PARTICLES)
	_p_max_life.resize(MAX_PARTICLES)
	_p_size.resize(MAX_PARTICLES)
	_p_col.resize(MAX_PARTICLES)
	_egg_poly.resize(EGG_PTS)
	_egg_outline.resize(EGG_PTS + 1)
	_star_poly.resize(8)
	_clear_particles()


func _clear_particles() -> void:
	_particles_alive = 0
	for i in range(MAX_PARTICLES):
		_p_life[i] = 0.0


func _spawn_burst(origin: Vector2, count: int, speed: float) -> void:
	var n: int = mini(count, MAX_PARTICLES)
	var spawned: int = 0
	for i in range(MAX_PARTICLES):
		if spawned >= n:
			break
		if _p_life[i] > 0.0 and spawned + _particles_alive < MAX_PARTICLES:
			continue
		var ang: float = (TAU * float(spawned) / float(maxi(n, 1))) + randf_range(-0.22, 0.22)
		var spd: float = speed * randf_range(0.45, 1.15)
		_p_pos[i] = origin + Vector2(cos(ang), sin(ang)) * randf_range(10.0, 28.0)
		_p_vel[i] = Vector2(cos(ang), sin(ang)) * spd
		var max_l: float = randf_range(0.55, 1.05)
		_p_life[i] = max_l
		_p_max_life[i] = max_l
		_p_size[i] = randf_range(3.5, 7.2)
		_p_col[i] = _rarity_col.lerp(Color.WHITE, randf_range(0.20, 0.70))
		spawned += 1
	_particles_alive = mini(MAX_PARTICLES, _particles_alive + spawned)


func _step_particles(dt: float) -> void:
	var alive: int = 0
	for i in range(MAX_PARTICLES):
		var life: float = _p_life[i]
		if life <= 0.0:
			continue
		life -= dt
		_p_life[i] = life
		if life > 0.0:
			alive += 1
			var vel: Vector2 = _p_vel[i]
			vel.y += 120.0 * dt
			vel *= maxf(0.0, 1.0 - dt * 1.4)
			_p_vel[i] = vel
			_p_pos[i] = _p_pos[i] + vel * dt
	_particles_alive = alive


func _bind_parent_portraits() -> void:
	if not _parent_a.is_empty():
		var ra: int = clampi(int(_parent_a.get("rar", 1)), 1, 5)
		_par_a_card.theme_type_variation = StringName("CardPanelR%d" % ra)
		Portraits.bind_portrait(_par_a_tex, _parent_a, 128)
	if not _parent_b.is_empty():
		var rb: int = clampi(int(_parent_b.get("rar", 1)), 1, 5)
		_par_b_card.theme_type_variation = StringName("CardPanelR%d" % rb)
		Portraits.bind_portrait(_par_b_tex, _parent_b, 128)


func _populate_result_card() -> void:
	var rar: int = _rarity
	var is_sup: bool = bool(_child.get("supreme", false))
	var tier_i: int = clampi(int(_child.get("tier", 1)), 0, 4)
	var lvl: int = int(_child.get("lvl", 1))
	var rar_cfg: Dictionary = GameData.RARITIES.get(rar, GameData.RARITIES[1])

	_result_card.theme_type_variation = StringName("CardPanelR%d" % rar)
	if is_sup or rar == 5:
		_celebration_lbl.text = "ВЫСШАЯ ЛЕГЕНДА!"
		_celebration_lbl.theme_type_variation = &"NameLabelR5"
	elif rar == 4:
		_celebration_lbl.text = "ЛЕГЕНДАРНЫЙ ГЕРОЙ!"
		_celebration_lbl.theme_type_variation = &"NameLabelR4"
	else:
		_celebration_lbl.text = "Новый персонаж!"
		_celebration_lbl.theme_type_variation = &"TitleLabel"

	_name_lbl.theme_type_variation = StringName("NameLabelR%d" % rar)
	_name_lbl.text = GameData.display_name(_child)
	_rar_plate.theme_type_variation = StringName("RarityPlateR%d" % rar)
	_rar_icon.texture = UiIcons.rarity(rar)
	_rar_lbl.text = str(rar_cfg["n"])
	_stars.set_rarity(rar)
	_stars.set_star_size(18 if _compact else 20)
	_meta_lbl.text = "Ступень %s · Ур. %d" % [ROMAN[tier_i], lvl]

	_clear_children(_els_flow)
	var e1: int = int(_child.get("e1", 0))
	var e2: int = int(_child.get("e2", e1))
	var els: Array[int] = [e1] if e2 == e1 else [e1, e2]
	for el_i: int in els:
		var chip: IconChip = ICON_CHIP_SCENE.instantiate() as IconChip
		var ename: String = str(GameData.ELEMENTS[el_i]["n"])
		chip.set_icon_size(18)
		chip.setup(
			UiIcons.element(el_i), ename, "Стихия: " + ename,
			StringName("ElementChip_" + UiTokens.element_id(el_i))
		)
		_els_flow.add_child(chip)

	_clear_children(_muts_flow)
	var muts: Array = _child.get("muts", [])
	_muts_title.text = "Без мутаций" if muts.is_empty() else "Мутации:"
	_muts_flow.visible = not muts.is_empty()
	for m_v in muts:
		var m_id: String = str(m_v)
		var m_cfg: Dictionary = _find_by_id(GameData.MUTATIONS, m_id)
		var m_name: String = str(m_cfg.get("n", m_id))
		var m_desc: String = str(m_cfg.get("d", ""))
		var chip: IconChip = ICON_CHIP_SCENE.instantiate() as IconChip
		chip.set_icon_size(18)
		chip.setup(
			UiIcons.get_icon("mutation"), m_name,
			"%s: %s" % [m_name, m_desc] if m_desc != "" else m_name, &"ChipPanel"
		)
		chip.set_clickable(true)
		_muts_flow.add_child(chip)

	var pass_d: Dictionary = _child.get("pass", {})
	var mega_id: String = str(pass_d.get("m", ""))
	if is_sup and mega_id != "":
		var mega_cfg: Dictionary = _find_by_id(GameData.PASS_MEGA, mega_id)
		var mp_name: String = str(mega_cfg.get("n", ""))
		_mega_lbl.visible = mp_name != ""
		if mp_name != "":
			_mega_lbl.text = "Мега-пассивка: %s" % mp_name
			_mega_lbl.tooltip_text = str(mega_cfg.get("d", ""))
	else:
		_mega_lbl.visible = false

	var art_path: String = str(_child.get("art", ""))
	var show_art: bool = is_sup and art_path != "" and ResourceLoader.exists(art_path)
	if show_art:
		var tex: Texture2D = load(art_path) as Texture2D
		if tex != null:
			_art_rect.texture = tex
			_art_rect.material = holo_mat
			_art_rect.visible = true
			_child_view.visible = false
			_showcase_frame.theme_type_variation = &"CardPanelR5"
		else:
			show_art = false
	if not show_art:
		_art_rect.visible = false
		_art_rect.material = null
		_child_view.visible = true
		_showcase_frame.theme_type_variation = &"ShowcasePanel"

	_update_action_buttons()


func _clear_children(box: Node) -> void:
	for c in box.get_children():
		box.remove_child(c)
		c.queue_free()


func _find_by_id(arr: Array, item_id: String) -> Dictionary:
	for item_v in arr:
		var d: Dictionary = item_v
		if str(d["id"]) == item_id:
			return d
	return {}


func _update_action_buttons() -> void:
	var uid: int = int(_child.get("uid", -1))
	var in_team: bool = uid >= 0 and GameData.is_in_team(uid)
	var team_full: bool = GameData.team.size() >= GameData.TEAM_SIZE
	if in_team:
		_team_btn.disabled = true
		_team_btn.text = "В команде"
		_team_btn.icon = UltButton.sized_icon(UiIcons.get_icon("check"), 22)
		_team_btn.tooltip_text = "Персонаж уже в команде"
	elif team_full:
		_team_btn.disabled = true
		_team_btn.text = "Команда заполнена"
		_team_btn.icon = UltButton.sized_icon(UiIcons.get_icon("team"), 22)
		_team_btn.tooltip_text = "Убери кого-то из команды в Супердоме"
	else:
		_team_btn.disabled = false
		_team_btn.text = "В команду"
		_team_btn.icon = UltButton.sized_icon(UiIcons.get_icon("team"), 22)
		_team_btn.tooltip_text = "Добавить в боевую команду"

	var short: int = maxi(0, _breed_cost - GameData.custard)
	if short > 0:
		_again_btn.disabled = true
		_again_btn.text = "Не хватает %d" % short
		_again_btn.tooltip_text = (
			"Для повторного скрещивания нужно %d пузи-крема (не хватает %d)" % [_breed_cost, short]
		)
	else:
		_again_btn.disabled = false
		_again_btn.text = "Ещё раз (%d)" % _breed_cost
		_again_btn.tooltip_text = "Скрестить тех же родителей ещё раз"


func _apply_theme() -> void:
	var th: Theme = UiWindow.get_theme_for_mode(GameData.night_mode)
	if th != null:
		theme = th


func _on_night_mode_changed(_is_night: bool) -> void:
	_apply_theme()


func _on_team_pressed() -> void:
	var uid: int = int(_child.get("uid", -1))
	if uid >= 0:
		GameData.team_add(uid)
		_update_action_buttons()


func _on_view_pressed() -> void:
	var uid: int = int(_child.get("uid", -1))
	close()
	if uid >= 0:
		view_creature_requested.emit(uid)


func _on_again_pressed() -> void:
	breed_again_requested.emit()


func _on_resized() -> void:
	if visible:
		_sync_layout()


func _sync_layout() -> void:
	if not is_node_ready():
		return
	var vp: Vector2 = _viewport_size()
	if vp.x <= 0.0 or vp.y <= 0.0:
		return
	var pad_x: float = 24.0 if _compact else 64.0
	var max_w: float = minf(760.0 if not _compact else 740.0, maxf(320.0, vp.x - pad_x))
	_result_card.custom_minimum_size = Vector2(max_w, 0.0)
	var sh_px: float = 176.0 if _compact else 248.0
	if vp.y < 520.0:
		sh_px = minf(sh_px, 152.0)
	_showcase_frame.custom_minimum_size = Vector2(sh_px, sh_px)
	var cap_w: float = 132.0 if _compact else 164.0
	var cap_h: float = 158.0 if _compact else 196.0
	_capsule_pivot.custom_minimum_size = Vector2(cap_w, cap_h)
	_capsule_pivot.size = Vector2(cap_w, cap_h)
	_capsule_pivot.pivot_offset = Vector2(cap_w * 0.5, cap_h * 0.56)
	_capsule_pivot.position = vp * 0.5 - _capsule_pivot.pivot_offset
	_fusion_box.position = vp * 0.5 - _fusion_box.size * 0.5


func _apply_compact() -> void:
	if not is_node_ready():
		return
	var btn_h: float = float(UiTokens.TOUCH_MIN_COMPACT if _compact else UiTokens.TOUCH_MIN)
	_close_btn.custom_minimum_size = Vector2(btn_h, btn_h)
	_team_btn.custom_minimum_size = Vector2(0.0, btn_h)
	_view_btn.custom_minimum_size = Vector2(0.0, btn_h)
	_again_btn.custom_minimum_size = Vector2(0.0, btn_h)
	_body_row.add_theme_constant_override("separation", 12 if _compact else 16)
	_sync_layout()


func _viewport_size() -> Vector2:
	return size if (size.x > 1.0 and size.y > 1.0) else get_viewport_rect().size


func _viewport_center() -> Vector2:
	return _viewport_size() * 0.5


func _soft_factor() -> float:
	return 0.62 if Settings.reduce_shake else 1.0


func _ease_back_out(u: float, from_v: float, to_v: float) -> float:
	var c1: float = 1.70158
	var k: float = 1.0 + (c1 + 1.0) * pow(u - 1.0, 3.0) + c1 * pow(u - 1.0, 2.0)
	return lerpf(from_v, to_v, k)


class _RevealFxCanvas extends Control:
	var owner_overlay: RevealOverlay

	func _draw() -> void:
		if is_instance_valid(owner_overlay):
			owner_overlay._draw_fx(self)


class _TvEggCapsuleCanvas extends Control:
	var owner_overlay: RevealOverlay

	func _draw() -> void:
		if is_instance_valid(owner_overlay):
			owner_overlay._draw_tv_egg_capsule(self)
