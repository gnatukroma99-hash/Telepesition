class_name HeroPanel
extends PanelContainer
## Hero showcase and detail inspector panel for Супердом.

signal browse_requested(dir: int)
signal mutate_requested(uid: int)
signal rename_requested(uid: int)
signal art_mode_toggled(show_art: bool)
signal team_action_requested(uid: int)
signal release_requested(uid: int)
signal postcard_requested(uid: int)

const ICON_CHIP_SCENE: PackedScene = preload("res://ui/icon_chip.tscn")
const SHOWCASE_NORMAL: Vector2 = Vector2(300.0, 320.0)
const SHOWCASE_COMPACT: Vector2 = Vector2(220.0, 236.0)
const SWIPE_MIN_PX: float = 64.0

var hero_view: CreatureView:
	get:
		_ensure_nodes()
		return _creature_view

var _uid: int = -1
var _compact: bool = false
var _show_art: bool = false
var _last_visual_sig: String = ""
var _last_creature: Dictionary = {}
var _nodes_bound: bool = false
var _drag_swiped: bool = false
var _gesture := YardGesture.new()
var _pressed_uid: int = -1
var _pet_fx: YardPetFx

var _main_row: HBoxContainer
var _showcase_col: VBoxContainer
var _details_col: VBoxContainer
var _showcase_panel: PanelContainer
var _stage_area: Control
var _creature_view: CreatureView
var _art_card: ArtCard
var _holo_template: ShaderMaterial
var _prev_btn: Button
var _next_btn: Button
var _index_lbl: Label
var _name_lbl: Label
var _rename_icon_btn: Button
var _favorite_btn: Button
var _breed_lbl: Label
var _rarity_plate: PanelContainer
var _rarity_icon: TextureRect
var _rarity_stars: RarityStars
var _rarity_lbl: Label
var _el1_chip: IconChip
var _el2_chip: IconChip
var _xp_icon: TextureRect
var _xp_lbl: Label
var _xp_bar: ProgressBar
var _stat_bars: StatBars
var _bio_lbl: Label
var _mega_plate: PanelContainer
var _mega_icon: TextureRect
var _mega_name_lbl: Label
var _mega_desc_lbl: Label
var _mega_weak_lbl: Label
var _passives_row: HFlowContainer
var _no_passives_lbl: Label
var _passive_pool: Array[IconChip] = []
var _team_btn: Button
var _mutate_btn: Button
var _rename_btn: Button
var _art_btn: Button
var _release_btn: Button
var _postcard_btn: Button


func _ready() -> void:
	_ensure_nodes()
	_pet_fx = YardPetFx.new()
	_stage_area.add_child(_pet_fx)
	_connect_signals()
	visibility_changed.connect(_cancel_gesture)


func set_holo_material(mat: ShaderMaterial) -> void:
	_ensure_nodes()
	if _holo_template == mat:
		return
	_holo_template = mat
	if not _last_creature.is_empty():
		_last_visual_sig = ""
		_bind_showcase(_last_creature, _show_art)


func set_compact(on: bool) -> void:
	_compact = on
	_ensure_nodes()
	_main_row.add_theme_constant_override("separation", 12 if on else 20)
	_showcase_col.size_flags_stretch_ratio = 0.36 if on else 0.40
	_details_col.size_flags_stretch_ratio = 0.64 if on else 0.60
	_showcase_panel.custom_minimum_size = SHOWCASE_COMPACT if on else SHOWCASE_NORMAL
	_showcase_panel.size_flags_vertical = SIZE_SHRINK_BEGIN if on else SIZE_EXPAND_FILL
	_art_card.set_compact(on)
	_stat_bars.set_compact(on)
	var btn_h: float = float(UiTokens.TOUCH_MIN_COMPACT if on else UiTokens.TOUCH_MIN)
	var nav_sz := Vector2(maxf(52.0, btn_h), btn_h)
	_prev_btn.custom_minimum_size = nav_sz
	_next_btn.custom_minimum_size = nav_sz
	_rename_icon_btn.custom_minimum_size = Vector2(btn_h, btn_h)
	_favorite_btn.custom_minimum_size = Vector2(btn_h, btn_h)
	_postcard_btn.custom_minimum_size = Vector2(btn_h, btn_h)
	_postcard_btn.text = "" if on else "Сохранить карточку"
	_postcard_btn.icon_alignment = (
		HORIZONTAL_ALIGNMENT_CENTER if on else HORIZONTAL_ALIGNMENT_LEFT
	)
	_postcard_btn.theme_type_variation = &"IconButton" if on else &"Button"
	var actions: Control = _details_col.get_node("ActionsRow") as Control
	_details_col.move_child(actions, 1 if on else _details_col.get_child_count() - 1)
	var act_sz := Vector2(btn_h, btn_h)
	_team_btn.custom_minimum_size = act_sz
	_mutate_btn.custom_minimum_size = act_sz
	_rename_btn.custom_minimum_size = act_sz
	_rename_btn.visible = not on
	_art_btn.custom_minimum_size = act_sz
	_release_btn.custom_minimum_size = act_sz
	if not _last_creature.is_empty():
		_bind_bio(_last_creature)
		_bind_passives(_last_creature)


func reset_visual_cache() -> void:
	_last_visual_sig = ""


func get_showcase_center() -> Vector2:
	_ensure_nodes()
	return _stage_area.global_position + _stage_area.size * 0.5


func bind(p: Dictionary, idx: int = 0, total: int = 1, show_art: bool = false) -> void:
	_ensure_nodes()
	if p.is_empty():
		return
	var prev_uid: int = _uid
	_last_creature = p
	_uid = int(p.get("uid", -1))
	if _uid != prev_uid and _pet_fx != null:
		_pet_fx.clear()
	_show_art = show_art

	var rar: int = clampi(int(p.get("rar", 1)), 1, 5)
	var rar_cfg: Dictionary = GameData.RARITIES.get(rar, GameData.RARITIES[1])
	var disp_name: String = GameData.display_name(p)
	theme_type_variation = StringName("CardPanelR%d" % rar)
	_name_lbl.theme_type_variation = StringName("NameLabelR%d" % rar)
	_name_lbl.text = disp_name
	_breed_lbl.text = str(p.get("name", ""))
	_breed_lbl.visible = not str(p.get("nick", "")).strip_edges().is_empty()
	var favorite: bool = bool(p.get("fav", false))
	_favorite_btn.set_pressed_no_signal(favorite)
	_favorite_btn.icon = UiIcons.get_icon("heart" if favorite else "heart_outline")
	_favorite_btn.tooltip_text = "Убрать из избранного" if favorite else "В избранное"

	_rarity_plate.theme_type_variation = StringName("RarityPlateR%d" % rar)
	_rarity_icon.texture = UiIcons.rarity(rar)
	_rarity_stars.set_rarity(rar)
	_rarity_lbl.text = str(rar_cfg["n"])

	_index_lbl.text = "%d / %d" % [idx + 1, maxi(1, total)]
	var multi: bool = total > 1
	_prev_btn.disabled = not multi
	_next_btn.disabled = not multi

	_bind_showcase(p, show_art)
	_bind_elements(p)
	_bind_xp(p)
	_stat_bars.bind(GameData.calc_stats(p), prev_uid >= 0 and prev_uid != _uid)
	_bind_bio(p)
	_bind_passives(p)
	update_custard(GameData.custard)
	update_team_and_release(p)


func update_custard(custard: int) -> void:
	_ensure_nodes()
	var cost: int = GameData.MUTATE_COST
	var enough: bool = custard >= cost
	_mutate_btn.disabled = not enough
	_mutate_btn.text = "Мутировать (%d)" % cost
	if enough:
		_mutate_btn.tooltip_text = "Добавить или изменить мутацию за %d пузи-крема" % cost
	else:
		_mutate_btn.tooltip_text = "Не хватает %d пузи-крема" % (cost - custard)


func update_team_and_release(p: Dictionary) -> void:
	_ensure_nodes()
	if p.is_empty():
		return
	var p_uid: int = int(p.get("uid", -1))
	var in_team: bool = GameData.is_in_team(p_uid)
	if in_team:
		_team_btn.text = "Убрать из команды"
		_team_btn.disabled = false
		_team_btn.tooltip_text = "Убрать персонажа из боевой команды"
	elif GameData.team_units().size() >= GameData.TEAM_SIZE:
		_team_btn.text = "Команда заполнена"
		_team_btn.disabled = true
		_team_btn.tooltip_text = "Сначала освободи место в команде"
	else:
		_team_btn.text = "В команду"
		_team_btn.disabled = false
		_team_btn.tooltip_text = "Добавить персонажа в боевую команду"

	if GameData.can_release(p_uid):
		var refund: int = int(GameData.release_refund(p).get("custard", 0))
		_release_btn.disabled = false
		_release_btn.text = "Отпустить (+%d)" % refund
		_release_btn.tooltip_text = "Отпустить персонажа и вернуть %d пузи-крема" % refund
	else:
		_release_btn.disabled = true
		if GameData.is_favorite(p_uid):
			_release_btn.text = "Отпустить (в избранном)"
			_release_btn.tooltip_text = "Сними сердечко, чтобы отпустить"
		elif in_team:
			_release_btn.text = "Отпустить (в команде)"
			_release_btn.tooltip_text = "Сначала убери персонажа из команды"
		else:
			_release_btn.text = "Отпустить (последний)"
			_release_btn.tooltip_text = "Нельзя отпустить последнего персонажа"


func _bind_showcase(p: Dictionary, show_art: bool) -> void:
	var art_path: String = str(p.get("art", ""))
	var art: Texture2D = ArtCard.load_art(art_path)
	var has_art: bool = art != null
	_art_btn.visible = has_art
	var using_art: bool = show_art and has_art
	if has_art:
		_art_btn.set_pressed_no_signal(using_art)
		_art_btn.icon = UiIcons.get_icon("model" if using_art else "art")

	var sig: String = "%d|%s|%s|%s|%s" % [
		int(p.get("uid", -1)), str(p.get("muts", [])), art_path, str(using_art),
		GameData.display_name(p) if using_art else "",
	]
	if using_art:
		_creature_view.visible = false
		_art_card.visible = true
		if sig != _last_visual_sig:
			_art_card.bind(p, art, false, _holo_template)
	else:
		_art_card.visible = false
		_creature_view.visible = true
		if sig != _last_visual_sig:
			_creature_view.show_creature(p, 1.0)
	_last_visual_sig = sig


func _bind_elements(p: Dictionary) -> void:
	var e1: int = int(p.get("e1", 0))
	var e2: int = int(p.get("e2", e1))
	_setup_element_chip(_el1_chip, e1)
	var has_e2: bool = e2 != e1 and e2 >= 0 and e2 < GameData.ELEMENTS.size()
	_el2_chip.visible = has_e2
	if has_e2:
		_setup_element_chip(_el2_chip, e2)


func _setup_element_chip(chip: IconChip, el: int) -> void:
	var eid: String = UiTokens.element_id(el)
	var valid_el: bool = el >= 0 and el < GameData.ELEMENTS.size()
	var el_name: String = str(GameData.ELEMENTS[el]["n"]) if valid_el else ""
	var var_name: StringName = (
		StringName("ElementChip_" + eid) if not eid.is_empty() else &"ChipPanel"
	)
	chip.setup(UiIcons.element(el), el_name, "Стихия: " + el_name, var_name)
	chip.set_clickable(true)


func _bind_xp(p: Dictionary) -> void:
	var lvl: int = int(p.get("lvl", 1))
	var xp: int = int(p.get("xp", 0))
	var need: int = GameData.xp_to_next(lvl)
	if lvl >= GameData.MAX_LVL:
		_xp_lbl.text = "Ур. %d · максимум" % lvl
		_xp_bar.max_value = 1.0
		_xp_bar.value = 1.0
	else:
		_xp_lbl.text = "Ур. %d · опыт %d/%d" % [lvl, xp, need]
		_xp_bar.max_value = float(maxi(1, need))
		_xp_bar.value = clampf(float(xp), 0.0, _xp_bar.max_value)


func _bind_bio(p: Dictionary) -> void:
	var bio_txt: String = str(p.get("bio", ""))
	_bio_lbl.text = bio_txt
	_bio_lbl.visible = not bio_txt.is_empty() and not _compact


func _bind_passives(p: Dictionary) -> void:
	var ps: Dictionary = p.get("pass", {})
	var rar: int = clampi(int(p.get("rar", 1)), 1, 5)
	var mega_id: String = str(ps.get("m", ""))
	var has_mega: bool = false
	if not mega_id.is_empty():
		var m: Dictionary = GameData.get_pass_mega(mega_id)
		if not m.is_empty():
			has_mega = true
			_mega_plate.visible = true
			_mega_name_lbl.theme_type_variation = StringName("NameLabelR%d" % rar)
			_mega_name_lbl.text = "МЕГА: " + str(m["n"])
			_mega_desc_lbl.text = str(m["d"])
			var wk_txt: String = str(m["wk"])
			if not wk_txt.begins_with("Уязвимость"):
				wk_txt = "Уязвимость: " + wk_txt
			_mega_weak_lbl.text = wk_txt
			_mega_desc_lbl.visible = not _compact
			_mega_plate.tooltip_text = "%s\n%s\n%s" % [str(m["n"]), str(m["d"]), wk_txt]
	if not has_mega:
		_mega_plate.visible = false

	var chips_data: Array = _collect_passive_chips(p, ps)
	_apply_passive_pool(chips_data)
	_passives_row.visible = not chips_data.is_empty()
	_no_passives_lbl.visible = chips_data.is_empty() and not has_mega and not _compact


func _collect_passive_chips(p: Dictionary, ps: Dictionary) -> Array:
	var items: Array = []
	var mut_icon: Texture2D = UiIcons.get_icon("mutation")
	for mid in p.get("muts", []):
		var md: Dictionary = GameData.get_mut(str(mid))
		if not md.is_empty():
			items.append({
				"icon": mut_icon,
				"name": str(md["n"]),
				"tip": "Мутация: %s — %s" % [str(md["n"]), str(md["d"])],
			})
	var uniq_icon: Texture2D = UiIcons.get_icon("ult")
	for uid_s in ps.get("u", []):
		var u: Dictionary = GameData.get_pass_uniq(str(uid_s))
		if not u.is_empty():
			items.append({
				"icon": uniq_icon,
				"name": str(u["n"]),
				"tip": "Уникальная пассивка: %s — %s" % [str(u["n"]), str(u["d"])],
			})
	var stat_icon: Texture2D = UiIcons.get_icon("passive")
	for sid in ps.get("st", []):
		var s: Dictionary = GameData.get_pass_stat(str(sid))
		if not s.is_empty():
			items.append({
				"icon": stat_icon,
				"name": str(s["n"]),
				"tip": "Пассивка: %s — %s" % [str(s["n"]), str(s["d"])],
			})
	return items


func _apply_passive_pool(items: Array) -> void:
	while _passive_pool.size() < items.size():
		var chip: IconChip = ICON_CHIP_SCENE.instantiate() as IconChip
		chip.set_clickable(true)
		_passives_row.add_child(chip)
		_passive_pool.append(chip)
	for i in range(_passive_pool.size()):
		var chip: IconChip = _passive_pool[i]
		if i < items.size():
			var item: Dictionary = items[i]
			var txt: String = "" if _compact else str(item["name"])
			chip.visible = true
			chip.setup(item["icon"] as Texture2D, txt, str(item["tip"]), &"ChipPanel")
			chip.set_clickable(true)
		else:
			chip.visible = false


func _ensure_nodes() -> void:
	if _nodes_bound:
		return
	_nodes_bound = true
	mouse_filter = Control.MOUSE_FILTER_PASS
	var sc: String = "MainRow/ShowcaseCol"
	var dc: String = "MainRow/DetailsCol"
	_main_row = get_node("MainRow") as HBoxContainer
	_showcase_col = get_node(sc) as VBoxContainer
	_details_col = get_node(dc) as VBoxContainer
	_showcase_panel = get_node(sc + "/ShowcasePanel") as PanelContainer
	_stage_area = get_node(sc + "/ShowcasePanel/StageArea") as Control
	_creature_view = get_node(sc + "/ShowcasePanel/StageArea/CreatureView") as CreatureView
	_art_card = ArtCard.replace_slot(_stage_area.get_node("ArtRect") as TextureRect)
	_prev_btn = get_node(sc + "/BrowseRow/PrevBtn") as Button
	_next_btn = get_node(sc + "/BrowseRow/NextBtn") as Button
	_index_lbl = get_node(sc + "/BrowseRow/IndexLabel") as Label

	var rar_row: String = dc + "/HeaderBox/BadgesRow/RarityPlate/RarityRow"
	_name_lbl = get_node(dc + "/HeaderBox/NameRow/NameLabel") as Label
	_rename_icon_btn = get_node(dc + "/HeaderBox/NameRow/RenameIconBtn") as Button
	_favorite_btn = get_node(dc + "/HeaderBox/NameRow/FavoriteBtn") as Button
	_breed_lbl = get_node(dc + "/HeaderBox/BreedLabel") as Label
	_rarity_plate = get_node(dc + "/HeaderBox/BadgesRow/RarityPlate") as PanelContainer
	_rarity_icon = get_node(rar_row + "/RarityIcon") as TextureRect
	_rarity_stars = get_node(rar_row + "/RarityStars") as RarityStars
	_rarity_lbl = get_node(rar_row + "/RarityLabel") as Label
	_el1_chip = get_node(dc + "/HeaderBox/BadgesRow/El1Chip") as IconChip
	_el2_chip = get_node(dc + "/HeaderBox/BadgesRow/El2Chip") as IconChip

	_xp_icon = get_node(dc + "/XpRow/XpIcon") as TextureRect
	_xp_lbl = get_node(dc + "/XpRow/XpLabel") as Label
	_xp_bar = get_node(dc + "/XpRow/XpBar") as ProgressBar
	_stat_bars = get_node(dc + "/StatsBox/StatBars") as StatBars

	_bio_lbl = get_node(dc + "/BioLabel") as Label
	_mega_plate = get_node(dc + "/MegaPlate") as PanelContainer
	_mega_icon = get_node(dc + "/MegaPlate/MegaRow/MegaIcon") as TextureRect
	_mega_name_lbl = get_node(dc + "/MegaPlate/MegaRow/MegaTextCol/MegaNameLabel") as Label
	_mega_desc_lbl = get_node(dc + "/MegaPlate/MegaRow/MegaTextCol/MegaDescLabel") as Label
	_mega_weak_lbl = get_node(dc + "/MegaPlate/MegaRow/MegaTextCol/MegaWeakLabel") as Label
	_passives_row = get_node(dc + "/PassivesRow") as HFlowContainer
	_no_passives_lbl = get_node(dc + "/NoPassivesLabel") as Label

	_team_btn = get_node(dc + "/ActionsRow/TeamBtn") as Button
	_mutate_btn = get_node(dc + "/ActionsRow/MutateBtn") as Button
	_rename_btn = get_node(dc + "/ActionsRow/RenameBtn") as Button
	_art_btn = get_node(dc + "/ActionsRow/ArtToggleBtn") as Button
	_release_btn = get_node(dc + "/ActionsRow/ReleaseBtn") as Button
	_postcard_btn = get_node(dc + "/ActionsRow/PostcardBtn") as Button

	_rarity_stars.set_star_size(18)
	_prev_btn.icon = UiIcons.get_icon("arrow_left")
	_prev_btn.tooltip_text = "Предыдущий персонаж"
	_next_btn.icon = UiIcons.get_icon("arrow_right")
	_next_btn.tooltip_text = "Следующий персонаж"
	_rename_icon_btn.icon = UiIcons.get_icon("rename")
	_rename_icon_btn.tooltip_text = "Переименовать персонажа"
	_favorite_btn.icon = UiIcons.get_icon("heart_outline")
	_favorite_btn.tooltip_text = "В избранное"
	_postcard_btn.icon = UiIcons.get_icon("postcard")
	_postcard_btn.tooltip_text = "Сохранить карточку"
	_xp_icon.texture = UiIcons.get_icon("xp")
	_mega_icon.texture = UiIcons.get_icon("crown")
	_mega_plate.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_team_btn.icon = UiIcons.get_icon("team")
	_mutate_btn.icon = UiIcons.get_icon("dna")
	_rename_btn.icon = UiIcons.get_icon("rename")
	_rename_btn.tooltip_text = "Задать своё имя персонажу"
	_art_btn.icon = UiIcons.get_icon("art")
	_art_btn.tooltip_text = "Переключить показ объёмной модели и арта"
	_release_btn.icon = UiIcons.get_icon("release")
	for ctrl: Control in [
		_showcase_panel, _stage_area, _rarity_plate, _mega_plate,
		_prev_btn, _next_btn, _rename_icon_btn, _favorite_btn, _postcard_btn,
		_team_btn, _mutate_btn, _rename_btn, _art_btn, _release_btn,
	]:
		ctrl.mouse_filter = Control.MOUSE_FILTER_PASS


func _connect_signals() -> void:
	if not _prev_btn.pressed.is_connected(_on_prev_pressed):
		_prev_btn.pressed.connect(_on_prev_pressed)
	if not _next_btn.pressed.is_connected(_on_next_pressed):
		_next_btn.pressed.connect(_on_next_pressed)
	if not _rename_icon_btn.pressed.is_connected(_on_rename_pressed):
		_rename_icon_btn.pressed.connect(_on_rename_pressed)
	if not _favorite_btn.toggled.is_connected(_on_favorite_toggled):
		_favorite_btn.toggled.connect(_on_favorite_toggled)
	if not _postcard_btn.pressed.is_connected(_on_postcard_pressed):
		_postcard_btn.pressed.connect(_on_postcard_pressed)
	if not _mutate_btn.pressed.is_connected(_on_mutate_pressed):
		_mutate_btn.pressed.connect(_on_mutate_pressed)
	if not _rename_btn.pressed.is_connected(_on_rename_pressed):
		_rename_btn.pressed.connect(_on_rename_pressed)
	if not _art_btn.toggled.is_connected(_on_art_toggled):
		_art_btn.toggled.connect(_on_art_toggled)
	if not _team_btn.pressed.is_connected(_on_team_pressed):
		_team_btn.pressed.connect(_on_team_pressed)
	if not _release_btn.pressed.is_connected(_on_release_pressed):
		_release_btn.pressed.connect(_on_release_pressed)
	if not _stage_area.gui_input.is_connected(_on_stage_gui_input):
		_stage_area.gui_input.connect(_on_stage_gui_input)
	if not _mega_plate.gui_input.is_connected(_on_mega_gui_input):
		_mega_plate.gui_input.connect(_on_mega_gui_input)


func _on_prev_pressed() -> void:
	browse_requested.emit(-1)


func _on_next_pressed() -> void:
	browse_requested.emit(1)


func _on_mutate_pressed() -> void:
	if _uid >= 0:
		mutate_requested.emit(_uid)


func _on_rename_pressed() -> void:
	if _uid >= 0:
		rename_requested.emit(_uid)


func _on_favorite_toggled(on: bool) -> void:
	if _uid >= 0:
		GameData.set_favorite(_uid, on)
		var favorite: bool = GameData.is_favorite(_uid)
		_favorite_btn.set_pressed_no_signal(favorite)
		_favorite_btn.icon = UiIcons.get_icon("heart" if favorite else "heart_outline")
		_favorite_btn.tooltip_text = "Убрать из избранного" if favorite else "В избранное"
		update_team_and_release(GameData.get_by_uid(_uid))


func _on_postcard_pressed() -> void:
	if _uid >= 0:
		postcard_requested.emit(_uid)


func _on_art_toggled(on: bool) -> void:
	art_mode_toggled.emit(on)


func _on_team_pressed() -> void:
	if _uid >= 0:
		team_action_requested.emit(_uid)


func _on_release_pressed() -> void:
	if _uid >= 0:
		release_requested.emit(_uid)


func _on_mega_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if (
			mb.device != InputEvent.DEVICE_ID_EMULATION
			and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT
		):
			UiFx.show_tooltip(_mega_plate)
			_mega_plate.accept_event()
	elif event is InputEventScreenTouch:
		var st: InputEventScreenTouch = event
		if st.device != InputEvent.DEVICE_ID_EMULATION and not st.pressed:
			if _gesture.pointer == -1:
				UiFx.show_tooltip(_mega_plate)


func _on_stage_gui_input(event: InputEvent) -> void:
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_hero_pointer(YardGesture.MOUSE, mb.position, mb.pressed, mb.canceled)
		elif mb.pressed:
			if mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_LEFT:
				browse_requested.emit(-1)
				_stage_area.accept_event()
			elif (
				mb.button_index == MOUSE_BUTTON_WHEEL_DOWN
				or mb.button_index == MOUSE_BUTTON_WHEEL_RIGHT
			):
				browse_requested.emit(1)
				_stage_area.accept_event()
	elif event is InputEventScreenTouch:
		var st: InputEventScreenTouch = event as InputEventScreenTouch
		_hero_pointer(st.index, st.position, st.pressed, st.canceled)
	elif event is InputEventScreenDrag:
		var sd: InputEventScreenDrag = event as InputEventScreenDrag
		_gesture.track(sd.index, sd.position)
		if _gesture.pointer == sd.index and not _drag_swiped:
			if _try_swipe(sd.position - _gesture.start):
				_stage_area.accept_event()
	elif event is InputEventMouseMotion:
		_gesture.track(YardGesture.MOUSE, event.position)


func _hero_pointer(id: int, point: Vector2, pressed: bool, canceled: bool) -> void:
	if pressed:
		if _gesture.begin(id, point):
			_drag_swiped = false
			_pressed_uid = _uid
		return
	if _gesture.pointer != id:
		return
	if id != YardGesture.MOUSE and not _drag_swiped and not canceled:
		_try_swipe(point - _gesture.start)
	var tap: bool = _gesture.end(id, point, canceled)
	if tap and not _drag_swiped and _pressed_uid == _uid and _creature_view.visible:
		if Rect2(Vector2.ZERO, _stage_area.size).has_point(point):
			_pet_hero()
	_cancel_gesture()


func _cancel_gesture() -> void:
	_gesture.reset()
	_pressed_uid = -1
	_drag_swiped = false


func _pet_hero() -> void:
	var pet: Dictionary = GameData.get_by_uid(_uid)
	if pet.is_empty() or not is_instance_valid(_creature_view.creature()):
		return
	_creature_view.play("happy")
	_pet_fx.position = _stage_area.size * Vector2(0.5, 0.25)
	_pet_fx.burst(YardPetFx.award(pet))
	_bind_xp(pet)


func _try_swipe(delta: Vector2) -> bool:
	if absf(delta.x) >= SWIPE_MIN_PX and absf(delta.x) > absf(delta.y):
		_drag_swiped = true
		browse_requested.emit(-1 if delta.x > 0.0 else 1)
		return true
	return false
