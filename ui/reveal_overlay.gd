class_name RevealOverlay
extends PanelContainer
## ×1 summon ceremony (AFK-2, R03 + R04):
## 1) glowing TV-egg capsule over the rotating rune circle may «jump» up through rarity colours
##    (seeded by uid, never above real rarity, Common never jumps): flash + shake + rising sound;
## 2) capsule cracks with rarity rays & bloom (+ flash for Legendary / Supreme);
## 3) R04 ornate gold hologram card with stars stamped one by one, «Новое!» ribbon, and actions.
## Pure _process state machine: zero Tweens, zero coroutines, zero per-frame allocations.

signal view_creature_requested(uid: int)
signal summon_again_requested(kind: String, count: int)
signal closed

enum Phase { IDLE, WOBBLE, GLOW, FINAL }

const ICON_CHIP_SCENE: PackedScene = preload("res://ui/icon_chip.tscn")
const FRAME_SCRIPT: GDScript = preload("res://ui/summon/card_frame_overlay.gd")
const SKIP_ARM_SEC: float = 0.08
const SKIP_GUARD_SEC: float = 0.26
const FLASH_IN_DUR: float = 0.10
const FLASH_OUT_DUR: float = 0.36
const CARD_POP_DUR: float = 0.24
const STAR_STAMP_STEP: float = 0.11
const STAR_STAMP_DUR: float = 0.16
const RESUME_SKIP_FRAMES: int = 2

var holo_mat: ShaderMaterial

var _phase: int = Phase.IDLE
var _phase_t: float = 0.0
var _seq_elapsed: float = 0.0
var _skip_guard_t: float = 0.0
var _last_step: int = -1
var _jump_seq: Array[int] = [1]
var _shown_rar: int = 1
var _flash_alpha: float = 0.0
var _flash_fading: bool = false
var _card_pop_t: float = 1.0
var _star_target: int = 1
var _star_stamped: int = 0
var _star_timer: float = 0.0
var _star_anim: PackedFloat32Array = PackedFloat32Array()
var _shake_trauma: float = 0.0
var _pet: Dictionary = {}
var _summon_kind: String = ""
var _summon_count: int = 1
var _allow_again: bool = false
var _rarity: int = 1
var _rarity_col: Color = Color.WHITE
var _compact: bool = false
var _app_paused: bool = false
var _resume_skip_frames: int = 0
var _was_processing_before_pause: bool = false

var _fx: RevealFx
var _pet_view: CreatureView
var _art_card: ArtCard
var _card_frame: SummonCardFrame
var _showcase_kit_frame: TextureRect

@onready var _stage_root: Control = $StageRoot
@onready var _stage_backdrop: ColorRect = $StageRoot/StageBackdrop
@onready var _anim_stage: Control = $StageRoot/AnimStage
@onready var _capsule_pivot: Control = $StageRoot/AnimStage/CapsulePivot
@onready var _skip_hint: Label = $StageRoot/AnimStage/SkipHint
@onready var _flash_rect: ColorRect = $StageRoot/FlashRect
@onready var _result_center: CenterContainer = $StageRoot/ResultCenter
@onready var _result_card: PanelContainer = $StageRoot/ResultCenter/RevealCard
@onready var _body_row: HBoxContainer = $StageRoot/ResultCenter/RevealCard/CardVBox/BodyRow
@onready var _showcase_frame: PanelContainer = (
	_body_row.get_node("ShowcaseFrame") as PanelContainer
)
@onready var _celebration_lbl: Label = (
	_result_card.get_node("CardVBox/HeaderRow/CelebrationLabel") as Label
)
@onready var _close_btn: Button = _result_card.get_node("CardVBox/HeaderRow/CloseBtn") as Button
@onready var _info_vb: VBoxContainer = _body_row.get_node("InfoVBox") as VBoxContainer
@onready var _stars: RarityStars = _info_vb.get_node("RarityRow/Stars") as RarityStars
@onready var _view_btn: Button = _result_card.get_node("CardVBox/ActionsRow/ViewBtn") as Button
@onready var _again_btn: Button = _result_card.get_node("CardVBox/ActionsRow/AgainBtn") as Button
@onready var _done_btn: Button = _result_card.get_node("CardVBox/ActionsRow/DoneBtn") as Button


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_process(false)
	_star_anim.resize(RarityStars.MAX_STARS)
	_star_anim.fill(1.0)

	_fx = RevealFx.new()
	_fx.attach(_stage_root.get_node("FxHost"), _capsule_pivot)

	var holder: Control = _showcase_frame.get_node("Holder") as Control
	_art_card = ArtCard.replace_slot(holder.get_node("SupremeArt") as TextureRect)
	_pet_view = CreatureView.new()
	_pet_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	holder.add_child(_pet_view)
	holder.move_child(_pet_view, 0)
	_showcase_kit_frame = TextureRect.new()
	_showcase_kit_frame.name = "ShowcaseKitFrame"
	_showcase_kit_frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_showcase_kit_frame.stretch_mode = TextureRect.STRETCH_SCALE
	_showcase_kit_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_showcase_kit_frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	holder.add_child(_showcase_kit_frame)

	_card_frame = FRAME_SCRIPT.new() as SummonCardFrame
	_card_frame.name = "GoldCardFrame"
	_result_card.add_child(_card_frame)

	_close_btn.icon = UltButton.sized_icon(UiIcons.get_icon("close"), 22)
	_view_btn.icon = UltButton.sized_icon(UiIcons.get_icon("eye"), 22)
	_again_btn.icon = UltButton.sized_icon(UiIcons.get_icon("scroll"), 22)
	_done_btn.icon = UltButton.sized_icon(UiIcons.get_icon("check"), 22)

	_close_btn.pressed.connect(close)
	_view_btn.pressed.connect(_on_view_pressed)
	_again_btn.pressed.connect(_on_again_pressed)
	_done_btn.pressed.connect(close)
	if not GameData.night_mode_changed.is_connected(_apply_theme):
		GameData.night_mode_changed.connect(_apply_theme)
	if not GameData.currency_changed.is_connected(_on_currency_changed):
		GameData.currency_changed.connect(_on_currency_changed)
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
	if GameData.currency_changed.is_connected(_on_currency_changed):
		GameData.currency_changed.disconnect(_on_currency_changed)
	if UiWindow.safe_margins_changed.is_connected(_on_safe_margins_changed):
		UiWindow.safe_margins_changed.disconnect(_on_safe_margins_changed)


func _input(event: InputEvent) -> void:
	if not visible or _app_paused:
		return
	if _phase == Phase.FINAL and _skip_guard_t > 0.0:
		if event is InputEventMouseButton or event is InputEventScreenTouch:
			get_viewport().set_input_as_handled()
		return
	if _seq_elapsed < SKIP_ARM_SEC or (_phase != Phase.WOBBLE and _phase != Phase.GLOW):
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
		_skip_guard_t = SKIP_GUARD_SEC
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
	if _skip_guard_t > 0.0:
		_skip_guard_t = maxf(0.0, _skip_guard_t - dt)
	var need_fx: bool = false
	var need_cap: bool = false

	if _fx.jump_ring_t > 0.001:
		_fx.jump_ring_t = maxf(0.0, _fx.jump_ring_t - dt * 2.5)
		need_fx = true
		need_cap = true

	if _phase == Phase.WOBBLE:
		_tick_wobble()
		need_fx = true
		need_cap = true
	elif _phase == Phase.GLOW:
		_tick_glow()
		need_fx = true
		need_cap = true
	elif _phase == Phase.FINAL:
		_tick_final(dt)

	if _flash_fading and _flash_alpha > 0.001:
		_flash_alpha = maxf(0.0, _flash_alpha - dt / FLASH_OUT_DUR)
		_flash_rect.modulate = Color(1.0, 1.0, 1.0, _flash_alpha)
		_flash_fading = _flash_alpha > 0.001

	if _fx.rays_alpha > 0.005:
		var spd: float = 0.14 if _phase == Phase.FINAL else (0.44 if _rarity >= 5 else 0.34)
		_fx.rays_angle += dt * spd
		need_fx = true
	if _fx.rune_alpha > 0.005:
		_fx.rune_angle = fmod(_fx.rune_angle + dt * (0.20 if _phase == Phase.FINAL else 0.45), TAU)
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

	var stars_done: bool = _star_stamped >= _star_target and not _any_star_animating()
	if (
		_phase == Phase.FINAL and _card_pop_t >= 1.0 and stars_done and _skip_guard_t <= 0.0
		and not _flash_fading and not _fx.has_particles() and _fx.rays_alpha <= 0.005
		and _fx.rune_alpha <= 0.005 and _shake_trauma <= 0.001
	):
		set_process(false)


func show_summon(
	pet: Dictionary, kind: String = "", count: int = 1,
	instant: bool = false, allow_again: bool = true,
) -> void:
	_pet = pet
	_summon_kind = kind
	_summon_count = maxi(1, count)
	_allow_again = allow_again and SummonRules.is_kind(kind)
	_rarity = AfkRules.rarity_of(pet)
	_rarity_col = SummonCeremony.rarity_color(_rarity)
	_jump_seq = SummonCeremony.jump_sequence(int(pet.get("uid", 0)), _rarity)
	_shown_rar = _jump_seq[0]

	_app_paused = false
	_resume_skip_frames = 0
	_was_processing_before_pause = false
	_apply_theme(GameData.night_mode)
	_reset_fx_state()
	_populate_result_card()
	visible = true
	_sync_layout()

	if instant:
		_fx.rarity_col = _rarity_col
		_fx.prev_rarity_col = _rarity_col
		_play_reveal_sound()
		_enter_final(true)
		return
	var start_col: Color = SummonCeremony.rarity_color(_shown_rar)
	_fx.rarity_col = start_col
	_fx.prev_rarity_col = start_col
	_stage_backdrop.color = Color(0.03, 0.015, 0.08, 0.66)
	_set_stage_vis(true, true)
	_capsule_pivot.scale = Vector2(0.2, 0.2)
	_capsule_pivot.rotation_degrees = 0.0
	_phase = Phase.WOBBLE
	_fx.show_ring = true
	_fx.rune_alpha = 0.62
	_fx.screen_glow = 0.45
	_fx.crack_progress = 0.0
	_fx.spawn_burst(_safe_center(), 12, 135.0)
	_tick_wobble()
	set_process(true)


## Compatibility helper for legacy tests calling show_reveal(pet, ...).
func show_reveal(
	pet: Dictionary, _a: Variant = null, _b: Variant = null,
	_c: Variant = null, instant: bool = false,
) -> void:
	show_summon(pet, "", 1, instant, false)


func skip_to_result() -> void:
	if visible and _phase != Phase.FINAL and _phase != Phase.IDLE:
		_fx.rarity_col = _rarity_col
		_fx.prev_rarity_col = _rarity_col
		_enter_final(false, true)


func set_shot_phase(phase_name: String) -> void:
	if not visible:
		return
	_sync_layout()
	var center: Vector2 = _safe_center()
	_reset_fx_state()
	if phase_name == "jump":
		_phase = Phase.WOBBLE
		var prev_r: int = maxi(1, _rarity - 1)
		_fx.prev_rarity_col = SummonCeremony.rarity_color(prev_r)
		_fx.rarity_col = _rarity_col
		_fx.jump_ring_t = 0.72
		_fx.show_ring = true
		_fx.rune_alpha = 0.76
		_stage_backdrop.color = Color(0.025, 0.012, 0.07, 0.68)
		_set_stage_vis(true, true)
		_capsule_pivot.scale = Vector2(1.16, 1.06)
		_capsule_pivot.rotation_degrees = -6.0
		_fx.screen_glow = 0.92
		_fx.crack_progress = 0.42
		_fx.aura_strength = 0.90
		_fx.aura_radius = 275.0
		_fx.rays_alpha = 0.56 if _rarity >= 4 else 0.25
		_fx.rays_angle = 0.28
		_fx.spawn_burst(center, 28, 220.0)
		for _step in range(8):
			_fx.step_particles(0.03)
	elif phase_name == "wobble" or phase_name == "glow":
		var is_glow: bool = phase_name == "glow"
		var soft: float = 0.62 if Settings.reduce_shake else 1.0
		_phase = Phase.GLOW if is_glow else Phase.WOBBLE
		_fx.rarity_col = _rarity_col
		_fx.prev_rarity_col = _rarity_col
		_fx.show_ring = true
		_fx.rune_alpha = 0.74 if is_glow else 0.58
		_stage_backdrop.color = Color(0.025, 0.012, 0.07, 0.70 if is_glow else 0.60)
		_set_stage_vis(true, true)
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
		_fx.rarity_col = _rarity_col
		_fx.prev_rarity_col = _rarity_col
		_enter_final(true)
		_fx.spawn_burst(center, 24, 240.0)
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
	if is_instance_valid(_card_frame):
		_card_frame.set_paused(true)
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
	if is_instance_valid(_card_frame):
		_card_frame.set_paused(true)


func on_app_resumed() -> void:
	if not _app_paused:
		return
	_app_paused = false
	_resume_skip_frames = RESUME_SKIP_FRAMES
	if visible and _was_processing_before_pause:
		set_process(true)
	if is_instance_valid(_card_frame) and visible and _phase == Phase.FINAL:
		_card_frame.set_paused(false)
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


func _reset_fx_state() -> void:
	if _fx != null:
		_fx.reset()
	_stage_root.position = Vector2.ZERO
	_flash_alpha = 0.0
	_flash_fading = false
	_flash_rect.modulate = Color(1.0, 1.0, 1.0, 0.0)
	_shake_trauma = 0.0
	_seq_elapsed = 0.0
	_skip_guard_t = 0.0
	_phase_t = 0.0
	_last_step = -1


func _set_stage_vis(anim_on: bool, capsule_on: bool) -> void:
	_anim_stage.visible = anim_on
	_result_center.visible = not anim_on
	_capsule_pivot.visible = capsule_on


func _tick_wobble() -> void:
	var center: Vector2 = _safe_center()
	var step_dur: float = SummonCeremony.step_duration(_jump_seq)
	var total_dur: float = SummonCeremony.total_wobble_duration(_jump_seq)
	var t: float = _phase_t
	if t < SummonCeremony.POP_DUR:
		var u: float = clampf(t / SummonCeremony.POP_DUR, 0.0, 1.0)
		var sc: float = _ease_back_out(u, 0.2, 1.0)
		_capsule_pivot.scale = Vector2(sc, sc)
		_capsule_pivot.rotation_degrees = 0.0
		_fx.aura_strength = lerpf(0.32, 0.48, u)
		_fx.aura_radius = 175.0
		return
	if t >= total_dur:
		_enter_glow(center)
		return

	var wt: float = t - SummonCeremony.POP_DUR
	var max_beats: int = maxi(2, _jump_seq.size())
	var step: int = mini(max_beats - 1, int(wt / step_dur))
	var local_u: float = clampf((wt - float(step) * step_dur) / step_dur, 0.0, 1.0)
	if step != _last_step:
		_last_step = step
		_on_wobble_step(step, center)

	var mult: float = 0.85 + float(step) * 0.22
	var deg: float = (
		(8.0 + float(_shown_rar - 1) * 4.0) * mult * (0.62 if Settings.reduce_shake else 1.0)
	)
	var env: float = sin(local_u * PI)
	var wave: float = sin(local_u * TAU)
	_capsule_pivot.rotation_degrees = -deg * wave * env
	var pop_jump: float = 0.16 * _fx.jump_ring_t
	var sx: float = (
		1.0 + pop_jump + (0.035 + float(_shown_rar - 1) * 0.025) * mult * absf(wave) * env
	)
	_capsule_pivot.scale = Vector2(sx, (1.0 + pop_jump) / maxf(0.5, sx - pop_jump))
	_fx.screen_glow = 0.50 + float(step) * 0.15 + 0.10 * env
	_fx.crack_progress = 0.16 * float(step) if _shown_rar >= 3 else 0.0
	_fx.aura_strength = (
		(0.45 + float(step + 1) * 0.14) * (0.62 if Settings.reduce_shake else 1.0)
	)
	_fx.aura_radius = 185.0 + float(step) * 28.0


func _on_wobble_step(step: int, center: Vector2) -> void:
	if _jump_seq.size() > 1 and step > 0 and step < _jump_seq.size():
		var prev_col: Color = _fx.rarity_col
		_shown_rar = _jump_seq[step]
		var next_col: Color = SummonCeremony.rarity_color(_shown_rar)
		_fx.prev_rarity_col = prev_col
		_fx.rarity_col = next_col
		_fx.jump_ring_t = 1.0
		_flash_rect.color = next_col.lerp(Color.WHITE, 0.55)
		_flash_alpha = (0.48 if _shown_rar >= 4 else 0.32) * (
			Settings.shake_scale() if Settings.reduce_shake else 1.0
		)
		_flash_rect.modulate = Color(1.0, 1.0, 1.0, _flash_alpha)
		_flash_fading = true
		_shake_trauma = minf(1.0, (0.36 + float(step) * 0.16) * Settings.shake_scale())
		_fx.spawn_burst(center, 12 + _shown_rar * 4, 170.0 + float(step) * 40.0)
		Sfx.play("capsule_jump", {"pitch": 0.90 + float(step) * 0.16})
	else:
		if _shown_rar >= 4:
			_shake_trauma = minf(1.0, (0.26 + float(step) * 0.12) * Settings.shake_scale())
		_fx.spawn_burst(center, 6 + _shown_rar * 2, 125.0 + float(step) * 32.0)


func _enter_glow(center: Vector2) -> void:
	_shown_rar = _rarity
	_fx.rarity_col = _rarity_col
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
	Sfx.play("capsule_crack")


func _tick_glow() -> void:
	var hi_rar: bool = _rarity >= 4
	var glow_dur: float = 0.72 if hi_rar else 0.44
	var soft: float = 0.62 if Settings.reduce_shake else 1.0
	var t: float = _phase_t
	if t < glow_dur:
		var u: float = clampf(t / glow_dur, 0.0, 1.0)
		var sc: float = lerpf(1.0, 1.24 if hi_rar else 1.14, u * u)
		_capsule_pivot.scale = Vector2(sc, sc)
		_capsule_pivot.rotation_degrees = sin(t * 42.0) * (3.5 if hi_rar else 1.5) * u * soft
		_fx.screen_glow = lerpf(0.75, 1.0, u)
		_fx.crack_progress = lerpf(0.24, 1.0, u)
		_fx.aura_strength = lerpf(0.68, 1.0 if hi_rar else 0.84, u) * soft
		_fx.aura_radius = lerpf(215.0, 320.0 if hi_rar else 245.0, u)
		_fx.rune_alpha = lerpf(0.62, 0.86, u) * soft
		if hi_rar:
			_fx.rays_alpha = lerpf(0.0, 0.78, clampf(u * 1.3, 0.0, 1.0)) * soft
		return

	var ft: float = t - glow_dur
	var flash_peak: float = (0.85 if hi_rar else 0.34) * (
		Settings.shake_scale() if Settings.reduce_shake else 1.0
	)
	if ft < FLASH_IN_DUR:
		_flash_alpha = lerpf(0.0, flash_peak, clampf(ft / FLASH_IN_DUR, 0.0, 1.0))
		_flash_rect.modulate = Color(1.0, 1.0, 1.0, _flash_alpha)
		return
	_flash_alpha = flash_peak
	_flash_rect.modulate = Color(1.0, 1.0, 1.0, _flash_alpha)
	_enter_final(false, false)


func _tick_final(dt: float) -> void:
	if _card_pop_t < 1.0:
		_card_pop_t = minf(1.0, _card_pop_t + dt / CARD_POP_DUR)
		var sc: float = _ease_back_out(_card_pop_t, 0.86, 1.0)
		_result_card.pivot_offset = _result_card.size * 0.5
		_result_card.scale = Vector2(sc, sc)
		_result_card.modulate = Color(1.0, 1.0, 1.0, clampf(_card_pop_t / 0.72, 0.0, 1.0))
	if _card_pop_t >= 0.70 and _star_stamped < _star_target:
		_star_timer += dt
		if _star_timer >= STAR_STAMP_STEP:
			_star_timer -= STAR_STAMP_STEP
			_stamp_star(_star_stamped)
			_star_stamped += 1
	for i in range(_star_target):
		if _star_anim[i] < 1.0:
			_star_anim[i] = minf(1.0, _star_anim[i] + dt / STAR_STAMP_DUR)
			_apply_star_scale(i, _star_anim[i])


func _enter_final(instant: bool, skipped: bool = false) -> void:
	_phase = Phase.FINAL
	_fx.show_ring = false
	_fx.jump_ring_t = 0.0
	_fx.rarity_col = _rarity_col
	_fx.prev_rarity_col = _rarity_col
	_phase_t = 0.0
	_set_stage_vis(false, false)
	_stage_root.position = Vector2.ZERO
	_stage_backdrop.color = Color(0.03, 0.015, 0.08, 0.50)
	var soft: float = 0.62 if Settings.reduce_shake else 1.0
	_fx.aura_strength = (0.58 if _rarity >= 4 else 0.30) * soft
	_fx.aura_radius = 285.0 if _rarity >= 4 else 210.0
	_fx.rays_alpha = (0.34 if _rarity >= 5 else (0.24 if _rarity == 4 else 0.0)) * soft
	_fx.rune_alpha = (0.46 if _rarity >= 4 else 0.24) * soft

	if is_instance_valid(_card_frame):
		_card_frame.set_rarity(_rarity, not instant)

	if _pet_view.visible:
		_pet_view.show_creature(_pet, 1.0)
		_pet_view.play("happy")

	if not instant and not skipped:
		_play_reveal_sound()
		if bool(_pet.get("supreme", false)) or _rarity >= 5:
			Settings.vibrate(40)
		_fx.spawn_burst(
			_safe_center(), RevealFx.BASE_MAX_PARTICLES if _rarity >= 4 else 22, 260.0
		)
		_flash_fading = _flash_alpha > 0.001
		_card_pop_t = 0.0
		_result_card.pivot_offset = _result_card.size * 0.5
		_result_card.scale = Vector2(0.86, 0.86)
		_result_card.modulate = Color(1.0, 1.0, 1.0, 0.0)
		_reset_stars_for_stamp()
		set_process(not _app_paused)
	else:
		if skipped:
			_play_reveal_sound()
			_fx.spawn_burst(_safe_center(), 20, 220.0)
		_flash_alpha = 0.0
		_flash_fading = false
		_flash_rect.modulate = Color(1.0, 1.0, 1.0, 0.0)
		_card_pop_t = 1.0
		_result_card.scale = Vector2.ONE
		_result_card.modulate = Color.WHITE
		_finish_all_stars()
		var keep_anim: bool = (
			_fx.rays_alpha > 0.005 or _fx.rune_alpha > 0.005
			or _fx.has_particles() or _skip_guard_t > 0.0
		)
		set_process(not _app_paused and keep_anim)
	_fx.queue_redraw(true, false)


func _reset_stars_for_stamp() -> void:
	_star_stamped = 0
	_star_timer = STAR_STAMP_STEP
	for i in range(RarityStars.MAX_STARS):
		_star_anim[i] = 0.0 if i < _star_target else 1.0
		var tr: Control = _stars.get_child(i) as Control
		if tr == null:
			continue
		if i < _star_target:
			tr.modulate = Color(1.0, 1.0, 1.0, 0.0)
			tr.scale = Vector2(1.9, 1.9)
		else:
			tr.modulate = Color.WHITE
			tr.scale = Vector2.ONE


func _stamp_star(idx: int) -> void:
	if idx < 0 or idx >= _stars.get_child_count():
		return
	_star_anim[idx] = 0.01
	_apply_star_scale(idx, 0.01)
	Sfx.play("star_stamp", {"pitch": 0.92 + float(idx) * 0.08})


func _apply_star_scale(idx: int, u: float) -> void:
	if idx < 0 or idx >= _stars.get_child_count():
		return
	var tr: Control = _stars.get_child(idx) as Control
	if tr == null:
		return
	tr.pivot_offset = tr.size * 0.5
	var sc: float = lerpf(1.85, 1.0, 1.0 - pow(1.0 - u, 3.0))
	tr.scale = Vector2(sc, sc)
	tr.modulate = Color(1.0, 1.0, 1.0, clampf(u * 2.2, 0.0, 1.0))


func _finish_all_stars() -> void:
	_star_stamped = _star_target
	_star_anim.fill(1.0)
	for i in range(_stars.get_child_count()):
		var tr: Control = _stars.get_child(i) as Control
		if tr != null:
			tr.scale = Vector2.ONE
			tr.modulate = Color.WHITE


func _any_star_animating() -> bool:
	for i in range(_star_target):
		if _star_anim[i] < 1.0:
			return true
	return false


func _play_reveal_sound() -> void:
	Sfx.play("reveal_%d" % (5 if bool(_pet.get("supreme", false)) else _rarity))


func _populate_result_card() -> void:
	var rar: int = _rarity
	var is_sup: bool = bool(_pet.get("supreme", false))
	var rar_cfg: Dictionary = GameData.RARITIES.get(rar, GameData.RARITIES[1])

	_result_card.theme_type_variation = StringName("CardPanelR%d" % rar)
	_celebration_lbl.text = "Новый питомец!"
	_celebration_lbl.theme_type_variation = (
		&"NameLabelR5" if is_sup else (&"NameLabelR4" if rar == 4 else &"TitleLabel")
	)

	var name_lbl: Label = _info_vb.get_node("ChildName") as Label
	var rar_plate: PanelContainer = _info_vb.get_node("RarityRow/RarityPlate") as PanelContainer
	var els_flow: HFlowContainer = _info_vb.get_node("ElementsFlow") as HFlowContainer
	var muts_title: Label = _info_vb.get_node("MutationsTitle") as Label
	var muts_flow: HFlowContainer = _info_vb.get_node("MutationsFlow") as HFlowContainer
	var mega_lbl: Label = _info_vb.get_node("MegaPassiveLabel") as Label

	name_lbl.theme_type_variation = StringName("NameLabelR%d" % rar)
	name_lbl.text = GameData.display_name(_pet)
	rar_plate.theme_type_variation = StringName("RarityPlateR%d" % rar)
	(rar_plate.get_node("HBox/Icon") as TextureRect).texture = UiIcons.rarity(rar)
	(rar_plate.get_node("HBox/Label") as Label).text = str(rar_cfg["n"])
	_star_target = clampi(AfkRules.stars_of(_pet), 1, RarityStars.MAX_STARS)
	_stars.set_rarity(_star_target)
	_stars.set_star_size(18 if _compact else 20)
	var pwr: String = CurrencyRow.format_amount(GameData.power(_pet))
	(_info_vb.get_node("MetaLabel") as Label).text = (
		"Ур. %d · Сила %s" % [int(_pet.get("lvl", 1)), pwr]
	)

	_populate_elements(els_flow)
	_populate_mutations(muts_title, muts_flow)
	_populate_mega(is_sup, mega_lbl)

	name_lbl.visible = not _bind_art(is_sup)
	_populate_discovery()
	_update_action_buttons()


func _populate_elements(els_flow: HFlowContainer) -> void:
	_clear_children(els_flow)
	var e1: int = int(_pet.get("e1", 0))
	var e2: int = int(_pet.get("e2", e1))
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


func _populate_mutations(muts_title: Label, muts_flow: HFlowContainer) -> void:
	_clear_children(muts_flow)
	var muts: Array = _pet.get("muts", [])
	muts_title.visible = not muts.is_empty()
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


func _populate_mega(is_sup: bool, mega_lbl: Label) -> void:
	var pass_d: Dictionary = _pet.get("pass", {})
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


func _populate_discovery() -> void:
	var found: Dictionary = GameData.discovery_of(int(_pet.get("uid", -1)))
	var badge: Label = _result_card.get_node("CardVBox/HeaderRow/NewBadge") as Label
	badge.visible = bool(found.get("combo", false))
	var lines: PackedStringArray = []
	if bool(found.get("tier", false)):
		lines.append("Новая ступень!")
	for id: String in found.get("muts", []):
		var mutation: Dictionary = _find_by_id(GameData.MUTATIONS, id)
		lines.append("Новая мутация: " + str(mutation.get("n", id)))
	if bool(found.get("variant", false)):
		var variant: int = clampi(int(_pet.get("v", 0)), 0, GameData.VARIANTS.size() - 1)
		lines.append("Новый окрас: " + str(GameData.VARIANTS[variant]["n"]))
	var label: Label = _info_vb.get_node("DiscoveryLabel") as Label
	label.text = "\n".join(lines)
	label.visible = not lines.is_empty()


func _bind_art(is_sup: bool) -> bool:
	var tex: Texture2D = ArtCard.load_art(str(_pet.get("art", ""))) if is_sup else null
	var has_art: bool = tex != null
	if has_art:
		_art_card.bind(_pet, tex, false, holo_mat)
	_art_card.visible = has_art
	_pet_view.visible = not has_art
	_showcase_frame.self_modulate.a = 0.0 if has_art else 1.0
	if is_instance_valid(_showcase_kit_frame):
		_showcase_kit_frame.visible = not has_art
		if not has_art:
			_showcase_kit_frame.texture = UiKit.rarity_frame(_rarity)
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
	var uid: int = int(_pet.get("uid", -1))
	_view_btn.visible = uid >= 0 and not GameData.get_by_uid(uid).is_empty()
	_view_btn.text = "Рассмотреть"
	_view_btn.tooltip_text = "Открыть питомца в Супердоме"

	var can_again: bool = _allow_again and GameData.can_summon(_summon_kind, _summon_count)
	_again_btn.visible = can_again
	if can_again:
		var icon_id: String = str(SummonRules.CURRENCY.get(_summon_kind, "scroll"))
		_again_btn.icon = UltButton.sized_icon(UiIcons.get_icon(icon_id), 22)
		_again_btn.text = "Ещё раз" if _summon_count == 1 else ("Ещё ×%d" % _summon_count)
		_again_btn.tooltip_text = "Призвать ещё раз"
	_done_btn.theme_type_variation = &"Button" if can_again else &"PrimaryButton"


func _apply_theme(is_night: bool = true) -> void:
	var th: Theme = UiWindow.get_theme_for_mode(is_night)
	if th != null:
		theme = th


func _on_currency_changed(_id: String, _val: int) -> void:
	if visible and is_node_ready() and not _pet.is_empty():
		_update_action_buttons()


func _on_view_pressed() -> void:
	var uid: int = int(_pet.get("uid", -1))
	close()
	if uid >= 0:
		view_creature_requested.emit(uid)


func _on_again_pressed() -> void:
	if _allow_again and GameData.can_summon(_summon_kind, _summon_count):
		summon_again_requested.emit(_summon_kind, _summon_count)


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


func _apply_compact() -> void:
	if not is_node_ready():
		return
	var bh: float = float(UiTokens.TOUCH_MIN_COMPACT if _compact else UiTokens.TOUCH_MIN)
	_close_btn.custom_minimum_size = Vector2(bh, bh)
	for b: Button in [_view_btn, _again_btn, _done_btn]:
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
