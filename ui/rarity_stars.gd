class_name RarityStars
extends HBoxContainer
## Displays 1..5 rarity stars (filled vs empty) so rarity is never conveyed by colour alone.

const MAX_STARS: int = 5
const DEFAULT_STAR_SIZE: int = 20

var _rarity: int = 1
var _star_size: int = DEFAULT_STAR_SIZE


func _ready() -> void:
	_ensure_stars()
	_refresh()


func set_rarity(rar: int) -> void:
	_rarity = clampi(rar, 0, MAX_STARS)
	_ensure_stars()
	_refresh()


func set_star_size(px: int) -> void:
	_star_size = maxi(px, 8)
	_ensure_stars()
	_refresh()


func _ensure_stars() -> void:
	while get_child_count() < MAX_STARS:
		var idx: int = get_child_count() + 1
		var tr := TextureRect.new()
		tr.name = "Star%d" % idx
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(tr)


func _refresh() -> void:
	var filled: Texture2D = UiIcons.get_icon("star")
	var empty: Texture2D = UiIcons.get_icon("star_empty")
	var sz := Vector2(_star_size, _star_size)
	for i in MAX_STARS:
		var tr: TextureRect = get_child(i) as TextureRect
		if tr == null:
			continue
		tr.custom_minimum_size = sz
		tr.texture = filled if i < _rarity else empty
