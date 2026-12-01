class_name TurnIndicator
extends PanelContainer
## Compact turn-state chip floating at top-center of the battle stage:
## "Твой ход" (TurnPlayerChip with gentle pulse while awaiting input) /
## "Ход соперника" (TurnEnemyChip while the enemy's action plays).

const PULSE_SCALE: float = 1.035
const PULSE_HALF_SEC: float = 0.7

var current_side: String = "player"

var _pulsing: bool = false
var _pulse_tw: Tween = null

@onready var icon_rect: TextureRect = $Row/IconRect
@onready var turn_lbl: Label = $Row/TurnLabel


func _ready() -> void:
	resized.connect(_sync_pivot)
	_sync_pivot()
	set_turn(current_side, _pulsing)


func _exit_tree() -> void:
	_stop_pulse()


func set_turn(side: String, pulsing: bool = false) -> void:
	current_side = side
	_pulsing = pulsing
	if not is_node_ready():
		return
	var is_enemy: bool = side == "enemy"
	theme_type_variation = &"TurnEnemyChip" if is_enemy else &"TurnPlayerChip"
	turn_lbl.text = "Ход соперника" if is_enemy else "Твой ход"
	var ic: Texture2D = (
		UiIcons.get_icon("hourglass") if is_enemy else UiIcons.get_icon("swords")
	)
	if ic == null:
		ic = UiIcons.get_icon("swords")
	icon_rect.texture = ic
	icon_rect.visible = ic != null
	_sync_pivot()
	if _pulsing and visible and is_inside_tree():
		_start_pulse()
	else:
		_stop_pulse()


func set_compact(on: bool) -> void:
	if not is_node_ready():
		return
	var ic_px: float = 18.0 if on else 20.0
	icon_rect.custom_minimum_size = Vector2(ic_px, ic_px)


func _sync_pivot() -> void:
	pivot_offset = size * 0.5


func _start_pulse() -> void:
	if _pulse_tw != null and _pulse_tw.is_valid():
		return
	scale = Vector2.ONE
	_pulse_tw = create_tween().set_loops()
	_pulse_tw.tween_property(
		self, "scale", Vector2.ONE * PULSE_SCALE, PULSE_HALF_SEC
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_pulse_tw.tween_property(
		self, "scale", Vector2.ONE, PULSE_HALF_SEC
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _stop_pulse() -> void:
	if _pulse_tw != null and _pulse_tw.is_valid():
		_pulse_tw.kill()
	_pulse_tw = null
	scale = Vector2.ONE
