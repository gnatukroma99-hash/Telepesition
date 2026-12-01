class_name HpPlate
extends PanelContainer
## Battle HUD HP plate (Pokemon layout: sits beside its fighter, never over its body).
## Displays name (GameData.display_name), level, element icons, colour-coded HP bar
## (HpBarHigh/Mid/Low), hp/max readout, status icon + turns badge, reserve dots,
## and optional enemy EnergyGauge.

const WIDTH_NORMAL: float = 276.0
const WIDTH_COMPACT: float = 236.0
const BAR_NORMAL: Vector2 = Vector2(120.0, 14.0)
const BAR_COMPACT: Vector2 = Vector2(86.0, 12.0)
const DOT_NORMAL: float = 14.0
const DOT_COMPACT: float = 12.0
const SWAP_TWEEN_SEC: float = 0.2

var is_enemy: bool = false
var energy_gauge: EnergyGauge = null

var _compact: bool = false
var _el_key: String = ""
var _el_icons: Array[TextureRect] = []
var _reserve_dots: Array[Panel] = []
var _move_tw: Tween = null
var _target_pos: Vector2 = Vector2.ZERO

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
	_apply_compact()
	if is_enemy and energy_gauge == null:
		_attach_energy_gauge()


func _exit_tree() -> void:
	_kill_tween()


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
	var p: Dictionary = fighter["p"]
	var max_hp: int = maxi(1, int(fighter.get("max", 1)))
	var hp_clamped: int = clampi(shown_hp, 0, max_hp)
	name_lbl.text = GameData.display_name(p)
	level_lbl.text = "Ур. %d" % int(p.get("lvl", 1))
	hp_val_lbl.text = "%d/%d" % [hp_clamped, max_hp]
	hp_bar.max_value = float(max_hp)
	hp_bar.value = float(hp_clamped)
	_apply_hp_bar_variation(float(hp_clamped) / float(max_hp))
	_update_elements(p)
	_update_status(fighter)
	_update_reserve_dots(team, active_idx, hp_clamped)
	if is_enemy and energy_gauge != null:
		energy_gauge.update_energy(
			shown_energy, BattleRules.ENERGY_MAX, fighter.get("ult", {})
		)
	reset_size()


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
	if ratio > 0.50:
		hp_bar.theme_type_variation = &"HpBarHigh"
	elif ratio > 0.20:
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
	if _move_tw != null and _move_tw.is_valid():
		_move_tw.kill()
	_move_tw = null
