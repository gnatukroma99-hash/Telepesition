extends ScreenBase
## Лаборатория screen: two parent showcases facing each other, mutagen CheckButton,
## InnerPanel breeding preview (element pair IconChips, tiers, RarityPlate chips, recipe hint,
## pity counter), PrimaryButton «Скрестить» with custard icon + missing-custard state.
## Partial updates only via GameData signals (custard_changed touches only the breed button).

signal creature_bred(uid: int)

const ICON_CHIP_SCENE: PackedScene = preload("res://ui/icon_chip.tscn")
const ROMAN: Array[String] = ["0", "I", "II", "III", "IV"]

var use_mutagen: bool = true

var _parent_a: Dictionary = {}
var _parent_b: Dictionary = {}
var _can_pair: bool = false
var _view_a: CreatureView
var _view_b: CreatureView
var _shown_uid_a: int = -1
var _shown_uid_b: int = -1
var _rarity_plates: Array[PanelContainer] = []
var _rarity_labels: Array[Label] = []

@onready var _main_vbox: VBoxContainer = $Card/MainVBox
@onready var _header_icon: TextureRect = $Card/MainVBox/HeaderRow/HeaderIcon
@onready var _sub_lbl: Label = $Card/MainVBox/HeaderRow/SubLabel
@onready var _breed_icon: TextureRect = $Card/MainVBox/ParentsRow/BreedIcon
@onready var _slot_a: PanelContainer = $Card/MainVBox/ParentsRow/SlotA
@onready var _showcase_a: PanelContainer = $Card/MainVBox/ParentsRow/SlotA/VBox/Showcase
@onready var _holder_a: Control = $Card/MainVBox/ParentsRow/SlotA/VBox/Showcase/Holder
@onready var _name_a: Label = $Card/MainVBox/ParentsRow/SlotA/VBox/InfoRow/NameLabel
@onready var _tier_a: Label = $Card/MainVBox/ParentsRow/SlotA/VBox/InfoRow/TierLabel
@onready var _stars_a: RarityStars = $Card/MainVBox/ParentsRow/SlotA/VBox/InfoRow/Stars
@onready var _els_a: HBoxContainer = $Card/MainVBox/ParentsRow/SlotA/VBox/InfoRow/Elements
@onready var _swap_a: Button = $Card/MainVBox/ParentsRow/SlotA/VBox/SwapBtn
@onready var _slot_b: PanelContainer = $Card/MainVBox/ParentsRow/SlotB
@onready var _showcase_b: PanelContainer = $Card/MainVBox/ParentsRow/SlotB/VBox/Showcase
@onready var _holder_b: Control = $Card/MainVBox/ParentsRow/SlotB/VBox/Showcase/Holder
@onready var _name_b: Label = $Card/MainVBox/ParentsRow/SlotB/VBox/InfoRow/NameLabel
@onready var _tier_b: Label = $Card/MainVBox/ParentsRow/SlotB/VBox/InfoRow/TierLabel
@onready var _stars_b: RarityStars = $Card/MainVBox/ParentsRow/SlotB/VBox/InfoRow/Stars
@onready var _els_b: HBoxContainer = $Card/MainVBox/ParentsRow/SlotB/VBox/InfoRow/Elements
@onready var _swap_b: Button = $Card/MainVBox/ParentsRow/SlotB/VBox/SwapBtn
@onready var _mutagen_chk: CheckButton = $Card/MainVBox/MutagenPanel/MutagenCheck
@onready var _preview_panel: PanelContainer = $Card/MainVBox/PreviewPanel
@onready var _tier_lbl: Label = $Card/MainVBox/PreviewPanel/PreviewVBox/TopRow/TierLabel
@onready var _pairs_flow: HFlowContainer = $Card/MainVBox/PreviewPanel/PreviewVBox/PairsFlow
@onready var _rarities_flow: HFlowContainer = $Card/MainVBox/PreviewPanel/PreviewVBox/RaritiesFlow
@onready var _recipe_row: HBoxContainer = (
	$Card/MainVBox/PreviewPanel/PreviewVBox/BottomMetaRow/RecipeRow
)
@onready var _recipe_icon: TextureRect = (
	$Card/MainVBox/PreviewPanel/PreviewVBox/BottomMetaRow/RecipeRow/RecipeIcon
)
@onready var _recipe_lbl: Label = (
	$Card/MainVBox/PreviewPanel/PreviewVBox/BottomMetaRow/RecipeRow/RecipeLabel
)
@onready var _pity_icon: TextureRect = (
	$Card/MainVBox/PreviewPanel/PreviewVBox/BottomMetaRow/PityRow/PityIcon
)
@onready var _pity_lbl: Label = (
	$Card/MainVBox/PreviewPanel/PreviewVBox/BottomMetaRow/PityRow/PityLabel
)
@onready var _empty_warn: Label = $Card/MainVBox/EmptyWarn
@onready var _breed_btn: Button = $Card/MainVBox/BreedBtn


func _ready() -> void:
	screen_id = "lab"
	_header_icon.texture = UiIcons.get_icon("tab_lab")
	_breed_icon.texture = UiIcons.get_icon("breed")
	_pity_icon.texture = UiIcons.rarity(4)
	_swap_a.icon = UltButton.sized_icon(UiIcons.get_icon("arrow_right"), 22)
	_swap_b.icon = UltButton.sized_icon(UiIcons.get_icon("arrow_right"), 22)
	_mutagen_chk.icon = UltButton.sized_icon(UiIcons.get_icon("mutagen"), 26)
	_mutagen_chk.button_pressed = use_mutagen
	_mutagen_chk.tooltip_text = (
		"78%% шанс мутации, повышенный шанс следующей ступени и высокой редкости (+%d пузи-крема)."
		% GameData.MUTAGEN_COST
	)
	_breed_btn.icon = UltButton.sized_icon(UiIcons.get_icon("custard"), 26)

	_view_a = _create_creature_view(_holder_a)
	_view_b = _create_creature_view(_holder_b)
	_build_rarity_plates()

	_swap_a.pressed.connect(_on_swap_pressed.bind(0))
	_swap_b.pressed.connect(_on_swap_pressed.bind(1))
	_mutagen_chk.toggled.connect(_on_mutagen_toggled)
	_breed_btn.pressed.connect(_on_breed_pressed)

	if not GameData.custard_changed.is_connected(_on_custard_changed):
		GameData.custard_changed.connect(_on_custard_changed)
	if not GameData.roster_changed.is_connected(_on_roster_changed):
		GameData.roster_changed.connect(_on_roster_changed)
	if not GameData.progress_reset.is_connected(_on_progress_reset):
		GameData.progress_reset.connect(_on_progress_reset)

	_apply_compact()


func _exit_tree() -> void:
	if GameData.custard_changed.is_connected(_on_custard_changed):
		GameData.custard_changed.disconnect(_on_custard_changed)
	if GameData.roster_changed.is_connected(_on_roster_changed):
		GameData.roster_changed.disconnect(_on_roster_changed)
	if GameData.progress_reset.is_connected(_on_progress_reset):
		GameData.progress_reset.disconnect(_on_progress_reset)


func set_compact(on: bool) -> void:
	if _compact == on:
		return
	_compact = on
	_apply_compact()


func refresh() -> void:
	if GameData.roster.is_empty():
		_parent_a = {}
		_parent_b = {}
		_can_pair = false
		_preview_panel.visible = false
		_empty_warn.visible = true
		_swap_a.disabled = true
		_swap_b.disabled = true
		_update_breed_button()
		return

	_resolve_parents()
	_can_pair = GameData.roster.size() >= 2 and int(_parent_a["uid"]) != int(_parent_b["uid"])
	_update_slot(0, _parent_a)
	_update_slot(1, _parent_b)
	_preview_panel.visible = _can_pair
	_empty_warn.visible = not _can_pair
	if _can_pair:
		_update_preview()
	_update_breed_button()


func _resolve_parents() -> void:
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
	holder.add_child(cv)
	return cv


func _build_rarity_plates() -> void:
	_rarity_plates.clear()
	_rarity_labels.clear()
	for r_i: int in range(1, 6):
		var plate := PanelContainer.new()
		plate.theme_type_variation = StringName("RarityPlateR%d" % r_i)
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 6)
		plate.add_child(hb)
		var ic := TextureRect.new()
		ic.texture = UiIcons.rarity(r_i)
		ic.custom_minimum_size = Vector2(20.0, 20.0)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(ic)
		var lbl := Label.new()
		lbl.theme_type_variation = &"ChipLabel"
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		hb.add_child(lbl)
		_rarities_flow.add_child(plate)
		_rarity_plates.append(plate)
		_rarity_labels.append(lbl)


func _update_slot(slot: int, par: Dictionary) -> void:
	var is_a: bool = slot == 0
	var card: PanelContainer = _slot_a if is_a else _slot_b
	var name_lbl: Label = _name_a if is_a else _name_b
	var tier_lbl: Label = _tier_a if is_a else _tier_b
	var stars: RarityStars = _stars_a if is_a else _stars_b
	var els_box: HBoxContainer = _els_a if is_a else _els_b
	var swap_btn: Button = _swap_a if is_a else _swap_b
	var view: CreatureView = _view_a if is_a else _view_b

	var rar: int = clampi(int(par.get("rar", 1)), 1, 5)
	var tier_i: int = clampi(int(par.get("tier", 1)), 1, 4)
	card.theme_type_variation = StringName("CardPanelR%d" % rar)
	name_lbl.theme_type_variation = StringName("NameLabelR%d" % rar)
	name_lbl.text = str(par.get("name", ""))
	tier_lbl.text = "Ступ. %s" % ROMAN[tier_i]
	stars.set_rarity(rar)
	_populate_element_chips(els_box, par)
	swap_btn.disabled = GameData.roster.size() < 2
	swap_btn.tooltip_text = "Выбрать другого родителя"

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
	for el_i: int in els:
		var chip: IconChip = ICON_CHIP_SCENE.instantiate() as IconChip
		var eid: String = UiTokens.element_id(el_i)
		var ename: String = str(GameData.ELEMENTS[el_i]["n"])
		chip.set_icon_size(18)
		chip.setup(
			UiIcons.element(el_i), ename, "Стихия: " + ename,
			StringName("ElementChip_" + eid)
		)
		box.add_child(chip)


func _update_preview() -> void:
	var prev: Dictionary = GameData.breed_preview(_parent_a, _parent_b, use_mutagen)

	var tiers: Dictionary = prev.get("tiers", {})
	var tier_parts: PackedStringArray = PackedStringArray()
	for t_i: int in [1, 2, 3, 4]:
		if tiers.has(t_i) and float(tiers[t_i]) > 0.0001:
			tier_parts.append("%s: %.0f%%" % [ROMAN[t_i], float(tiers[t_i]) * 100.0])
	_tier_lbl.text = "Ступень: " + ", ".join(tier_parts)

	for c in _pairs_flow.get_children():
		_pairs_flow.remove_child(c)
		c.queue_free()
	var pairs_hdr := Label.new()
	pairs_hdr.theme_type_variation = &"DimLabel"
	pairs_hdr.text = "Стихии:"
	pairs_hdr.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_pairs_flow.add_child(pairs_hdr)

	var pairs: Array = prev.get("pairs", [])
	for idx in range(pairs.size()):
		var pair_arr: Array = pairs[idx]
		var pair_box := HBoxContainer.new()
		pair_box.add_theme_constant_override("separation", 4)
		var e1: int = int(pair_arr[0])
		var e2: int = int(pair_arr[1])
		pair_box.add_child(_make_el_chip(e1))
		if e2 != e1:
			var plus := Label.new()
			plus.theme_type_variation = &"DimLabel"
			plus.text = "+"
			plus.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			pair_box.add_child(plus)
			pair_box.add_child(_make_el_chip(e2))
		_pairs_flow.add_child(pair_box)
		if idx + 1 < pairs.size():
			var sep := Label.new()
			sep.theme_type_variation = &"DimLabel"
			sep.text = "·"
			sep.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			_pairs_flow.add_child(sep)

	var wild_pct: float = float(prev.get("wild_chance", 0.0)) * 100.0
	var wild_lbl := Label.new()
	wild_lbl.theme_type_variation = &"DimLabel"
	wild_lbl.text = "(случайная примесь: %.0f%%)" % wild_pct
	wild_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_pairs_flow.add_child(wild_lbl)

	var rar_dict: Dictionary = prev.get("rarity", {})
	for r_i: int in range(1, 6):
		var r_name: String = str(GameData.RARITIES[r_i]["n"])
		var pct: float = float(rar_dict.get(r_i, 0.0)) * 100.0
		var plate: PanelContainer = _rarity_plates[r_i - 1]
		var lbl: Label = _rarity_labels[r_i - 1]
		lbl.text = "%s: %.1f%%" % [r_name, pct]
		plate.visible = r_i < 5 or pct > 0.001

	var hint: String = str(prev.get("recipe_hint", ""))
	_recipe_row.visible = hint != ""
	if hint != "":
		var sup_ch: float = float(prev.get("supreme_chance", 0.0))
		_recipe_icon.texture = UiIcons.get_icon("crown" if sup_ch > 0.0 else "info")
		_recipe_lbl.theme_type_variation = &"SuccessLabel" if sup_ch > 0.0 else &"WarningLabel"
		_recipe_lbl.text = hint

	var pity_left: int = int(prev.get("pity_left", GameData.PITY_EVERY))
	_pity_lbl.text = "До гарантированной Легендарной: %d" % pity_left


func _make_el_chip(el_i: int) -> IconChip:
	var chip: IconChip = ICON_CHIP_SCENE.instantiate() as IconChip
	var eid: String = UiTokens.element_id(el_i)
	var ename: String = str(GameData.ELEMENTS[el_i]["n"])
	chip.set_icon_size(18)
	chip.setup(
		UiIcons.element(el_i), ename, "Стихия: " + ename,
		StringName("ElementChip_" + eid)
	)
	return chip


func _update_breed_button() -> void:
	var cost: int = GameData.BREED_COST + (GameData.MUTAGEN_COST if use_mutagen else 0)
	var short: int = maxi(0, cost - GameData.custard)
	if not _can_pair:
		_breed_btn.disabled = true
		_breed_btn.text = "Скрестить (%d пузи-крема)" % cost
	elif short > 0:
		_breed_btn.disabled = true
		_breed_btn.text = "Скрестить (%d · не хватает %d пузи-крема)" % [cost, short]
	else:
		_breed_btn.disabled = false
		_breed_btn.text = "Скрестить (%d пузи-крема)" % cost


func _on_swap_pressed(slot: int) -> void:
	var par: Dictionary = _parent_a if slot == 0 else _parent_b
	var cnt: int = GameData.roster.size()
	if cnt < 2 or par.is_empty():
		return
	var par_uid: int = int(par["uid"])
	var cur_i: int = 0
	for r_i in range(cnt):
		if int(GameData.roster[r_i]["uid"]) == par_uid:
			cur_i = r_i
			break
	for step in range(1, cnt):
		var cand: Dictionary = GameData.roster[(cur_i + step) % cnt]
		if GameData.set_lab_slot(slot, int(cand["uid"])):
			_resolve_parents()
			_can_pair = (
				GameData.roster.size() >= 2 and int(_parent_a["uid"]) != int(_parent_b["uid"])
			)
			_update_slot(slot, _parent_a if slot == 0 else _parent_b)
			if _can_pair:
				_update_preview()
			_update_breed_button()
			break


func _on_mutagen_toggled(v: bool) -> void:
	use_mutagen = v
	if _can_pair:
		_update_preview()
	_update_breed_button()


func _on_breed_pressed() -> void:
	if not _can_pair:
		return
	var child: Dictionary = GameData.breed(_parent_a, _parent_b, use_mutagen)
	if child.is_empty():
		_update_breed_button()
		return
	if is_instance_valid(fx):
		fx.burst(get_viewport_rect().size * 0.5, UiTokens.GOLD, 48, 320.0)
		if bool(child.get("supreme", false)):
			fx.show_mega_seal("ВЫСШАЯ ЛЕГА: " + str(child["name"]) + "!", Color("#ec4899"), "crown")
		elif int(child["rar"]) == 4:
			fx.show_mega_seal("ЛЕГЕНДАРКА: " + str(child["name"]) + "!", Color("#f59e0b"), "crown")
		else:
			fx.pop_text(
				get_viewport_rect().size * 0.5,
				"Родился: " + str(child["name"]), Color("#a8ff60"), true
			)
	creature_bred.emit(int(child["uid"]))
	navigate_requested.emit("home")


func _on_custard_changed(_value: int) -> void:
	if is_inside_tree():
		_update_breed_button()


func _on_roster_changed() -> void:
	_shown_uid_a = -1
	_shown_uid_b = -1
	request_refresh()


func _on_progress_reset() -> void:
	_shown_uid_a = -1
	_shown_uid_b = -1
	request_refresh()


func _apply_compact() -> void:
	if not is_node_ready():
		return
	_main_vbox.add_theme_constant_override("separation", 8 if _compact else 10)
	_sub_lbl.visible = not _compact
	var sh_h: float = 110.0 if _compact else 122.0
	_showcase_a.custom_minimum_size = Vector2(0.0, sh_h)
	_showcase_b.custom_minimum_size = Vector2(0.0, sh_h)
	var btn_h: float = float(UiTokens.TOUCH_MIN_COMPACT if _compact else UiTokens.TOUCH_MIN)
	_swap_a.custom_minimum_size = Vector2(0.0, btn_h)
	_swap_b.custom_minimum_size = Vector2(0.0, btn_h)
	_mutagen_chk.custom_minimum_size = Vector2(0.0, btn_h)
	_breed_btn.custom_minimum_size = Vector2(0.0, float(UiTokens.TOUCH_MIN_COMPACT))
