class_name ThemeKitBoxes
extends RefCounted
## Cached StyleBoxTexture builders derived from UiKit (R16) pieces for day, night and compact UI.
## Uses ONLY native C++ Image methods (resize, adjust_bcs, fill_rect, blend_rect, get_region)
## and GradientTexture2D — zero per-pixel GDScript loops, < 50 ms total for both themes.

static var _tex_cache: Dictionary = {}
static var _box_cache: Dictionary = {}


static func kit_box(
	piece: String,
	scale: float,
	pad_h: float,
	pad_v: float,
	tint: Color = Color.WHITE,
	shift_y: float = 0.0,
) -> StyleBoxTexture:
	var key: String = "kit_%s@%.3f_%.0f_%.0f_%s_%.1f" % [
		piece, scale, pad_h, pad_v, tint.to_html(true), shift_y,
	]
	var cached: StyleBoxTexture = _box_cache.get(key) as StyleBoxTexture
	if cached != null:
		return cached
	var sb: StyleBoxTexture = UiKit.box(piece, scale)
	_apply_box_opts(sb, pad_h, pad_v, tint, shift_y)
	_box_cache[key] = sb
	return sb


static func desaturated_box(
	piece: String,
	scale: float,
	pad_h: float,
	pad_v: float,
	is_night: bool,
) -> StyleBoxTexture:
	var key: String = "desat_%s_%s@%.3f_%.0f_%.0f" % [
		piece, "n" if is_night else "d", scale, pad_h, pad_v,
	]
	var cached: StyleBoxTexture = _box_cache.get(key) as StyleBoxTexture
	if cached != null:
		return cached
	var tkey: String = "tex_desat_%s_%s@%.3f" % [piece, "n" if is_night else "d", scale]
	var tex: Texture2D = _tex_cache.get(tkey) as Texture2D
	if tex == null:
		var img: Image = _scaled_rgba(piece, scale)
		if img != null:
			img.adjust_bcs(0.68 if is_night else 0.84, 0.92, 0.14)
			tex = _finalize_tex(img)
		else:
			tex = UiKit.tex(piece)
		_tex_cache[tkey] = tex
	var sb: StyleBoxTexture = _box_from_piece_margins(piece, scale, tex)
	var tint: Color = Color(0.84, 0.82, 0.90, 0.90) if is_night else Color(0.90, 0.89, 0.92, 0.92)
	_apply_box_opts(sb, pad_h, pad_v, tint, 0.0)
	_box_cache[key] = sb
	return sb


static func parchment_box(
	is_night: bool,
	scale: float,
	pad_h: float,
	pad_v: float,
	dark_mult: float = 1.0,
	tint: Color = Color.WHITE,
) -> StyleBoxTexture:
	if not is_night:
		return kit_box("panel_parchment", scale, pad_h, pad_v, tint, 0.0)
	var key: String = "nparch_%.2f@%.3f_%.0f_%.0f_%s" % [
		dark_mult, scale, pad_h, pad_v, tint.to_html(true),
	]
	var cached: StyleBoxTexture = _box_cache.get(key) as StyleBoxTexture
	if cached != null:
		return cached
	var tkey: String = "tex_nparch_%.2f@%.3f" % [dark_mult, scale]
	var tex: Texture2D = _tex_cache.get(tkey) as Texture2D
	if tex == null:
		tex = _make_night_parchment_tex(scale, dark_mult)
		_tex_cache[tkey] = tex
	var sb: StyleBoxTexture = _box_from_piece_margins("panel_parchment", scale, tex)
	_apply_box_opts(sb, pad_h, pad_v, tint, 0.0)
	_box_cache[key] = sb
	return sb


static func crimson_button_box(
	scale: float,
	pad_h: float,
	pad_v: float,
	tint: Color = Color.WHITE,
	shift_y: float = 0.0,
) -> StyleBoxTexture:
	var key: String = "crim@%.3f_%.0f_%.0f_%s_%.1f" % [
		scale, pad_h, pad_v, tint.to_html(true), shift_y,
	]
	var cached: StyleBoxTexture = _box_cache.get(key) as StyleBoxTexture
	if cached != null:
		return cached
	var tkey: String = "tex_crim@%.3f" % scale
	var tex: Texture2D = _tex_cache.get(tkey) as Texture2D
	if tex == null:
		var baked_path: String = UiKit.DIR + "btn_red.png"
		if ResourceLoader.exists(baked_path):
			var baked: Image = _scaled_rgba_path(baked_path, scale)
			tex = _finalize_tex(baked) if baked != null else UiKit.tex("btn_bronze")
		else:
			var img: Image = _scaled_rgba("btn_bronze", scale)
			if img != null:
				img.adjust_bcs(0.95, 1.24, 0.25)
				tex = _finalize_tex(img)
			else:
				tex = UiKit.tex("btn_bronze")
		_tex_cache[tkey] = tex
	var sb: StyleBoxTexture = _box_from_piece_margins("btn_bronze", scale, tex)
	var red_tint: Color = Color(1.0, 0.34, 0.42) * tint
	red_tint.a = tint.a
	if ResourceLoader.exists(UiKit.DIR + "btn_red.png"):
		red_tint = tint
	_apply_box_opts(sb, pad_h, pad_v, red_tint, shift_y)
	_box_cache[key] = sb
	return sb


static func element_button_box(
	eid: String,
	el_col: Color,
	is_night: bool,
	scale: float,
	pad_h: float,
	pad_v: float,
	tint: Color = Color.WHITE,
	shift_y: float = 0.0,
) -> StyleBoxTexture:
	var key: String = "el_%s_%s@%.3f_%.0f_%.0f_%s_%.1f" % [
		eid, "n" if is_night else "d", scale, pad_h, pad_v, tint.to_html(true), shift_y,
	]
	var cached: StyleBoxTexture = _box_cache.get(key) as StyleBoxTexture
	if cached != null:
		return cached
	var tkey: String = "tex_bronze_neutral@%.3f" % scale
	var tex: Texture2D = _tex_cache.get(tkey) as Texture2D
	if tex == null:
		var img: Image = _scaled_rgba("btn_bronze", scale)
		if img != null:
			img.adjust_bcs(1.14, 1.06, 0.22)
			tex = _finalize_tex(img)
		else:
			tex = UiKit.tex("btn_bronze")
		_tex_cache[tkey] = tex
	var sb: StyleBoxTexture = _box_from_piece_margins("btn_bronze", scale, tex)
	var el_tint: Color = (
		el_col.lerp(Color("#1f1233"), 0.42) if is_night else el_col.lerp(Color("#fff8e8"), 0.56)
	)
	var final_tint: Color = el_tint * tint
	final_tint.a = tint.a
	_apply_box_opts(sb, pad_h, pad_v, final_tint, shift_y)
	_box_cache[key] = sb
	return sb


static func rarity_card_box(
	rar: int,
	is_night: bool,
	scale: float,
	pad_h: float,
	pad_v: float,
	tint: Color = Color.WHITE,
	shift_y: float = 0.0,
) -> StyleBoxTexture:
	var c_rar: int = clampi(rar, 1, 5)
	var key: String = "rc_%d_%s@%.3f_%.0f_%.0f_%s_%.1f" % [
		c_rar, "n" if is_night else "d", scale, pad_h, pad_v, tint.to_html(true), shift_y,
	]
	var cached: StyleBoxTexture = _box_cache.get(key) as StyleBoxTexture
	if cached != null:
		return cached
	var piece: String = UiKit.RARITY_FRAMES[c_rar - 1]
	var tkey: String = "tex_rc_%d_%s@%.3f" % [c_rar, "n" if is_night else "d", scale]
	var tex: Texture2D = _tex_cache.get(tkey) as Texture2D
	if tex == null:
		var img: Image = _build_filled_rarity_img(piece, c_rar, is_night, scale)
		tex = _finalize_tex(img) if img != null else UiKit.tex(piece)
		_tex_cache[tkey] = tex
	var sb: StyleBoxTexture = _box_from_piece_margins(piece, scale, tex)
	var top_extra: float = 6.0 if c_rar >= 4 else 0.0
	_apply_box_opts(sb, pad_h, pad_v, tint, shift_y)
	sb.content_margin_top += top_extra
	_box_cache[key] = sb
	return sb


static func desaturated_rarity_card_box(
	rar: int,
	is_night: bool,
	scale: float,
	pad_h: float,
	pad_v: float,
) -> StyleBoxTexture:
	var c_rar: int = clampi(rar, 1, 5)
	var key: String = "rc_dis_%d_%s@%.3f_%.0f_%.0f" % [
		c_rar, "n" if is_night else "d", scale, pad_h, pad_v,
	]
	var cached: StyleBoxTexture = _box_cache.get(key) as StyleBoxTexture
	if cached != null:
		return cached
	var piece: String = UiKit.RARITY_FRAMES[c_rar - 1]
	var tkey: String = "tex_rc_dis_%d_%s@%.3f" % [c_rar, "n" if is_night else "d", scale]
	var tex: Texture2D = _tex_cache.get(tkey) as Texture2D
	if tex == null:
		var img: Image = _build_filled_rarity_img(piece, c_rar, is_night, scale)
		if img != null:
			img.adjust_bcs(0.74 if is_night else 0.86, 0.90, 0.14)
			tex = _finalize_tex(img)
		else:
			tex = UiKit.tex(piece)
		_tex_cache[tkey] = tex
	var sb: StyleBoxTexture = _box_from_piece_margins(piece, scale, tex)
	var tint: Color = Color(0.84, 0.82, 0.90, 0.92) if is_night else Color(0.90, 0.89, 0.92, 0.94)
	_apply_box_opts(sb, pad_h, pad_v, tint, 0.0)
	_box_cache[key] = sb
	return sb


static func bar_empty_box(scale: float) -> StyleBoxTexture:
	var key: String = "bar_empty@%.3f" % scale
	var cached: StyleBoxTexture = _box_cache.get(key) as StyleBoxTexture
	if cached != null:
		return cached
	var sb: StyleBoxTexture = UiKit.box("bar_empty", scale)
	sb.content_margin_left = 0.0
	sb.content_margin_right = 0.0
	sb.content_margin_top = 0.0
	sb.content_margin_bottom = 0.0
	_box_cache[key] = sb
	return sb


static func bar_fill_box(scale: float, tint: Color) -> StyleBoxTexture:
	var key: String = "bar_fill@%.3f_%s" % [scale, tint.to_html(true)]
	var cached: StyleBoxTexture = _box_cache.get(key) as StyleBoxTexture
	if cached != null:
		return cached
	var tkey: String = "tex_bar_liquid@%.3f" % scale
	var tex: Texture2D = _tex_cache.get(tkey) as Texture2D
	if tex == null:
		tex = _make_bar_liquid_tex(scale)
		_tex_cache[tkey] = tex
	var sb := StyleBoxTexture.new()
	sb.texture = tex
	var cap: float = roundf(10.0 * clampf(scale * 2.0, 0.5, 1.4))
	sb.texture_margin_left = cap
	sb.texture_margin_right = cap
	sb.texture_margin_top = 3.0
	sb.texture_margin_bottom = 3.0
	var inset_h: float = roundf(28.0 * scale)
	var inset_v: float = roundf(10.0 * scale)
	sb.expand_margin_left = -inset_h
	sb.expand_margin_right = -inset_h
	sb.expand_margin_top = -inset_v
	sb.expand_margin_bottom = -inset_v
	sb.modulate_color = tint
	_box_cache[key] = sb
	return sb


static func medallion_box(
	pad: float,
	tint: Color = Color.WHITE,
	shift_y: float = 0.0,
) -> StyleBoxTexture:
	var key: String = "medal_%.0f_%s_%.1f" % [pad, tint.to_html(true), shift_y]
	var cached: StyleBoxTexture = _box_cache.get(key) as StyleBoxTexture
	if cached != null:
		return cached
	var sb := StyleBoxTexture.new()
	sb.texture = UiKit.tex("medal_empty")
	_apply_box_opts(sb, pad, pad, tint, shift_y)
	_box_cache[key] = sb
	return sb


static func warm_glow_tex(px: int = 96) -> Texture2D:
	var sz: int = maxi(16, px)
	var key: String = "warm_glow_%d" % sz
	var tex: Texture2D = _tex_cache.get(key) as Texture2D
	if tex != null:
		return tex
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.45, 0.80, 1.0])
	grad.colors = PackedColorArray([
		Color(1.0, 0.95, 0.65, 0.88),
		Color(1.0, 0.78, 0.28, 0.55),
		Color(1.0, 0.65, 0.14, 0.14),
		Color(1.0, 0.65, 0.14, 0.0),
	])
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.width = sz
	gt.height = sz
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	_tex_cache[key] = gt
	return gt


static func dark_gradient_box(top_alpha: float, pad_h: float, pad_v: float) -> StyleBoxTexture:
	var key: String = "top_grad_%.2f_%.0f_%.0f" % [top_alpha, pad_h, pad_v]
	var cached: StyleBoxTexture = _box_cache.get(key) as StyleBoxTexture
	if cached != null:
		return cached
	var tkey: String = "tex_top_grad_%.2f" % top_alpha
	var tex: Texture2D = _tex_cache.get(tkey) as Texture2D
	if tex == null:
		var grad := Gradient.new()
		grad.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
		grad.colors = PackedColorArray([
			Color(0.10, 0.05, 0.18, top_alpha),
			Color(0.10, 0.05, 0.18, top_alpha * 0.36),
			Color(0.10, 0.05, 0.18, 0.0),
		])
		var gt := GradientTexture2D.new()
		gt.gradient = grad
		gt.width = 4
		gt.height = 32
		gt.fill = GradientTexture2D.FILL_LINEAR
		gt.fill_from = Vector2(0.5, 0.0)
		gt.fill_to = Vector2(0.5, 1.0)
		tex = gt
		_tex_cache[tkey] = tex
	var sb := StyleBoxTexture.new()
	sb.texture = tex
	_apply_box_opts(sb, pad_h, pad_v, Color.WHITE, 0.0)
	_box_cache[key] = sb
	return sb


static func _box_from_piece_margins(
	piece: String, scale: float, tex: Texture2D
) -> StyleBoxTexture:
	var sb := StyleBoxTexture.new()
	sb.texture = tex
	var m: Array = UiKit.margins(piece)
	var k: float = clampf(scale, 0.05, 4.0)
	sb.texture_margin_left = roundf(float(m[0]) * k)
	sb.texture_margin_top = roundf(float(m[1]) * k)
	sb.texture_margin_right = roundf(float(m[2]) * k)
	sb.texture_margin_bottom = roundf(float(m[3]) * k)
	return sb


static func _apply_box_opts(
	sb: StyleBoxTexture, pad_h: float, pad_v: float, tint: Color, shift_y: float
) -> void:
	sb.modulate_color = tint
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v + shift_y
	sb.content_margin_bottom = maxf(0.0, pad_v - shift_y)
	if not is_zero_approx(shift_y):
		sb.expand_margin_top = -shift_y
		sb.expand_margin_bottom = shift_y


static func _scaled_rgba(piece: String, scale: float) -> Image:
	var src: Texture2D = UiKit.tex(piece)
	return _scaled_rgba_tex(src, scale)


static func _scaled_rgba_path(path: String, scale: float) -> Image:
	var src: Texture2D = load(path) as Texture2D
	return _scaled_rgba_tex(src, scale)


static func _scaled_rgba_tex(src: Texture2D, scale: float) -> Image:
	if src == null:
		return null
	var raw: Image = src.get_image()
	if raw == null or raw.is_empty():
		return null
	var img: Image = raw.duplicate() as Image
	if img.is_compressed():
		img.decompress()
	img.clear_mipmaps()
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	var k: float = clampf(scale, 0.05, 4.0)
	if not is_equal_approx(k, 1.0):
		var nw: int = maxi(1, roundi(float(img.get_width()) * k))
		var nh: int = maxi(1, roundi(float(img.get_height()) * k))
		img.resize(nw, nh, Image.INTERPOLATE_BILINEAR)
	return img


static func _finalize_tex(img: Image) -> ImageTexture:
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static func _make_night_parchment_tex(scale: float, dark_mult: float) -> Texture2D:
	var baked_path: String = UiKit.DIR + "panel_night.png"
	if ResourceLoader.exists(baked_path):
		var baked: Image = _scaled_rgba_path(baked_path, scale)
		if baked != null:
			if not is_equal_approx(dark_mult, 1.0):
				baked.adjust_bcs(dark_mult, 1.0, 1.0)
			return _finalize_tex(baked)
	var img: Image = _scaled_rgba("panel_parchment", scale)
	if img == null:
		return UiKit.tex("panel_parchment")
	var w: int = img.get_width()
	var h: int = img.get_height()
	if w <= 8 or h <= 8:
		return _finalize_tex(img)
	# Native C++ composite: fill interior velvet purple while keeping outer gold trim & corners.
	var rim_x: int = mini(maxi(4, roundi(14.0 * scale)), w / 3)
	var rim_y: int = mini(maxi(4, roundi(14.0 * scale)), h / 3)
	var cx: int = mini(maxi(rim_x + 4, roundi(64.0 * scale)), w / 2)
	var cy: int = mini(maxi(rim_y + 4, roundi(58.0 * scale)), h / 2)
	var dark_bg := Color(0.145 * dark_mult, 0.092 * dark_mult, 0.255 * dark_mult, 1.0)
	var inner_hi := Color(0.175 * dark_mult, 0.112 * dark_mult, 0.300 * dark_mult, 1.0)
	var orig: Image = img.duplicate() as Image
	img.fill_rect(Rect2i(rim_x, rim_y, w - rim_x * 2, h - rim_y * 2), dark_bg)
	var mid_h: int = maxi(1, (h - rim_y * 2) / 2)
	img.fill_rect(Rect2i(rim_x, rim_y, w - rim_x * 2, mid_h), inner_hi)
	# Tint corner filigree blocks cleanly via C++ adjust_bcs + blend_rect so gold & gems pop.
	var corner_src: Image = orig.duplicate() as Image
	corner_src.adjust_bcs(0.54 * dark_mult, 1.25, 1.10)
	for rect: Rect2i in [
		Rect2i(0, 0, cx, cy),
		Rect2i(w - cx, 0, cx, cy),
		Rect2i(0, h - cy, cx, cy),
		Rect2i(w - cx, h - cy, cx, cy),
	]:
		img.blit_rect(corner_src, rect, rect.position)
	# Restore bright gold outer edges between the corners.
	img.blit_rect(orig, Rect2i(cx, 0, w - cx * 2, rim_y), Vector2i(cx, 0))
	img.blit_rect(orig, Rect2i(cx, h - rim_y, w - cx * 2, rim_y), Vector2i(cx, h - rim_y))
	img.blit_rect(orig, Rect2i(0, cy, rim_x, h - cy * 2), Vector2i(0, cy))
	img.blit_rect(orig, Rect2i(w - rim_x, cy, rim_x, h - cy * 2), Vector2i(w - rim_x, cy))
	return _finalize_tex(img)


static func _build_filled_rarity_img(
	piece: String, rar: int, is_night: bool, scale: float
) -> Image:
	var frame: Image = _scaled_rgba(piece, scale)
	if frame == null:
		return null
	var w: int = frame.get_width()
	var h: int = frame.get_height()
	if w <= 8 or h <= 8:
		return frame
	var out: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	var rc: Color = UiTokens.rarity_color(rar)
	var base: Color = Color("#211338") if is_night else Color("#f6ebd2")
	var tint_amt: float = (0.05 + float(rar) * 0.012) if is_night else (0.03 + float(rar) * 0.015)
	var fill_top: Color = base.lerp(rc, tint_amt).lightened(0.04)
	var fill_bot: Color = base.lerp(rc, tint_amt + 0.03).darkened(0.04)
	var in_l: int = maxi(2, roundi(float(w) * 0.08))
	var in_r: int = maxi(2, roundi(float(w) * 0.08))
	var in_t: int = maxi(2, roundi(float(h) * (0.14 if rar >= 4 else 0.08)))
	var in_b: int = maxi(2, roundi(float(h) * 0.08))
	var fw: int = maxi(1, w - in_l - in_r)
	var fh: int = maxi(1, h - in_t - in_b)
	var half_h: int = maxi(1, fh / 2)
	out.fill_rect(Rect2i(in_l, in_t, fw, half_h), fill_top)
	out.fill_rect(Rect2i(in_l, in_t + half_h, fw, maxi(1, fh - half_h)), fill_bot)
	out.blend_rect(frame, Rect2i(0, 0, w, h), Vector2i.ZERO)
	return out


static func _make_bar_liquid_tex(scale: float) -> Texture2D:
	var baked_path: String = UiKit.DIR + "bar_liquid.png"
	if ResourceLoader.exists(baked_path):
		var baked: Image = _scaled_rgba_path(baked_path, scale)
		if baked != null:
			return _finalize_tex(baked)
	var full: Image = _scaled_rgba("bar_fill", 1.0)
	if full == null:
		return UiKit.tex("bar_fill")
	var fw: int = full.get_width()
	var fh: int = full.get_height()
	if fw <= 8 or fh <= 6:
		return _finalize_tex(full)
	var x0: int = clampi(roundi(float(fw) * 0.085), 0, fw - 2)
	var x1: int = clampi(roundi(float(fw) * 0.55), x0 + 1, fw)
	var y0: int = clampi(roundi(float(fh) * 0.28), 0, fh - 2)
	var y1: int = clampi(roundi(float(fh) * 0.72), y0 + 1, fh)
	var crop: Image = full.get_region(Rect2i(x0, y0, x1 - x0, y1 - y0))
	crop.adjust_bcs(1.22, 1.08, 0.08)
	var k: float = clampf(scale * 1.6, 0.35, 1.5)
	crop.resize(
		maxi(8, roundi(float(crop.get_width()) * k)),
		maxi(6, roundi(float(crop.get_height()) * k)),
		Image.INTERPOLATE_BILINEAR,
	)
	return _finalize_tex(crop)
