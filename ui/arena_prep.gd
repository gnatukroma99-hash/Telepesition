class_name ArenaPrep
extends VBoxContainer
## Pre-battle preparation screen: scrollable matchup body (header + two columns:
## «Твоя команда» left, «Соперники» right) and a sticky bottom action row
## («В бой», «Испытания», «Сменить команду») pinned above NavBar.
## In compact mode uses slim 1-row cards so all 3 team + 3 enemy units fit without scrolling.

signal fight_pressed
signal trials_pressed
signal change_team_pressed
signal clear_trial_pressed

const CREATURE_CARD_SCENE: PackedScene = preload("res://ui/creature_card.tscn")
const ICON_CHIP_SCENE: PackedScene = preload("res://ui/icon_chip.tscn")
const RARITY_STARS_SCENE: PackedScene = preload("res://ui/rarity_stars.tscn")

var _compact: bool = false
var _can_fight: bool = false
var _built: bool = false
var _last_team: Array = []
var _last_enemies: Array = []
var _last_trial_idx: int = -1

var _scroll_body: ScrollContainer
var _body_vbox: VBoxContainer

var _header_panel: PanelContainer
var _header_icon: TextureRect
var _header_title: Label
var _header_sub: Label
var _clear_trial_btn: Button

var _columns_box: HBoxContainer
var _team_panel: PanelContainer
var _team_title_lbl: Label
var _team_count_lbl: Label
var _team_cards_box: VBoxContainer
var _team_compact_box: VBoxContainer
var _team_hint_lbl: Label
var _empty_box: VBoxContainer
var _empty_home_btn: Button
var _team_card_pool: Array[CreatureCard] = []
var _team_compact_pool: Array[Dictionary] = []

var _enemy_panel: PanelContainer
var _enemy_icon: TextureRect
var _enemy_title_lbl: Label
var _enemy_meta_lbl: Label
var _enemy_cards_box: VBoxContainer
var _enemy_compact_box: VBoxContainer
var _enemy_card_pool: Array[Dictionary] = []
var _enemy_compact_pool: Array[Dictionary] = []

var _actions_row: HBoxContainer
var _fight_btn: Button
var _trials_btn: Button
var _team_btn: Button


func _ready() -> void:
	_ensure_built()
	_apply_compact()


func can_start_fight() -> bool:
	return _can_fight


func set_compact(on: bool) -> void:
	if _compact == on:
		return
	_compact = on
	_apply_compact()
	if _built and (not _last_team.is_empty() or not _last_enemies.is_empty() or _last_trial_idx >= 0):
		bind(_last_team, _last_enemies, _last_trial_idx)


func bind(team_units: Array, enemies: Array, trial_idx: int = -1) -> void:
	_ensure_built()
	_last_team = team_units
	_last_enemies = enemies
	_last_trial_idx = trial_idx
	if is_instance_valid(_scroll_body):
		_scroll_body.scroll_vertical = 0

	var is_trial: bool = trial_idx >= 0 and trial_idx < GameData.TRIALS.size()
	_bind_header(is_trial, trial_idx)
	_bind_team(team_units)
	_bind_enemies(enemies, is_trial)

	_can_fight = not team_units.is_empty() and not enemies.is_empty()
	_fight_btn.disabled = not _can_fight
	var fight_tip: String = "Начать бой" if Platform.is_phone() else "Начать бой (Enter / Пробел)"
	_fight_btn.tooltip_text = (
		fight_tip if _can_fight
		else "Добавь персонажей в команду в Супердоме"
	)
	var done_n: int = GameData.trials_done.size()
	var total_n: int = GameData.TRIALS.size()
	_trials_btn.tooltip_text = "Испытания Высших легенд (пройдено %d из %d)" % [done_n, total_n]


func _bind_header(is_trial: bool, trial_idx: int) -> void:
	if is_trial:
		var tr_cfg: Dictionary = GameData.TRIALS[trial_idx]
		var sup_key: String = str(tr_cfg["key"])
		var sup_cfg: Dictionary = GameData.SUPREME_LEGENDS.get(sup_key, {})
		var leg_name: String = str(sup_cfg.get("name", sup_key))
		var rec_lvl: int = int(tr_cfg["lvl"])
		var reward: int = int(tr_cfg["reward"])
		var is_done: bool = trial_idx in GameData.trials_done
		_header_panel.visible = true
		_header_panel.theme_type_variation = &"RarityPlateR4"
		_header_icon.texture = UiIcons.get_icon("trophy")
		_header_title.text = "Испытание %d: %s" % [trial_idx + 1, leg_name]
		if _compact:
			_header_sub.text = (
				"Пройдено · Ур. %d" % rec_lvl if is_done
				else "Рек. ур. %d · Награда %d" % [rec_lvl, reward]
			)
		else:
			_header_sub.text = (
				"Пройдено · Рекомендуемый уровень: %d" % rec_lvl if is_done
				else "Рекомендуемый уровень: %d · Награда: %d пузи-крема" % [rec_lvl, reward]
			)
		_header_sub.visible = true
		_clear_trial_btn.visible = true
	else:
		_header_panel.visible = not _compact
		_header_panel.theme_type_variation = &"CardPanel"
		_header_icon.texture = UiIcons.get_icon("swords")
		_header_title.text = "Подготовка к бою"
		_header_sub.visible = false
		_clear_trial_btn.visible = false


func _bind_team(team_units: Array) -> void:
	var n: int = team_units.size()
	_team_count_lbl.text = "%d / %d" % [n, GameData.TEAM_SIZE]
	var is_empty: bool = n == 0
	_empty_box.visible = is_empty
	_team_cards_box.visible = not is_empty and not _compact
	_team_compact_box.visible = not is_empty and _compact
	_team_panel.theme_type_variation = &"InnerPanel" if _compact else &"CardPanel"

	if _compact:
		_bind_compact_pool(_team_compact_box, _team_compact_pool, team_units, false)
	else:
		while _team_card_pool.size() < n:
			var card: CreatureCard = CREATURE_CARD_SCENE.instantiate() as CreatureCard
			card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			card.focus_mode = Control.FOCUS_NONE
			card.set_compact(false)
			_team_cards_box.add_child(card)
			_team_card_pool.append(card)
		for i in range(_team_card_pool.size()):
			var card: CreatureCard = _team_card_pool[i]
			if i < n:
				var p: Dictionary = team_units[i]
				card.visible = true
				card.set_compact(false)
				card.bind(p)
				card.set_selected(false)
				card.set_in_team(true)
				if card.has_method("set_read_only"):
					card.call("set_read_only", true)
				else:
					card.disabled = false
					card.mouse_filter = Control.MOUSE_FILTER_PASS
			else:
				card.visible = false

	var show_hint: bool = not is_empty and not _compact and n < GameData.TEAM_SIZE
	_team_hint_lbl.visible = show_hint
	if show_hint:
		_team_hint_lbl.text = "В команде %d из %d — можно добавить в Супердоме" % [
			n, GameData.TEAM_SIZE
		]


func _bind_enemies(enemies: Array, is_trial: bool) -> void:
	if _compact:
		_enemy_panel.theme_type_variation = &"InnerPanel"
	else:
		_enemy_panel.theme_type_variation = &"CardPanelR5" if is_trial else &"CardPanel"
	_enemy_icon.texture = UiIcons.get_icon("trophy" if is_trial else "target")

	var count: int = enemies.size()
	var max_lvl: int = 1
	var min_lvl: int = 999
	for en_v in enemies:
		var en: Dictionary = en_v
		var lv: int = int(en.get("lvl", 1))
		max_lvl = maxi(max_lvl, lv)
		min_lvl = mini(min_lvl, lv)
	if count == 0:
		_enemy_meta_lbl.text = "Нет соперников"
	elif min_lvl == max_lvl:
		_enemy_meta_lbl.text = "%d · Ур. %d" % [count, max_lvl]
	else:
		_enemy_meta_lbl.text = "%d · Ур. %d–%d" % [count, min_lvl, max_lvl]

	_enemy_cards_box.visible = not _compact
	_enemy_compact_box.visible = _compact
	if _compact:
		_bind_compact_pool(_enemy_compact_box, _enemy_compact_pool, enemies, true)
		return

	while _enemy_card_pool.size() < count:
		var entry: Dictionary = _create_enemy_row()
		var panel: PanelContainer = entry["root"]
		_enemy_cards_box.add_child(panel)
		_enemy_card_pool.append(entry)

	for i in range(_enemy_card_pool.size()):
		var entry: Dictionary = _enemy_card_pool[i]
		var root_p: PanelContainer = entry["root"]
		if i < count:
			root_p.visible = true
			_bind_enemy_entry(entry, enemies[i])
		else:
			root_p.visible = false


func _bind_compact_pool(
	container: VBoxContainer, pool: Array[Dictionary], units: Array, show_boss: bool
) -> void:
	var n: int = units.size()
	while pool.size() < n:
		var entry: Dictionary = _create_compact_row()
		var root_p: PanelContainer = entry["root"]
		container.add_child(root_p)
		pool.append(entry)
	for i in range(pool.size()):
		var entry: Dictionary = pool[i]
		var root_p: PanelContainer = entry["root"]
		if i < n:
			root_p.visible = true
			_bind_compact_entry(entry, units[i], show_boss)
		else:
			root_p.visible = false


func _bind_compact_entry(entry: Dictionary, unit: Dictionary, show_boss: bool) -> void:
	var rar: int = clampi(int(unit.get("rar", 1)), 1, 5)
	var lvl: int = int(unit.get("lvl", 1))
	var nm: String = GameData.display_name(unit)
	var root_p: PanelContainer = entry["root"]
	root_p.theme_type_variation = StringName("RarityPlateR%d" % rar)

	var portrait: TextureRect = entry["portrait"]
	Portraits.bind_portrait(portrait, unit, 128)

	var name_lbl: Label = entry["name_lbl"]
	name_lbl.theme_type_variation = StringName("NameLabelR%d" % rar)
	name_lbl.text = nm

	var boss_tag: Label = entry["boss_tag"]
	boss_tag.visible = show_boss and bool(unit.get("boss", false))

	var e1: int = int(unit.get("e1", 0))
	var e2: int = int(unit.get("e2", e1))
	var el1: TextureRect = entry["el1"]
	var el2: TextureRect = entry["el2"]
	el1.texture = UiIcons.element(e1)
	el1.visible = el1.texture != null
	var has_e2: bool = e2 != e1 and e2 >= 0 and e2 < GameData.ELEMENTS.size()
	el2.texture = UiIcons.element(e2) if has_e2 else null
	el2.visible = has_e2 and el2.texture != null

	var lvl_lbl: Label = entry["lvl_lbl"]
	lvl_lbl.text = "Ур.%d" % lvl


func _bind_enemy_entry(entry: Dictionary, en: Dictionary) -> void:
	var rar: int = clampi(int(en.get("rar", 1)), 1, 5)
	var lvl: int = int(en.get("lvl", 1))
	var is_boss: bool = bool(en.get("boss", false))
	var nm: String = GameData.display_name(en)
	var rar_cfg: Dictionary = GameData.RARITIES.get(rar, GameData.RARITIES[1])

	var root_p: PanelContainer = entry["root"]
	root_p.theme_type_variation = StringName("CardPanelR%d" % rar)

	var portrait: TextureRect = entry["portrait"]
	portrait.custom_minimum_size = Vector2(56.0, 56.0)
	Portraits.bind_portrait(portrait, en, 128)

	var name_lbl: Label = entry["name_lbl"]
	name_lbl.theme_type_variation = StringName("NameLabelR%d" % rar)
	name_lbl.text = nm

	var boss_tag: Label = entry["boss_tag"]
	boss_tag.visible = is_boss

	var lvl_lbl: Label = entry["lvl_lbl"]
	lvl_lbl.text = "Ур. %d" % lvl

	var stars: RarityStars = entry["stars"]
	stars.set_rarity(rar)

	var rar_lbl: Label = entry["rar_lbl"]
	rar_lbl.text = str(rar_cfg.get("n", ""))

	var e1: int = int(en.get("e1", 0))
	var e2: int = int(en.get("e2", e1))
	_setup_element_chip(entry["el1_chip"], e1)
	var el2_chip: IconChip = entry["el2_chip"]
	if e2 != e1 and e2 >= 0 and e2 < GameData.ELEMENTS.size():
		el2_chip.visible = true
		_setup_element_chip(el2_chip, e2)
	else:
		el2_chip.visible = false

	var muts: Array = en.get("muts", [])
	var mut_chip: IconChip = entry["mut_chip"]
	if muts.is_empty():
		mut_chip.visible = false
	else:
		mut_chip.visible = true
		mut_chip.set_icon_size(16)
		mut_chip.setup(
			UiIcons.get_icon("mutation"),
			"×%d" % muts.size(),
			"Мутаций у соперника: %d" % muts.size(),
			&"ChipPanel"
		)


func _setup_element_chip(chip: IconChip, el_idx: int) -> void:
	if el_idx < 0 or el_idx >= GameData.ELEMENTS.size():
		chip.visible = false
		return
	var el_cfg: Dictionary = GameData.ELEMENTS[el_idx]
	var eid: String = str(el_cfg["id"])
	var en_name: String = str(el_cfg["n"])
	chip.visible = true
	chip.set_icon_size(18)
	chip.setup(
		UiIcons.element(el_idx),
		en_name,
		"Стихия: %s" % en_name,
		StringName("ElementChip_" + eid)
	)


func _create_compact_row() -> Dictionary:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.theme_type_variation = &"RarityPlateR1"

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	panel.add_child(row)

	var portrait := TextureRect.new()
	portrait.custom_minimum_size = Vector2(44.0, 44.0)
	portrait.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(portrait)

	var name_lbl := Label.new()
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_lbl.theme_type_variation = &"NameLabelR1"
	name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(name_lbl)

	var boss_tag := Label.new()
	boss_tag.theme_type_variation = &"TagBadLabel"
	boss_tag.text = "БОСС"
	boss_tag.visible = false
	boss_tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(boss_tag)

	var el1 := _make_icon_rect("", 20.0)
	var el2 := _make_icon_rect("", 20.0)
	row.add_child(el1)
	row.add_child(el2)

	var lvl_lbl := Label.new()
	lvl_lbl.theme_type_variation = &"ChipLabel"
	lvl_lbl.text = "Ур.1"
	lvl_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(lvl_lbl)

	return {
		"root": panel,
		"portrait": portrait,
		"name_lbl": name_lbl,
		"boss_tag": boss_tag,
		"el1": el1,
		"el2": el2,
		"lvl_lbl": lvl_lbl,
	}


func _create_enemy_row() -> Dictionary:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.theme_type_variation = &"CardPanelR1"

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 12)
	panel.add_child(hbox)

	var p_frame := PanelContainer.new()
	p_frame.theme_type_variation = &"InnerPanel"
	p_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hbox.add_child(p_frame)

	var portrait := TextureRect.new()
	portrait.custom_minimum_size = Vector2(56.0, 56.0)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p_frame.add_child(portrait)

	var info_vb := VBoxContainer.new()
	info_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_vb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	info_vb.add_theme_constant_override("separation", 4)
	hbox.add_child(info_vb)

	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 8)
	info_vb.add_child(top_row)

	var name_lbl := Label.new()
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_lbl.theme_type_variation = &"NameLabelR1"
	name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top_row.add_child(name_lbl)

	var boss_tag := Label.new()
	boss_tag.theme_type_variation = &"TagBadLabel"
	boss_tag.text = "БОСС"
	boss_tag.visible = false
	boss_tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top_row.add_child(boss_tag)

	var lvl_chip := PanelContainer.new()
	lvl_chip.theme_type_variation = &"ChipPanel"
	lvl_chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top_row.add_child(lvl_chip)

	var lvl_lbl := Label.new()
	lvl_lbl.theme_type_variation = &"ChipLabel"
	lvl_lbl.text = "Ур. 1"
	lvl_chip.add_child(lvl_lbl)

	var mid_row := HBoxContainer.new()
	mid_row.add_theme_constant_override("separation", 8)
	info_vb.add_child(mid_row)

	var stars: RarityStars = RARITY_STARS_SCENE.instantiate() as RarityStars
	stars.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	stars.set_star_size(16)
	mid_row.add_child(stars)

	var rar_lbl := Label.new()
	rar_lbl.theme_type_variation = &"DimLabel"
	rar_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rar_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	rar_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	mid_row.add_child(rar_lbl)

	var chips_row := HFlowContainer.new()
	chips_row.add_theme_constant_override("h_separation", 6)
	chips_row.add_theme_constant_override("v_separation", 4)
	info_vb.add_child(chips_row)

	var el1_chip: IconChip = ICON_CHIP_SCENE.instantiate() as IconChip
	var el2_chip: IconChip = ICON_CHIP_SCENE.instantiate() as IconChip
	var mut_chip: IconChip = ICON_CHIP_SCENE.instantiate() as IconChip
	chips_row.add_child(el1_chip)
	chips_row.add_child(el2_chip)
	chips_row.add_child(mut_chip)

	return {
		"root": panel,
		"portrait": portrait,
		"name_lbl": name_lbl,
		"boss_tag": boss_tag,
		"lvl_lbl": lvl_lbl,
		"stars": stars,
		"rar_lbl": rar_lbl,
		"el1_chip": el1_chip,
		"el2_chip": el2_chip,
		"mut_chip": mut_chip,
	}


func _ensure_built() -> void:
	if _built:
		return
	_built = true
	_scroll_body = ScrollContainer.new()
	_scroll_body.name = "PrepBodyScroll"
	_scroll_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll_body.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(_scroll_body)

	_body_vbox = VBoxContainer.new()
	_body_vbox.name = "PrepBodyVBox"
	_body_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body_vbox.add_theme_constant_override("separation", 8)
	_scroll_body.add_child(_body_vbox)

	_build_header()
	_build_columns()
	_build_actions()


func _build_header() -> void:
	_header_panel = PanelContainer.new()
	_header_panel.name = "PrepHeader"
	_header_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_header_panel.theme_type_variation = &"CardPanel"
	_body_vbox.add_child(_header_panel)

	var hdr_row := HBoxContainer.new()
	hdr_row.add_theme_constant_override("separation", 10)
	_header_panel.add_child(hdr_row)

	_header_icon = _make_icon_rect("swords", 28.0)
	hdr_row.add_child(_header_icon)

	var title_vb := VBoxContainer.new()
	title_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_vb.add_theme_constant_override("separation", 2)
	hdr_row.add_child(title_vb)

	_header_title = Label.new()
	_header_title.name = "PrepTitleLabel"
	_header_title.theme_type_variation = &"TitleLabel"
	_header_title.text = "Подготовка к бою"
	_header_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title_vb.add_child(_header_title)

	_header_sub = Label.new()
	_header_sub.name = "PrepSubLabel"
	_header_sub.theme_type_variation = &"DimLabel"
	_header_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_vb.add_child(_header_sub)

	_clear_trial_btn = Button.new()
	_clear_trial_btn.name = "NormalBattleBtn"
	_clear_trial_btn.theme_type_variation = &"GhostButton"
	_clear_trial_btn.text = "Обычный бой"
	_clear_trial_btn.icon = UltButton.sized_icon(UiIcons.get_icon("close"), 20)
	_clear_trial_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_clear_trial_btn.visible = false
	_clear_trial_btn.tooltip_text = "Вернуться к обычному бою"
	_clear_trial_btn.pressed.connect(func() -> void: clear_trial_pressed.emit())
	hdr_row.add_child(_clear_trial_btn)


func _build_columns() -> void:
	_columns_box = HBoxContainer.new()
	_columns_box.name = "MatchupColumns"
	_columns_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_columns_box.add_theme_constant_override("separation", 12)
	_body_vbox.add_child(_columns_box)

	# Left column: Player team
	_team_panel = PanelContainer.new()
	_team_panel.name = "TeamColumn"
	_team_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_team_panel.theme_type_variation = &"CardPanel"
	_columns_box.add_child(_team_panel)

	var team_vb := VBoxContainer.new()
	team_vb.add_theme_constant_override("separation", 6)
	_team_panel.add_child(team_vb)

	var team_hdr := HBoxContainer.new()
	team_hdr.add_theme_constant_override("separation", 8)
	team_vb.add_child(team_hdr)
	team_hdr.add_child(_make_icon_rect("team", 22.0))

	_team_title_lbl = Label.new()
	_team_title_lbl.theme_type_variation = &"SubtitleLabel"
	_team_title_lbl.text = "Твоя команда"
	_team_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	team_hdr.add_child(_team_title_lbl)

	var team_chip := PanelContainer.new()
	team_chip.theme_type_variation = &"ChipPanel"
	team_chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	team_hdr.add_child(team_chip)

	_team_count_lbl = Label.new()
	_team_count_lbl.theme_type_variation = &"ChipLabel"
	_team_count_lbl.text = "0 / 3"
	team_chip.add_child(_team_count_lbl)

	_team_cards_box = VBoxContainer.new()
	_team_cards_box.name = "TeamCardsBox"
	_team_cards_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_team_cards_box.add_theme_constant_override("separation", 6)
	team_vb.add_child(_team_cards_box)

	_team_compact_box = VBoxContainer.new()
	_team_compact_box.name = "TeamCompactBox"
	_team_compact_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_team_compact_box.add_theme_constant_override("separation", 6)
	_team_compact_box.visible = false
	team_vb.add_child(_team_compact_box)

	_team_hint_lbl = Label.new()
	_team_hint_lbl.theme_type_variation = &"DimLabel"
	_team_hint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_team_hint_lbl.visible = false
	team_vb.add_child(_team_hint_lbl)

	_empty_box = VBoxContainer.new()
	_empty_box.name = "EmptyTeamNotice"
	_empty_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_empty_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_empty_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_empty_box.add_theme_constant_override("separation", 10)
	_empty_box.visible = false
	team_vb.add_child(_empty_box)

	var warn_icon: TextureRect = _make_icon_rect("warning", 36.0)
	warn_icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_empty_box.add_child(warn_icon)

	var empty_title := Label.new()
	empty_title.theme_type_variation = &"SubtitleLabel"
	empty_title.text = "Команда пуста"
	empty_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	empty_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_empty_box.add_child(empty_title)

	var empty_hint := Label.new()
	empty_hint.theme_type_variation = &"DimLabel"
	empty_hint.text = "Выбери до трёх персонажей в Супердоме, чтобы выйти на арену."
	empty_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	empty_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_empty_box.add_child(empty_hint)

	_empty_home_btn = Button.new()
	_empty_home_btn.name = "EmptyHomeBtn"
	_empty_home_btn.theme_type_variation = &"PrimaryButton"
	_empty_home_btn.text = "В Супердом"
	_empty_home_btn.icon = UltButton.sized_icon(UiIcons.get_icon("tab_home"), 22)
	_empty_home_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_empty_home_btn.pressed.connect(func() -> void: change_team_pressed.emit())
	_empty_box.add_child(_empty_home_btn)

	# Right column: Enemies
	_enemy_panel = PanelContainer.new()
	_enemy_panel.name = "EnemyColumn"
	_enemy_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_enemy_panel.theme_type_variation = &"CardPanel"
	_columns_box.add_child(_enemy_panel)

	var en_vb := VBoxContainer.new()
	en_vb.add_theme_constant_override("separation", 6)
	_enemy_panel.add_child(en_vb)

	var en_hdr := HBoxContainer.new()
	en_hdr.add_theme_constant_override("separation", 8)
	en_vb.add_child(en_hdr)

	_enemy_icon = _make_icon_rect("target", 22.0)
	en_hdr.add_child(_enemy_icon)

	_enemy_title_lbl = Label.new()
	_enemy_title_lbl.theme_type_variation = &"SubtitleLabel"
	_enemy_title_lbl.text = "Соперники"
	_enemy_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	en_hdr.add_child(_enemy_title_lbl)

	var en_chip := PanelContainer.new()
	en_chip.theme_type_variation = &"ChipPanel"
	en_chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	en_hdr.add_child(en_chip)

	_enemy_meta_lbl = Label.new()
	_enemy_meta_lbl.theme_type_variation = &"ChipLabel"
	_enemy_meta_lbl.text = "3 · Ур. 1"
	en_chip.add_child(_enemy_meta_lbl)

	_enemy_cards_box = VBoxContainer.new()
	_enemy_cards_box.name = "EnemyCardsBox"
	_enemy_cards_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_enemy_cards_box.add_theme_constant_override("separation", 6)
	en_vb.add_child(_enemy_cards_box)

	_enemy_compact_box = VBoxContainer.new()
	_enemy_compact_box.name = "EnemyCompactBox"
	_enemy_compact_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_enemy_compact_box.add_theme_constant_override("separation", 6)
	_enemy_compact_box.visible = false
	en_vb.add_child(_enemy_compact_box)


func _build_actions() -> void:
	_actions_row = HBoxContainer.new()
	_actions_row.name = "PrepActionsRow"
	_actions_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_actions_row.add_theme_constant_override("separation", 12)
	add_child(_actions_row)

	_fight_btn = Button.new()
	_fight_btn.name = "FightBtn"
	_fight_btn.theme_type_variation = &"PrimaryButton"
	_fight_btn.text = "В бой"
	_fight_btn.icon = UltButton.sized_icon(UiIcons.get_icon("swords"), 24)
	_fight_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_fight_btn.size_flags_stretch_ratio = 1.6
	_fight_btn.pressed.connect(func() -> void: fight_pressed.emit())
	CoachTarget.tag(_fight_btn, "fight")
	_actions_row.add_child(_fight_btn)

	_trials_btn = Button.new()
	_trials_btn.name = "TrialsBtn"
	_trials_btn.text = "Испытания"
	_trials_btn.icon = UltButton.sized_icon(UiIcons.get_icon("trophy"), 22)
	_trials_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_trials_btn.pressed.connect(func() -> void: trials_pressed.emit())
	_actions_row.add_child(_trials_btn)

	_team_btn = Button.new()
	_team_btn.name = "ChangeTeamBtn"
	_team_btn.text = "Сменить команду"
	_team_btn.icon = UltButton.sized_icon(UiIcons.get_icon("team"), 22)
	_team_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_team_btn.tooltip_text = "Сменить состав команды в Супердоме"
	_team_btn.pressed.connect(func() -> void: change_team_pressed.emit())
	_actions_row.add_child(_team_btn)


func _make_icon_rect(icon_id: String, px: float) -> TextureRect:
	var tr := TextureRect.new()
	tr.texture = UiIcons.get_icon(icon_id) if not icon_id.is_empty() else null
	tr.custom_minimum_size = Vector2(px, px)
	tr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr


func _apply_compact() -> void:
	if not _built:
		return
	add_theme_constant_override("separation", 6 if _compact else 8)
	_body_vbox.add_theme_constant_override("separation", 6 if _compact else 8)
	_columns_box.add_theme_constant_override("separation", UiTokens.SP_1 if _compact else 12)
	_actions_row.add_theme_constant_override("separation", UiTokens.SP_1 if _compact else 12)
	_header_title.theme_type_variation = &"ChipLabel" if _compact else &"TitleLabel"
	_team_title_lbl.theme_type_variation = &"ChipLabel" if _compact else &"SubtitleLabel"
	_enemy_title_lbl.theme_type_variation = &"ChipLabel" if _compact else &"SubtitleLabel"
	var btn_h: float = float(UiTokens.TOUCH_MIN_COMPACT if _compact else 50)
	_fight_btn.custom_minimum_size = Vector2(0.0, btn_h)
	_trials_btn.custom_minimum_size = Vector2(0.0, btn_h)
	_team_btn.custom_minimum_size = Vector2(0.0, btn_h)
	_team_btn.text = "Команда" if _compact else "Сменить команду"
	if _compact:
		_clear_trial_btn.theme_type_variation = &"IconButton"
		_clear_trial_btn.text = ""
		_clear_trial_btn.icon = UiIcons.get_icon("close")
		_clear_trial_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_clear_trial_btn.expand_icon = true
		_clear_trial_btn.custom_minimum_size = Vector2(btn_h, btn_h)
	else:
		_clear_trial_btn.theme_type_variation = &"GhostButton"
		_clear_trial_btn.text = "Обычный бой"
		_clear_trial_btn.icon = UltButton.sized_icon(UiIcons.get_icon("close"), 20)
		_clear_trial_btn.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
		_clear_trial_btn.expand_icon = false
		_clear_trial_btn.custom_minimum_size = Vector2(160.0, float(UiTokens.TOUCH_MIN))
	_empty_home_btn.custom_minimum_size = Vector2(200.0, btn_h)
