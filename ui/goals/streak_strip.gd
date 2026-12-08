class_name StreakStrip
extends HBoxContainer
## Seven calendar gifts. Pure presentation: the owner handles claiming.

const REWARD_SCENE: PackedScene = preload("res://ui/goals/reward_line.tscn")

var _streak: int = 1
var _gift_ready: bool = false
var _compact: bool = false
var _days: Array[PanelContainer] = []
var _labels: Array[Label] = []
var _checks: Array[TextureRect] = []
var _rewards: Array[RewardLine] = []


func _ready() -> void:
	for i in 7:
		var card := PanelContainer.new()
		card.name = "Day%d" % (i + 1)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(card)
		_days.append(card)
		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation", 2)
		card.add_child(column)
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		column.add_child(row)
		var label := Label.new()
		row.add_child(label)
		_labels.append(label)
		var check := TextureRect.new()
		check.custom_minimum_size = Vector2(16, 16)
		check.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		check.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		check.texture = UiIcons.get_icon("check")
		row.add_child(check)
		_checks.append(check)
		var reward: RewardLine = REWARD_SCENE.instantiate()
		column.add_child(reward)
		_rewards.append(reward)
	_apply()


func set_state(streak: int, gift_ready: bool) -> void:
	_streak = maxi(1, streak)
	_gift_ready = gift_ready
	if is_node_ready():
		_apply()


func set_compact(on: bool) -> void:
	_compact = on
	if is_node_ready():
		_apply()


func _apply() -> void:
	var today: int = (_streak - 1) % 7
	var week: int = _streak - today
	for i in 7:
		var current: bool = i == today
		var claimed: bool = i < today or (current and not _gift_ready)
		_days[i].theme_type_variation = &"ShowcasePanel" if current else &"InnerPanel"
		if current and _gift_ready:
			_days[i].theme_type_variation = &"RarityPlateR4"
		_days[i].modulate.a = 1.0 if i <= today else 0.66
		_labels[i].text = str(week + i) if _compact else "День %d" % (week + i)
		_labels[i].theme_type_variation = &"GoldLabel" if current else &"DimLabel"
		_checks[i].visible = claimed
		var reward: Dictionary = DailyQuests.gift_for(i + 1)
		_rewards[i].set_reward(int(reward.get("custard", 0)), int(reward.get("mutagen", 0)))
		_rewards[i].set_compact(_compact)
		_days[i].tooltip_text = "Сегодня" if current else "День %d" % (week + i)
		# The reward theme's soft shadow gives today a static, inexpensive glow.
		if current and _gift_ready:
			_days[i].tooltip_text = "Подарок ждёт тебя"
