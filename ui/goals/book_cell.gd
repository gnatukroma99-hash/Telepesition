class_name BookCell
extends Button
## One species cell in the 60-species Пузипедия grid (either one of 55 element combinations or
## one of the 5 Supreme Legends with a gold frame and crown). Shows portrait/art when discovered,
## dark silhouette with «?» when undiscovered. Safe inside ScrollContainer (MOUSE_FILTER_PASS).

const SILHOUETTE: Shader = preload("res://shaders/goals_silhouette.gdshader")
const PORTRAIT_PX: int = 96

static var _sil_mat: ShaderMaterial = null

var entry_id: String = ""
var combo_key: String = ""
var supreme_key: String = ""
var is_supreme_species: bool = false
var discovered: bool = false
var best_tier: int = -1
var supreme: bool = false
var portrait: TextureRect
var tier_label: Label

var _kit_frame: NinePatchRect
var _kit_piece: String = "frame_common"
var _crown: TextureRect
var _question: Label
var _el1: TextureRect
var _el2: TextureRect
var _sample: Dictionary = {}
var _signature: String = ""
var _bound_signature: String = ""


func _ready() -> void:
	custom_minimum_size = Vector2(72.0, 72.0)
	theme_type_variation = &"ToggleCardButton"
	mouse_filter = Control.MOUSE_FILTER_PASS
	clip_contents = true

	portrait = GoalsUi.icon(self, null, 0.0)
	portrait.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	portrait.offset_left = 5.0
	portrait.offset_right = -5.0
	portrait.offset_top = 5.0
	portrait.offset_bottom = -5.0

	_kit_frame = UiKit.nine("frame_common", 0.14)
	_kit_frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_kit_frame)

	var el_row := HBoxContainer.new()
	el_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	el_row.add_theme_constant_override("separation", 1)
	el_row.set_anchors_preset(Control.PRESET_TOP_LEFT)
	el_row.offset_left = 4.0
	el_row.offset_top = 4.0
	add_child(el_row)

	_el1 = GoalsUi.icon(el_row, null, 15.0)
	_el2 = GoalsUi.icon(el_row, null, 15.0)

	_question = GoalsUi.label(self, "?", &"OutlinedLabel")
	_question.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_question.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_question.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	tier_label = GoalsUi.label(self, "", &"GoldLabel")
	tier_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	tier_label.offset_left = -34.0
	tier_label.offset_top = -24.0
	tier_label.offset_right = -4.0
	tier_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	_crown = GoalsUi.icon(self, UiIcons.get_icon("crown"), 0.0)
	_crown.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_crown.offset_left = -24.0
	_crown.offset_top = 3.0
	_crown.offset_bottom = 25.0
	_crown.offset_right = -3.0
	_crown.visible = false


func set_cell_size(px: float) -> void:
	var s: float = maxf(56.0, px)
	custom_minimum_size = Vector2(s, s)


## Bind a species entry ("c:lo_hi" or "s:lo_hi_4").
func bind_species(p_entry_id: String, is_found: bool, tier: int = -1) -> void:
	entry_id = p_entry_id
	is_supreme_species = SpeciesInfo.is_supreme(p_entry_id)
	combo_key = SpeciesInfo.combo_key_of(p_entry_id)
	supreme_key = SpeciesInfo.supreme_key_of(p_entry_id)
	supreme = is_supreme_species
	discovered = is_found
	best_tier = (4 if is_found else -1) if is_supreme_species else (tier if is_found else -1)

	var e: Array[int] = SpeciesInfo.elements_of(p_entry_id)
	_el1.texture = UiIcons.element(e[0])
	_el2.visible = e[1] != e[0]
	if _el2.visible:
		_el2.texture = UiIcons.element(e[1])

	_apply_frame_variation()
	_crown.visible = is_supreme_species
	_crown.modulate.a = 1.0 if discovered else 0.55
	_question.visible = not discovered
	tier_label.text = (
		BookSamples.ROMAN[best_tier]
		if (discovered and not is_supreme_species and best_tier > 0)
		else ""
	)

	if is_supreme_species and discovered:
		var art: Texture2D = SpeciesInfo.supreme_art(supreme_key)
		if art != null:
			_sample = BookSamples.supreme_creature(supreme_key)
			_signature = "art:" + supreme_key
			_bound_signature = _signature
			portrait.material = null
			portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			portrait.texture = art
			_update_tooltip()
			return

	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_sample = (
		BookSamples.supreme_creature(supreme_key) if is_supreme_species
		else BookSamples.creature(combo_key, maxi(0, best_tier), false)
	)
	_signature = Portraits.key_for(_sample, PORTRAIT_PX)
	portrait.material = null if discovered else _silhouette_material()
	_update_tooltip()


## Legacy helper kept for compatibility: binds a combination key.
func bind(key: String, tier: int, has_supreme: bool) -> void:
	if has_supreme and CollectionBook.has_supreme(key):
		bind_species(CollectionBook.supreme_entry(key + "_4"), true, 4)
		return
	bind_species(CollectionBook.combo_entry(key), tier >= 0, tier)


func needs_portrait() -> bool:
	return _bound_signature != _signature


func bake_visible() -> void:
	if not is_visible_in_tree() or not needs_portrait():
		return
	_bound_signature = _signature
	Portraits.bind_portrait(portrait, _sample, PORTRAIT_PX)


func kit_frame_piece() -> String:
	return _kit_piece


func _apply_frame_variation() -> void:
	if is_supreme_species:
		theme_type_variation = &"CardButtonR4"
		_kit_piece = "frame_supreme"
	elif not discovered or best_tier <= 1:
		theme_type_variation = &"ToggleCardButton"
		_kit_piece = "frame_common"
	elif best_tier == 2:
		theme_type_variation = &"CardButtonR2"
		_kit_piece = "frame_rare"
	elif best_tier == 3:
		theme_type_variation = &"CardButtonR3"
		_kit_piece = "frame_epic"
	else:
		theme_type_variation = &"CardButtonR4"
		_kit_piece = "frame_legendary"
	if is_instance_valid(_kit_frame):
		var sc: float = 0.16 if is_supreme_species else 0.14
		var fresh: NinePatchRect = UiKit.nine(_kit_piece, sc)
		_kit_frame.texture = fresh.texture
		_kit_frame.patch_margin_left = fresh.patch_margin_left
		_kit_frame.patch_margin_top = fresh.patch_margin_top
		_kit_frame.patch_margin_right = fresh.patch_margin_right
		_kit_frame.patch_margin_bottom = fresh.patch_margin_bottom
		fresh.free()
		_kit_frame.modulate = (
			Color.WHITE if discovered else Color(0.65, 0.62, 0.74, 0.72)
		)


func _update_tooltip() -> void:
	var nm: String = SpeciesInfo.species_name(entry_id, maxi(0, best_tier))
	if not discovered:
		tooltip_text = "%s\nЕщё не найден" % nm
	elif is_supreme_species:
		tooltip_text = "%s\nВысшая лега" % nm
	elif best_tier == 0:
		tooltip_text = "%s\nОснователь" % nm
	else:
		tooltip_text = "%s\nСтупень %s" % [nm, BookSamples.ROMAN[best_tier]]


static func _silhouette_material() -> ShaderMaterial:
	if _sil_mat == null:
		_sil_mat = ShaderMaterial.new()
		_sil_mat.shader = SILHOUETTE
	return _sil_mat
