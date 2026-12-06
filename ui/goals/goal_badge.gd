class_name GoalBadge
extends PanelContainer

var count: int = 0
var _label: Label


func _ready() -> void:
	theme_type_variation = &"ChipPanel"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label = GoalsUi.label(self, "", &"GoldLabel")
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	set_count(count)


func set_count(value: int) -> void:
	count = maxi(0, value)
	visible = count > 0
	if is_instance_valid(_label):
		_label.text = str(count)
		tooltip_text = "Награды: %d" % count
