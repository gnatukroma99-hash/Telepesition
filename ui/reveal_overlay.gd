class_name RevealOverlay
extends PanelContainer
## Lab breeding reveal sequence (2.5-3.6 s, click/Space skips to the final card):
## 1) parents slide together with heart/DNA emblem;
## 2) on-brand Teletubby TV-egg capsule (antenna + glowing belly screen) wobbles 3 times;
## 3) rarity glow + cracks + additive radial-falloff rays & bloom (+ flash for R4/R5);
## 4) opens into child CreatureView (play happy) or holo art for Supreme Legend.
## Pure _process state machine: zero Tweens, zero coroutines, zero per-frame allocations, 0 leaks.
## Procedural canvas FX & capsule drawing live in RevealFx (ui/reveal_fx.gd).

signal view_creature_requested(uid: int)
signal breed_again_requested
signal closed

enum Phase { IDLE, CONVERGE, WOBBLE, GLOW, FINAL }

const ICON_CHIP_SCENE: PackedScene = preload("res://ui/icon_chip.tscn")
const ROMAN: Array[String] = ["0", "I", "II", "III", "IV"]
const SKIP_ARM_SEC: float = 0.08
const CONVERGE_DUR: float = 0.82
const WOBBLE_POP_DUR: float = 0.22
const WOBBLE_BEAT_DUR: float = 0.34
const FLASH_IN_DUR: float = 0.10
const FLASH_OUT_DUR: float = 0.36
const CARD_POP_DUR: float = 0.24
const RESUME_SKIP_FRAMES: int = 2

var holo_mat: ShaderMaterial

var _phase: int = Phase.IDLE
var _phase_t: float = 0.0
var _seq_elapsed: float = 0.0
var _last_wobble_beat: int = -1
var _flash_alpha: float = 0.0
var _flash_fading: bool = false
var _card_pop_t: float = 1.0
var _shake_trauma: float = 0.0
var _child: Dictionary = {}
var _parent_a: Dictionary = {}
var _parent_b: Dictionary = {}
var _breed_cost: int = 25
var _rarity: int = 1
var _rarity_col: Color = Color.WHITE
var _compact: bool = false
var _app_paused: bool = false
var _resume_skip_frames: int = 0
var _was_processing_before_pause: bool = false

var _fx: RevealFx
var _child_view: CreatureView
var _art_card: ArtCard

@onready var _stage_root: Control = $StageRoot
@onready var _stage_backdrop: ColorRect = $StageRoot/StageBackdrop
@onready var _anim_stage: Control = $StageRoot/AnimStage
@onready var _par_a_card: PanelContainer = $StageRoot/AnimStage/ParentAFrame
@onready var _par_a_tex: TextureRect = $StageRoot/AnimStage/ParentAFrame/Portrait
@onready var _par_b_card: PanelContainer = $StageRoot/AnimStage/ParentBFrame
@onready var _par_b_tex: TextureRect = $StageRoot/AnimStage/ParentBFrame/Portrait
@onready var _fusion_box: Control = $StageRoot/AnimStage/FusionEmblem
@onready var _capsule_pivot: Control = $StageRoot/AnimStage/CapsulePivot
@onready var _skip_hint: Label = $StageRoot/AnimStage/SkipHint
@onready var _flash_rect: ColorRect = $StageRoot/FlashRect
@onready var _result_center: CenterContainer = $StageRoot/ResultCenter
@onready var _result_card: PanelContainer = $StageRoot/ResultCenter/RevealCard
@onready var _body_row: HBoxContainer = $StageRoot/ResultCenter/RevealCard/CardVBox/BodyRow
@onready var _showcase_frame: PanelContainer = _body_row.get_node("ShowcaseFrame") as PanelContainer
@onready var _celebration_lbl: Label = (
	_result_card.get_node("CardVBox/HeaderRow/CelebrationLabel") as Label
)
@onready var _close_btn: Button = _result_card.get_node("CardVBox/HeaderRow/CloseBtn") as Button
@onready var _info_vb: VBoxContainer = _body_row.get_node("InfoVBox") as VBoxContainer
@onready var _team_btn: Button = _result_card.get_node("CardVBox/ActionsRow/AddTeamBtn") as Button
@onready var _view_btn: Button = _result_card.get_node("CardVBox/ActionsRow/ViewBtn") as Button
@onready var _again_btn: Button = (
	_result_card.get_node("CardVBox/ActionsRow/BreedAgainBtn") as Button
)


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_process(false)

	_fx = RevealFx.new()
	_fx.attach(_stage_root.get_node("FxHost"), _capsule_pivot)

	var holder: Control = _showcase_frame.get_node("Holder") as Control
	_art_card = ArtCard.replace_slot(holder.get_node("SupremeArt") as TextureRect)
	_child_view = CreatureView.new()
	_child_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	holder.add_child(_child_view)
	holder.move_child(_child_view, 0)

	(_fusion_box.get_node("DnaIcon") as TextureRect).texture = UiIcons.get_icon("dna")
	(_fusion_box.get_node("HeartIcon") as TextureRect).texture = UiIcons.get_icon("heart")
	var btn_icons: Array = [
		[_close_btn, "close"], [_team_btn, "team"], [_view_btn, "eye"], [_again_btn, "retry"],
	]
	for pair_v in btn_icons:
		var pair: Array = pair_v
		(pair[0] as Button).icon = UltButton.sized_icon(UiIcons.get_icon(str(pair[1])), 22)
	_close_btn.pressed.connect(close)
	_team_btn.pressed.connect(_on_team_pressed)
	_view_btn.pressed.connect(_on_view_pressed)
	_again_btn.pressed.connect(breed_again_requested.emit)
	if not GameData.night_mode_changed.is_connected(_apply_theme):
		GameData.night_mode_changed.connect(_apply_theme)
	if not UiWindow.safe_margins_changed.is_connected(_on_safe_margins_changed):
		UiWindow.safe_margins_changed.connect(_on_safe_margins_changed)
	if not resized.is_connected(_sync_if_visible):
		resized.connect(_sync_if_visible)
	_apply_theme(GameData.night_mode)
	_apply_compact()


func _exit_tree() -> void:
	set_process(false)
	if GameData.night_mode_changed.is_connected(_apply_theme):
		GameData.night_mode_changed.disconnect(_apply_theme)
	if UiWindow.safe_margins_changed.is_connected(_on_safe_margins_changed):
		UiWindow.safe_margins_changed.disconnect(_on_safe_margins_changed)


func _input(event: InputEvent) -> void:
	if not visible or _app_paused or _seq_elapsed < SKIP_ARM_SEC:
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
	if not visible or _app_paused:
		set_process(false)
		return
	if _resume_skip_frames > 0:
		_resume_skip_frames -= 1
		return
	var dt: float = minf(delta, 0.05)
	_fx.fx_time += dt
	_seq_elapsed += dt
	_phase_t += dt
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
		_card_pop_t = minf(1.0, _card_pop_t + dt / CARD_POP_DUR)
		var sc: float = _ease_back_out(_card_pop_t, 0.86, 1.0)
		_result_card.pivot_offset = _result_card.size * 0.5
		_result_card.scale = Vector2(sc, sc)
		_result_card.modulate = Color(1.0, 1.0, 1.0, clampf(_card_pop_t / 0.72, 0.0, 1.0))

	if _flash_fading and _flash_alpha > 0.001:
		_flash_alpha = maxf(0.0, _flash_alpha - dt / FLASH_OUT_DUR)
		_flash_rect.modulate = Color(1.0, 1.0, 1.0, _flash_alpha)
		_flash_fading = _flash_alpha > 0.001

	if _fx.rays_alpha > 0.005:
		var spd: float = 0.14 if _phase == Phase.FINAL else (0.44 if _rarity >= 5 else 0.34)
		_fx.rays_angle += dt * spd
		need_fx = true
	if _fx.aura_strength > 0.005:
		need_fx = true

	if _shake_trauma > 0.001:
		_shake_trauma = maxf(0.0, _shake_trauma - dt * 2.4)
		var mag: float = 13.0 * _shake_trauma * _shake_trauma * Settings.shake_scale()
		_stage_root.position = Vector2(
			sin(_fx.fx_time * 58.0) * mag, cos(_fx.fx_time * 73.0) * mag * 0.7
		)
	elif _stage_root.position != Vector2.ZERO:
		_stage_root.position = Vector2.ZERO

	if _fx.has_particles():
		_fx.step_particles(dt)
		need_fx = true
	_fx.queue_redraw(need_fx, need_cap)

	if (
		_phase == Phase.FINAL and _card_pop_t >= 1.0 and not _flash_fading
		and not _fx.has_particles() and _fx.rays_alpha <= 0.005 and _shake_trauma <= 0.001
	):
		set_process(false)


func show_reveal(
	child: Dictionary, parent_a: Dictionary, parent_b: Dictionary,
	breed_cost: int, instant: bool = false,
) -> void:
	_child = child
	_parent_a = parent_a
	_parent_b = parent_b
	_breed_cost = breed_cost
	_rarity = clampi(int(child.get("rar", 1)), 1, 5)
	_rarity_col = UiTokens.rarity_color(_rarity)
	_fx.rarity_col = _rarity_col

	_app_paused = false
	_resume_skip_frames = 0
	_was_processing_before_pause = false
	_apply_theme(GameData.night_mode)
	_reset_fx_state()
	_populate_result_card()
	_bind_parent_portraits()
	visible = true
	_sync_layout()

	if instant:
		_play_reveal_sound()
		_enter_final(true)
		return
	_stage_backdrop.color = Color(0.03, 0.015, 0.08, 0.56)
	_set_stage_vis(true, true, false)
	_phase = Phase.CONVERGE
	_fx.show_ring = false
	_tick_converge()
	set_process(true)


func skip_to_result() -> void:
	if visible and _phase != Phase.FINAL and _phase != Phase.IDLE:
		_enter_final(false)


func set_shot_phase(phase_name: String) -> void:
	if not visible:
		return
	_sync_layout()
	var center: Vector2 = _safe_center()
	_reset_fx_state()
	if phase_name == "converge":
		_phase = Phase.CONVERGE
		_fx.show_ring = false
		_stage_backdrop.color = Color(0.03, 0.015, 0.08, 0.56)
		_set_stage_vis(true, true, false)
		for card: PanelContainer in [_par_a_card, _par_b_card]:
			card.modulate = Color.WHITE
			card.scale = Vector2.ONE
		_par_a_card.position = center + Vector2(-152.0, -56.0)
		_par_b_card.position = center + Vector2(40.0, -56.0)
		_fusion_box.scale = Vector2.ONE
		_fusion_box.modulate = Color.WHITE
		_fx.aura_strength = 0.30
		_fx.aura_radius = 150.0
	elif phase_name == "wobble" or phase_name == "glow":
		var is_glow: bool = phase_name == "glow"
		var soft: float = 0.62 if Settings.reduce_shake else 1.0
		_phase = Phase.GLOW if is_glow else Phase.WOBBLE
		_fx.show_ring = true
		_stage_backdrop.color = Color(0.025, 0.012, 0.07, 0.68 if is_glow else 0.58)
		_set_stage_vis(true, false, true)
		_capsule_pivot.scale = Vector2(1.14, 1.14) if is_glow else Vector2(1.06, 0.95)
		_capsule_pivot.rotation_degrees = 0.0 if is_glow else -14.0
		_fx.screen_glow = 1.0 if is_glow else 0.65
		_fx.crack_progress = 0.88 if is_glow else 0.0
		_fx.aura_strength = ((0.95 if _rarity >= 4 else 0.82) if is_glow else 0.54) * soft
		_fx.aura_radius = (290.0 if _rarity >= 4 else 235.0) if is_glow else 195.0
		_fx.rays_alpha = (0.72 * soft) if (is_glow and _rarity >= 4) else 0.0
		_fx.rays_angle = 0.35
		var pcnt: int = RevealFx.BASE_MAX_PARTICLES if (is_glow and _rarity >= 4) else 20
		_fx.spawn_burst(center, pcnt, 240.0 if is_glow else 175.0)
		for _step in range(10 if is_glow else 8):
			_fx.step_particles(0.03)
	else:
		_enter_final(true)
		_fx.spawn_burst(center, 22, 240.0)
		for _step in range(10):
			_fx.step_particles(0.03)
	_fx.queue_redraw(true, true)
	set_process(false)


func close() -> void:
	if not visible:
		return
	_phase = Phase.IDLE
	_app_paused = false
	_resume_skip_frames = 0
	_was_processing_before_pause = false
	_reset_fx_state()
	set_process(false)
	visible = false
	closed.emit()


func is_open() -> bool:
	return visible


func get_phase() -> int:
	return _phase


func is_app_paused() -> bool:
	return _app_paused


func active_particle_count() -> int:
	return _fx.active_particle_count() if _fx != null else 0


func on_app_paused() -> void:
	if _app_paused:
		return
	_app_paused = true
	_was_processing_before_pause = is_processing()
	set_process(false)


func on_app_resumed() -> void:
	if not _app_paused:
		return
	_app_paused = false
	_resume_skip_frames = RESUME_SKIP_FRAMES
	if visible and _was_processing_before_pause:
		set_process(true)
	_was_processing_before_pause = false


func handle_back() -> bool:
	if not visible:
		return false
	if _phase != Phase.FINAL and _phase != Phase.IDLE:
		skip_to_result()
		return true
	close()
	return true


func set_compact(on: bool) -> void:
	if _compact == on:
		return
	_compact = on
	if _fx != null:
		_fx.compact = _compact
	_apply_compact()
	if visible:
		_sync_layout()


func refresh_team_and_custard(breed_cost: int) -> void:
	_breed_cost = breed_cost
	if is_node_ready() and not _child.is_empty():
		_update_action_buttons()


func _reset_fx_state() -> void:
	if _fx != null:
		_fx.reset()
	_stage_root.position = Vector2.ZERO
	_flash_alpha = 0.0
	_flash_fading = false
	_flash_rect.modulate = Color(1.0, 1.0, 1.0, 0.0)
	_shake_trauma = 0.0
	_seq_elapsed = 0.0
	_phase_t = 0.0
	_last_wobble_beat = -1


func _set_stage_vis(anim_on: bool, parents_on: bool, capsule_on: bool) -> void:
	_anim_stage.visible = anim_on
	_result_center.visible = not anim_on
	_par_a_card.visible = parents_on
	_par_b_card.visible = parents_on
	_fusion_box.visible = parents_on
	_capsule_pivot.visible = capsule_on


func _tick_converge() -> void:
	var safe_sz: Vector2 = _safe_size()
	var center: Vector2 = _safe_center()
	var p_sz: Vector2 = _par_a_card.size
	var off_x: float = minf(210.0, safe_sz.x * 0.24)
	var t: float = _phase_t
	var py: float = center.y - p_sz.y * 0.5
	if t < 0.52:
		var e: float = 1.0 - pow(1.0 - clampf(t / 0.48, 0.0, 1.0), 3.0)
		var col := Color(1.0, 1.0, 1.0, clampf(t / 0.18, 0.0, 1.0))
		var sc: float = lerpf(0.85, 1.0, clampf(t / 0.24, 0.0, 1.0))
		_par_a_card.modulate = col
		_par_b_card.modulate = col
		_par_a_card.scale = Vector2(sc, sc)
		_par_b_card.scale = Vector2(sc, sc)
		var ax0: float = center.x - off_x - p_sz.x * 0.5
		var bx0: float = center.x + off_x - p_sz.x * 0.5
		_par_a_card.position = Vector2(lerpf(ax0, center.x - p_sz.x - 36.0, e), py)
		_par_b_card.position = Vector2(lerpf(bx0, center.x + 36.0, e), py)
		var fu: float = clampf((t - 0.12) / 0.30, 0.0, 1.0)
		var fsc: float = _ease_back_out(fu, 0.2, 1.15)
		_fusion_box.scale = Vector2(fsc, fsc)
		_fusion_box.modulate = Color(1.0, 1.0, 1.0, clampf(fu * 1.4, 0.0, 1.0))
		_fx.aura_strength = 0.25 * fu
		_fx.aura_radius = 150.0
	elif t < CONVERGE_DUR:
		var u: float = clampf((t - 0.52) / (CONVERGE_DUR - 0.52), 0.0, 1.0)
		var e: float = u * u * u
		var cx: float = center.x - p_sz.x * 0.5
		_par_a_card.position = Vector2(lerpf(center.x - p_sz.x - 36.0, cx, e), py)
		_par_b_card.position = Vector2(lerpf(center.x + 36.0, cx, e), py)
		var col := Color(1.0, 1.0, 1.0, 1.0 - clampf(u * 1.25, 0.0, 1.0))
		_par_a_card.modulate = col
		_par_b_card.modulate = col
		var fsc: float = lerpf(1.15, 1.48, u)
		_fusion_box.scale = Vector2(fsc, fsc)
		_fusion_box.modulate = col
		_fx.aura_strength = lerpf(0.25, 0.42, u)
	else:
		_set_stage_vis(true, false, true)
		_capsule_pivot.scale = Vector2(0.2, 0.2)
		_capsule_pivot.rotation_degrees = 0.0
		_phase = Phase.WOBBLE
		_fx.show_ring = true
		_phase_t = 0.0
		_last_wobble_beat = -1
		_fx.screen_glow = 0.42
		_fx.crack_progress = 0.0
		_fx.spawn_burst(center, 12, 130.0)


func _tick_wobble() -> void:
	var center: Vector2 = _safe_center()
	var beat_dur: float = WOBBLE_BEAT_DUR if _rarity <= 2 else (WOBBLE_BEAT_DUR + 0.05)
	var total_dur: float = WOBBLE_POP_DUR + beat_dur * 3.0
	var t: float = _phase_t
	if t < WOBBLE_POP_DUR:
		var u: float = clampf(t / WOBBLE_POP_DUR, 0.0, 1.0)
		var sc: float = _ease_back_out(u, 0.2, 1.0)
		_capsule_pivot.scale = Vector2(sc, sc)
		_capsule_pivot.rotation_degrees = 0.0
		_fx.aura_strength = lerpf(0.32, 0.42, u)
		_fx.aura_radius = 165.0
		return
	if t >= total_dur:
		_capsule_pivot.rotation_degrees = 0.0
		_capsule_pivot.scale = Vector2.ONE
		_phase = Phase.GLOW
		_fx.show_ring = true
		_phase_t = 0.0
		var hi_rar: bool = _rarity >= 4
		_flash_rect.color = _rarity_col.lerp(Color.WHITE, 0.65 if hi_rar else 0.45)
		if hi_rar:
			_shake_trauma = 0.68 * Settings.shake_scale()
		_fx.spawn_burst(
			center, RevealFx.BASE_MAX_PARTICLES if hi_rar else 18, 220.0 if hi_rar else 160.0
		)
		return

	var wt: float = t - WOBBLE_POP_DUR
	var beat: int = mini(2, int(wt / beat_dur))
	var local_u: float = clampf((wt - float(beat) * beat_dur) / beat_dur, 0.0, 1.0)
	if beat != _last_wobble_beat:
		_last_wobble_beat = beat
		if _rarity >= 4:
			_shake_trauma = minf(1.0, (0.26 + float(beat) * 0.14) * Settings.shake_scale())
		_fx.spawn_burst(center, 6 + _rarity * 2, 125.0 + float(beat) * 32.0)

	var mult: float = 0.82 + float(beat) * 0.22
	var deg: float = (
		(8.0 + float(_rarity - 1) * 4.2) * mult * (0.62 if Settings.reduce_shake else 1.0)
	)
	var env: float = sin(local_u * PI)
	var wave: float = sin(local_u * TAU)
	_capsule_pivot.rotation_degrees = -deg * wave * env
	var sx: float = 1.0 + (0.035 + float(_rarity - 1) * 0.028) * mult * absf(wave) * env
	_capsule_pivot.scale = Vector2(sx, 1.0 / sx)
	_fx.screen_glow = 0.48 + float(beat) * 0.14 + 0.10 * env
	_fx.crack_progress = 0.14 * float(beat) if _rarity >= 3 else 0.0
	_fx.aura_strength = (0.42 + float(beat + 1) * 0.12) * (0.62 if Settings.reduce_shake else 1.0)
	_fx.aura_radius = 180.0 + float(beat) * 24.0


func _tick_glow() -> void:
	var hi_rar: bool = _rarity >= 4
	var glow_dur: float = 0.76 if hi_rar else 0.48
	var soft: float = 0.62 if Settings.reduce_shake else 1.0
	var t: float = _phase_t
	if t < glow_dur:
		var u: float = clampf(t / glow_dur, 0.0, 1.0)
		var sc: float = lerpf(1.0, 1.22 if hi_rar else 1.14, u * u)
		_capsule_pivot.scale = Vector2(sc, sc)
		_capsule_pivot.rotation_degrees = sin(t * 42.0) * (3.5 if hi_rar else 1.5) * u * soft
		_fx.screen_glow = lerpf(0.75, 1.0, u)
		_fx.crack_progress = lerpf(0.20, 1.0, u)
		_fx.aura_strength = lerpf(0.65, 1.0 if hi_rar else 0.82, u) * soft
		_fx.aura_radius = lerpf(210.0, 310.0 if hi_rar else 240.0, u)
		if hi_rar:
			_fx.rays_alpha = lerpf(0.0, 0.72, clampf(u * 1.3, 0.0, 1.0)) * soft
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
	_fx.show_ring = false
	_phase_t = 0.0
	_set_stage_vis(false, false, false)
	_stage_root.position = Vector2.ZERO
	_stage_backdrop.color = Color(0.03, 0.015, 0.08, 0.42)
	var soft: float = 0.62 if Settings.reduce_shake else 1.0
	_fx.aura_strength = (0.52 if _rarity >= 4 else 0.28) * soft
	_fx.aura_radius = 270.0 if _rarity >= 4 else 200.0
	_fx.rays_alpha = (0.28 if _rarity >= 5 else (0.22 if _rarity == 4 else 0.0)) * soft

	if _child_view.visible:
		_child_view.show_creature(_child, 1.0)
		_child_view.play("happy")

	if not instant:
		_play_reveal_sound()
		if bool(_child.get("supreme", false)) or _rarity >= 5:
			Settings.vibrate(40)
		_fx.spawn_burst(
			_safe_center(), RevealFx.BASE_MAX_PARTICLES if _rarity >= 4 else 22, 260.0
		)
		_flash_fading = _flash_alpha > 0.001
		_card_pop_t = 0.0
		_result_card.pivot_offset = _result_card.size * 0.5
		_result_card.scale = Vector2(0.86, 0.86)
		_result_card.modulate = Color(1.0, 1.0, 1.0, 0.0)
		set_process(not _app_paused)
	else:
		_flash_alpha = 0.0
		_flash_fading = false
		_flash_rect.modulate = Color(1.0, 1.0, 1.0, 0.0)
		_card_pop_t = 1.0
		_result_card.scale = Vector2.ONE
		_result_card.modulate = Color.WHITE
		set_process(not _app_paused and (_fx.rays_alpha > 0.005 or _fx.has_particles()))
	_fx.queue_redraw(true, false)


func _play_reveal_sound() -> void:
	Sfx.play("reveal_%d" % (5 if bool(_child.get("supreme", false)) else _rarity))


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
	var rar_cfg: Dictionary = GameData.RARITIES.get(rar, GameData.RARITIES[1])

	_result_card.theme_type_variation = StringName("CardPanelR%d" % rar)
	var cel_titles: Dictionary = {
		5: ["ВЫСШАЯ ЛЕГЕНДА!", &"NameLabelR5"],
		4: ["ЛЕГЕНДАРНЫЙ ГЕРОЙ!", &"NameLabelR4"],
	}
	var cel: Array = cel_titles.get(5 if is_sup else rar, ["Новый персонаж!", &"TitleLabel"])
	_celebration_lbl.text = str(cel[0])
	_celebration_lbl.theme_type_variation = cel[1] as StringName

	var name_lbl: Label = _info_vb.get_node("ChildName") as Label
	var rar_plate: PanelContainer = _info_vb.get_node("RarityRow/RarityPlate") as PanelContainer
	var stars: RarityStars = _info_vb.get_node("RarityRow/Stars") as RarityStars
	var els_flow: HFlowContainer = _info_vb.get_node("ElementsFlow") as HFlowContainer
	var muts_title: Label = _info_vb.get_node("MutationsTitle") as Label
	var muts_flow: HFlowContainer = _info_vb.get_node("MutationsFlow") as HFlowContainer
	var mega_lbl: Label = _info_vb.get_node("MegaPassiveLabel") as Label

	name_lbl.theme_type_variation = StringName("NameLabelR%d" % rar)
	name_lbl.text = GameData.display_name(_child)
	rar_plate.theme_type_variation = StringName("RarityPlateR%d" % rar)
	(rar_plate.get_node("HBox/Icon") as TextureRect).texture = UiIcons.rarity(rar)
	(rar_plate.get_node("HBox/Label") as Label).text = str(rar_cfg["n"])
	stars.set_rarity(rar)
	stars.set_star_size(18 if _compact else 20)
	(_info_vb.get_node("MetaLabel") as Label).text = (
		"Ступень %s · Ур. %d" % [ROMAN[tier_i], int(_child.get("lvl", 1))]
	)

	_clear_children(els_flow)
	var e1: int = int(_child.get("e1", 0))
	var e2: int = int(_child.get("e2", e1))
	var els: Array[int] = [e1]
	if e2 != e1:
		els.append(e2)
	for el_i: int in els:
		var chip: IconChip = ICON_CHIP_SCENE.instantiate() as IconChip
		var ename: String = str(GameData.ELEMENTS[el_i]["n"])
		chip.set_icon_size(18)
		chip.setup(
			UiIcons.element(el_i), ename, "Стихия: " + ename,
			StringName("ElementChip_" + UiTokens.element_id(el_i))
		)
		els_flow.add_child(chip)

	_clear_children(muts_flow)
	var muts: Array = _child.get("muts", [])
	muts_title.text = "Без мутаций" if muts.is_empty() else "Мутации:"
	muts_flow.visible = not muts.is_empty()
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
		muts_flow.add_child(chip)

	var pass_d: Dictionary = _child.get("pass", {})
	var mega_id: String = str(pass_d.get("m", ""))
	if is_sup and mega_id != "":
		var mega_cfg: Dictionary = _find_by_id(GameData.PASS_MEGA, mega_id)
		var mp_name: String = str(mega_cfg.get("n", ""))
		mega_lbl.visible = mp_name != ""
		if mp_name != "":
			mega_lbl.text = "Мега-пассивка: %s" % mp_name
			mega_lbl.tooltip_text = str(mega_cfg.get("d", ""))
	else:
		mega_lbl.visible = false

	name_lbl.visible = not _bind_art(is_sup)
	_populate_discovery()
	_update_action_buttons()


func _populate_discovery() -> void:
	var found: Dictionary = GameData.discovery_of(int(_child.get("uid", -1)))
	var badge: Label = _result_card.get_node("CardVBox/HeaderRow/NewBadge") as Label
	badge.visible = bool(found.get("combo", false))
	var lines: PackedStringArray = []
	if bool(found.get("tier", false)):
		lines.append("Новая ступень!")
	for id: String in found.get("muts", []):
		var mutation: Dictionary = _find_by_id(GameData.MUTATIONS, id)
		lines.append("Новая мутация: " + str(mutation.get("n", id)))
	if bool(found.get("variant", false)):
		var variant: int = clampi(int(_child.get("v", 0)), 0, GameData.VARIANTS.size() - 1)
		lines.append("Новый окрас: " + str(GameData.VARIANTS[variant]["n"]))
	var label: Label = _info_vb.get_node("DiscoveryLabel") as Label
	label.text = "\n".join(lines)
	label.visible = not lines.is_empty()


func _bind_art(is_sup: bool) -> bool:
	var tex: Texture2D = ArtCard.load_art(str(_child.get("art", ""))) if is_sup else null
	var has_art: bool = tex != null
	if has_art:
		_art_card.bind(_child, tex, false, holo_mat)
	_art_card.visible = has_art
	_child_view.visible = not has_art
	_showcase_frame.self_modulate.a = 0.0 if has_art else 1.0
	return has_art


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
	_team_btn.disabled = in_team or team_full
	_team_btn.icon = UltButton.sized_icon(UiIcons.get_icon("check" if in_team else "team"), 22)
	if in_team:
		_team_btn.text = "В команде"
		_team_btn.tooltip_text = "Персонаж уже в команде"
	elif team_full:
		_team_btn.text = "Команда заполнена"
		_team_btn.tooltip_text = "Убери кого-то из команды в Супердоме"
	else:
		_team_btn.text = "В команду"
		_team_btn.tooltip_text = "Добавить в боевую команду"

	var short: int = maxi(0, _breed_cost - GameData.custard)
	_again_btn.disabled = short > 0
	_again_btn.text = ("Не хватает %d" % short) if short > 0 else ("Ещё раз (%d)" % _breed_cost)
	_again_btn.tooltip_text = (
		("Для повторного скрещивания нужно %d пузи-крема (не хватает %d)" % [_breed_cost, short])
		if short > 0 else "Скрестить тех же родителей ещё раз"
	)


func _apply_theme(is_night: bool = true) -> void:
	var th: Theme = UiWindow.get_theme_for_mode(is_night)
	if th != null:
		theme = th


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


func _on_safe_margins_changed(_margins: Vector4i) -> void:
	if is_node_ready():
		_sync_layout()


func _sync_if_visible() -> void:
	if visible:
		_sync_layout()


func _sync_layout() -> void:
	if not is_node_ready():
		return
	var vp: Vector2 = _viewport_size()
	if vp.x <= 0.0 or vp.y <= 0.0:
		return
	var safe: Vector4i = UiWindow.safe_margins
	var safe_sz: Vector2 = _safe_size()
	var safe_ctr: Vector2 = _safe_center()
	_result_center.offset_left = float(safe.x)
	_result_center.offset_top = float(safe.y)
	_result_center.offset_right = -float(safe.z)
	_result_center.offset_bottom = -float(safe.w)
	_skip_hint.offset_left = float(safe.x)
	_skip_hint.offset_right = -float(safe.z)
	_skip_hint.offset_bottom = -28.0 - float(safe.w)
	_skip_hint.offset_top = -68.0 - float(safe.w)
	if _fx != null:
		_fx.fx_center = safe_ctr

	var pad_x: float = 24.0 if _compact else 64.0
	var max_w: float = minf(740.0 if _compact else 760.0, maxf(280.0, safe_sz.x - pad_x))
	_result_card.custom_minimum_size = Vector2(max_w, 0.0)
	var sh_px: float = 248.0
	if _compact:
		sh_px = 144.0 if safe_sz.x < 680.0 else (152.0 if safe_sz.y < 520.0 else 176.0)
	_showcase_frame.custom_minimum_size = Vector2(sh_px, sh_px)
	var cap_sz := Vector2(132.0, 158.0) if _compact else Vector2(164.0, 196.0)
	_capsule_pivot.custom_minimum_size = cap_sz
	_capsule_pivot.size = cap_sz
	_capsule_pivot.pivot_offset = Vector2(cap_sz.x * 0.5, cap_sz.y * 0.56)
	_capsule_pivot.position = safe_ctr - _capsule_pivot.pivot_offset
	_fusion_box.position = safe_ctr - _fusion_box.size * 0.5


func _apply_compact() -> void:
	if not is_node_ready():
		return
	var bh: float = float(UiTokens.TOUCH_MIN_COMPACT if _compact else UiTokens.TOUCH_MIN)
	_close_btn.custom_minimum_size = Vector2(bh, bh)
	for b: Button in [_team_btn, _view_btn, _again_btn]:
		b.custom_minimum_size = Vector2(0.0, bh)
	_art_card.set_compact(_compact)
	_body_row.add_theme_constant_override("separation", 12 if _compact else 16)
	_sync_layout()


func _viewport_size() -> Vector2:
	return size if (size.x > 1.0 and size.y > 1.0) else get_viewport_rect().size


func _safe_size() -> Vector2:
	var vp: Vector2 = _viewport_size()
	var safe: Vector4i = UiWindow.safe_margins
	return Vector2(
		maxf(280.0, vp.x - float(safe.x + safe.z)),
		maxf(240.0, vp.y - float(safe.y + safe.w)),
	)


func _safe_center() -> Vector2:
	var safe: Vector4i = UiWindow.safe_margins
	var sz: Vector2 = _safe_size()
	return Vector2(float(safe.x) + sz.x * 0.5, float(safe.y) + sz.y * 0.5)


func _ease_back_out(u: float, from_v: float, to_v: float) -> float:
	var c1: float = 1.70158
	return lerpf(from_v, to_v, 1.0 + (c1 + 1.0) * pow(u - 1.0, 3.0) + c1 * pow(u - 1.0, 2.0))
