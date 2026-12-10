class_name UiKit
extends RefCounted
## The AFK look (AFK-3, R16): painted frames, ribbons, plates, bars, buttons, medallions, currency
## icons, stars and gems cut out of the user's kit picture by .tools/afk3_assets.py (assets/afk/ui).
## One system for every screen: take pieces from here instead of drawing new ones. Stretchy pieces
## come as nine-patch boxes whose margins keep the painted corners and ends whole.
## Textures have mipmaps (the project's canvas filter is linear with mipmaps), so a piece may be
## shown much smaller than its file.

const DIR: String = "res://assets/afk/ui/"
const PIECES: Array[String] = [
	"frame_common", "frame_rare", "frame_epic", "frame_legendary", "frame_supreme",
	"ribbon", "ribbon_wide", "panel_parchment", "plate_winged", "bar_empty", "bar_fill",
	"btn_gold_big", "btn_bronze", "btn_gold",
	"medal_shield", "medal_helmet", "medal_bag", "medal_star", "medal_empty", "nav_valley",
	"icon_custard", "icon_exp", "icon_scroll", "icon_star_scroll", "icon_crystal",
	"star_full", "star_empty", "dot_red", "corner_bl", "corner_br",
	"gem_red", "gem_purple", "gem_blue", "gem_white", "gem_gold",
]
## Nine-patch margins (left, top, right, bottom) in texture pixels: the parts that never stretch.
const MARGINS: Dictionary = {
	"frame_common": [40, 40, 40, 40], "frame_rare": [40, 40, 40, 40], "frame_epic": [40, 40, 40, 40],
	"frame_legendary": [44, 64, 44, 44], "frame_supreme": [44, 64, 44, 44],
	"ribbon": [150, 40, 150, 40], "ribbon_wide": [230, 60, 230, 60],
	"panel_parchment": [76, 68, 76, 68], "plate_winged": [150, 44, 150, 44],
	"bar_empty": [44, 20, 44, 20], "bar_fill": [44, 20, 44, 20],
	"btn_gold_big": [96, 52, 96, 52], "btn_bronze": [56, 40, 56, 40], "btn_gold": [36, 36, 36, 36],
}
## Rarity 1..5 (Обычный, Редкий, Эпический, Легендарный, Высший) -> card frame.
const RARITY_FRAMES: Array[String] = [
	"frame_common", "frame_rare", "frame_epic", "frame_legendary", "frame_supreme",
]
## AfkRules currency id -> icon.
const CURRENCY_ICONS: Dictionary = {
	"custard": "icon_custard", "exp": "icon_exp", "scroll": "icon_scroll",
	"star_scroll": "icon_star_scroll", "crystal": "icon_crystal",
}

static var _cache: Dictionary = {}


static func tex(piece: String) -> Texture2D:
	if not _cache.has(piece):
		var path: String = DIR + piece + ".png"
		_cache[piece] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	return _cache[piece] as Texture2D


static func rarity_frame(rar: int) -> Texture2D:
	return tex(RARITY_FRAMES[clampi(rar, 1, RARITY_FRAMES.size()) - 1])


static func currency_icon(id: String) -> Texture2D:
	return tex(str(CURRENCY_ICONS[id])) if CURRENCY_ICONS.has(id) else null


static func margins(piece: String) -> Array:
	return MARGINS.get(piece, [0, 0, 0, 0]) as Array


## A nine-patch style box of the piece. `scale` < 1 draws the unstretched parts smaller (a 0.5 box
## keeps half-size corners); `content` = text inset in screen pixels (-1 = from the margins).
static func box(piece: String, scale: float = 0.5, content: float = -1.0) -> StyleBoxTexture:
	var sb := StyleBoxTexture.new()
	sb.texture = tex(piece)
	var m: Array = margins(piece)
	sb.texture_margin_left = float(m[0])
	sb.texture_margin_top = float(m[1])
	sb.texture_margin_right = float(m[2])
	sb.texture_margin_bottom = float(m[3])
	var k: float = clampf(scale, 0.05, 4.0)
	# StyleBoxTexture draws its margins at texture size: a smaller look takes a smaller texture.
	if not is_equal_approx(k, 1.0):
		sb.texture = _scaled(piece, k)
		sb.texture_margin_left = roundf(float(m[0]) * k)
		sb.texture_margin_top = roundf(float(m[1]) * k)
		sb.texture_margin_right = roundf(float(m[2]) * k)
		sb.texture_margin_bottom = roundf(float(m[3]) * k)
	var inset_h: float = content if content >= 0.0 else sb.texture_margin_left * 0.75
	var inset_v: float = content if content >= 0.0 else sb.texture_margin_top * 0.5
	sb.content_margin_left = inset_h
	sb.content_margin_right = inset_h
	sb.content_margin_top = inset_v
	sb.content_margin_bottom = inset_v
	return sb


## A NinePatchRect node of the piece (frames, ribbons, plates behind content).
static func nine(piece: String, scale: float = 0.5) -> NinePatchRect:
	var n := NinePatchRect.new()
	n.texture = tex(piece) if is_equal_approx(scale, 1.0) else _scaled(piece, scale)
	var m: Array = margins(piece)
	var k: float = 1.0 if is_equal_approx(scale, 1.0) else scale
	n.patch_margin_left = roundi(float(m[0]) * k)
	n.patch_margin_top = roundi(float(m[1]) * k)
	n.patch_margin_right = roundi(float(m[2]) * k)
	n.patch_margin_bottom = roundi(float(m[3]) * k)
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return n


## A TextureRect showing the piece whole (icons, medallions, stars, gems, dots).
static func icon_rect(piece: String, px: float) -> TextureRect:
	var r := TextureRect.new()
	r.texture = tex(piece)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.custom_minimum_size = Vector2(px, px)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


## The piece resized once (cached per scale): nine-patch margins are drawn at texture size, so a
## smaller look needs a smaller texture.
static func _scaled(piece: String, k: float) -> Texture2D:
	var key: String = "%s@%.3f" % [piece, k]
	if _cache.has(key):
		return _cache[key] as Texture2D
	var src: Texture2D = tex(piece)
	if src == null or src.get_image() == null:
		return null
	# A copy: the headless renderer hands out the texture's own Image, resizing it in place
	# would shrink the piece for everyone.
	var img: Image = src.get_image().duplicate() as Image
	if img.is_compressed():
		img.decompress()
	img.clear_mipmaps()
	img.resize(maxi(1, roundi(img.get_width() * k)), maxi(1, roundi(img.get_height() * k)),
		Image.INTERPOLATE_LANCZOS)
	img.generate_mipmaps()
	var out: ImageTexture = ImageTexture.create_from_image(img)
	_cache[key] = out
	return out
