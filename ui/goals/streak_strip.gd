class_name StreakStrip
extends HBoxContainer
## Seven calendar gifts (resolved AFK CurrencyRow per day). Pure presentation.

var _streak: int = 1
var _gift_ready: bool = false
var _compact: bool = false
var _days: Array[PanelContainer] = []
var _columns: Array[VBoxContainer] = []
var _labels: Array[Label] = []
var _checks: Array[TextureRect] = []
var _rewards: Array[CurrencyRow] = []
var _rewards_extra: Array[CurrencyRow] = []


func _ready() -> void:
	for i in 7:
		var card := PanelContainer.new()
		card.name = "Day%d" % (i + 1)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.mouse_filter = Control.MOUSE_FILTER_PASS
		add_child(card)
		_days.append(card)
		var column := VBoxContainer.new()
		column.mouse_filter = Control.MOUSE_FILTER_IGNORE
		column.alignment = BoxContainer.ALIGNMENT_CENTER
		column.add_theme_constant_override("separation", 4)
		card.add_child(column)
		_columns.append(column)
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 4)
		column.add_child(row)
		var label := Label.new()
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(label)
		_labels.append(label)
		var check := TextureRect.new()
		check.custom_minimum_size = Vector2(16, 16)
		check.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		check.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		check.mouse_filter = Control.MOUSE_FILTER_IGNORE
		check.texture = UiIcons.get_icon("check")
		row.add_child(check)
		_checks.append(check)
		var reward := CurrencyRow.new()
		reward.add_theme_constant_override("separation", 5)
		column.add_child(reward)
		_rewards.append(reward)
		var extra := CurrencyRow.new()
		extra.add_theme_constant_override("separation", 4)
		extra.visible = false
		column.add_child(extra)
		_rewards_extra.append(extra)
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
	add_theme_constant_override("separation", 4 if _compact else 6)
	var today: int = (_streak - 1) % 7
	var week: int = _streak - today
	var icon_px: float = 15.0 if _compact else 18.0
	var rew_sep: int = 4 if _compact else 5
	for i in 7:
		var current: bool = i == today
		var claimed: bool = i < today or (current and not _gift_ready)
		_days[i].theme_type_variation = &"ShowcasePanel" if current else &"InnerPanel"
		if current and _gift_ready:
			_days[i].theme_type_variation = &"RarityPlateR4"
		_days[i].modulate.a = 1.0 if i <= today else 0.66
		_columns[i].add_theme_constant_override("separation", 2 if _compact else 4)
		_labels[i].text = str(week + i) if _compact else "День %d" % (week + i)
		_labels[i].theme_type_variation = &"GoldLabel" if current else &"DimLabel"
		_checks[i].visible = claimed
		var reward: Dictionary = GameData.resolve_reward(DailyQuests.gift_for(i + 1))
		_bind_day_reward(i, reward, icon_px, rew_sep)
		_days[i].tooltip_text = "Сегодня" if current else "День %d" % (week + i)
		# The reward theme's soft shadow gives today a static, inexpensive glow.
		if current and _gift_ready:
			_days[i].tooltip_text = "Подарок ждёт тебя"
	queue_redraw()


func _draw() -> void:
	if _days.size() < 2:
		return
	var y: float = size.y * 0.5
	var x0: float = _days[0].position.x + _days[0].size.x * 0.5
	var x1: float = _days[-1].position.x + _days[-1].size.x * 0.5
	if x1 > x0:
		draw_line(Vector2(x0, y), Vector2(x1, y), Color("#d8a648", 0.55), 4.0)
	if _gift_ready:
		var today: int = (_streak - 1) % 7
		if today >= 0 and today < _days.size():
			var d: PanelContainer = _days[today]
			var dot: Texture2D = UiKit.tex("dot_red")
			if dot != null:
				draw_texture_rect(
					dot, Rect2(d.position.x + d.size.x - 16.0, d.position.y - 4.0, 18.0, 18.0),
					false
				)


func _bind_day_reward(i: int, reward: Dictionary, icon_px: float, sep: int) -> void:
	var row1: CurrencyRow = _rewards[i]
	var row2: CurrencyRow = _rewards_extra[i]
	row1.set_icon_px(icon_px)
	row1.add_theme_constant_override("separation", sep)
	row1.set_short(true)
	row2.set_icon_px(icon_px)
	row2.add_theme_constant_override("separation", sep)
	row2.set_short(true)
	# Two rewards per row: a day with three in one row made the week wider than the gift card.
	if reward.size() <= 2:
		row1.set_reward(reward)
		row2.visible = false
		return
	var first: Dictionary = {}
	var second: Dictionary = {}
	var taken: int = 0
	for id: String in AfkRules.CURRENCIES:
		var v: int = int(reward.get(id, 0))
		if v <= 0:
			continue
		if taken < 2:
			first[id] = v
		else:
			second[id] = v
		taken += 1
	row1.set_reward(first)
	row2.set_reward(second)
	row2.visible = not second.is_empty()
