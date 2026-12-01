class_name LegendCard
extends PanelContainer
## Supreme Legend showcase card: CardPanelR5, toggleable 3D/2D model or holo anime art,
## crown + NameLabelR5 + RarityStars, element chips, recipe, passive IconChips with tooltips,
## ult line in its signature colour, and «Тест-бой за …» button.

signal practice_pressed(sup_key: String)

const ICON_CHIP_SCENE: PackedScene = preload("res://ui/icon_chip.tscn")

var _sup_key: String = ""
var _art_mode: bool = false
var _compact: bool = false
var _ult_base_col: Color = Color("#f472b6")
var _has_ult: bool = false
var _creature_view: CreatureView
var _art_rect: TextureRect

@onready var _showcase: PanelContainer = $Row/Showcase
@onready var _holder: Control = $Row/Showcase/Holder
@onready var _crown_icon: TextureRect = $Row/InfoVBox/TitleRow/CrownIcon
@onready var _name_lbl: Label = $Row/InfoVBox/TitleRow/NameLabel
@onready var _stars: RarityStars = $Row/InfoVBox/TitleRow/Stars
@onready var _els_box: HBoxContainer = $Row/InfoVBox/TitleRow/Elements
@onready var _recipe_icon: TextureRect = $Row/InfoVBox/RecipeRow/RecipeIcon
@onready var _recipe_lbl: Label = $Row/InfoVBox/RecipeRow/RecipeLabel
@onready var _passives_flow: HFlowContainer = $Row/InfoVBox/PassivesFlow
@onready var _ult_row: HBoxContainer = $Row/InfoVBox/UltRow
@onready var _ult_icon: TextureRect = $Row/InfoVBox/UltRow/UltIcon
@onready var _ult_lbl: Label = $Row/InfoVBox/UltRow/UltLabel
@onready var _test_btn: Button = $Row/InfoVBox/TestBtn


func _ready() -> void:
	_crown_icon.texture = UiIcons.get_icon("crown")
	_recipe_icon.texture = UiIcons.get_icon("breed")
	_ult_icon.texture = UiIcons.get_icon("ult")
	_test_btn.icon = UltButton.sized_icon(UiIcons.get_icon("swords"), 22)
	_stars.set_rarity(5)
	_test_btn.pressed.connect(func() -> void:
		if _sup_key != "":
			practice_pressed.emit(_sup_key)
	)
	if not GameData.night_mode_changed.is_connected(_on_night_mode_changed):
		GameData.night_mode_changed.connect(_on_night_mode_changed)
	_apply_compact()


func _exit_tree() -> void:
	if GameData.night_mode_changed.is_connected(_on_night_mode_changed):
		GameData.night_mode_changed.disconnect(_on_night_mode_changed)


func bind(data: Dictionary) -> void:
	_sup_key = str(data.get("key", ""))
	var holo: ShaderMaterial = data.get("holo", null) as ShaderMaterial
	_art_mode = bool(data.get("art_mode", false))
	var demo: Dictionary = GameData.make_supreme_demo(_sup_key)

	_ensure_showcase_nodes(demo, holo)
	_apply_art_mode()

	var leg_name: String = str(demo.get("name", _sup_key))
	_name_lbl.text = leg_name
	_stars.set_rarity(5)
	_recipe_lbl.text = "Рецепт: " + str(demo.get("recipe", ""))
	_populate_elements(demo)
	_populate_passives(demo)

	var ult_cfg: Dictionary = GameData.ULTS.get(_sup_key, {})
	_has_ult = not ult_cfg.is_empty()
	_ult_row.visible = _has_ult
	if _has_ult:
		_ult_base_col = Color(str(ult_cfg.get("col", "#f472b6")))
		_ult_lbl.text = "Ульта: %s — %s" % [str(ult_cfg["n"]), str(ult_cfg["d"])]
		_apply_ult_color()

	_test_btn.text = "Тест-бой за %s" % leg_name
	_test_btn.tooltip_text = "Пробный бой за %s (без наград и опыта)" % leg_name


func set_art_mode(art_mode: bool) -> void:
	if _art_mode == art_mode:
		return
	_art_mode = art_mode
	_apply_art_mode()


func set_compact(on: bool) -> void:
	if _compact == on:
		return
	_compact = on
	_apply_compact()


func _ensure_showcase_nodes(demo: Dictionary, holo: ShaderMaterial) -> void:
	if _creature_view == null:
		_creature_view = CreatureView.new()
		_creature_view.set_anchors_preset(Control.PRESET_FULL_RECT)
		_holder.add_child(_creature_view)
	_creature_view.show_creature(demo, 1.0)

	if _art_rect == null:
		_art_rect = TextureRect.new()
		_art_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		_art_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_art_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		_art_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_holder.add_child(_art_rect)
	var art_path: String = str(demo.get("art", ""))
	_art_rect.texture = (
		load(art_path) as Texture2D
		if (art_path != "" and ResourceLoader.exists(art_path))
		else null
	)
	_art_rect.material = holo


func _apply_art_mode() -> void:
	if is_instance_valid(_creature_view):
		_creature_view.visible = not _art_mode
	if is_instance_valid(_art_rect):
		_art_rect.visible = _art_mode


func _populate_elements(demo: Dictionary) -> void:
	for c in _els_box.get_children():
		_els_box.remove_child(c)
		c.queue_free()
	var e1: int = int(demo.get("e1", 0))
	var e2: int = int(demo.get("e2", e1))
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
		_els_box.add_child(chip)


func _populate_passives(demo: Dictionary) -> void:
	for c in _passives_flow.get_children():
		_passives_flow.remove_child(c)
		c.queue_free()
	var ps: Dictionary = demo.get("pass", {})
	var mega_id: String = str(ps.get("m", ""))
	if mega_id != "":
		var m: Dictionary = GameData.get_pass_mega(mega_id)
		if not m.is_empty():
			var tip: String = "МЕГА: %s — %s (Уязвимость: %s)" % [
				str(m["n"]), str(m["d"]), str(m["wk"])
			]
			_add_passive_chip("crown", str(m["n"]), tip, &"RarityPlateR5")
	for uid_v in ps.get("u", []):
		var u: Dictionary = GameData.get_pass_uniq(str(uid_v))
		if not u.is_empty():
			_add_passive_chip("passive", str(u["n"]), "%s: %s" % [str(u["n"]), str(u["d"])])
	for sid_v in ps.get("st", []):
		var s: Dictionary = GameData.get_pass_stat(str(sid_v))
		if not s.is_empty():
			_add_passive_chip("xp", str(s["n"]), "%s: %s" % [str(s["n"]), str(s["d"])])
	for mid_v in demo.get("muts", []):
		var md: Dictionary = GameData.get_mut(str(mid_v))
		if not md.is_empty():
			_add_passive_chip("mutation", str(md["n"]), "%s: %s" % [str(md["n"]), str(md["d"])])


func _add_passive_chip(
	icon_id: String, txt: String, tip: String, variation: StringName = &"ChipPanel"
) -> void:
	var chip: IconChip = ICON_CHIP_SCENE.instantiate() as IconChip
	chip.set_icon_size(18)
	chip.setup(UiIcons.get_icon(icon_id), txt, tip, variation)
	_passives_flow.add_child(chip)


func _apply_ult_color() -> void:
	if not _has_ult or not is_instance_valid(_ult_lbl):
		return
	var col: Color = (
		_ult_base_col.lightened(0.30) if GameData.night_mode
		else _ult_base_col.darkened(0.32)
	)
	_ult_lbl.add_theme_color_override("font_color", col)


func _on_night_mode_changed(_is_night: bool) -> void:
	_apply_ult_color()


func _apply_compact() -> void:
	if not is_node_ready():
		return
	var sh_sz: float = 168.0 if _compact else 216.0
	_showcase.custom_minimum_size = Vector2(sh_sz, sh_sz)
	var btn_h: float = float(UiTokens.TOUCH_MIN_COMPACT if _compact else UiTokens.TOUCH_MIN)
	_test_btn.custom_minimum_size = Vector2(0.0, btn_h)
