class_name ArenaBackdrop2D
extends ColorRect
## An opaque landscape attached to the stationary host, not the screen-shake wrapper.
## In Поход battles of chapters 1-8 shows the chapter's painted backdrop cover-fit with a soft
## readability blur & vignette; chapters 9-12 and practice battles keep the procedural sky look.

const SHADER: Shader = preload("res://shaders/arena_backdrop_2d.gdshader")
const TINT_DURATION: float = 0.62
const NIGHT: Array[Color] = [Color("#171333"), Color("#65517e"), Color("#392e55"), Color("#241d3d")]
const DAY: Array[Color] = [Color("#84c8ee"), Color("#ffead4"), Color("#9daec6"), Color("#b0adc4")]
const PHOTO_SHADER_CODE: String = """shader_type canvas_item;
uniform float blur_px = 2.4;
uniform vec4 tint : source_color = vec4(0.84, 0.84, 0.88, 1.0);
uniform float vignette = 0.30;
void fragment() {
	vec2 d = TEXTURE_PIXEL_SIZE * blur_px;
	vec4 c = texture(TEXTURE, UV) * 0.40;
	c += texture(TEXTURE, UV + vec2(d.x, d.y)) * 0.15;
	c += texture(TEXTURE, UV + vec2(-d.x, d.y)) * 0.15;
	c += texture(TEXTURE, UV + vec2(d.x, -d.y)) * 0.15;
	c += texture(TEXTURE, UV + vec2(-d.x, -d.y)) * 0.15;
	vec2 p = UV - vec2(0.5);
	float vig = 1.0 - vignette * dot(p, p) * 2.4;
	COLOR = vec4(c.rgb * tint.rgb * clamp(vig, 0.52, 1.0), 1.0);
}
"""

static var _tex_cache: Dictionary = {}
static var _photo_shader: Shader = null

var _sky: ShaderMaterial
var _photo: TextureRect
var _photo_mat: ShaderMaterial
var _backdrop_path: String = ""
var _fx: FXManager
var _opponent: int = -1
var _tint: Color = Color.WHITE
var _tint_tween: Tween
var _drift_phase: float = 0.0
var _last_shake: Vector2 = Vector2.ZERO


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sky = ShaderMaterial.new()
	_sky.shader = SHADER
	material = _sky
	_build_photo_layer()
	_tint = UiTokens.element_color(_opponent)
	resized.connect(_update_size)
	if not GameData.night_mode_changed.is_connected(_update_theme):
		GameData.night_mode_changed.connect(_update_theme)
	_update_size()
	_update_theme(GameData.night_mode)


func _exit_tree() -> void:
	if GameData.night_mode_changed.is_connected(_update_theme):
		GameData.night_mode_changed.disconnect(_update_theme)


func bind_shake(fx: FXManager) -> void:
	_fx = fx


func set_chapter_backdrop(path: String) -> void:
	if path == _backdrop_path and is_instance_valid(_photo):
		return
	_backdrop_path = path
	if not is_instance_valid(_photo):
		return
	if path.is_empty() or not ResourceLoader.exists(path):
		_photo.texture = null
		_photo.visible = false
		return
	var tex: Texture2D = _tex_cache.get(path, null) as Texture2D
	if tex == null:
		tex = load(path) as Texture2D
		if tex != null:
			_tex_cache[path] = tex
	_photo.texture = tex
	_photo.visible = tex != null
	_update_photo_tint(GameData.night_mode)


func has_chapter_backdrop() -> bool:
	return is_instance_valid(_photo) and _photo.visible and _photo.texture != null


func set_opponent_element(element: int) -> void:
	if element == _opponent:
		return
	var initial: bool = _opponent < 0
	_opponent = element
	var target: Color = UiTokens.element_color(element)
	if _tint_tween != null and _tint_tween.is_valid():
		_tint_tween.kill()
	if not is_inside_tree() or initial:
		_set_tint(target)
		return
	var from_lab: Vector3 = ColorMix.to_oklab(_tint)
	var to_lab: Vector3 = ColorMix.to_oklab(target)
	_tint_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tint_tween.tween_method(_blend_tint.bind(from_lab, to_lab), 0.0, 1.0, TINT_DURATION)
	_tint_tween.tween_callback(_set_tint.bind(target))


func current_tint() -> Color:
	return _tint


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_drift_phase = fposmod(_drift_phase + minf(delta, 0.05) * 0.061, TAU)
	_sky.set_shader_parameter("drift", sin(_drift_phase) * 0.045)
	var shake: Vector2 = _fx.get_shake_offset() if is_instance_valid(_fx) else Vector2.ZERO
	if shake != _last_shake:
		_last_shake = shake
		_update_parallax()


func _build_photo_layer() -> void:
	if _photo_shader == null:
		_photo_shader = Shader.new()
		_photo_shader.code = PHOTO_SHADER_CODE
	_photo_mat = ShaderMaterial.new()
	_photo_mat.shader = _photo_shader
	_photo = TextureRect.new()
	_photo.name = &"ChapterPhoto"
	_photo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_photo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_photo.material = _photo_mat
	_photo.visible = false
	add_child(_photo)


func _update_size() -> void:
	_sky.set_shader_parameter("aspect", size.x / maxf(size.y, 1.0))
	_update_parallax()


func _update_parallax() -> void:
	_sky.set_shader_parameter("shake", _last_shake / size.max(Vector2.ONE))


func _blend_tint(weight: float, from_lab: Vector3, to_lab: Vector3) -> void:
	_set_tint(ColorMix.from_oklab(from_lab.lerp(to_lab, weight)))


func _set_tint(tint: Color) -> void:
	_tint = tint
	if _sky != null:
		_update_theme(GameData.night_mode)


func _update_theme(night: bool) -> void:
	var colors: Array[Color] = NIGHT if night else DAY
	_sky.set_shader_parameter("night", night)
	_sky.set_shader_parameter("zenith", ColorMix.mix(colors[0], _tint, 0.06 if night else 0.12))
	_sky.set_shader_parameter("haze", ColorMix.mix(colors[1], _tint, 0.43 if night else 0.27))
	_sky.set_shader_parameter("far_hills", ColorMix.mix(colors[2], _tint, 0.29 if night else 0.33))
	_sky.set_shader_parameter("ground", ColorMix.mix(colors[3], _tint, 0.17 if night else 0.24))
	_update_photo_tint(night)


func _update_photo_tint(night: bool) -> void:
	if _photo_mat == null:
		return
	var tint_col: Color = (
		Color(0.60, 0.60, 0.78, 1.0) if night else Color(0.84, 0.84, 0.88, 1.0)
	)
	_photo_mat.set_shader_parameter("tint", tint_col)
	_photo_mat.set_shader_parameter("vignette", 0.36 if night else 0.24)
