extends ScreenBase
## Лаборатория screen: two facing parent SlotButtons flanking the breeding preview panel
## (element pair chips with %, tier + bump chance, RarityChanceBar, recipe hint, pity counter),
## MutagenToggle card, big «Скрестить» PrimaryButton, CreaturePicker overlay, and RevealOverlay.
## Compact phone mode: internal scroll for compressed horizontal parent slots + preview (key
## rarity bar visible at scroll=0) with a sticky bottom ActionRow pinned above NavBar.

signal creature_bred(uid: int)
signal view_creature_requested(uid: int)

const ICON_CHIP_SCENE: PackedScene = preload("res://ui/icon_chip.tscn")
const CREATURE_PICKER_SCENE: PackedScene = preload("res://ui/creature_picker.tscn")
const REVEAL_OVERLAY_SCENE: PackedScene = preload("res://ui/reveal_overlay.tscn")
const ROMAN: Array[String] = ["0", "I", "II", "III", "IV"]

var use_mutagen: bool = true

var _parent_a: Dictionary = {}
var _parent_b: Dictionary = {}
var _can_pair: bool = false
var _view_a: CreatureView
var _view_b: CreatureView
var _shown_uid_a: int = -1
var _shown_uid_b: int = -1
var _overlay_layer: CanvasLayer
var _picker: CreaturePicker
var _reveal: RevealOverlay
var _host_scroll: ScrollContainer
var _season_banner: SeasonBanner

@onready var _main_vbox: VBoxContainer = $Card/MainVBox
@onready var _header_row: HBoxContainer = $Card/MainVBox/HeaderRow
@onready var _header_icon: TextureRect = $Card/MainVBox/HeaderRow/HeaderIcon
@onready var _sub_lbl: Label = $Card/MainVBox/HeaderRow/SubLabel
@onready var _compact_scroll: ScrollContainer = $Card/MainVBox/CompactScroll
@onready var _compact_scroll_vb: VBoxContainer = $Card/MainVBox/CompactScroll/CompactScrollVBox
@onready var _stage_row: HBoxContainer = $Card/MainVBox/StageRow
@onready var _slot_a: Button = $Card/MainVBox/StageRow/SlotA
@onready var _margin_a: MarginContainer = $Card/MainVBox/StageRow/SlotA/Margin
@onready var _cbox_a: BoxContainer = $Card/MainVBox/StageRow/SlotA/Margin/ContentBox
@onready var _topbar_a: HBoxContainer = $Card/MainVBox/StageRow/SlotA/Margin/ContentBox/TopBar
@onready var _showcase_a: PanelContainer = (
	$Card/MainVBox/StageRow/SlotA/Margin/ContentBox/Showcase
)
@onready var _holder_a: Control = $Card/MainVBox/StageRow/SlotA/Margin/ContentBox/Showcase/Holder
@onready var _info_a: VBoxContainer = $Card/MainVBox/StageRow/SlotA/Margin/ContentBox/InfoCol
@onready var _name_a: Label = (
	$Card/MainVBox/StageRow/SlotA/Margin/ContentBox/InfoCol/NameLabel
)
@onready var _meta_a: HBoxContainer = (
	$Card/MainVBox/StageRow/SlotA/Margin/ContentBox/InfoCol/MetaRow
)
@onready var _stars_a: RarityStars = (
	$Card/MainVBox/StageRow/SlotA/Margin/ContentBox/InfoCol/MetaRow/Stars
)
@onready var _tier_a: Label = (
	$Card/MainVBox/StageRow/SlotA/Margin/ContentBox/InfoCol/MetaRow/TierLabel
)
@onready var _els_a: HBoxContainer = (
	$Card/MainVBox/StageRow/SlotA/Margin/ContentBox/InfoCol/Elements
)
@onready var _compact_connector: VBoxContainer = $Card/MainVBox/StageRow/CompactConnector
@onready var _connector_icon: TextureRect = (
	$Card/MainVBox/StageRow/CompactConnector/ConnectorIcon
)
@onready var _preview_panel: PanelContainer = $Card/MainVBox/StageRow/PreviewPanel
@onready var _preview_vb: VBoxContainer = $Card/MainVBox/StageRow/PreviewPanel/PreviewVBox
@onready var _dna_icon: TextureRect = (
	$Card/MainVBox/StageRow/PreviewPanel/PreviewVBox/TopRow/DnaIcon
)
@onready var _preview_title: Label = (
	$Card/MainVBox/StageRow/PreviewPanel/PreviewVBox/TopRow/PreviewTitle
)
@onready var _tier_lbl: Label = (
	$Card/MainVBox/StageRow/PreviewPanel/PreviewVBox/TopRow/TierChip/TierLabel
)
@onready var _sep1: HSeparator = $Card/MainVBox/StageRow/PreviewPanel/PreviewVBox/Sep1
@onready var _pairs_hdr: HBoxContainer = (
	$Card/MainVBox/StageRow/PreviewPanel/PreviewVBox/PairsHeaderRow
)
@onready var _wild_lbl: Label = (
	$Card/MainVBox/StageRow/PreviewPanel/PreviewVBox/PairsHeaderRow/WildLabel
)
@onready var _pairs_flow: HFlowContainer = (
	$Card/MainVBox/StageRow/PreviewPanel/PreviewVBox/PairsFlow
)
@onready var _rarity_title: Label = (
	$Card/MainVBox/StageRow/PreviewPanel/PreviewVBox/RarityTitle
)
@onready var _rarity_bar: RarityChanceBar = (
	$Card/MainVBox/StageRow/PreviewPanel/PreviewVBox/RarityChanceBar
)
@onready var _recipe_panel: PanelContainer = (
	$Card/MainVBox/StageRow/PreviewPanel/PreviewVBox/RecipePanel
)
@onready var _recipe_icon: TextureRect = (
	$Card/MainVBox/StageRow/PreviewPanel/PreviewVBox/RecipePanel/RecipeRow/RecipeIcon
)
@onready var _recipe_lbl: Label = (
	$Card/MainVBox/StageRow/PreviewPanel/PreviewVBox/RecipePanel/RecipeRow/RecipeLabel
)
@onready var _pity_icon: TextureRect = (
	$Card/MainVBox/StageRow/PreviewPanel/PreviewVBox/PityRow/PityIcon
)
@onready var _pity_lbl: Label = (
	$Card/MainVBox/StageRow/PreviewPanel/PreviewVBox/PityRow/PityLabel
)
@onready var _slot_b: Button = $Card/MainVBox/StageRow/SlotB
@onready var _margin_b: MarginContainer = $Card/MainVBox/StageRow/SlotB/Margin
@onready var _cbox_b: BoxContainer = $Card/MainVBox/StageRow/SlotB/Margin/ContentBox
@onready var _topbar_b: HBoxContainer = $Card/MainVBox/StageRow/SlotB/Margin/ContentBox/TopBar
@onready var _showcase_b: PanelContainer = (
	$Card/MainVBox/StageRow/SlotB/Margin/ContentBox/Showcase
)
@onready var _holder_b: Control = $Card/MainVBox/StageRow/SlotB/Margin/ContentBox/Showcase/Holder
@onready var _info_b: VBoxContainer = $Card/MainVBox/StageRow/SlotB/Margin/ContentBox/InfoCol
@onready var _name_b: Label = (
	$Card/MainVBox/StageRow/SlotB/Margin/ContentBox/InfoCol/NameLabel
)
@onready var _meta_b: HBoxContainer = (
	$Card/MainVBox/StageRow/SlotB/Margin/ContentBox/InfoCol/MetaRow
)
@onready var _stars_b: RarityStars = (
	$Card/MainVBox/StageRow/SlotB/Margin/ContentBox/InfoCol/MetaRow/Stars
)
@onready var _tier_b: Label = (
	$Card/MainVBox/StageRow/SlotB/Margin/ContentBox/InfoCol/MetaRow/TierLabel
)
@onready var _els_b: HBoxContainer = (
	$Card/MainVBox/StageRow/SlotB/Margin/ContentBox/InfoCol/Elements
)
@onready var _compact_preview_host: VBoxContainer = $Card/MainVBox/CompactPreviewHost
@onready var _empty_warn: Label = $Card/MainVBox/EmptyWarn
@onready var _action_row: HBoxContainer = $Card/MainVBox/ActionRow
@onready var _mutagen_toggle: MutagenToggle = $Card/MainVBox/ActionRow/MutagenToggle
@onready var _breed_btn: Button = $Card/MainVBox/ActionRow/BreedBtn


func _ready() -> void:
	screen_id = "lab"
	_header_icon.texture = UiIcons.get_icon("tab_lab")
	_connector_icon.texture = UiIcons.get_icon("heart")
	_dna_icon.texture = UiIcons.get_icon("dna")
	_pity_icon.texture = UiIcons.rarity(4)
	_breed_btn.icon = UltButton.sized_icon(UiIcons.get_icon("custard"), 26)
	_mutagen_toggle.set_enabled(use_mutagen)
	($Card as Control).mouse_filter = Control.MOUSE_FILTER_PASS
	_slot_a.mouse_filter = Control.MOUSE_FILTER_PASS
	_slot_b.mouse_filter = Control.MOUSE_FILTER_PASS
	_preview_panel.mouse_filter = Control.MOUSE_FILTER_PASS
	_recipe_panel.mouse_filter = Control.MOUSE_FILTER_PASS

	_view_a = _create_creature_view(_holder_a)
	_view_b = _create_creature_view(_holder_b)
	_build_overlays()
	_bind_host_scroll()
	_season_banner = SeasonBanner.new()
	_season_banner.name = "SeasonBanner"
	_preview_vb.add_child(_season_banner)

	_slot_a.pressed.connect(open_picker.bind(0))
	_slot_b.pressed.connect(open_picker.bind(1))
	_mutagen_toggle.mutagen_toggled.connect(_on_mutagen_toggled)
	_breed_btn.pressed.connect(_on_breed_pressed)
	CoachTarget.tag(_breed_btn, "breed")

	if not GameData.custard_changed.is_connected(_on_custard_changed):
		GameData.custard_changed.connect(_on_custard_changed)
	GameData.goals_changed.connect(_on_goals_changed)
	if not GameData.roster_changed.is_connected(_on_roster_changed):
		GameData.roster_changed.connect(_on_roster_changed)
	if not GameData.team_changed.is_connected(_on_team_changed):
		GameData.team_changed.connect(_on_team_changed)
	if not GameData.lab_pair_changed.is_connected(_on_lab_pair_changed):
		GameData.lab_pair_changed.connect(_on_lab_pair_changed)
	if not GameData.progress_reset.is_connected(_on_progress_reset):
		GameData.progress_reset.connect(_on_progress_reset)

	_apply_compact()


func _exit_tree() -> void:
	if is_instance_valid(_host_scroll) and _host_scroll.resized.is_connected(_sync_compact_height):
		_host_scroll.resized.disconnect(_sync_compact_height)
	var vp: Viewport = get_viewport()
	if vp != null and vp.size_changed.is_connected(_sync_compact_height):
		vp.size_changed.disconnect(_sync_compact_height)
	if GameData.custard_changed.is_connected(_on_custard_changed):
		GameData.custard_changed.disconnect(_on_custard_changed)
	if GameData.goals_changed.is_connected(_on_goals_changed):
		GameData.goals_changed.disconnect(_on_goals_changed)
	if GameData.roster_changed.is_connected(_on_roster_changed):
		GameData.roster_changed.disconnect(_on_roster_changed)
	if GameData.team_changed.is_connected(_on_team_changed):
		GameData.team_changed.disconnect(_on_team_changed)
	if GameData.lab_pair_changed.is_connected(_on_lab_pair_changed):
		GameData.lab_pair_changed.disconnect(_on_lab_pair_changed)
	if GameData.progress_reset.is_connected(_on_progress_reset):
		GameData.progress_reset.disconnect(_on_progress_reset)


func setup_shell(fx_mgr: FXManager, holo: ShaderMaterial) -> void:
	super.setup_shell(fx_mgr, holo)
	if is_instance_valid(_reveal):
		_reveal.holo_mat = holo_mat


func on_show() -> void:
	super.on_show()
	_season_banner.refresh()
	_preview_title.visible = not (_compact and _season_banner.visible)
	if _compact and is_instance_valid(_compact_scroll):
		_compact_scroll.scroll_vertical = 0
		_sync_compact_height()


func on_hide() -> void:
	super.on_hide()
	if is_instance_valid(_picker) and _picker.is_open():
		_picker.close()
	if is_instance_valid(_reveal) and _reveal.is_open():
		_reveal.close()


func on_app_paused() -> void:
	if is_instance_valid(_reveal):
		_reveal.on_app_paused()


func on_app_resumed() -> void:
	if is_instance_valid(_reveal):
		_reveal.on_app_resumed()


func handle_back() -> bool:
	if is_instance_valid(_reveal) and _reveal.handle_back():
		return true
	if is_instance_valid(_picker) and _picker.handle_back():
		return true
	return false


func set_compact(on: bool) -> void:
	if _compact == on:
		if _compact:
			_sync_compact_height()
		return
	_compact = on
	_apply_compact()


func open_picker(slot: int) -> void:
	if GameData.roster.size() < 2 or not is_instance_valid(_picker):
		return
	if is_instance_valid(_reveal) and _reveal.is_open():
		return
	if _parent_a.is_empty() or _parent_b.is_empty():
		_resolve_parents()
	var s: int = clampi(slot, 0, 1)
	var cur_uid: int = int(_parent_a.get("uid", -1)) if s == 0 else int(_parent_b.get("uid", -1))
	var other_uid: int = int(_parent_b.get("uid", -1)) if s == 0 else int(_parent_a.get("uid", -1))
	_picker.open(s, cur_uid, other_uid)


func show_reveal(child: Dictionary, instant: bool = false) -> void:
	if child.is_empty() or not is_instance_valid(_reveal):
		return
	if is_instance_valid(_picker) and _picker.is_open():
		_picker.close()
	if _parent_a.is_empty() or _parent_b.is_empty():
		_resolve_parents()
	_reveal.holo_mat = holo_mat
	_reveal.show_reveal(child, _parent_a, _parent_b, _current_breed_cost(), instant)


func get_reveal_overlay() -> RevealOverlay:
	return _reveal


func get_picker_overlay() -> CreaturePicker:
	return _picker


func set_mutagen(on: bool) -> void:
	use_mutagen = on
	if is_instance_valid(_mutagen_toggle):
		_mutagen_toggle.set_enabled(on)
	if _can_pair:
		_update_preview()
	_update_breed_button()


func refresh() -> void:
	if GameData.roster.is_empty():
		_parent_a = {}
		_parent_b = {}
		_can_pair = false
		_preview_panel.visible = false
		_compact_preview_host.visible = false
		_empty_warn.visible = true
		_slot_a.disabled = true
		_slot_b.disabled = true
		_update_breed_button()
		return

	_resolve_parents()
	_can_pair = GameData.roster.size() >= 2 and int(_parent_a["uid"]) != int(_parent_b["uid"])
	_update_slot(0, _parent_a)
	_update_slot(1, _parent_b)
	_preview_panel.visible = _can_pair
	_compact_preview_host.visible = _compact and _can_pair
	_empty_warn.visible = not _can_pair
	if _can_pair:
		_update_preview()
	_season_banner.refresh()
	_preview_title.visible = not (_compact and _season_banner.visible)
	_update_breed_button()
	if _compact:
		_sync_compact_height()


func _bind_host_scroll() -> void:
	var cur: Node = get_parent()
	while cur != null:
		if cur is ScrollContainer:
			_host_scroll = cur as ScrollContainer
			break
		cur = cur.get_parent()
	if is_instance_valid(_host_scroll) and not _host_scroll.resized.is_connected(_sync_compact_height):
		_host_scroll.resized.connect(_sync_compact_height)
	var vp: Viewport = get_viewport()
	if vp != null and not vp.size_changed.is_connected(_sync_compact_height):
		vp.size_changed.connect(_sync_compact_height)


func _build_overlays() -> void:
	_overlay_layer = CanvasLayer.new()
	_overlay_layer.name = "LabOverlayLayer"
	_overlay_layer.layer = 10
	add_child(_overlay_layer)

	_picker = CREATURE_PICKER_SCENE.instantiate() as CreaturePicker
	_picker.creature_selected.connect(_on_picker_selected)
	_overlay_layer.add_child(_picker)

	_reveal = REVEAL_OVERLAY_SCENE.instantiate() as RevealOverlay
	_reveal.holo_mat = holo_mat
	_reveal.view_creature_requested.connect(_on_reveal_view_requested)
	_reveal.breed_again_requested.connect(_on_reveal_breed_again)
	_overlay_layer.add_child(_reveal)


func _resolve_parents() -> void:
	if GameData.roster.is_empty():
		_parent_a = {}
		_parent_b = {}
		return
	var a: Dictionary = GameData.get_by_uid(int(GameData.lab_pair[0]))
	var b: Dictionary = GameData.get_by_uid(int(GameData.lab_pair[1]))
	if a.is_empty():
		a = GameData.roster[0]
	if b.is_empty() or int(b["uid"]) == int(a["uid"]):
		b = {}
		for u_d: Dictionary in GameData.roster:
			if int(u_d["uid"]) != int(a["uid"]):
				b = u_d
				break
		if b.is_empty():
			b = a
	_parent_a = a
	_parent_b = b


func _create_creature_view(holder: Control) -> CreatureView:
	var cv := CreatureView.new()
	cv.set_anchors_preset(Control.PRESET_FULL_RECT)
	cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(cv)
	return cv


func _update_slot(slot: int, par: Dictionary) -> void:
	var is_a: bool = slot == 0
	var slot_btn: Button = _slot_a if is_a else _slot_b
	var showcase: PanelContainer = _showcase_a if is_a else _showcase_b
	var name_lbl: Label = _name_a if is_a else _name_b
	var tier_lbl: Label = _tier_a if is_a else _tier_b
	var stars: RarityStars = _stars_a if is_a else _stars_b
	var els_box: HBoxContainer = _els_a if is_a else _els_b
	var view: CreatureView = _view_a if is_a else _view_b

	var rar: int = clampi(int(par.get("rar", 1)), 1, 5)
	var tier_i: int = clampi(int(par.get("tier", 1)), 0, 4)
	showcase.theme_type_variation = StringName("CardPanelR%d" % rar)
	name_lbl.theme_type_variation = StringName("NameLabelR%d" % rar)
	name_lbl.text = GameData.display_name(par)
	tier_lbl.text = "Ступ. %s" % ROMAN[tier_i]
	stars.set_rarity(rar)
	stars.set_star_size(14 if _compact else 18)
	_populate_element_chips(els_box, par)
	slot_btn.disabled = GameData.roster.size() < 2
	slot_btn.tooltip_text = "Нажми, чтобы выбрать другого родителя"

	var uid: int = int(par.get("uid", -1))
	var shown_uid: int = _shown_uid_a if is_a else _shown_uid_b
	if uid != shown_uid:
		view.show_creature(par, 1.0 if is_a else -1.0)
		if is_a:
			_shown_uid_a = uid
		else:
			_shown_uid_b = uid


func _populate_element_chips(box: HBoxContainer, par: Dictionary) -> void:
	for c in box.get_children():
		box.remove_child(c)
		c.queue_free()
	var e1: int = int(par.get("e1", 0))
	var e2: int = int(par.get("e2", e1))
	var els: Array[int] = [e1]
	if e2 != e1:
		els.append(e2)
	var hide_text: bool = _compact and els.size() > 1
	for el_i: int in els:
		var chip: IconChip = ICON_CHIP_SCENE.instantiate() as IconChip
		var eid: String = UiTokens.element_id(el_i)
		var ename: String = str(GameData.ELEMENTS[el_i]["n"])
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip.set_icon_size(16 if _compact else 18)
		chip.setup(
			UiIcons.element(el_i), "" if hide_text else ename, "Стихия: " + ename,
			StringName("ElementChip_" + eid)
		)
		box.add_child(chip)


func _update_preview() -> void:
	var prev: Dictionary = GameData.breed_preview(_parent_a, _parent_b, use_mutagen)

	var tiers: Dictionary = prev.get("tiers", {})
	var tier_keys: Array[int] = []
	for t_i: int in [1, 2, 3, 4]:
		if tiers.has(t_i) and float(tiers[t_i]) > 0.0001:
			tier_keys.append(t_i)
	if tier_keys.size() >= 2:
		var base_t: int = tier_keys[0]
		var next_t: int = tier_keys[1]
		var bump_pct: float = float(tiers[next_t]) * 100.0
		_tier_lbl.text = "Ступень %s (+%.0f%% %s)" % [ROMAN[base_t], bump_pct, ROMAN[next_t]]
	elif tier_keys.size() == 1:
		_tier_lbl.text = "Ступень %s" % ROMAN[tier_keys[0]]
	else:
		_tier_lbl.text = "Ступень I"

	for c in _pairs_flow.get_children():
		_pairs_flow.remove_child(c)
		c.queue_free()

	var pair_chances: Dictionary = prev.get("pair_chances", {})
	var pairs: Array = prev.get("pairs", [])
	var weighted: Array[Dictionary] = []
	for pair_v in pairs:
		var pa: Array = pair_v
		var lo: int = int(pa[0])
		var hi: int = int(pa[1])
		var pk: String = "%d_%d" % [lo, hi]
		weighted.append({"lo": lo, "hi": hi, "p": float(pair_chances.get(pk, 0.0))})
	weighted.sort_custom(func(x: Dictionary, y: Dictionary) -> bool:
		return float(x["p"]) > float(y["p"])
	)

	var compact_names: bool = weighted.size() > 2 or _compact
	for item: Dictionary in weighted:
		var lo: int = int(item["lo"])
		var hi: int = int(item["hi"])
		var pct: float = float(item["p"]) * 100.0
		_pairs_flow.add_child(_make_pair_chip(lo, hi, pct, compact_names))

	var wild_pct: float = float(prev.get("wild_chance", 0.0)) * 100.0
	_wild_lbl.text = "Примесь: %.0f%%" % wild_pct

	var rar_dict: Dictionary = prev.get("rarity", {})
	_rarity_bar.set_chances(rar_dict)

	var hint: String = str(prev.get("recipe_hint", ""))
	_recipe_panel.visible = hint != ""
	if hint != "":
		var sup_ch: float = float(prev.get("supreme_chance", 0.0))
		_recipe_icon.texture = UiIcons.get_icon("crown" if sup_ch > 0.0 else "recipe")
		_recipe_lbl.theme_type_variation = &"SuccessLabel" if sup_ch > 0.0 else &"WarningLabel"
		_recipe_lbl.text = hint

	var pity_left: int = int(prev.get("pity_left", GameData.PITY_EVERY))
	_pity_lbl.text = "Гарантия Легендарной через %d" % pity_left


func _make_pair_chip(lo: int, hi: int, pct: float, short_mode: bool) -> PanelContainer:
	var n1: String = str(GameData.ELEMENTS[lo]["n"])
	var n2: String = str(GameData.ELEMENTS[hi]["n"])
	var pct_s: String = ("%.1f%%" % pct) if pct < 10.0 else ("%.0f%%" % pct)

	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_PASS
	if lo == hi:
		panel.theme_type_variation = StringName("ElementChip_" + UiTokens.element_id(lo))
		panel.tooltip_text = "Стихия %s: %.1f%%" % [n1, pct]
	else:
		panel.theme_type_variation = &"ChipPanel"
		panel.tooltip_text = "Стихии %s + %s: %.1f%%" % [n1, n2, pct]

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 5)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(hb)

	var ic1 := TextureRect.new()
	ic1.texture = UiIcons.element(lo)
	ic1.custom_minimum_size = Vector2(18.0, 18.0)
	ic1.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic1.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic1.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ic1.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(ic1)

	if hi != lo:
		var ic2 := TextureRect.new()
		ic2.texture = UiIcons.element(hi)
		ic2.custom_minimum_size = Vector2(18.0, 18.0)
		ic2.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic2.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic2.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ic2.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(ic2)

	var lbl := Label.new()
	lbl.theme_type_variation = &"ChipLabel"
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if lo == hi:
		lbl.text = "%s %s" % [n1, pct_s]
	elif short_mode:
		lbl.text = pct_s
	else:
		lbl.text = "%s+%s %s" % [n1, n2, pct_s]
	hb.add_child(lbl)
	return panel


func _current_breed_cost() -> int:
	return GameData.breed_cost(use_mutagen)


func _update_breed_button() -> void:
	var cost: int = _current_breed_cost()
	var short: int = maxi(0, cost - GameData.custard)
	if not _can_pair:
		_breed_btn.disabled = true
		_breed_btn.text = "Скрестить (%d)" % cost
		_breed_btn.tooltip_text = "Нужно минимум два разных персонажа"
	elif short > 0:
		_breed_btn.disabled = true
		_breed_btn.text = "Скрестить · Не хватает %d" % short
		_breed_btn.tooltip_text = "Стоимость %d пузи-крема · не хватает %d" % [cost, short]
	else:
		_breed_btn.disabled = false
		_breed_btn.text = (
			"Скрестить (%d)" % cost if _compact else "Скрестить (%d пузи-крема)" % cost
		)
		_breed_btn.tooltip_text = "Скрестить выбранную пару за %d пузи-крема" % cost


func _do_breed() -> void:
	if not _can_pair:
		return
	var child: Dictionary = GameData.breed(_parent_a, _parent_b, use_mutagen)
	if child.is_empty():
		_update_breed_button()
		return
	creature_bred.emit(int(child["uid"]))
	_update_preview()
	_update_breed_button()
	show_reveal(child, false)


func _on_picker_selected(slot: int, uid: int) -> void:
	GameData.set_lab_slot(slot, uid)


func _on_mutagen_toggled(v: bool) -> void:
	use_mutagen = v
	if _can_pair:
		_update_preview()
	_update_breed_button()
	if is_instance_valid(_reveal) and _reveal.is_open():
		_reveal.refresh_team_and_custard(_current_breed_cost())


func _on_breed_pressed() -> void:
	_do_breed()


func _on_reveal_view_requested(uid: int) -> void:
	view_creature_requested.emit(uid)


func _on_reveal_breed_again() -> void:
	_do_breed()


func _on_custard_changed(_value: int) -> void:
	if is_inside_tree():
		_update_breed_button()
		if is_instance_valid(_reveal) and _reveal.is_open():
			_reveal.refresh_team_and_custard(_current_breed_cost())


func _on_goals_changed() -> void:
	_on_custard_changed(GameData.custard)


func _on_team_changed() -> void:
	if is_inside_tree() and is_instance_valid(_reveal) and _reveal.is_open():
		_reveal.refresh_team_and_custard(_current_breed_cost())


func _on_lab_pair_changed() -> void:
	_shown_uid_a = -1
	_shown_uid_b = -1
	request_refresh()


func _on_roster_changed() -> void:
	_shown_uid_a = -1
	_shown_uid_b = -1
	request_refresh()


func _on_progress_reset() -> void:
	if is_instance_valid(_picker) and _picker.is_open():
		_picker.close()
	if is_instance_valid(_reveal) and _reveal.is_open():
		_reveal.close()
	_shown_uid_a = -1
	_shown_uid_b = -1
	request_refresh()


func _configure_slot_layout(
	slot_btn: Button, margin: MarginContainer, cbox: BoxContainer,
	topbar: HBoxContainer, showcase: PanelContainer, info_col: VBoxContainer,
	name_lbl: Label, meta_row: HBoxContainer, els_box: HBoxContainer, stars: RarityStars,
) -> void:
	var m_h: int = 10 if _compact else 14
	var m_v: int = 8 if _compact else 12
	margin.add_theme_constant_override("margin_left", m_h)
	margin.add_theme_constant_override("margin_right", m_h)
	margin.add_theme_constant_override("margin_top", m_v)
	margin.add_theme_constant_override("margin_bottom", m_v)
	cbox.vertical = not _compact
	cbox.add_theme_constant_override("separation", 10 if _compact else 6)
	info_col.add_theme_constant_override("separation", 3 if _compact else 6)

	if _compact:
		if topbar.get_parent() != info_col:
			topbar.reparent(info_col, false)
			info_col.move_child(topbar, 0)
		showcase.custom_minimum_size = Vector2(114.0, 114.0)
		showcase.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		showcase.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		slot_btn.custom_minimum_size = Vector2(180.0, 134.0)
		name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		meta_row.alignment = BoxContainer.ALIGNMENT_BEGIN
		els_box.alignment = BoxContainer.ALIGNMENT_BEGIN
		stars.set_star_size(14)
	else:
		if topbar.get_parent() != cbox:
			topbar.reparent(cbox, false)
			cbox.move_child(topbar, 0)
		showcase.custom_minimum_size = Vector2(0.0, 224.0)
		showcase.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		showcase.size_flags_vertical = Control.SIZE_EXPAND_FILL
		slot_btn.custom_minimum_size = Vector2(220.0, 392.0)
		name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		meta_row.alignment = BoxContainer.ALIGNMENT_CENTER
		els_box.alignment = BoxContainer.ALIGNMENT_CENTER
		stars.set_star_size(18)


func _sync_compact_height() -> void:
	if not is_node_ready():
		return
	if not _compact:
		if custom_minimum_size.y != 0.0:
			custom_minimum_size = Vector2(0.0, 0.0)
		return
	var avail_h: float = 0.0
	if is_instance_valid(_host_scroll) and _host_scroll.size.y > 100.0:
		avail_h = _host_scroll.size.y - 16.0
	else:
		var vp_h: float = get_viewport_rect().size.y
		if vp_h > 100.0:
			avail_h = vp_h - 164.0
	if avail_h > 200.0:
		var target_h: float = floorf(avail_h)
		if absf(custom_minimum_size.y - target_h) > 0.5:
			custom_minimum_size = Vector2(0.0, target_h)


func _apply_compact() -> void:
	if not is_node_ready():
		return
	_main_vbox.add_theme_constant_override("separation", 8 if _compact else 12)
	_stage_row.add_theme_constant_override("separation", 8 if _compact else 14)
	_action_row.add_theme_constant_override("separation", 10 if _compact else 14)
	_preview_vb.add_theme_constant_override("separation", 6 if _compact else 10)
	_header_row.visible = not _compact
	_sub_lbl.visible = not _compact
	_sep1.visible = not _compact
	_rarity_title.visible = not _compact
	_preview_title.theme_type_variation = &"ChipLabel" if _compact else &"SubtitleLabel"
	_season_banner.set_compact(_compact)
	_season_banner.refresh()
	_preview_title.visible = not (_compact and _season_banner.visible)
	var season_host: Node = _preview_title.get_parent() if _compact else _preview_vb
	if _season_banner.get_parent() != season_host:
		_season_banner.reparent(season_host, false)
	if _compact:
		season_host.move_child(_season_banner, 1)
	_season_banner.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	if _compact:
		_compact_scroll.visible = true
		if _stage_row.get_parent() != _compact_scroll_vb:
			_stage_row.reparent(_compact_scroll_vb, false)
			_compact_scroll_vb.move_child(_stage_row, 0)
		if _preview_panel.get_parent() != _compact_preview_host:
			_preview_panel.reparent(_compact_preview_host, false)
		if _compact_preview_host.get_parent() != _compact_scroll_vb:
			_compact_preview_host.reparent(_compact_scroll_vb, false)
			_compact_scroll_vb.move_child(_compact_preview_host, 1)
		_compact_connector.visible = true
		_compact_preview_host.visible = _can_pair
		# Put key RarityChanceBar right at the top of PreviewPanel so it's visible at scroll=0
		_preview_vb.move_child(_rarity_bar, 1)
	else:
		_compact_scroll.visible = false
		if _stage_row.get_parent() != _main_vbox:
			_stage_row.reparent(_main_vbox, false)
			_main_vbox.move_child(_stage_row, 2)
		if _preview_panel.get_parent() != _stage_row:
			_preview_panel.reparent(_stage_row, false)
			_stage_row.move_child(_preview_panel, 2)
		if _compact_preview_host.get_parent() != _main_vbox:
			_compact_preview_host.reparent(_main_vbox, false)
			_main_vbox.move_child(_compact_preview_host, 3)
		_compact_connector.visible = false
		_compact_preview_host.visible = false
		# Restore desktop order: TopRow, Sep1, PairsHeaderRow, PairsFlow, RarityTitle, RarityChanceBar
		_preview_vb.move_child(_pairs_hdr, 2)
		_preview_vb.move_child(_pairs_flow, 3)
		_preview_vb.move_child(_rarity_title, 4)
		_preview_vb.move_child(_rarity_bar, 5)

	_configure_slot_layout(
		_slot_a, _margin_a, _cbox_a, _topbar_a, _showcase_a, _info_a,
		_name_a, _meta_a, _els_a, _stars_a
	)
	_configure_slot_layout(
		_slot_b, _margin_b, _cbox_b, _topbar_b, _showcase_b, _info_b,
		_name_b, _meta_b, _els_b, _stars_b
	)

	_rarity_bar.set_compact(_compact)
	_mutagen_toggle.set_compact(_compact)
	_breed_btn.custom_minimum_size = Vector2(200.0 if _compact else 240.0, 58.0 if _compact else 70.0)
	if is_instance_valid(_picker):
		_picker.set_compact(_compact)
	if is_instance_valid(_reveal):
		_reveal.set_compact(_compact)
	if not _parent_a.is_empty():
		_populate_element_chips(_els_a, _parent_a)
	if not _parent_b.is_empty():
		_populate_element_chips(_els_b, _parent_b)
	if _can_pair:
		_update_preview()
	_update_breed_button()
	_sync_compact_height()
	call_deferred("_sync_compact_height")
