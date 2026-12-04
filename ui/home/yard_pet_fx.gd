class_name YardPetFx
extends Node2D
## One reusable feedback emitter per character, shared with the Home showcase.

const DURATION: float = 1.15
const INK: Color = Color("#301a42")
static var _heart_shape := PackedVector2Array([
	Vector2(0, 5.5), Vector2(-5.5, 0.5), Vector2(-6, -2), Vector2(-4.2, -4.5),
	Vector2(-2, -4.7), Vector2(0, -2.8), Vector2(2, -4.7), Vector2(4.2, -4.5),
	Vector2(6, -2), Vector2(5.5, 0.5),
])

var elapsed: float = DURATION
var _count: int = 0
var _message: String = ""
var _message_width: float = 0.0
var _font: Font = ThemeDB.fallback_font
var _sleep_time: float = -1.0


func _ready() -> void:
	var host: Control = get_parent() as Control
	if host == null:
		host = get_parent().get_parent() as Control
	if host != null:
		_font = host.get_theme_default_font()
	clear()


static func award(pet: Dictionary) -> String:
	var old_level: int = int(pet.get("lvl", 1))
	var gained: int = GameData.pet(int(pet["uid"]))
	Sfx.play("pet")
	var level: int = int(pet["lvl"])
	if level > old_level:
		return "Ур. %d!" % level
	return "+%d опыта" % gained if gained > 0 else ""


func burst(message: String) -> void:
	_message = message
	_message_width = _font.get_string_size(message, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	_count = GraphicsQuality.particle_count(6)
	elapsed = 0.0
	show()
	set_process(true)
	queue_redraw()


func clear() -> void:
	elapsed = DURATION
	visible = _sleep_time >= 0.0
	set_process(false)
	queue_redraw()


func show_sleep(time: float) -> void:
	if time < 0.0 and _sleep_time < 0.0:
		return
	_sleep_time = time
	visible = _sleep_time >= 0.0 or elapsed < DURATION
	queue_redraw()


func _process(delta: float) -> void:
	elapsed += delta
	if elapsed >= DURATION:
		clear()
		return
	queue_redraw()


func _draw() -> void:
	if _sleep_time >= 0.0:
		var drift: float = fmod(_sleep_time * 0.67, 1.0)
		var z := Vector2(17.0 + drift * 9.0, 3.0 - drift * 17.0)
		var sleep_alpha: float = 0.28 + sin(drift * PI) * 0.72
		_draw_caption(z, "Zzz", Color(0.80, 0.90, 1, sleep_alpha), 4)
	if elapsed >= DURATION:
		return
	for i in _count:
		var age: float = (elapsed - float(i) * 0.045) / 0.83
		if age < 0.0 or age > 1.0:
			continue
		var side: float = -1.0 if i % 2 == 0 else 1.0
		var drift: float = side * (16.0 + float(i) * 3.0)
		var offset := Vector2(drift * (0.45 + age), 6.0 - age * (32.0 + float(i) * 3.4))
		var zoom: float = 0.65 + sin(age * PI) * 0.55
		draw_set_transform(offset, side * (0.11 + age * 0.27), Vector2.ONE * zoom)
		draw_colored_polygon(_heart_shape, Color(1.0, 0.48 + 0.06 * float(i), 0.65, 1.0 - age))
		draw_circle(Vector2(-2.8, -1.9), 0.9, Color(1.0, 0.91, 0.83, 1.0 - age), true, -1.0, true)
	draw_set_transform(Vector2.ZERO)
	if not _message.is_empty():
		var alpha: float = clampf((DURATION - elapsed) * 5.0, 0.0, 1.0)
		var pos := Vector2(-_message_width * 0.5, -5.0 - 13.0 * elapsed)
		_draw_caption(pos, _message, Color(1, 0.96, 0.81, alpha), 5)


func _draw_caption(pos: Vector2, text: String, ink: Color, outline: int) -> void:
	draw_string_outline(
		_font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, outline, Color(INK, ink.a)
	)
	draw_string(_font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, ink)
