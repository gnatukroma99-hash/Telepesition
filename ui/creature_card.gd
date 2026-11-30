class_name CreatureCard
extends Button
## Collectible roster card for a single creature; pooled and reused in Супердом.

signal card_pressed(uid: int)

const MIN_SIZE_NORMAL: Vector2 = Vector2(200.0, 132.0)
const MIN_SIZE_COMPACT: Vector2 = Vector2(180.0, 136.0)
const STAR_PX: int = 16

var uid: int = -1

var _selected: bool = false
var _compact: bool = false
var _nodes_bound: bool = false

var _name_lbl: Label
var _stars: RarityStars
var _level_lbl: Label
var _el1_icon: TextureRect
var _el2_icon: TextureRect
var _mut_box: HBoxContainer
var _mut_icon: TextureRect
var _mut_count: Label
var _team_icon: TextureRect


func _ready() -> void:
	_ensure_nodes()
	if not pressed.is_connected(_on_pressed):
		pressed.connect(_on_pressed)


func bind(p: Dictionary) -> void:
	_ensure_nodes()
	uid = int(p.get("uid", -1))
	var rar: int = clampi(int(p.get("rar", 1)), 1, 5)
	var lvl: int = int(p.get("lvl", 1))
	var nm: String = str(p.get("name", ""))
	var rar_cfg: Dictionary = GameData.RARITIES.get(rar, GameData.RARITIES[1])

	theme_type_variation = StringName("CardButtonR%d" % rar)
	_name_lbl.theme_type_variation = StringName("NameLabelR%d" % rar)
	_name_lbl.text = nm
	_stars.set_rarity(rar)
	_level_lbl.text = "Ур.%d" % lvl

	var e1: int = int(p.get("e1", 0))
	var e2: int = int(p.get("e2", e1))
	_el1_icon.texture = UiIcons.element(e1)
	_el1_icon.visible = _el1_icon.texture != null
	var has_e2: bool = e2 != e1 and e2 >= 0
	_el2_icon.texture = UiIcons.element(e2) if has_e2 else null
	_el2_icon.visible = has_e2 and _el2_icon.texture != null

	var muts: Array = p.get("muts", [])
	var mut_n: int = muts.size()
	_mut_box.visible = mut_n > 0
	if mut_n > 0:
		_mut_count.text = "×%d" % mut_n

	set_in_team(GameData.is_in_team(uid))
	tooltip_text = "%s · %s · Ур. %d" % [nm, str(rar_cfg["n"]), lvl]


func set_selected(on: bool) -> void:
	_selected = on
	set_pressed_no_signal(on)


func set_in_team(in_team: bool) -> void:
	_ensure_nodes()
	_team_icon.visible = in_team


func set_compact(on: bool) -> void:
	_compact = on
	custom_minimum_size = MIN_SIZE_COMPACT if _compact else MIN_SIZE_NORMAL


func _ensure_nodes() -> void:
	if _nodes_bound:
		return
	_nodes_bound = true
	toggle_mode = true
	text = ""
	_name_lbl = get_node("Margin/VBox/TopRow/NameLabel") as Label
	_stars = get_node("Margin/VBox/MidRow/RarityStars") as RarityStars
	_level_lbl = get_node("Margin/VBox/MidRow/LevelChip/LevelLabel") as Label
	_el1_icon = get_node("Margin/VBox/BottomRow/ElementsBox/El1Icon") as TextureRect
	_el2_icon = get_node("Margin/VBox/BottomRow/ElementsBox/El2Icon") as TextureRect
	_mut_box = get_node("Margin/VBox/BottomRow/MutBox") as HBoxContainer
	_mut_icon = get_node("Margin/VBox/BottomRow/MutBox/MutIcon") as TextureRect
	_mut_count = get_node("Margin/VBox/BottomRow/MutBox/MutCount") as Label
	_team_icon = get_node("Margin/VBox/BottomRow/TeamIcon") as TextureRect
	_stars.set_star_size(STAR_PX)
	_mut_icon.texture = UiIcons.get_icon("mutation")
	_team_icon.texture = UiIcons.get_icon("team")
	custom_minimum_size = MIN_SIZE_COMPACT if _compact else MIN_SIZE_NORMAL


func _on_pressed() -> void:
	set_pressed_no_signal(_selected)
	if uid >= 0:
		card_pressed.emit(uid)
