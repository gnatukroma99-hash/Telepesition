class_name LegendCard
extends Button
## Collectible grid card for a Supreme Legend in «Храм Высших лег».
## Owned: full colour art or baked portrait with holo highlight, crown & «Есть в Супердоме: N».
## Not owned: darkened silhouette with a centered lock and «Где найти» hint.

signal card_pressed(sup_key: String)

const ICON_CHIP_SCENE: PackedScene = preload("res://ui/icon_chip.tscn")
const PORTRAIT_PX: int = 256
const MIN_H_NORMAL: float = 390.0
const MIN_H_COMPACT: float = 334.0
const SHOWCASE_H_NORMAL: float = 212.0
const SHOWCASE_H_COMPACT: float = 154.0
const ART_H_NORMAL: float = 278.0
const ART_H_COMPACT: float = 228.0
const TOUCH_DRAG_SLOP_PX: float = 18.0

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
var _owned_count: int = 0
var _holo_mat: ShaderMaterial = null
var _portrait_foil: ShaderMaterial = null
var _demo: Dictionary = {}
var _art_texture: Texture2D = null
var _status_chip: IconChip = null
var _touch_active: bool = false
var _touch_index: int = -1
var _touch_pos: Vector2 = Vector2.ZERO
var _touch_canceled: bool = false
var _last_activate_frame: int = -100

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
@onready var _where_icon: TextureRect = $Margin/VBox/WhereRow/WhereIcon
@onready var _where_lbl: Label = $Margin/VBox/WhereRow/WhereLabel
@onready var _status_box: HBoxContainer = $Margin/VBox/FooterRow/StatusBox
@onready var _inspect_icon: TextureRect = $Margin/VBox/FooterRow/InspectIcon


static func owned_count_of(sup_key: String) -> int:
	if sup_key.is_empty():
		return 0
	var n: int = 0
	for p_v in GameData.roster:
		var p: Dictionary = p_v
		if GameData.supreme_key(p) == sup_key:
			n += 1
	return n


static func boss_chapter_of(sup_key: String) -> int:
	for i in range(CampaignRules.CHAPTER_LIST.size()):
		if str(CampaignRules.CHAPTER_LIST[i]["sup"]) == sup_key:
			return i + 1
	return 0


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
	_where_icon.texture = UiIcons.get_icon("swords")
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
	_owned_count = int(data.get("owned_count", owned_count_of(_sup_key)))
	_owned = _owned_count > 0

	if _demo.is_empty() or str(_demo.get("_key", "")) != _sup_key:
		_demo = GameData.make_supreme_demo(_sup_key)
		_demo["_key"] = _sup_key
		_art_texture = ArtCard.load_art(str(_demo.get("art", "")))
		_populate_elements()

	_art_card.bind(_demo, _art_texture, not _owned, _holo_mat)
	Portraits.bind_portrait(_portrait_rect, _demo, PORTRAIT_PX)

	var leg_name: String = str(_demo.get("name", _sup_key))
	_name_lbl.text = leg_name
	var ch: int = boss_chapter_of(_sup_key)
	_where_lbl.text = (
		"Босс главы %d Похода · %s" % [ch, CampaignRules.chapter_name(ch)]
		if ch > 0 else "Звёздный и обычный призыв"
	)

	_apply_ownership_style()
	_update_status_chip()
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
	_owned_lbl.text = (
		"Есть: %d" % _owned_count if _compact else "Есть в Супердоме: %d" % _owned_count
	)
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


func _update_status_chip() -> void:
	if _status_chip == null:
		_status_chip = ICON_CHIP_SCENE.instantiate() as IconChip
		_status_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_status_chip.set_icon_size(18)
		_status_box.add_child(_status_chip)

	if _owned:
		var txt: String = "Есть в Супердоме: %d" % _owned_count
		_status_chip.setup(UiIcons.get_icon("check"), txt, "", &"RarityPlateR5")
	else:
		var pct: String = SummonRatesDialog.format_pct(float(SummonRules.RATES["star"][4]))
		var txt: String = "Звёздный призыв — %s" % pct
		_status_chip.setup(UiIcons.get_icon("star_scroll"), txt, "", &"ChipPanel")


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
	_owned_lbl.text = (
		"Есть: %d" % _owned_count if _compact else "Есть в Супердоме: %d" % _owned_count
	)
	custom_minimum_size = Vector2(220.0, MIN_H_COMPACT if _compact else MIN_H_NORMAL)
	if not _demo.is_empty():
		_populate_elements()


func _notification(what: int) -> void:
	if what == NOTIFICATION_SCROLL_BEGIN:
		_touch_canceled = true


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var st: InputEventScreenTouch = event
		if st.device != InputEvent.DEVICE_ID_EMULATION:
			if st.pressed:
				_touch_active = true
				_touch_index = st.index
				_touch_pos = st.position
				_touch_canceled = false
			elif _touch_active and st.index == _touch_index:
				_touch_active = false
				var in_card: bool = Rect2(Vector2.ZERO, size).has_point(st.position)
				if (
					not _touch_canceled and in_card
					and st.position.distance_to(_touch_pos) <= TOUCH_DRAG_SLOP_PX
				):
					_activate()
					accept_event()
	elif event is InputEventScreenDrag:
		var sd: InputEventScreenDrag = event
		if _touch_active and sd.index == _touch_index:
			if sd.position.distance_to(_touch_pos) > TOUCH_DRAG_SLOP_PX:
				_touch_canceled = true


func _on_pressed() -> void:
	_activate()


func _activate() -> void:
	var frame: int = Engine.get_process_frames()
	if _sup_key == "" or frame - _last_activate_frame <= 2:
		return
	_last_activate_frame = frame
	card_pressed.emit(_sup_key)
