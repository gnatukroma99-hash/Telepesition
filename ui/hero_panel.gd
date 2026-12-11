class_name HeroPanel
extends PanelContainer
## Hero showcase and detail inspector panel for Супердом (AFK-1 levels, stars, power, refund).

signal browse_requested(dir: int)
signal mutate_requested(uid: int)
signal rename_requested(uid: int)
signal art_mode_toggled(show_art: bool)
signal team_action_requested(uid: int)
signal release_requested(uid: int)
signal postcard_requested(uid: int)
signal ascend_requested(uid: int)

const ICON_CHIP_SCENE: PackedScene = preload("res://ui/icon_chip.tscn")
const SHOWCASE_NORMAL: Vector2 = Vector2(300.0, 320.0)
const SHOWCASE_COMPACT: Vector2 = Vector2(220.0, 236.0)
const SWIPE_MIN_PX: float = 64.0

var hero_view: CreatureView:
	get:
		_ensure_nodes()
		return _creature_view

var _uid: int = -1
var _shown_lvl: int = 1
var _ascend_ready: bool = false
var _compact: bool = false
var _show_art: bool = false
var _last_visual_sig: String = ""
var _last_creature: Dictionary = {}
var _nodes_bound: bool = false
var _drag_swiped: bool = false
var _gesture := YardGesture.new()
var _pressed_uid: int = -1
var _pet_fx: YardPetFx
var _lvl_pop_lbl: Label
var _pop_tw: Tween
var _hop_tw: Tween

var _main_row: HBoxContainer
var _showcase_col: VBoxContainer
var _details_col: VBoxContainer
var _showcase_panel: PanelContainer
var _stage_area: Control
var _pedestal: HeroPedestal
var _name_ribbon: KitRibbon
var _level_plate: KitRibbon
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
var _stars_row: HBoxContainer
var _star_icons: Array[TextureRect] = []
var _rarity_lbl: Label
var _ascend_btn: AscendEntryBtn
var _el1_chip: IconChip
var _el2_chip: IconChip
var _level_panel: PanelContainer
var _level_lbl: Label
var _power_chip: PanelContainer
var _power_icon: TextureRect
var _power_lbl: Label
var _upgrade_row: HFlowContainer
var _cost_chip: PanelContainer
var _cost_row: CurrencyRow
var _level_up_btn: Button
var _level_up_multi_btn: Button
var _cap_box: VBoxContainer
var _cap_hint: Label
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
	_setup_level_pop()
	_connect_signals()
	visibility_changed.connect(_cancel_gesture)
	if not GameData.creature_leveled_up.is_connected(_on_creature_leveled_up):
		GameData.creature_leveled_up.connect(_on_creature_leveled_up)


func _exit_tree() -> void:
	if GameData.creature_leveled_up.is_connected(_on_creature_leveled_up):
		GameData.creature_leveled_up.disconnect(_on_creature_leveled_up)
	_kill_fx_tweens()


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
	_level_up_btn.custom_minimum_size = Vector2(128.0 if on else 140.0, btn_h)
	_level_up_multi_btn.custom_minimum_size = Vector2(144.0 if on else 156.0, btn_h)
	_ascend_btn.custom_minimum_size = Vector2(118.0 if on else 124.0, btn_h)
	if is_instance_valid(_name_ribbon):
		_name_ribbon.set_compact(on)
	if is_instance_valid(_level_plate):
		_level_plate.set_compact(on)
	_cost_row.set_icon_px(18.0 if on else 22.0)
	_cost_row.set_short(on or Platform.is_phone())
	var star_px: float = 16.0 if on else 18.0
	for star: TextureRect in _star_icons:
		star.custom_minimum_size = Vector2(star_px, star_px)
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
	_shown_lvl = int(p.get("lvl", 1))
	if _uid != prev_uid:
		if _pet_fx != null:
			_pet_fx.clear()
		_reset_level_fx()
	_show_art = show_art

	var rar: int = AfkRules.rarity_of(p)
	var rar_cfg: Dictionary = GameData.RARITIES.get(rar, GameData.RARITIES[1])
	var disp_name: String = GameData.display_name(p)
	var breed_str: String = str(p.get("name", ""))
	var has_nick: bool = not str(p.get("nick", "")).strip_edges().is_empty()
	theme_type_variation = StringName("CardPanelR%d" % rar)
	_pedestal.set_rarity(rar)
	_name_ribbon.set_text(disp_name, breed_str if has_nick else "")
	_name_lbl.text = disp_name
	_breed_lbl.text = breed_str
	_breed_lbl.visible = has_nick
	var favorite: bool = bool(p.get("fav", false))
	_favorite_btn.set_pressed_no_signal(favorite)
	_favorite_btn.icon = UiIcons.get_icon("heart" if favorite else "heart_outline")
	_favorite_btn.tooltip_text = "Убрать из избранного" if favorite else "В избранное"

	_rarity_plate.theme_type_variation = StringName("RarityPlateR%d" % rar)
	_rarity_icon.texture = UiIcons.rarity(rar)
	_bind_stars(p, rar)
	_rarity_lbl.text = str(rar_cfg["n"])

	_index_lbl.text = "%d / %d" % [idx + 1, maxi(1, total)]
	var multi: bool = total > 1
	_prev_btn.disabled = not multi
	_next_btn.disabled = not multi

	_bind_showcase(p, show_art)
	_bind_elements(p)
	refresh_ascend_entry(p)
	_bind_level_section(p)
	_stat_bars.bind(GameData.calc_stats(p), prev_uid >= 0 and prev_uid != _uid)
	_bind_bio(p)
	_bind_passives(p)
	update_currencies()
	update_team_and_release(p)


func refresh_ascend_entry(p: Dictionary) -> void:
	_ensure_nodes()
	if p.is_empty():
		return
	var p_uid: int = int(p.get("uid", -1))
	_ascend_ready = (
		AscendRules.can_gain_star(p) and not GameData.ascend_auto_pick(p_uid).is_empty()
	)
	_apply_ascend_entry_state(p)


func update_custard(_custard: int) -> void:
	update_currencies()


func update_currencies() -> void:
	_ensure_nodes()
	var cur_id: String = GameData.MUTATE_CURRENCY
	var cost: int = GameData.MUTATE_COST
	var bal: int = GameData.currency(cur_id)
	var enough: bool = bal >= cost
	_mutate_btn.disabled = not enough
	_mutate_btn.text = "Мутировать (%d)" % cost
	var cur_word: String = RuPlural.pick(cost, "кристалл", "кристалла", "кристаллов")
	if enough:
		_mutate_btn.tooltip_text = "Добавить или изменить мутацию за %d %s" % [cost, cur_word]
	else:
		var need: int = cost - bal
		var need_word: String = RuPlural.pick(need, "кристалл", "кристалла", "кристаллов")
		_mutate_btn.tooltip_text = "Не хватает %d %s" % [need, need_word]
	var p: Dictionary = GameData.get_by_uid(_uid) if _uid >= 0 else _last_creature
	if not p.is_empty():
		_bind_level_section(p)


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
		var refund_txt: String = format_refund(GameData.release_refund(p))
		_release_btn.disabled = false
		_release_btn.text = "Отпустить"
		_release_btn.tooltip_text = "Отпустить питомца. " + refund_txt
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


static func format_refund(refund: Dictionary) -> String:
	var parts: Array[String] = []
	var exp_v: int = int(refund.get("exp", 0))
	if exp_v > 0:
		parts.append("%s опыта" % CurrencyRow.format_amount(exp_v))
	var cust_v: int = int(refund.get("custard", 0))
	if cust_v > 0:
		parts.append("%s пузи-крема" % CurrencyRow.format_amount(cust_v))
	var crys_v: int = int(refund.get("crystal", 0))
	if crys_v > 0:
		var word: String = RuPlural.pick(crys_v, "кристалл", "кристалла", "кристаллов")
		parts.append("%s %s" % [CurrencyRow.format_amount(crys_v), word])
	if parts.is_empty():
		return ""
	if parts.size() == 1:
		return "Вернётся " + parts[0]
	if parts.size() == 2:
		return "Вернётся %s и %s" % [parts[0], parts[1]]
	return "Вернётся %s, %s и %s" % [parts[0], parts[1], parts[2]]


func _bind_stars(p: Dictionary, rar: int) -> void:
	var filled_cnt: int = AfkRules.stars_of(p)
	var max_cnt: int = AfkRules.max_stars(rar)
	var filled: Texture2D = UiKit.tex("star_full")
	if filled == null:
		filled = UiIcons.get_icon("star")
	var empty: Texture2D = UiKit.tex("star_empty")
	if empty == null:
		empty = UiIcons.get_icon("star_empty")
	for i: int in range(_star_icons.size()):
		var tr: TextureRect = _star_icons[i]
		tr.visible = i < max_cnt
		if i < max_cnt:
			tr.texture = filled if i < filled_cnt else empty
	_rarity_plate.tooltip_text = "Звёзды: %d из %d · предел ур. %d" % [
		filled_cnt, max_cnt, GameData.level_cap(p),
	]


func _bind_level_section(p: Dictionary) -> void:
	var lvl: int = int(p.get("lvl", 1))
	var cap: int = GameData.level_cap(p)
	var pwr: int = GameData.power(p)
	_shown_lvl = lvl
	var lvl_str: String = "Ур. %d / %d" % [lvl, cap]
	_level_plate.set_text(lvl_str)
	_level_lbl.text = lvl_str
	_power_lbl.text = "Сила %s" % CurrencyRow.format_amount(pwr)
	_power_chip.tooltip_text = "Боевая сила питомца: %s" % CurrencyRow.format_amount(pwr)
	var at_cap: bool = lvl >= cap
	_upgrade_row.visible = not at_cap
	_cap_box.visible = at_cap
	_apply_ascend_entry_state(p)
	if at_cap:
		_cap_hint.text = (
			"Вознеси, чтобы поднять предел"
			if AscendRules.can_gain_star(p)
			else "Высшая звезда — максимальный уровень"
		)
		return
	var cost1: Dictionary = GameData.level_up_cost(p, 1)
	_cost_row.set_price(cost1)
	var aff1: int = GameData.affordable_levels(p, 1)
	var aff10: int = GameData.affordable_levels(p, 10)
	_level_up_btn.disabled = aff1 < 1
	_level_up_btn.tooltip_text = (
		"Повысить уровень питомца на 1" if aff1 >= 1 else "Не хватает опыта или пузи-крема"
	)
	_level_up_multi_btn.visible = aff10 >= 2
	if aff10 >= 2:
		_level_up_multi_btn.text = "Улучшить ×%d" % aff10
		var cost_n: Dictionary = GameData.level_up_cost(p, aff10)
		_level_up_multi_btn.tooltip_text = "Сразу +%d ур. (%s опыта, %s пузи-крема)" % [
			aff10,
			CurrencyRow.format_amount(int(cost_n.get("exp", 0))),
			CurrencyRow.format_amount(int(cost_n.get("custard", 0))),
		]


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


func _bind_bio(p: Dictionary) -> void:
	var bio_txt: String = str(p.get("bio", ""))
	_bio_lbl.text = bio_txt
	_bio_lbl.visible = not bio_txt.is_empty() and not _compact


func _bind_passives(p: Dictionary) -> void:
	var ps: Dictionary = p.get("pass", {})
	var rar: int = AfkRules.rarity_of(p)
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
	_pedestal = HeroPedestal.new()
	_pedestal.name = "HeroPedestal"
	_stage_area.add_child(_pedestal)
	_stage_area.move_child(_pedestal, 0)
	_creature_view = get_node(sc + "/ShowcasePanel/StageArea/CreatureView") as CreatureView
	_art_card = ArtCard.replace_slot(_stage_area.get_node("ArtRect") as TextureRect)
	_name_ribbon = KitRibbon.new()
	_name_ribbon.name = "NameRibbon"
	_name_ribbon.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_showcase_col.add_child(_name_ribbon)
	_showcase_col.move_child(_name_ribbon, 1)
	_name_ribbon.setup("ribbon", "", "", 0.30)
	_prev_btn = get_node(sc + "/BrowseRow/PrevBtn") as Button
	_next_btn = get_node(sc + "/BrowseRow/NextBtn") as Button
	_index_lbl = get_node(sc + "/BrowseRow/IndexLabel") as Label

	var rar_row: String = dc + "/HeaderBox/BadgesRow/RarityPlate/RarityRow"
	var old_name_lbl: Label = get_node(dc + "/HeaderBox/NameRow/NameLabel") as Label
	old_name_lbl.visible = false
	var old_breed_lbl: Label = get_node(dc + "/HeaderBox/BreedLabel") as Label
	old_breed_lbl.visible = false
	_name_lbl = _name_ribbon.get_title_label()
	_breed_lbl = _name_ribbon.get_subtitle_label()
	_rename_icon_btn = get_node(dc + "/HeaderBox/NameRow/RenameIconBtn") as Button
	_favorite_btn = get_node(dc + "/HeaderBox/NameRow/FavoriteBtn") as Button
	_rarity_plate = get_node(dc + "/HeaderBox/BadgesRow/RarityPlate") as PanelContainer
	_rarity_icon = get_node(rar_row + "/RarityIcon") as TextureRect
	_stars_row = get_node(rar_row + "/StarsRow") as HBoxContainer
	_rarity_lbl = get_node(rar_row + "/RarityLabel") as Label
	_ascend_btn = get_node(dc + "/HeaderBox/BadgesRow/AscendBtn") as AscendEntryBtn
	_el1_chip = get_node(dc + "/HeaderBox/BadgesRow/El1Chip") as IconChip
	_el2_chip = get_node(dc + "/HeaderBox/BadgesRow/El2Chip") as IconChip

	var lv: String = dc + "/LevelPanel/LevelVBox"
	_level_panel = get_node(dc + "/LevelPanel") as PanelContainer
	var lv_top: HBoxContainer = get_node(lv + "/LevelTopRow") as HBoxContainer
	var old_lvl_lbl: Label = get_node(lv + "/LevelTopRow/LevelLabel") as Label
	old_lvl_lbl.visible = false
	_level_plate = KitRibbon.new()
	_level_plate.name = "LevelPlate"
	lv_top.add_child(_level_plate)
	lv_top.move_child(_level_plate, 0)
	_level_plate.setup("plate_winged", "Ур. 1 / 20", "", 0.30)
	_level_lbl = _level_plate.get_title_label()
	_power_chip = get_node(lv + "/LevelTopRow/PowerChip") as PanelContainer
	var name_row: HBoxContainer = get_node(dc + "/HeaderBox/NameRow") as HBoxContainer
	var badges_row: HFlowContainer = get_node(dc + "/HeaderBox/BadgesRow") as HFlowContainer
	badges_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	badges_row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	badges_row.reparent(name_row)
	name_row.move_child(badges_row, 0)
	_power_icon = get_node(lv + "/LevelTopRow/PowerChip/PowerRow/PowerIcon") as TextureRect
	_power_lbl = get_node(lv + "/LevelTopRow/PowerChip/PowerRow/PowerLabel") as Label
	_upgrade_row = get_node(lv + "/UpgradeRow") as HFlowContainer
	_cost_chip = get_node(lv + "/UpgradeRow/CostChip") as PanelContainer
	_cost_row = get_node(lv + "/UpgradeRow/CostChip/CostRow") as CurrencyRow
	_level_up_btn = get_node(lv + "/UpgradeRow/LevelUpBtn") as Button
	_level_up_multi_btn = get_node(lv + "/UpgradeRow/LevelUpMultiBtn") as Button
	_cap_box = get_node(lv + "/CapBox") as VBoxContainer
	_cap_hint = get_node(lv + "/CapBox/CapHint") as Label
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

	_star_icons.clear()
	for i: int in range(AfkRules.MAX_STARS):
		var tr := TextureRect.new()
		tr.name = "Star%d" % (i + 1)
		tr.custom_minimum_size = Vector2(18.0, 18.0)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_stars_row.add_child(tr)
		_star_icons.append(tr)

	_power_icon.texture = UiIcons.get_icon("swords")
	var exp_tex: Texture2D = UiKit.currency_icon("exp")
	_level_up_btn.icon = exp_tex if exp_tex != null else UiIcons.get_icon("exp")
	CoachTarget.tag(_level_up_btn, "level_up")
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
	_mega_icon.texture = UiIcons.get_icon("crown")
	_mega_plate.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_team_btn.icon = UiIcons.get_icon("team")
	var crys_tex: Texture2D = UiKit.currency_icon("crystal")
	_mutate_btn.icon = crys_tex if crys_tex != null else UiIcons.get_icon("crystal")
	_rename_btn.icon = UiIcons.get_icon("rename")
	_rename_btn.tooltip_text = "Задать своё имя персонажу"
	_art_btn.icon = UiIcons.get_icon("art")
	_art_btn.tooltip_text = "Переключить показ объёмной модели и арта"
	_release_btn.icon = UiIcons.get_icon("release")
	for ctrl: Control in [
		_showcase_panel, _stage_area, _rarity_plate, _level_panel, _power_chip, _cost_chip,
		_mega_plate, _prev_btn, _next_btn, _rename_icon_btn, _favorite_btn, _postcard_btn,
		_level_up_btn, _level_up_multi_btn, _team_btn, _mutate_btn, _rename_btn,
		_art_btn, _release_btn,
	]:
		ctrl.mouse_filter = Control.MOUSE_FILTER_PASS


func _setup_level_pop() -> void:
	_lvl_pop_lbl = Label.new()
	_lvl_pop_lbl.name = "LevelPopLabel"
	_lvl_pop_lbl.theme_type_variation = &"TitleLabel"
	_lvl_pop_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lvl_pop_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_lvl_pop_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lvl_pop_lbl.visible = false
	_stage_area.add_child(_lvl_pop_lbl)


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
	if not _ascend_btn.pressed.is_connected(_on_ascend_pressed):
		_ascend_btn.pressed.connect(_on_ascend_pressed)
	if not _level_up_btn.pressed.is_connected(_on_level_up_one):
		_level_up_btn.pressed.connect(_on_level_up_one)
	if not _level_up_multi_btn.pressed.is_connected(_on_level_up_multi):
		_level_up_multi_btn.pressed.connect(_on_level_up_multi)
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


func _on_level_up_one() -> void:
	if _uid >= 0:
		GameData.level_up(_uid, 1)


func _on_level_up_multi() -> void:
	if _uid >= 0:
		GameData.level_up(_uid, 10)


func _on_creature_leveled_up(uid: int, new_lvl: int) -> void:
	if uid != _uid:
		return
	var p: Dictionary = GameData.get_by_uid(uid)
	if p.is_empty():
		return
	var gained: int = maxi(1, new_lvl - _shown_lvl)
	_last_creature = p
	_bind_level_section(p)
	_stat_bars.bind(GameData.calc_stats(p), true)
	update_team_and_release(p)
	_play_level_up_fx(gained)


func _play_level_up_fx(gained: int) -> void:
	Sfx.play("level_up")
	if is_instance_valid(_creature_view) and _creature_view.visible:
		_creature_view.play("happy")
		if _hop_tw != null and _hop_tw.is_valid():
			_hop_tw.kill()
		_creature_view.position.y = 0.0
		_hop_tw = create_tween()
		_hop_tw.tween_property(
			_creature_view, "position:y", -16.0, 0.14
		).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_hop_tw.tween_property(
			_creature_view, "position:y", 0.0, 0.18
		).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	if is_instance_valid(_lvl_pop_lbl) and is_visible_in_tree():
		if _pop_tw != null and _pop_tw.is_valid():
			_pop_tw.kill()
		_lvl_pop_lbl.text = "+%d ур." % gained
		_lvl_pop_lbl.reset_size()
		var sz: Vector2 = _lvl_pop_lbl.get_combined_minimum_size()
		var start_y: float = _stage_area.size.y * 0.28
		_lvl_pop_lbl.size = sz
		_lvl_pop_lbl.pivot_offset = sz * 0.5
		_lvl_pop_lbl.position = Vector2((_stage_area.size.x - sz.x) * 0.5, start_y)
		_lvl_pop_lbl.scale = Vector2(0.7, 0.7)
		_lvl_pop_lbl.modulate = UiTokens.GOLD
		_lvl_pop_lbl.visible = true
		_pop_tw = create_tween()
		_pop_tw.set_parallel(true)
		_pop_tw.tween_property(
			_lvl_pop_lbl, "scale", Vector2(1.12, 1.12), 0.16
		).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_pop_tw.tween_property(
			_lvl_pop_lbl, "position:y", start_y - 46.0, 0.78
		).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_pop_tw.tween_property(_lvl_pop_lbl, "modulate:a", 0.0, 0.30).set_delay(0.48)
		_pop_tw.chain().tween_callback(func() -> void: _lvl_pop_lbl.visible = false)
	if is_visible_in_tree():
		TweenFX.pulsate(_level_lbl, 0.24, 1.10)
		TweenFX.pulsate(_power_chip, 0.24, 1.08)


func _kill_fx_tweens() -> void:
	if _pop_tw != null and _pop_tw.is_valid():
		_pop_tw.kill()
	_pop_tw = null
	if _hop_tw != null and _hop_tw.is_valid():
		_hop_tw.kill()
	_hop_tw = null


func _reset_level_fx() -> void:
	_kill_fx_tweens()
	if is_instance_valid(_lvl_pop_lbl):
		_lvl_pop_lbl.visible = false
	if is_instance_valid(_creature_view):
		_creature_view.position.y = 0.0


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
		var updated: Dictionary = GameData.get_by_uid(_uid)
		update_team_and_release(updated)
		refresh_ascend_entry(updated)


func _on_postcard_pressed() -> void:
	if _uid >= 0:
		postcard_requested.emit(_uid)


func _on_ascend_pressed() -> void:
	if _uid >= 0:
		ascend_requested.emit(_uid)


func _apply_ascend_entry_state(p: Dictionary) -> void:
	if not is_instance_valid(_ascend_btn) or p.is_empty():
		return
	var can_gain: bool = AscendRules.can_gain_star(p)
	var at_cap: bool = int(p.get("lvl", 1)) >= GameData.level_cap(p)
	_ascend_btn.set_ascend_state(can_gain, _ascend_ready, can_gain and at_cap)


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
	_bind_level_section(pet)


func _try_swipe(delta: Vector2) -> bool:
	if absf(delta.x) >= SWIPE_MIN_PX and absf(delta.x) > absf(delta.y):
		_drag_swiped = true
		browse_requested.emit(-1 if delta.x > 0.0 else 1)
		return true
	return false
