class_name StageCard
extends PanelContainer
## Next-stage summary card on the Поход map: stage title & boss badge, team vs enemy power,
## 3 enemy portraits (level, elements, boss crown), first-clear reward (CurrencyRow), team
## preview + «Команда» button, and the primary gold «В бой · X-Y» button (CoachTarget "fight").
## Shows read-only cleared state when viewing an earlier chapter, or «Поход пройден!» at 240/240.

signal fight_pressed
signal change_team_pressed
signal jump_to_current_pressed

var _compact: bool = false
var _narrow: bool = false
var _can_fight: bool = false
var _is_read_only: bool = false
var _stage: int = 0

var _vbox: VBoxContainer
var _title_lbl: Label
var _boss_badge: Label
var _power_lbl: Label
var _enemies_row: HBoxContainer
var _enemy_slots: Array[Dictionary] = []
var _reward_box: HBoxContainer
var _reward_lbl: Label
var _reward_row: CurrencyRow
var _readonly_lbl: Label
var _team_panel: PanelContainer
var _team_row: HBoxContainer
var _team_portraits: Array[TextureRect] = []
var _team_empty_lbl: Label
var _team_btn: Button
var _fight_btn: Button
var _jump_btn: Button


func _ready() -> void:
	theme_type_variation = &"CardPanelR4"
	_build_ui()
	_apply_compact()


func can_start_fight() -> bool:
	return _can_fight


func set_compact(on: bool) -> void:
	if _compact == on:
		return
	_compact = on
	if is_node_ready():
		_apply_compact()


func set_narrow(on: bool) -> void:
	if _narrow == on:
		return
	_narrow = on
	if is_node_ready():
		_apply_compact()


func bind_active(stage: int, team_units: Array, enemies: Array) -> void:
	if not is_node_ready():
		return
	_is_read_only = false
	_stage = stage
	var lbl: String = CampaignRules.label(stage)
	var kind: String = CampaignRules.boss_kind(stage)
	_title_lbl.text = "Этап %s" % lbl
	_bind_boss_badge(kind)

	var my_pwr: int = GameData.team_power()
	var en_pwr: int = 0
	for en_v in enemies:
		en_pwr += GameData.power(en_v as Dictionary)
	_power_lbl.visible = true
	_power_lbl.text = "Сила команды %s · Соперники %s" % [
		CurrencyRow.format_amount(my_pwr, _compact),
		CurrencyRow.format_amount(en_pwr, _compact),
	]
	_power_lbl.theme_type_variation = (
		&"SuccessLabel" if my_pwr >= en_pwr else &"WarningLabel"
	)

	_readonly_lbl.visible = false
	_enemies_row.visible = true
	_bind_enemies(enemies)

	var rew: Dictionary = GameData.resolve_reward(CampaignRules.first_clear_reward(stage))
	_reward_row.set_icon_px(20.0 if _compact else 22.0)
	_reward_row.set_short(_compact)
	_reward_row.set_reward(rew)
	_reward_box.visible = not _reward_row.is_empty()

	_bind_team(team_units)

	_can_fight = not team_units.is_empty() and not enemies.is_empty()
	_fight_btn.visible = true
	_fight_btn.disabled = not _can_fight
	_fight_btn.text = "В бой · %s" % lbl
	_fight_btn.tooltip_text = (
		"Начать бой этапа %s" % lbl if _can_fight else "Собери команду в Супердоме"
	)
	_jump_btn.visible = false


func bind_cleared_chapter(chapter: int, team_units: Array) -> void:
	if not is_node_ready():
		return
	_is_read_only = true
	_can_fight = false
	_title_lbl.text = "Глава %d пройдена!" % chapter
	_boss_badge.visible = false
	_power_lbl.visible = true
	_power_lbl.text = "Сила команды %s" % CurrencyRow.format_amount(GameData.team_power(), _compact)
	_power_lbl.theme_type_variation = &"GoldLabel"
	_enemies_row.visible = false
	_reward_box.visible = false
	_readonly_lbl.visible = true
	_readonly_lbl.text = "Все 20 этапов главы «%s» позади." % CampaignRules.chapter_name(chapter)
	_bind_team(team_units)
	_fight_btn.visible = false
	var done: bool = GameData.campaign_done()
	_jump_btn.visible = not done
	if not done:
		_jump_btn.text = "К этапу %s" % CampaignRules.label(GameData.campaign_next())


func bind_all_done(team_units: Array) -> void:
	if not is_node_ready():
		return
	_is_read_only = true
	_can_fight = false
	_title_lbl.text = "Поход пройден!"
	_boss_badge.visible = true
	_boss_badge.theme_type_variation = &"TagGoodLabel"
	_boss_badge.text = "240 / 240"
	_power_lbl.visible = true
	_power_lbl.text = "Сила команды %s" % CurrencyRow.format_amount(GameData.team_power(), _compact)
	_power_lbl.theme_type_variation = &"GoldLabel"
	_enemies_row.visible = false
	_reward_box.visible = false
	_readonly_lbl.visible = true
	_readonly_lbl.text = "Пройдены все 12 глав Похода! Сундук копит добычу на максимуме."
	_bind_team(team_units)
	_fight_btn.visible = false
	_jump_btn.visible = false


func _bind_boss_badge(kind: String) -> void:
	if kind == "guard":
		_boss_badge.visible = true
		_boss_badge.theme_type_variation = &"GoldLabel"
		_boss_badge.text = "Страж"
	elif kind == "final":
		_boss_badge.visible = true
		_boss_badge.theme_type_variation = &"GoldLabel"
		_boss_badge.text = "Босс главы"
	elif kind == "supreme":
		_boss_badge.visible = true
		_boss_badge.theme_type_variation = &"TagGoodLabel"
		_boss_badge.text = "Высшая лега"
	else:
		_boss_badge.visible = false


func _bind_enemies(enemies: Array) -> void:
	for i in range(_enemy_slots.size()):
		var slot: Dictionary = _enemy_slots[i]
		var card: PanelContainer = slot["card"]
		if i >= enemies.size():
			card.visible = false
			continue
		card.visible = true
		var en: Dictionary = enemies[i]
		var rar: int = AfkRules.rarity_of(en)
		var is_boss: bool = bool(en.get("boss", false))
		card.theme_type_variation = &"InnerPanel"
		var port: TextureRect = slot["portrait"]
		Portraits.bind_portrait(port, en, 128)
		var frame_n: NinePatchRect = slot["kit_frame"]
		var piece: String = (
			"frame_supreme" if is_boss
			else UiKit.RARITY_FRAMES[clampi(rar, 1, 5) - 1]
		)
		var fresh: NinePatchRect = UiKit.nine(piece, 0.14)
		frame_n.texture = fresh.texture
		frame_n.patch_margin_left = fresh.patch_margin_left
		frame_n.patch_margin_top = fresh.patch_margin_top
		frame_n.patch_margin_right = fresh.patch_margin_right
		frame_n.patch_margin_bottom = fresh.patch_margin_bottom
		fresh.free()
		var crown: TextureRect = slot["crown"]
		crown.visible = is_boss
		var lvl_lbl: Label = slot["lvl_lbl"]
		lvl_lbl.text = "Ур. %d" % int(en.get("lvl", 1))
		var e1: int = int(en.get("e1", 0))
		var e2: int = int(en.get("e2", e1))
		var el1: TextureRect = slot["el1"]
		var el2: TextureRect = slot["el2"]
		el1.texture = UiIcons.element(e1)
		el2.visible = e2 != e1
		if el2.visible:
			el2.texture = UiIcons.element(e2)
		card.tooltip_text = "%s · Ур. %d · Сила %s" % [
			GameData.display_name(en), int(en.get("lvl", 1)),
			CurrencyRow.format_amount(GameData.power(en)),
		]


func _bind_team(team_units: Array) -> void:
	var has_team: bool = not team_units.is_empty()
	_team_empty_lbl.visible = not has_team
	for i in range(_team_portraits.size()):
		var rect: TextureRect = _team_portraits[i]
		var frame: PanelContainer = rect.get_parent() as PanelContainer
		if i < team_units.size():
			var p: Dictionary = team_units[i]
			frame.visible = true
			frame.theme_type_variation = StringName("CardPanelR%d" % AfkRules.rarity_of(p))
			Portraits.bind_portrait(rect, p, 96)
			frame.tooltip_text = "%s · Ур. %d" % [GameData.display_name(p), int(p.get("lvl", 1))]
		else:
			frame.visible = false


func _build_ui() -> void:
	_vbox = VBoxContainer.new()
	_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(_vbox)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 8)
	_vbox.add_child(hdr)

	_title_lbl = Label.new()
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_lbl.theme_type_variation = &"TitleLabel"
	_title_lbl.text = "Этап 1-1"
	hdr.add_child(_title_lbl)

	_boss_badge = Label.new()
	_boss_badge.visible = false
	_boss_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hdr.add_child(_boss_badge)

	_power_lbl = Label.new()
	_power_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_power_lbl.clip_text = true
	_power_lbl.theme_type_variation = &"SuccessLabel"
	_power_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_vbox.add_child(_power_lbl)

	_readonly_lbl = Label.new()
	_readonly_lbl.visible = false
	_readonly_lbl.theme_type_variation = &"DimLabel"
	_readonly_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_vbox.add_child(_readonly_lbl)

	_enemies_row = HBoxContainer.new()
	_enemies_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_enemies_row.add_theme_constant_override("separation", 8)
	_vbox.add_child(_enemies_row)
	for _i in range(CampaignRules.ENEMY_COUNT):
		var slot: Dictionary = _make_enemy_slot()
		_enemies_row.add_child(slot["card"] as Control)
		_enemy_slots.append(slot)

	_reward_box = HBoxContainer.new()
	_reward_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_reward_box.add_theme_constant_override("separation", 8)
	_vbox.add_child(_reward_box)

	_reward_lbl = Label.new()
	_reward_lbl.theme_type_variation = &"DimLabel"
	_reward_lbl.text = "Награда:"
	_reward_box.add_child(_reward_lbl)

	_reward_row = CurrencyRow.new()
	_reward_box.add_child(_reward_row)

	var team_panel := PanelContainer.new()
	team_panel.theme_type_variation = &"InnerPanel"
	_vbox.add_child(team_panel)
	_team_panel = team_panel

	_team_row = HBoxContainer.new()
	_team_row.add_theme_constant_override("separation", 6)
	team_panel.add_child(_team_row)

	for _i in range(GameData.TEAM_SIZE):
		var frame := PanelContainer.new()
		frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var rect := TextureRect.new()
		rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.add_child(rect)
		_team_row.add_child(frame)
		_team_portraits.append(rect)

	_team_empty_lbl = Label.new()
	_team_empty_lbl.visible = false
	_team_empty_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_team_empty_lbl.theme_type_variation = &"WarningLabel"
	_team_empty_lbl.text = "Команда пуста"
	_team_row.add_child(_team_empty_lbl)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_team_row.add_child(spacer)

	_team_btn = Button.new()
	_team_btn.text = "Команда"
	_team_btn.icon = UltButton.sized_icon(UiIcons.get_icon("team"), 20)
	_team_btn.tooltip_text = "Поменять команду или улучшить питомцев"
	_team_btn.pressed.connect(func() -> void: change_team_pressed.emit())
	_team_row.add_child(_team_btn)

	_fight_btn = Button.new()
	_fight_btn.theme_type_variation = &"PrimaryButton"
	_fight_btn.icon = UltButton.sized_icon(UiIcons.get_icon("swords"), 24)
	_fight_btn.text = "В бой · 1-1"
	_fight_btn.pressed.connect(func() -> void: fight_pressed.emit())
	CoachTarget.tag(_fight_btn, "fight")
	_vbox.add_child(_fight_btn)

	_jump_btn = Button.new()
	_jump_btn.visible = false
	_jump_btn.theme_type_variation = &"PrimaryButton"
	_jump_btn.icon = UltButton.sized_icon(UiIcons.get_icon("arrow_right"), 22)
	_jump_btn.text = "К текущему этапу"
	_jump_btn.pressed.connect(func() -> void: jump_to_current_pressed.emit())
	_vbox.add_child(_jump_btn)


func _make_enemy_slot() -> Dictionary:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.theme_type_variation = &"CardPanelR1"

	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 2)
	card.add_child(col)

	var stack := Control.new()
	stack.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(stack)

	var port := TextureRect.new()
	port.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	port.offset_left = 3.0
	port.offset_top = 3.0
	port.offset_right = -3.0
	port.offset_bottom = -3.0
	port.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	port.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	port.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(port)

	var kit_frame: NinePatchRect = UiKit.nine("frame_common", 0.14)
	kit_frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stack.add_child(kit_frame)

	var crown := TextureRect.new()
	crown.texture = UiIcons.get_icon("crown")
	crown.custom_minimum_size = Vector2(20.0, 20.0)
	crown.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	crown.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	crown.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	crown.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	crown.offset_left = -20.0
	crown.offset_bottom = 20.0
	crown.mouse_filter = Control.MOUSE_FILTER_IGNORE
	crown.visible = false
	stack.add_child(crown)

	var meta := HBoxContainer.new()
	meta.alignment = BoxContainer.ALIGNMENT_CENTER
	meta.add_theme_constant_override("separation", 3)
	col.add_child(meta)

	var el1 := TextureRect.new()
	el1.custom_minimum_size = Vector2(18.0, 18.0)
	el1.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	el1.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	el1.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	el1.mouse_filter = Control.MOUSE_FILTER_IGNORE
	meta.add_child(el1)

	var el2 := TextureRect.new()
	el2.custom_minimum_size = Vector2(18.0, 18.0)
	el2.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	el2.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	el2.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	el2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	meta.add_child(el2)

	var lvl_lbl := Label.new()
	lvl_lbl.theme_type_variation = &"ChipLabel"
	lvl_lbl.text = "Ур. 1"
	meta.add_child(lvl_lbl)

	return {
		"card": card, "stack": stack, "portrait": port, "kit_frame": kit_frame, "crown": crown,
		"el1": el1, "el2": el2, "lvl_lbl": lvl_lbl,
	}


func _apply_compact() -> void:
	var card_w: float = 416.0
	if _compact:
		card_w = 324.0 if _narrow else 376.0
	custom_minimum_size = Vector2(card_w, 0.0)
	_vbox.add_theme_constant_override("separation", 4 if _compact else 10)
	_enemies_row.add_theme_constant_override("separation", 4 if _narrow else 8)
	_team_row.add_theme_constant_override("separation", 4 if _narrow else 6)
	_title_lbl.theme_type_variation = &"SubtitleLabel" if _compact else &"TitleLabel"
	_reward_lbl.visible = not _narrow
	var p_sz: float = (34.0 if _narrow else 40.0) if _compact else 64.0
	var el_px: float = 14.0 if _narrow else 18.0
	for slot: Dictionary in _enemy_slots:
		(slot["stack"] as Control).custom_minimum_size = Vector2(p_sz, p_sz)
		(slot["el1"] as TextureRect).custom_minimum_size = Vector2(el_px, el_px)
		(slot["el2"] as TextureRect).custom_minimum_size = Vector2(el_px, el_px)
	var tp_sz: float = (26.0 if _narrow else 32.0) if _compact else 44.0
	for rect: TextureRect in _team_portraits:
		rect.custom_minimum_size = Vector2(tp_sz, tp_sz)
	if is_instance_valid(_team_panel):
		_team_panel.theme_type_variation = &"ChipPanel" if _compact else &"InnerPanel"
	var btn_h: float = float(UiTokens.TOUCH_MIN_COMPACT if _compact else 52)
	_fight_btn.custom_minimum_size = Vector2(0.0, btn_h)
	_jump_btn.custom_minimum_size = Vector2(0.0, btn_h)
	_team_btn.custom_minimum_size = Vector2(100.0 if _narrow else 112.0, btn_h)
