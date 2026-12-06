class_name RewardLine
extends HBoxContainer
## Shared reward readout used by the goals screen and the daily gift dialog.

var _custard: int = 0
var _mutagen: int = 0
var _compact: bool = false

@onready var cup_icon: TextureRect = $Custard/Icon
@onready var _cup_value: Label = $Custard/Value
@onready var _dose: HBoxContainer = $Mutagen
@onready var _dose_icon: TextureRect = $Mutagen/Icon
@onready var _dose_value: Label = $Mutagen/Value


func _ready() -> void:
	cup_icon.texture = UiIcons.get_icon("custard")
	_dose_icon.texture = UiIcons.get_icon("mutagen")
	_apply()


func set_reward(custard: int, mutagen: int) -> void:
	_custard = maxi(0, custard)
	_mutagen = maxi(0, mutagen)
	if is_node_ready():
		_apply()


func set_compact(on: bool) -> void:
	_compact = on
	if is_node_ready():
		_apply()


func _apply() -> void:
	_cup_value.text = str(_custard)
	_dose_value.text = str(_mutagen)
	_dose.visible = _mutagen > 0
	var px: float = 18.0 if _compact else 22.0
	cup_icon.custom_minimum_size = Vector2(px, px)
	_dose_icon.custom_minimum_size = Vector2(px, px)
	tooltip_text = RuPlural.count(_custard, "пузи-крема", "пузи-крема", "пузи-крема")
	if _mutagen > 0:
		tooltip_text += " · " + RuPlural.count(_mutagen, "доза", "дозы", "доз") + " мутагена"
