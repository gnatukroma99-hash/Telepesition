class_name AscendSlot
extends VBoxContainer
## Round ornate gold-framed Material / Fodder slot for R08 Ascension overlay.
## Empty: cute drawn Tubby silhouette + gold "+". Filled: portrait + level pill + remove badge.

signal slot_pressed(kind: String, index: int)
signal remove_requested(kind: String, index: int)

const SIZE_NORMAL: float = 92.0
const SIZE_COMPACT: float = 74.0
const PORTRAIT_PX: int = 128

var slot_kind: String = "material"
var slot_index: int = 0
var bound_uid: int = -1
var slot_btn: Button

var _compact: bool = false
var _rar_color: Color = Color("#d8a84a")
var _ring: _SlotRing
var _portrait: TextureRect
var _lvl_pill: PanelContainer
var _lvl_lbl: Label
var _remove_btn: Button
var _caption: Label


func _ready() -> void:
	alignment = BoxContainer.ALIGNMENT_CENTER
	add_theme_constant_override("separation", 3)
	mouse_filter = Control.MOUSE_FILTER_PASS

	var holder := Control.new()
	holder.name = "SlotHolder"
	holder.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	holder.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(holder)

	slot_btn = Button.new()
	slot_btn.name = "SlotBtn"
	slot_btn.theme_type_variation = &"GhostButton"
	slot_btn.flat = true
	slot_btn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	slot_btn.mouse_filter = Control.MOUSE_FILTER_PASS
	slot_btn.pressed.connect(func() -> void: slot_pressed.emit(slot_kind, slot_index))
	holder.add_child(slot_btn)

	_ring = _SlotRing.new()
	_ring.name = "GoldRing"
	_ring.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot_btn.add_child(_ring)

	_portrait = TextureRect.new()
	_portrait.name = "Portrait"
	_portrait.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_portrait.offset_left = 10.0
	_portrait.offset_top = 10.0
	_portrait.offset_right = -10.0
	_portrait.offset_bottom = -10.0
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_portrait.visible = false
	slot_btn.add_child(_portrait)

	_lvl_pill = PanelContainer.new()
	_lvl_pill.name = "LvlPill"
	_lvl_pill.theme_type_variation = &"ChipPanel"
	_lvl_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lvl_pill.visible = false
	_lvl_pill.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_lvl_pill.offset_top = -22.0
	_lvl_pill.offset_left = 8.0
	_lvl_pill.offset_right = -8.0
	_lvl_pill.offset_bottom = 2.0
	slot_btn.add_child(_lvl_pill)

	_lvl_lbl = Label.new()
	_lvl_lbl.theme_type_variation = &"BadgeLabel"
	_lvl_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lvl_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_lvl_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lvl_pill.add_child(_lvl_lbl)

	_remove_btn = _RemoveBadge.new()
	_remove_btn.name = "RemoveBtn"
	_remove_btn.custom_minimum_size = Vector2(26.0, 26.0)
	_remove_btn.size = Vector2(26.0, 26.0)
	_remove_btn.focus_mode = Control.FOCUS_NONE
	_remove_btn.tooltip_text = "Убрать питомца из слота"
	_remove_btn.visible = false
	_remove_btn.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_remove_btn.offset_left = -24.0
	_remove_btn.offset_top = -2.0
	_remove_btn.offset_right = 2.0
	_remove_btn.offset_bottom = 24.0
	_remove_btn.pressed.connect(func() -> void: remove_requested.emit(slot_kind, slot_index))
	holder.add_child(_remove_btn)

	_caption = Label.new()
	_caption.name = "Caption"
	_caption.theme_type_variation = &"ChipLabel"
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_caption)
	_apply_size()


func setup(kind: String, index: int, pet: Dictionary) -> void:
	slot_kind = kind
	slot_index = index
	var kind_label: String = "Материал" if kind == "material" else "Корм"
	_caption.text = kind_label
	var filled: bool = not pet.is_empty()
	bound_uid = int(pet.get("uid", -1)) if filled else -1
	_portrait.visible = filled
	_lvl_pill.visible = filled
	_remove_btn.visible = filled
	if filled:
		var rar: int = AfkRules.rarity_of(pet)
		_rar_color = UiTokens.rarity_color(rar)
		Portraits.bind_portrait(_portrait, pet, PORTRAIT_PX)
		_lvl_lbl.text = "Ур. %d" % int(pet.get("lvl", 1))
		slot_btn.tooltip_text = "%s: %s (нажми, чтобы сменить)" % [
			kind_label, GameData.display_name(pet),
		]
	else:
		_rar_color = Color("#c79af5") if kind == "material" else Color("#7bc4ff")
		slot_btn.tooltip_text = "Выбрать %s" % kind_label.to_lower()
	_ring.set_state(filled, kind == "material", _rar_color)


func set_compact(on: bool) -> void:
	_compact = on
	if is_node_ready():
		_apply_size()


func _apply_size() -> void:
	var px: float = SIZE_COMPACT if _compact else SIZE_NORMAL
	var holder: Control = get_node("SlotHolder") as Control
	holder.custom_minimum_size = Vector2(px, px)
	var pad: float = 8.0 if _compact else 10.0
	_portrait.offset_left = pad
	_portrait.offset_top = pad
	_portrait.offset_right = -pad
	_portrait.offset_bottom = -pad


class _SlotRing extends Control:
	var _filled: bool = false
	var _is_material: bool = true
	var _accent: Color = Color("#c79af5")

	func set_state(filled: bool, is_mat: bool, accent: Color) -> void:
		_filled = filled
		_is_material = is_mat
		_accent = accent
		queue_redraw()

	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var r: float = minf(size.x, size.y) * 0.46
		if r <= 4.0:
			return
		var bg := Color("#23153b") if GameData.night_mode else Color("#3c2661")
		var gold := Color("#f4c96b")
		var gold_dark := Color("#8a571c")
		draw_circle(c, r + 3.0, Color(_accent.r, _accent.g, _accent.b, 0.28 if _filled else 0.16))
		draw_circle(c, r, bg)
		draw_arc(c, r, 0.0, TAU, 48, gold_dark, 5.5, true)
		draw_arc(c, r - 1.5, 0.0, TAU, 48, gold, 3.0, true)
		var inner_col: Color = _accent if _filled else Color("#9376cc", 0.55)
		draw_arc(c, r - 5.5, 0.0, TAU, 40, inner_col, 1.8, true)
		var gem_col: Color = Color("#c780ff") if _is_material else Color("#5ce1ff")
		for ang: float in [0.0, PI * 0.5, PI, PI * 1.5]:
			var gp: Vector2 = c + Vector2(cos(ang), sin(ang)) * (r - 1.0)
			var pts := PackedVector2Array([
				gp + Vector2(0, -4.5), gp + Vector2(4.0, 0),
				gp + Vector2(0, 4.5), gp + Vector2(-4.0, 0),
			])
			draw_colored_polygon(pts, gem_col)
		if not _filled:
			var sil := Color(0.65, 0.72, 1.0, 0.24)
			var head_r: float = r * 0.28
			var head_c: Vector2 = c + Vector2(0.0, -r * 0.14)
			draw_circle(head_c, head_r, sil)
			draw_circle(head_c + Vector2(-head_r * 0.95, 0.0), head_r * 0.34, sil)
			draw_circle(head_c + Vector2(head_r * 0.95, 0.0), head_r * 0.34, sil)
			draw_circle(c + Vector2(0.0, r * 0.28), r * 0.32, sil)
			draw_line(
				head_c + Vector2(0, -head_r), head_c + Vector2(0, -head_r * 1.65), sil, 2.5, true
			)
			var plus_r: float = r * 0.26
			draw_line(
				c + Vector2(-plus_r, 0), c + Vector2(plus_r, 0), Color("#ffe79e"), 4.0, true
			)
			draw_line(
				c + Vector2(0, -plus_r), c + Vector2(0, plus_r), Color("#ffe79e"), 4.0, true
			)


class _RemoveBadge extends Button:
	func _init() -> void:
		flat = true
		text = ""

	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var r: float = minf(size.x, size.y) * 0.44
		draw_circle(c, r + 1.5, Color("#231338"))
		draw_circle(c, r, Color("#e84359"))
		var x_r: float = r * 0.44
		draw_line(c + Vector2(-x_r, -x_r), c + Vector2(x_r, x_r), Color.WHITE, 2.4, true)
		draw_line(c + Vector2(x_r, -x_r), c + Vector2(-x_r, x_r), Color.WHITE, 2.4, true)
