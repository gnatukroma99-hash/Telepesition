class_name HpPlate
extends PanelContainer
## Battle HUD HP plate (Pokemon layout: sits beside its fighter, never over its body).
## Displays name (GameData.display_name), level, element icons, colour-coded HP bar
## (HpBarHigh > 50%, HpBarMid > 25%, HpBarLow <= 25% with light pulse < 25%),
## smooth 0.35 s HP transitions, light ghost damage bar catching up after 0.4 s,
## green heal flash, hp/max readout, status icon + turns badge, reserve dots,
## and optional enemy EnergyGauge.

const WIDTH_NORMAL: float = 276.0
const WIDTH_COMPACT: float = 236.0
const BAR_NORMAL: Vector2 = Vector2(120.0, 14.0)
const BAR_COMPACT: Vector2 = Vector2(86.0, 12.0)
const DOT_NORMAL: float = 14.0
const DOT_COMPACT: float = 12.0
const SWAP_TWEEN_SEC: float = 0.2
const HP_TWEEN_SEC: float = 0.35
const GHOST_DELAY_SEC: float = 0.40
const GHOST_CATCH_SEC: float = 0.32
const HEAL_FLASH_SEC: float = 0.45
const LOW_HP_RATIO: float = 0.25
const MID_HP_RATIO: float = 0.50

static var _ghost_sb_night: StyleBoxFlat = null
static var _ghost_sb_day: StyleBoxFlat = null
static var _heal_sb: StyleBoxFlat = null
static var _pulse_sb: StyleBoxFlat = null

var is_enemy: bool = false
var energy_gauge: EnergyGauge = null

var _compact: bool = false
var _el_key: String = ""
var _el_icons: Array[TextureRect] = []
var _reserve_dots: Array[Panel] = []
var _move_tw: Tween = null
var _target_pos: Vector2 = Vector2.ZERO

var _hp_overlay: Control = null
var _hp_initialized: bool = false
var _fighter_key: String = ""
var _max_hp: int = 1
var _target_hp: int = 1
var _disp_hp: float = 1.0
var _ghost_hp: float = 1.0
var _heal_flash: float = 0.0
var _low_pulsing: bool = false
var _pulse_t: float = 0.0
var _hp_tw: Tween = null
var _ghost_tw: Tween = null
var _heal_tw: Tween = null

@onready var name_lbl: Label = $VBox/HeaderRow/NameLabel
@onready var level_lbl: Label = $VBox/HeaderRow/LevelLabel
@onready var hp_bar: ProgressBar = $VBox/HpRow/HpBar
@onready var hp_val_lbl: Label = $VBox/HpRow/HpValueLabel
@onready var status_box: HBoxContainer = $VBox/FooterRow/StatusBox
@onready var status_icon: TextureRect = $VBox/FooterRow/StatusBox/StatusIcon
@onready var status_turns_lbl: Label = $VBox/FooterRow/StatusBox/StatusTurnsLabel
@onready var _vbox: VBoxContainer = $VBox
@onready var _el_box: HBoxContainer = $VBox/HeaderRow/ElementsBox
@onready var _reserve_box: HBoxContainer = $VBox/FooterRow/ReserveBox


func _ready() -> void:
	set_process(false)
	_ensure_hp_overlay()
	_apply_compact()
	if is_enemy and energy_gauge == null:
		_attach_energy_gauge()


func _exit_tree() -> void:
	_kill_tween()
	_kill_hp_tweens()
	set_process(false)


func _process(delta: float) -> void:
	if not _low_pulsing:
		set_process(false)
		return
	_pulse_t += delta * 5.2
	var w: float = 0.5 + 0.5 * sin(_pulse_t)
	hp_bar.self_modulate = Color(1.0 + 0.16 * w, 1.0 - 0.08 * w, 1.0 - 0.06 * w, 1.0)
	if is_instance_valid(_hp_overlay):
		_hp_overlay.queue_redraw()


func configure(p_is_enemy: bool) -> void:
	is_enemy = p_is_enemy
	if is_enemy and is_node_ready() and energy_gauge == null:
		_attach_energy_gauge()


func set_compact(on: bool) -> void:
	if _compact == on:
		return
	_compact = on
	if is_node_ready():
		_apply_compact()


func update_fighter(
	fighter: Dictionary,
	shown_hp: int,
	team: Array,
	active_idx: int,
	shown_energy: int = 0
) -> void:
	if not is_node_ready() or fighter.is_empty():
		return
	_ensure_hp_overlay()
	var p: Dictionary = fighter["p"]
	var max_hp: int = maxi(1, int(fighter.get("max", 1)))
	var hp_clamped: int = clampi(shown_hp, 0, max_hp)
	var disp_name: String = GameData.display_name(p)
	name_lbl.text = disp_name
	level_lbl.text = "Ур. %d" % int(p.get("lvl", 1))
	hp_val_lbl.text = "%d/%d" % [hp_clamped, max_hp]
	hp_bar.max_value = float(max_hp)

	var next_key: String = "%d|%s|%d" % [int(p.get("uid", -1)), disp_name, active_idx]
	var same_fighter: bool = _hp_initialized and next_key == _fighter_key and max_hp == _max_hp
	_fighter_key = next_key
	_max_hp = max_hp

	if not same_fighter or not is_inside_tree():
		_snap_hp_values(hp_clamped)
	elif hp_clamped < _target_hp:
		_animate_damage(hp_clamped)
	elif hp_clamped > _target_hp:
		_animate_heal(hp_clamped)
	else:
		_sync_hp_visuals()

	_update_elements(p)
	_update_status(fighter)
	_update_reserve_dots(team, active_idx, hp_clamped)
	if is_enemy and energy_gauge != null:
		energy_gauge.update_energy(
			shown_energy, BattleRules.ENERGY_MAX, fighter.get("ult", {})
		)
	reset_size()


func snap_hp_animations() -> void:
	if not is_node_ready():
		return
	_snap_hp_values(_target_hp)


func get_display_hp() -> float:
	return _disp_hp


func get_ghost_hp() -> float:
	return _ghost_hp


func is_low_hp_pulsing() -> bool:
	return _low_pulsing


func get_heal_flash() -> float:
	return _heal_flash


func set_plate_position(pos: Vector2, animate: bool = false, slide_dx: float = 0.0) -> void:
	_target_pos = pos
	_kill_tween()
	if not animate or not is_inside_tree():
		position = pos
		modulate.a = 1.0
		return
	if absf(slide_dx) > 0.5:
		position = pos + Vector2(slide_dx, 0.0)
		modulate.a = 0.25
	_move_tw = create_tween().set_parallel(true)
	_move_tw.tween_property(
		self, "position", pos, SWAP_TWEEN_SEC
	).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_move_tw.tween_property(
		self, "modulate:a", 1.0, SWAP_TWEEN_SEC
	).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func snap_to_target() -> void:
	_kill_tween()
	position = _target_pos
	modulate.a = 1.0


func _attach_energy_gauge() -> void:
	energy_gauge = EnergyGauge.new()
	energy_gauge.set_compact(_compact)
	_vbox.add_child(energy_gauge)


func _ensure_hp_overlay() -> void:
	if is_instance_valid(_hp_overlay) or not is_instance_valid(hp_bar):
		return
	_hp_overlay = Control.new()
	_hp_overlay.name = "HpFxOverlay"
	_hp_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hp_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hp_overlay.draw.connect(_draw_hp_overlay)
	hp_bar.add_child(_hp_overlay)


func _snap_hp_values(hp_val: int) -> void:
	_kill_hp_tweens()
	_hp_initialized = true
	_target_hp = hp_val
	_disp_hp = float(hp_val)
	_ghost_hp = float(hp_val)
	_heal_flash = 0.0
	if is_instance_valid(hp_val_lbl):
		hp_val_lbl.modulate = Color.WHITE
	_sync_hp_visuals()


func _animate_damage(next_hp: int) -> void:
	var prev_disp: float = _disp_hp
	_target_hp = next_hp
	_ghost_hp = maxf(_ghost_hp, prev_disp)
	_kill_single_tween(_hp_tw)
	_kill_single_tween(_ghost_tw)
	_kill_single_tween(_heal_tw)
	_heal_flash = 0.0
	hp_val_lbl.modulate = Color.WHITE

	_hp_tw = create_tween()
	_hp_tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_hp_tw.tween_method(_set_disp_hp, prev_disp, float(next_hp), HP_TWEEN_SEC)

	var ghost_start: float = _ghost_hp
	_ghost_tw = create_tween()
	_ghost_tw.tween_interval(GHOST_DELAY_SEC)
	_ghost_tw.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_ghost_tw.tween_method(_set_ghost_hp, ghost_start, float(next_hp), GHOST_CATCH_SEC)
	_sync_hp_visuals()


func _animate_heal(next_hp: int) -> void:
	var prev_disp: float = _disp_hp
	_target_hp = next_hp
	_kill_single_tween(_hp_tw)
	_kill_single_tween(_ghost_tw)
	_kill_single_tween(_heal_tw)
	_ghost_hp = minf(_ghost_hp, prev_disp)
	_heal_flash = 1.0
	hp_val_lbl.modulate = Color("#7dffcf")

	_hp_tw = create_tween()
	_hp_tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_hp_tw.tween_method(_set_disp_hp, prev_disp, float(next_hp), HP_TWEEN_SEC)

	_heal_tw = create_tween().set_parallel(true)
	_heal_tw.tween_method(_set_heal_flash, 1.0, 0.0, HEAL_FLASH_SEC).set_trans(
		Tween.TRANS_QUAD
	).set_ease(Tween.EASE_OUT)
	_heal_tw.tween_property(hp_val_lbl, "modulate", Color.WHITE, HEAL_FLASH_SEC)
	_sync_hp_visuals()


func _set_disp_hp(val: float) -> void:
	_disp_hp = val
	if _ghost_hp < _disp_hp:
		_ghost_hp = _disp_hp
	_sync_hp_visuals()


func _set_ghost_hp(val: float) -> void:
	_ghost_hp = maxf(val, _disp_hp)
	if is_instance_valid(_hp_overlay):
		_hp_overlay.queue_redraw()


func _set_heal_flash(val: float) -> void:
	_heal_flash = clampf(val, 0.0, 1.0)
	if is_instance_valid(_hp_overlay):
		_hp_overlay.queue_redraw()


func _sync_hp_visuals() -> void:
	hp_bar.value = _disp_hp
	var ratio: float = _disp_hp / float(maxi(1, _max_hp))
	_apply_hp_bar_variation(ratio)
	var target_ratio: float = float(_target_hp) / float(maxi(1, _max_hp))
	var want_pulse: bool = target_ratio > 0.0 and target_ratio < LOW_HP_RATIO
	if want_pulse != _low_pulsing:
		_low_pulsing = want_pulse
		if _low_pulsing:
			_pulse_t = 0.0
			set_process(true)
		else:
			set_process(false)
			hp_bar.self_modulate = Color.WHITE
	if is_instance_valid(_hp_overlay):
		_hp_overlay.queue_redraw()


func _draw_hp_overlay() -> void:
	if not is_instance_valid(_hp_overlay):
		return
	var sz: Vector2 = _hp_overlay.size
	if sz.x <= 4.0 or sz.y <= 2.0 or _max_hp <= 0:
		return
	_ensure_overlay_styles()
	var max_f: float = float(_max_hp)
	var disp_r: float = clampf(_disp_hp / max_f, 0.0, 1.0)
	var ghost_r: float = clampf(_ghost_hp / max_f, 0.0, 1.0)
	var pad_x: float = 2.0
	var pad_y: float = 2.0
	var inner_w: float = maxf(0.0, sz.x - pad_x * 2.0)
	var inner_h: float = maxf(2.0, sz.y - pad_y * 2.0)

	# Light ghost bar segment showing recent HP lost before it catches up
	if ghost_r > disp_r + 0.002:
		var gx0: float = pad_x + disp_r * inner_w
		var gx1: float = pad_x + ghost_r * inner_w
		var gw: float = maxf(3.0, gx1 - gx0)
		var g_rect := Rect2(Vector2(gx0, pad_y), Vector2(gw, inner_h))
		var sb: StyleBoxFlat = _ghost_sb_night if GameData.night_mode else _ghost_sb_day
		_hp_overlay.draw_style_box(sb, g_rect)

	# Green flash across filled bar on heal
	if _heal_flash > 0.01 and disp_r > 0.002:
		var fw: float = maxf(4.0, disp_r * inner_w)
		_heal_sb.bg_color = Color(0.45, 1.0, 0.72, 0.62 * _heal_flash)
		_heal_sb.border_color = Color(0.85, 1.0, 0.92, 0.85 * _heal_flash)
		_hp_overlay.draw_style_box(_heal_sb, Rect2(Vector2(pad_x, pad_y), Vector2(fw, inner_h)))

	# Subtle red highlight breathe when HP < 25 %
	if _low_pulsing and disp_r > 0.002:
		var w: float = 0.5 + 0.5 * sin(_pulse_t)
		var pw: float = maxf(4.0, disp_r * inner_w)
		_pulse_sb.bg_color = Color(1.0, 0.48, 0.58, 0.28 * w)
		_hp_overlay.draw_style_box(_pulse_sb, Rect2(Vector2(pad_x, pad_y), Vector2(pw, inner_h)))


static func _ensure_overlay_styles() -> void:
	if _ghost_sb_night != null:
		return
	_ghost_sb_night = StyleBoxFlat.new()
	_ghost_sb_night.bg_color = Color("#fff0c4")
	_ghost_sb_night.border_color = Color("#ffffff")
	_ghost_sb_night.border_width_top = 1
	_ghost_sb_night.set_corner_radius_all(6)

	_ghost_sb_day = StyleBoxFlat.new()
	_ghost_sb_day.bg_color = Color("#ffe08a")
	_ghost_sb_day.border_color = Color("#d97706")
	_ghost_sb_day.set_border_width_all(1)
	_ghost_sb_day.set_corner_radius_all(6)

	_heal_sb = StyleBoxFlat.new()
	_heal_sb.border_width_top = 2
	_heal_sb.set_corner_radius_all(6)

	_pulse_sb = StyleBoxFlat.new()
	_pulse_sb.set_corner_radius_all(6)


func _apply_compact() -> void:
	var w: float = WIDTH_COMPACT if _compact else WIDTH_NORMAL
	custom_minimum_size = Vector2(w, 0.0)
	_vbox.add_theme_constant_override("separation", 3 if _compact else 4)
	hp_bar.custom_minimum_size = BAR_COMPACT if _compact else BAR_NORMAL
	var ic_px: float = 18.0 if _compact else 20.0
	status_icon.custom_minimum_size = Vector2(ic_px, ic_px)
	for tr: TextureRect in _el_icons:
		tr.custom_minimum_size = Vector2(ic_px, ic_px)
	var dot_px: float = DOT_COMPACT if _compact else DOT_NORMAL
	for dot: Panel in _reserve_dots:
		dot.custom_minimum_size = Vector2(dot_px, dot_px)
	if energy_gauge != null:
		energy_gauge.set_compact(_compact)
	size = Vector2(w, 0.0)


func _apply_hp_bar_variation(ratio: float) -> void:
	if ratio > MID_HP_RATIO:
		hp_bar.theme_type_variation = &"HpBarHigh"
	elif ratio > LOW_HP_RATIO:
		hp_bar.theme_type_variation = &"HpBarMid"
	else:
		hp_bar.theme_type_variation = &"HpBarLow"


func _update_elements(p: Dictionary) -> void:
	var e1: int = int(p.get("e1", 0))
	var e2: int = int(p.get("e2", e1))
	var key: String = "%d_%d" % [e1, e2]
	if key == _el_key and not _el_icons.is_empty():
		return
	_el_key = key
	var want: Array[int] = [e1]
	if e2 != e1:
		want.append(e2)
	var ic_px: float = 18.0 if _compact else 20.0
	while _el_icons.size() < want.size():
		var tr := TextureRect.new()
		tr.custom_minimum_size = Vector2(ic_px, ic_px)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_el_box.add_child(tr)
		_el_icons.append(tr)
	for i in range(_el_icons.size()):
		var tr: TextureRect = _el_icons[i]
		if i < want.size():
			tr.texture = UiIcons.element(want[i])
			tr.visible = tr.texture != null
		else:
			tr.visible = false


func _update_status(fighter: Dictionary) -> void:
	var st_id: String = str(fighter.get("status", ""))
	if st_id.is_empty():
		status_box.visible = false
		status_turns_lbl.text = ""
		status_box.tooltip_text = ""
		return
	var tex: Texture2D = UiIcons.status(st_id)
	var turns: int = int(fighter.get("status_turns", 0))
	var st_ru: String = str(GameData.STATUS_NAMES.get(st_id, st_id))
	status_icon.texture = tex
	status_icon.visible = tex != null
	status_turns_lbl.text = str(turns) if turns > 0 else ""
	status_turns_lbl.visible = turns > 0
	status_box.tooltip_text = (
		"%s — осталось ходов: %d" % [st_ru, turns] if turns > 0 else st_ru
	)
	status_box.visible = tex != null or turns > 0


func _update_reserve_dots(team: Array, active_idx: int, shown_active_hp: int) -> void:
	var dot_px: float = DOT_COMPACT if _compact else DOT_NORMAL
	while _reserve_dots.size() < team.size():
		var dot := Panel.new()
		dot.custom_minimum_size = Vector2(dot_px, dot_px)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_reserve_box.add_child(dot)
		_reserve_dots.append(dot)
	for i in range(_reserve_dots.size()):
		var dot: Panel = _reserve_dots[i]
		if i >= team.size():
			dot.visible = false
			continue
		dot.visible = true
		var f: Dictionary = team[i]
		var hp_val: int = shown_active_hp if i == active_idx else int(f.get("hp", 0))
		if i == active_idx and hp_val > 0:
			dot.theme_type_variation = &"ReserveDotActive"
		elif hp_val > 0:
			dot.theme_type_variation = &"ReserveDotAlive"
		else:
			dot.theme_type_variation = &"ReserveDotFainted"


func _kill_tween() -> void:
	_kill_single_tween(_move_tw)
	_move_tw = null


func _kill_hp_tweens() -> void:
	_kill_single_tween(_hp_tw)
	_kill_single_tween(_ghost_tw)
	_kill_single_tween(_heal_tw)
	_hp_tw = null
	_ghost_tw = null
	_heal_tw = null


func _kill_single_tween(tw: Tween) -> void:
	if tw != null and tw.is_valid():
		tw.kill()
