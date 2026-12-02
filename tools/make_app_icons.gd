extends SceneTree
## Android launcher icons from res://icon.svg (stage 7). Run from the project folder:
##   Godot_v4.3-stable_win64_console.exe --headless --path . --script res://tools/make_app_icons.gd
## Writes assets/app_icon/:
##   icon_192.png - the whole icon (legacy launchers, Android 7 and older);
##   icon_background_432.png - the gradient, full bleed (the launcher cuts its own shape);
##   icon_foreground_432.png - the character on transparency, inside the 66 dp safe circle.

const SRC: String = "res://icon.svg"
const OUT_DIR: String = "res://assets/app_icon"
const ADAPTIVE: int = 432
## The character spans y 12.5..110.5 and x 29.5..98.5 in the 128 px icon; its centre and the
## scale that keeps it inside the safe circle (264 px of 432) with a small margin.
const ART_CENTER: Vector2 = Vector2(64.0, 61.5)
const ART_SCALE: float = 2.5


func _initialize() -> void:
	var svg: String = FileAccess.get_file_as_string(SRC)
	if svg.is_empty():
		push_error("make_app_icons: cannot read " + SRC)
		quit(1)
		return
	var defs_from: int = svg.find("<defs>")
	var defs_to: int = svg.find("</defs>") + "</defs>".length()
	var body: String = svg.substr(defs_to, svg.rfind("</svg>") - defs_to)
	var bg_from: int = body.find("<rect")
	var bg_to: int = body.find("/>", bg_from) + 2
	if defs_from < 0 or bg_from < 0:
		push_error("make_app_icons: unexpected icon.svg layout")
		quit(1)
		return
	var defs: String = svg.substr(defs_from, defs_to - defs_from)
	var art: String = body.substr(0, bg_from) + body.substr(bg_to)
	var head: String = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 %d %d">'
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var ok: bool = true
	ok = _save(svg, 192.0 / 128.0, OUT_DIR + "/icon_192.png", 192) and ok
	var bg: String = (
		head % [128, 128] + defs + '<rect width="128" height="128" fill="url(#g)"/></svg>'
	)
	ok = _save(bg, float(ADAPTIVE) / 128.0, OUT_DIR + "/icon_background_432.png", ADAPTIVE) and ok
	var half: float = float(ADAPTIVE) * 0.5
	var fg: String = (
		head % [ADAPTIVE, ADAPTIVE]
		+ defs
		+ (
			'<g transform="translate(%s %s) scale(%s) translate(%s %s)">'
			% [half, half, ART_SCALE, -ART_CENTER.x, -ART_CENTER.y]
		)
		+ art
		+ "</g></svg>"
	)
	ok = _save(fg, 1.0, OUT_DIR + "/icon_foreground_432.png", ADAPTIVE) and ok
	quit(0 if ok else 1)


func _save(svg_text: String, scale: float, path: String, want: int) -> bool:
	var img: Image = Image.new()
	var err: Error = img.load_svg_from_string(svg_text, scale)
	if err != OK or img.get_width() != want or img.get_height() != want:
		push_error("make_app_icons: %s -> err %d, %dx%d" % [path, err, img.get_width(), img.get_height()])
		return false
	err = img.save_png(path)
	if err != OK:
		push_error("make_app_icons: cannot write %s (%d)" % [path, err])
		return false
	print("make_app_icons: %s %dx%d" % [path, want, want])
	return true
