class_name GoalsUi
extends RefCounted
## Small themed building blocks shared by the goals panels.

const REWARD: PackedScene = preload("res://ui/goals/reward_line.tscn")


static func label(parent: Node, text: String, style: StringName = &"DimLabel") -> Label:
	var node := Label.new()
	node.text = text
	node.theme_type_variation = style
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(node)
	return node


static func icon(parent: Node, texture: Texture2D, px: float = 24.0) -> TextureRect:
	var node := TextureRect.new()
	node.texture = texture
	node.custom_minimum_size = Vector2(px, px)
	node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	node.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(node)
	return node


static func button(parent: Node, text: String, style: StringName = &"PrimaryButton") -> Button:
	var node := Button.new()
	node.text = text
	node.theme_type_variation = style
	node.custom_minimum_size.y = UiTokens.TOUCH_MIN
	node.mouse_filter = Control.MOUSE_FILTER_PASS
	parent.add_child(node)
	return node


static func bar(parent: Node) -> ProgressBar:
	var node := ProgressBar.new()
	node.theme_type_variation = &"StatBar"
	node.show_percentage = false
	node.custom_minimum_size.y = 10
	node.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	node.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(node)
	return node


static func reward(parent: Node) -> RewardLine:
	var node: RewardLine = REWARD.instantiate()
	parent.add_child(node)
	return node


static func column(parent: Node, gap: int = 8) -> VBoxContainer:
	var node := VBoxContainer.new()
	node.mouse_filter = Control.MOUSE_FILTER_PASS
	node.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	node.add_theme_constant_override("separation", gap)
	parent.add_child(node)
	return node


static func row(parent: Node, gap: int = 8) -> HBoxContainer:
	var node := HBoxContainer.new()
	node.mouse_filter = Control.MOUSE_FILTER_PASS
	node.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	node.add_theme_constant_override("separation", gap)
	parent.add_child(node)
	return node


static func panel(
	parent: Node, style: StringName = &"InnerPanel", focusable: bool = false
) -> PanelContainer:
	var node: PanelContainer = GoalsFocusPanel.new() if focusable else PanelContainer.new()
	node.mouse_filter = Control.MOUSE_FILTER_PASS
	node.theme_type_variation = style
	node.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(node)
	return node
