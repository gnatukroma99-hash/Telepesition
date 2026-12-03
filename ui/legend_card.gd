class_name LegendCard
extends Button
## Collectible grid card for a Supreme Legend.
## Owned: full colour art or baked portrait with holo highlight, crown, R5 frame & name.
## Not owned: darkened silhouette with a centered lock, recipe, and recipe progress chip.

signal card_pressed(sup_key: String)

const ICON_CHIP_SCENE: PackedScene = preload("res://ui/icon_chip.tscn")
const ROMAN: Array[String] = ["0", "I", "II", "III", "IV"]
const PORTRAIT_PX: int = 256
const MIN_H_NORMAL: float = 390.0
const MIN_H_COMPACT: float = 334.0
const SHOWCASE_H_NORMAL: float = 212.0
const SHOWCASE_H_COMPACT: float = 154.0
const ART_H_NORMAL: float = 278.0
const ART_H_COMPACT: float = 228.0

const SILHOUETTE_CODE: String = (
	"shader_type canvas_item;\n"
	+ "uniform float darkness : hint_range(0.0, 1.0) = 0.86;\n"
	+ "uniform vec4 dark_tint : source_color = vec4(0.10, 0.06, 0.20, 1.0);\n"
	+ "uniform vec4 light_tint : source_color = vec4(0.32, 0.23, 0.50, 1.0);\n"
	+ "void fragment() {\n"
	+ "  vec4 tex = texture(TEXTURE, UV);\n"
	+ "  float luma = dot(tex.rgb, vec3(0.299, 0.587, 0.114));\n"
	+ "  vec3 sil = mix(dark_tint.rgb, light_tint.rgb, smoothstep(0.06, 0.88, luma) * 0.72);\n"
	+ "  vec3 col = mix(tex.rgb, sil, darkness);\n"
	+ "  COLOR = vec4(col, tex.a * COLOR.a);\n"
	+ "}\n"
)

static var _silhouette_mat: ShaderMaterial = null

var _sup_key: String = ""
var _art_mode: bool = false
var _compact: bool = false
var _owned: bool = false
var _holo_mat: ShaderMaterial = null
var _portrait_foil: ShaderMaterial = null
var _demo: Dictionary = {}
var _art_texture: Texture2D = null
var _progress_chip: IconChip = null

@onready var _margin: MarginContainer = $Margin
@onready var _showcase: PanelContainer = $Margin/VBox/Showcase
@onready var _art_card: ArtCard = $Margin/VBox/Showcase/Holder/ArtCard
@onready var _portrait_rect: TextureRect = $Margin/VBox/Showcase/Holder/PortraitRect
@onready var _lock_center: CenterContainer = $Margin/VBox/Showcase/Holder/LockCenter
@onready var _lock_icon: TextureRect = $Margin/VBox/Showcase/Holder/LockCenter/LockPlate/LockIcon
@onready var _owned_badge: Control = $Margin/VBox/Showcase/Holder/OwnedBadgePad
@onready var _owned_crown: TextureRect = (
	$Margin/VBox/Showcase/Holder/OwnedBadgePad/OwnedBadgeRow/OwnedPlate/OwnedHBox/OwnedCrown
)
@onready var _owned_lbl: Label = (
	$Margin/VBox/Showcase/Holder/OwnedBadgePad/OwnedBadgeRow/OwnedPlate/OwnedHBox/OwnedLabel
)
@onready var _status_icon: TextureRect = $Margin/VBox/TitleRow/StatusIcon
@onready var _name_lbl: Label = $Margin/VBox/TitleRow/NameLabel
@onready var _title_row: HBoxContainer = $Margin/VBox/TitleRow
@onready var _meta_row: HBoxContainer = $Margin/VBox/MetaRow
@onready var _stars: RarityStars = $Margin/VBox/MetaRow/Stars
@onready var _els_box: HBoxContainer = $Margin/VBox/MetaRow/Elements
@onready var _recipe_icon: TextureRect = $Margin/VBox/RecipeRow/RecipeIcon
@onready var _recipe_lbl: Label = $Margin/VBox/RecipeRow/RecipeLabel
@onready var _progress_box: HBoxContainer = $Margin/VBox/FooterRow/ProgressBox
@onready var _inspect_icon: TextureRect = $Margin/VBox/FooterRow/InspectIcon


static func _get_silhouette_mat() -> ShaderMaterial:
	if _silhouette_mat == null:
		var sh := Shader.new()
		sh.code = SILHOUETTE_CODE
		_silhouette_mat = ShaderMaterial.new()
		_silhouette_mat.shader = sh
	return _silhouette_mat


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	text = ""
	_lock_icon.texture = UiIcons.get_icon("lock")
	_owned_crown.texture = UiIcons.get_icon("crown")
	_recipe_icon.texture = UiIcons.get_icon("recipe")
	_inspect_icon.texture = UiIcons.get_icon("eye")
	_inspect_icon.modulate = Color(1.0, 1.0, 1.0, 0.72)
	_stars.set_star_size(16)
	_stars.set_rarity(5)
	if not pressed.is_connected(_on_pressed):
		pressed.connect(_on_pressed)
	_apply_compact()


func bind(data: Dictionary) -> void:
	_sup_key = str(data.get("key", ""))
	var template: ShaderMaterial = data.get("holo", null) as ShaderMaterial
	if _holo_mat != template:
		_holo_mat = template
		_portrait_foil = null
	_art_mode = bool(data.get("art_mode", false))
	var prog: Dictionary = data.get("progress", {})
	if prog.is_empty() and _sup_key != "":
		prog = GameData.legend_progress(_sup_key)
	_owned = bool(prog.get("owned", false))

	if _demo.is_empty() or str(_demo.get("_key", "")) != _sup_key:
		_demo = GameData.make_supreme_demo(_sup_key)
		_demo["_key"] = _sup_key
		_art_texture = ArtCard.load_art(str(_demo.get("art", "")))
		_populate_elements()

	_art_card.bind(_demo, _art_texture, not _owned, _holo_mat)
	Portraits.bind_portrait(_portrait_rect, _demo, PORTRAIT_PX)

	var leg_name: String = str(_demo.get("name", _sup_key))
	_name_lbl.text = leg_name
	_recipe_lbl.text = str(_demo.get("recipe", ""))

	_apply_ownership_style()
	_update_progress_chip(prog)
	_apply_art_mode()
	tooltip_text = "%s — нажми для подробностей" % leg_name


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


func get_sup_key() -> String:
	return _sup_key


func _apply_ownership_style() -> void:
	_name_lbl.theme_type_variation = &"NameLabelR5" if _owned else &"SubtitleLabel"
	_status_icon.texture = UiIcons.get_icon("crown" if _owned else "lock")
	_lock_center.visible = not _owned
	_owned_badge.visible = _owned
	_stars.modulate = Color.WHITE if _owned else Color(1.0, 1.0, 1.0, 0.45)

	if _owned and _portrait_foil == null:
		_portrait_foil = _art_card.make_portrait_foil()
	_portrait_rect.material = _portrait_foil if _owned else _get_silhouette_mat()


func _apply_art_mode() -> void:
	var has_art: bool = _art_mode and _art_texture != null
	theme_type_variation = &"CardButtonR5" if _owned and not has_art else &"CardButtonR1"
	_art_card.visible = has_art
	_portrait_rect.visible = not has_art
	_title_row.visible = not has_art
	_meta_row.visible = not has_art
	_lock_center.visible = not has_art and not _owned
	_owned_badge.visible = not has_art and _owned
	_showcase.self_modulate.a = 0.0 if has_art else 1.0
	var visual_h: float = SHOWCASE_H_COMPACT if _compact else SHOWCASE_H_NORMAL
	if has_art:
		visual_h = ART_H_COMPACT if _compact else ART_H_NORMAL
	_showcase.custom_minimum_size.y = visual_h


func _populate_elements() -> void:
	for c in _els_box.get_children():
		_els_box.remove_child(c)
		c.queue_free()
	var e1: int = int(_demo.get("e1", 0))
	var e2: int = int(_demo.get("e2", e1))
	var els: Array[int] = [e1]
	if e2 != e1:
		els.append(e2)
	for el_i: int in els:
		var chip: IconChip = ICON_CHIP_SCENE.instantiate() as IconChip
		var eid: String = UiTokens.element_id(el_i)
		var ename: String = str(GameData.ELEMENTS[el_i]["n"])
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip.set_icon_size(16)
		chip.setup(
			UiIcons.element(el_i),
			"" if _compact else ename,
			"Стихия: " + ename,
			StringName("ElementChip_" + eid)
		)
		_els_box.add_child(chip)


func _update_progress_chip(prog: Dictionary) -> void:
	if _progress_chip == null:
		_progress_chip = ICON_CHIP_SCENE.instantiate() as IconChip
		_progress_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_progress_chip.set_icon_size(18)
		_progress_box.add_child(_progress_chip)

	var best_tier: int = int(prog.get("best_tier", -1))
	var has_lo: bool = bool(prog.get("has_lo", false))
	var has_hi: bool = bool(prog.get("has_hi", false))

	if _owned:
		_progress_chip.setup(UiIcons.get_icon("check"), "Получена", "", &"RarityPlateR5")
	elif best_tier >= 0:
		var t_idx: int = clampi(best_tier, 0, ROMAN.size() - 1)
		var label_txt: String = "Есть: %s ступень" % ROMAN[t_idx]
		var variation: StringName = &"TurnPlayerChip" if best_tier >= 3 else &"ChipPanel"
		_progress_chip.setup(UiIcons.get_icon("dna"), label_txt, "", variation)
	elif has_lo and has_hi:
		_progress_chip.setup(UiIcons.get_icon("recipe"), "Стихии готовы", "", &"ChipPanel")
	else:
		_progress_chip.setup(UiIcons.get_icon("lock"), "Нет нужных стихий", "", &"ChipPanel")


func _apply_compact() -> void:
	if not is_node_ready():
		return
	var pad: float = 10.0 if _compact else 14.0
	_margin.offset_left = pad
	_margin.offset_top = pad
	_margin.offset_right = -pad
	_margin.offset_bottom = -pad
	_art_card.set_compact(_compact)
	_apply_art_mode()
	var lock_px: float = 28.0 if _compact else 36.0
	_lock_icon.custom_minimum_size = Vector2(lock_px, lock_px)
	_owned_lbl.text = "Есть" if _compact else "В коллекции"
	custom_minimum_size = Vector2(220.0, MIN_H_COMPACT if _compact else MIN_H_NORMAL)
	if not _demo.is_empty():
		_populate_elements()


func _on_pressed() -> void:
	if _sup_key != "":
		card_pressed.emit(_sup_key)
