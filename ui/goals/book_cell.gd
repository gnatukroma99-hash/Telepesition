class_name BookCell
extends Button

const SILHOUETTE: Shader = preload("res://shaders/goals_silhouette.gdshader")

var combo_key: String = ""
var discovered: bool = false
var best_tier: int = -1
var supreme: bool = false
var portrait: TextureRect
var tier_label: Label
var _crown: TextureRect
var _question: Label
var _sample: Dictionary = {}
var _signature: String = ""
var _bound_signature: String = ""


func _ready() -> void:
	custom_minimum_size = Vector2(56, 56)
	theme_type_variation = &"ToggleCardButton"
	mouse_filter = Control.MOUSE_FILTER_PASS
	portrait = GoalsUi.icon(self, null, 0)
	portrait.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	portrait.offset_left = 3
	portrait.offset_right = -3
	portrait.offset_bottom = -4
	_question = GoalsUi.label(self, "?", &"OutlinedLabel")
	_question.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_question.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_question.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tier_label = GoalsUi.label(self, "", &"GoldLabel")
	tier_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	tier_label.offset_left = -30
	tier_label.offset_top = -24
	tier_label.offset_right = -3
	tier_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_crown = GoalsUi.icon(self, UiIcons.get_icon("crown"), 0)
	_crown.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_crown.offset_left = -24
	_crown.offset_bottom = 22
	_crown.offset_right = -2


func bind(key: String, tier: int, has_supreme: bool) -> void:
	combo_key = key
	best_tier = tier
	discovered = tier >= 0
	supreme = has_supreme
	_sample = BookSamples.creature(key, maxi(0, tier), has_supreme)
	_signature = Portraits.key_for(_sample, 80)
	if discovered:
		portrait.material = null
	else:
		var silhouette := ShaderMaterial.new()
		silhouette.shader = SILHOUETTE
		portrait.material = silhouette
	_question.visible = not discovered
	tier_label.text = BookSamples.ROMAN[maxi(0, tier)] if tier > 0 and not supreme else ""
	_crown.visible = supreme
	tooltip_text = BookSamples.pair_name(key)
	if not discovered:
		tooltip_text += "\n" + BookSamples.recipe(key)
	elif tier > 0:
		tooltip_text += "\nСтупень " + BookSamples.ROMAN[tier]


func needs_portrait() -> bool:
	return _bound_signature != _signature


func bake_visible() -> void:
	if not is_visible_in_tree() or not needs_portrait():
		return
	_bound_signature = _signature
	Portraits.bind_portrait(portrait, _sample, 80)
