class_name StarStrip
extends HBoxContainer
## Displays 1..7 pet stars (AfkRules.stars_of / max_stars) with optional preview glow and stamp-in.

var _star_size: int = 18
var _filled: int = 1
var _total: int = 1
var _glow_idx: int = -1
var _icons: Array[TextureRect] = []
var _pulse_tw: Tween
var _stamp_tw: Tween


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	alignment = BoxContainer.ALIGNMENT_CENTER
	add_theme_constant_override("separation", 2)
	_ensure_icons()
	_refresh()


func _exit_tree() -> void:
	_kill_tweens()


func set_stars(filled: int, total: int = -1, glow_idx: int = -1) -> void:
	_filled = clampi(filled, 0, AfkRules.MAX_STARS)
	_total = _filled if total < 0 else clampi(total, _filled, AfkRules.MAX_STARS)
	_glow_idx = glow_idx
	_ensure_icons()
	_refresh()


func set_star_size(px: int) -> void:
	_star_size = maxi(px, 10)
	_ensure_icons()
	_refresh()


func get_filled_count() -> int:
	return _filled


func stamp_star(idx: int) -> void:
	_ensure_icons()
	if idx < 0 or idx >= _icons.size() or not is_inside_tree():
		return
	var tr: TextureRect = _icons[idx]
	if not tr.visible:
		return
	if _stamp_tw != null and _stamp_tw.is_valid():
		_stamp_tw.kill()
	tr.pivot_offset = Vector2(_star_size * 0.5, _star_size * 0.5)
	tr.scale = Vector2(2.2, 2.2)
	tr.modulate = Color(1.4, 1.32, 0.9, 1.0)
	_stamp_tw = create_tween()
	_stamp_tw.set_parallel(true)
	_stamp_tw.tween_property(
		tr, "scale", Vector2.ONE, 0.34
	).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_stamp_tw.tween_property(tr, "modulate", Color.WHITE, 0.42)


func _ensure_icons() -> void:
	if _icons.size() == AfkRules.MAX_STARS:
		return
	for i: int in range(AfkRules.MAX_STARS):
		var tr := TextureRect.new()
		tr.name = "Star%d" % (i + 1)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(tr)
		_icons.append(tr)


func _refresh() -> void:
	_kill_pulse()
	var filled_tex: Texture2D = UiKit.tex("star_full")
	if filled_tex == null:
		filled_tex = UiIcons.get_icon("star")
	var empty_tex: Texture2D = UiKit.tex("star_empty")
	if empty_tex == null:
		empty_tex = UiIcons.get_icon("star_empty")
	var sz := Vector2(_star_size, _star_size)
	for i: int in range(_icons.size()):
		var tr: TextureRect = _icons[i]
		tr.visible = i < _total
		tr.custom_minimum_size = sz
		tr.scale = Vector2.ONE
		tr.modulate = Color.WHITE
		if i < _total:
			tr.texture = filled_tex if i < _filled else empty_tex
	if _glow_idx >= 0 and _glow_idx < _total and is_inside_tree():
		var g: TextureRect = _icons[_glow_idx]
		g.pivot_offset = sz * 0.5
		g.modulate = Color(1.25, 1.18, 0.85, 1.0)
		_pulse_tw = create_tween().set_loops()
		_pulse_tw.tween_property(g, "scale", Vector2(1.22, 1.22), 0.55).set_trans(Tween.TRANS_SINE)
		_pulse_tw.tween_property(g, "scale", Vector2.ONE, 0.55).set_trans(Tween.TRANS_SINE)


func _kill_pulse() -> void:
	if _pulse_tw != null and _pulse_tw.is_valid():
		_pulse_tw.kill()
	_pulse_tw = null


func _kill_tweens() -> void:
	_kill_pulse()
	if _stamp_tw != null and _stamp_tw.is_valid():
		_stamp_tw.kill()
	_stamp_tw = null
