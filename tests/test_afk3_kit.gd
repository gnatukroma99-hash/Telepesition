extends "res://tests/test_case.gd"
## AFK-3 phase 1: the UI kit cut from R16 (UiKit) and the app icon files.


func test_every_piece_loads_with_mipmaps() -> void:
	for piece: String in UiKit.PIECES:
		var t: Texture2D = UiKit.tex(piece)
		ok(t != null, "%s loads" % piece)
		if t != null:
			ok(t.get_image().has_mipmaps(), "%s has mipmaps" % piece)
	ok(UiKit.tex("nope") == null, "unknown piece")
	for piece: String in UiKit.MARGINS:
		ok(piece in UiKit.PIECES, "%s margins belong to a piece" % piece)
		var m: Array = UiKit.margins(piece)
		var t2: Texture2D = UiKit.tex(piece)
		var middle: bool = m[0] + m[2] < t2.get_width() and m[1] + m[3] < t2.get_height()
		ok(middle, "%s margins leave a middle" % piece)


func test_frames_icons_and_boxes() -> void:
	var seen: Array = []
	for rar in range(1, 6):
		var f: Texture2D = UiKit.rarity_frame(rar)
		ok(f != null and not f in seen, "rarity %d has its own frame" % rar)
		seen.append(f)
	eq(UiKit.rarity_frame(0), UiKit.rarity_frame(1), "below range = Обычный")
	eq(UiKit.rarity_frame(9), UiKit.rarity_frame(5), "above range = Высший")
	for id: String in AfkRules.CURRENCIES:
		ok(UiKit.currency_icon(str(id)) != null, "%s has an icon" % id)
	ok(UiKit.currency_icon("nope") == null, "unknown currency")
	var full: StyleBoxTexture = UiKit.box("btn_gold", 1.0)
	eq(full.texture_margin_left, 36.0, "full-size margins")
	var half: StyleBoxTexture = UiKit.box("btn_gold", 0.5)
	eq(half.texture_margin_left, 18.0, "half-size margins")
	eq(half.texture.get_width(), roundi(UiKit.tex("btn_gold").get_width() * 0.5), "half-size texture")
	eq(UiKit.box("btn_gold", 0.5).texture, half.texture, "scaled textures are cached")
	var quarter: StyleBoxTexture = UiKit.box("btn_gold", 0.25)
	eq(quarter.texture.get_width(), roundi(334 * 0.25), "scaling never shrinks the source piece")
	eq(UiKit.tex("btn_gold").get_image().get_width(), 334, "the source piece keeps its size")
	eq(UiKit.box("panel_parchment", 0.5, 12.0).content_margin_left, 12.0, "explicit content inset")
	var n: NinePatchRect = UiKit.nine("ribbon", 0.25)
	eq(n.patch_margin_left, roundi(150 * 0.25), "nine-patch margins follow the scale")
	n.free()
	var r: TextureRect = UiKit.icon_rect("icon_crystal", 40.0)
	eq(r.custom_minimum_size, Vector2(40, 40), "icon rect size")
	r.free()


func test_app_icon_files() -> void:
	var files: Array[String] = [
		"icon_192.png", "icon_256.png", "icon_foreground_432.png", "icon_background_432.png",
	]
	for f: String in files:
		ok(load("res://assets/app_icon/" + f) is Texture2D, "%s imported" % f)
	var fg: Image = (load("res://assets/app_icon/icon_foreground_432.png") as Texture2D).get_image()
	eq(fg.get_size(), Vector2i(432, 432), "adaptive foreground size")
	near(fg.get_pixel(4, 4).a, 0.0, 0.01, "foreground is clear outside the badge")
	ok(fg.get_pixel(216, 216).a > 0.99, "badge in the middle")
	var legacy: Image = (load("res://assets/app_icon/icon_192.png") as Texture2D).get_image()
	near(legacy.get_pixel(0, 0).a, 0.0, 0.01, "rounded corners are clear")
