class_name FloatingNumber
extends Control
## Pooled battle floating number / callout that tracks a live screen anchor Callable
## every frame, pops 1.5 -> 1.0 in 0.15 s, rises 60 px with slight X jitter, and stays
## readable over bright white hit flashes via a dark backing halo + OutlinedLabel.

const POP_DURATION: float = 0.15
const RISE_PX: float = 60.0
const TOTAL_DURATION: float = 0.95
const FADE_START: float = 0.60
const POP_PEAK: float = 1.50
const BASE_SCALE_WEAK: float = 1.32
const BASE_SCALE_HEAL: float = 1.44
const BASE_SCALE_DAMAGE: float = 1.65
const BASE_SCALE_EFFECTIVE: float = 1.78
const BASE_SCALE_CRIT: float = 1.96
const COMPACT_SCALE_MUL: float = 0.80

const KIND_COLORS: Dictionary = {
	"damage": Color("#ffffff"),
	"crit": Color("#ffd23f"),
	"heal": Color("#5effb8"),
	"miss": Color("#d8e2f0"),
	"effective": Color("#ff9e2c"),
	"weak": Color("#93c5fd"),
	"status": Color("#e0aaff"),
}

const KIND_CAPTIONS: Dictionary = {
	"crit": "Крит!",
	"effective": "Эффективно!",
	"weak": "Слабо…",
	"miss": "Промах",
}

const KIND_STEMS: Dictionary = {
	"crit": "крит",
	"effective": "эффектив",
	"weak": "слабо",
	"miss": "промах",
}

var active: bool = false
var kind: String = "damage"
var anchor_fn: Callable = Callable()
var last_anchor: Vector2 = Vector2.ZERO
var x_jitter: float = 0.0
var stack_offset_y: float = 0.0
var elapsed: float = 0.0
var base_scale: float = BASE_SCALE_DAMAGE

var _vbox: VBoxContainer = null
var _caption_lbl: Label = null
var _main_lbl: Label = null
var _accent_col: Color = Color.WHITE


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_build_children()


func _draw() -> void:
	if not active or size.x < 4.0 or size.y < 4.0:
		return
	# Soft Gaussian dark halo keeps numbers sharp over bright white hit flashes
	# without boxy rectangular edges.
	var halo_tex: Texture2D = ParticlePresets.get_texture("circle")
	if halo_tex != null:
		var pad := Vector2(22.0, 14.0)
		var halo_rect := Rect2(-pad * 0.5, size + pad)
		draw_texture_rect(halo_tex, halo_rect, false, Color(0.08, 0.03, 0.18, 0.42))


func activate(
	p_anchor: Callable,
	p_text: String,
	p_kind: String,
	p_big: bool,
	p_x_jitter: float,
	p_stack_offset_y: float = 0.0
) -> void:
	kind = p_kind if KIND_COLORS.has(p_kind) else "damage"
	anchor_fn = p_anchor
	last_anchor = _sample_anchor(Vector2.ZERO)
	x_jitter = p_x_jitter
	stack_offset_y = p_stack_offset_y
	elapsed = 0.0
	active = true
	visible = true

	var col: Color = KIND_COLORS[kind] as Color
	_accent_col = col
	base_scale = _scale_for_kind(kind, p_big)

	_apply_texts(p_text, kind, col)
	_sync_layout_size()
	_apply_transform(0.0)
	queue_redraw()


func deactivate() -> void:
	active = false
	visible = false
	anchor_fn = Callable()
	elapsed = 0.0
	stack_offset_y = 0.0
	modulate.a = 1.0
	scale = Vector2.ONE


func set_stack_offset_y(off_y: float) -> void:
	stack_offset_y = off_y
	_apply_transform(elapsed)


func step(delta: float) -> bool:
	if not active:
		return false
	elapsed += delta
	if elapsed >= TOTAL_DURATION:
		deactivate()
		return false
	last_anchor = _sample_anchor(last_anchor)
	_apply_transform(elapsed)
	return true


func get_visual_rect() -> Rect2:
	var vis_sz: Vector2 = size * base_scale
	var rise_u: float = clampf(elapsed / TOTAL_DURATION, 0.0, 1.0)
	var rise_px: float = RISE_PX * _ease_out_cubic(rise_u)
	var center: Vector2 = last_anchor + Vector2(x_jitter, stack_offset_y - rise_px)
	return Rect2(center - vis_sz * 0.5, vis_sz)


func get_main_text() -> String:
	return _main_lbl.text if is_instance_valid(_main_lbl) else ""


func get_caption_text() -> String:
	if is_instance_valid(_caption_lbl) and _caption_lbl.visible:
		return _caption_lbl.text
	return ""


func _build_children() -> void:
	_vbox = VBoxContainer.new()
	_vbox.name = "NumVBox"
	_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	_vbox.add_theme_constant_override("separation", -2)
	add_child(_vbox)

	_caption_lbl = Label.new()
	_caption_lbl.name = "CaptionLabel"
	_caption_lbl.theme_type_variation = &"OutlinedLabel"
	_caption_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_caption_lbl.visible = false
	_vbox.add_child(_caption_lbl)

	_main_lbl = Label.new()
	_main_lbl.name = "MainLabel"
	_main_lbl.theme_type_variation = &"OutlinedLabel"
	_main_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_main_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vbox.add_child(_main_lbl)


func _apply_texts(raw_text: String, k: String, col: Color) -> void:
	var trimmed: String = raw_text.strip_edges()
	var cap: String = str(KIND_CAPTIONS.get(k, ""))
	var stem: String = str(KIND_STEMS.get(k, ""))

	if k == "miss":
		_caption_lbl.visible = false
		_caption_lbl.text = ""
		_main_lbl.text = cap if trimmed.is_empty() else trimmed
		_main_lbl.add_theme_color_override("font_color", col)
		return

	if not cap.is_empty():
		if trimmed.is_empty():
			_caption_lbl.visible = false
			_caption_lbl.text = ""
			_main_lbl.text = cap
		elif not stem.is_empty() and trimmed.to_lower().find(stem) != -1:
			_caption_lbl.visible = false
			_caption_lbl.text = ""
			_main_lbl.text = trimmed
		else:
			_caption_lbl.visible = true
			_caption_lbl.text = cap
			_caption_lbl.add_theme_color_override("font_color", col.lerp(Color.WHITE, 0.25))
			_main_lbl.text = trimmed
	else:
		_caption_lbl.visible = false
		_caption_lbl.text = ""
		_main_lbl.text = trimmed
	_main_lbl.add_theme_color_override("font_color", col)


func _sync_layout_size() -> void:
	_caption_lbl.reset_size()
	_main_lbl.reset_size()
	_vbox.reset_size()
	var min_sz: Vector2 = _vbox.get_combined_minimum_size()
	var pad_sz := Vector2(maxf(min_sz.x + 8.0, 28.0), maxf(min_sz.y + 2.0, 22.0))
	size = pad_sz
	_vbox.position = (pad_sz - min_sz) * 0.5
	_vbox.size = min_sz
	pivot_offset = pad_sz * 0.5


func _apply_transform(t: float) -> void:
	var rise_u: float = clampf(t / TOTAL_DURATION, 0.0, 1.0)
	var rise_px: float = RISE_PX * _ease_out_cubic(rise_u)
	var pop_u: float = clampf(t / POP_DURATION, 0.0, 1.0)
	var pop_s: float = lerpf(POP_PEAK, 1.0, _ease_out_cubic(pop_u))
	scale = Vector2.ONE * (base_scale * pop_s)
	var center: Vector2 = last_anchor + Vector2(x_jitter, stack_offset_y - rise_px)
	position = center - pivot_offset
	if t <= FADE_START:
		modulate.a = 1.0
	else:
		var fade_u: float = clampf((t - FADE_START) / (TOTAL_DURATION - FADE_START), 0.0, 1.0)
		modulate.a = 1.0 - fade_u * fade_u


func _sample_anchor(fallback: Vector2) -> Vector2:
	if not anchor_fn.is_valid():
		return fallback
	var v: Variant = anchor_fn.call()
	if v is Vector2:
		return v as Vector2
	return fallback


static func _scale_for_kind(k: String, p_big: bool) -> float:
	var s: float = BASE_SCALE_DAMAGE
	match k:
		"crit":
			s = BASE_SCALE_CRIT
		"effective":
			s = BASE_SCALE_EFFECTIVE
		"damage":
			s = BASE_SCALE_EFFECTIVE if p_big else BASE_SCALE_DAMAGE
		"heal":
			s = BASE_SCALE_DAMAGE if p_big else BASE_SCALE_HEAL
		_:
			s = BASE_SCALE_HEAL if p_big else BASE_SCALE_WEAK
	if UiWindow.compact:
		s *= COMPACT_SCALE_MUL
	return s


static func _ease_out_cubic(x: float) -> float:
	var inv: float = 1.0 - clampf(x, 0.0, 1.0)
	return 1.0 - inv * inv * inv
