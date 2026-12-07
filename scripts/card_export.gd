class_name CardExport
extends RefCounted
## Saves a rendered pet card as PNG: always to user://cards/, and on Android also to the phone's
## Pictures/Telepuztopia folder so the card shows up in the gallery (best effort: older phones
## without storage access keep only the copy inside the game folder).

const DIR: String = "user://cards"
const GALLERY_FOLDER: String = "Telepuztopia"
## The card image size (portrait 5:7).
const SIZE: Vector2i = Vector2i(720, 1008)


## "card_<uid>_YYYYMMDD_HHMMSS.png" (ASCII only: the pet's own name may be Cyrillic).
static func file_name(uid: int, stamp: Dictionary) -> String:
	return "card_%d_%04d%02d%02d_%02d%02d%02d.png" % [
		uid, int(stamp.get("year", 2000)), int(stamp.get("month", 1)), int(stamp.get("day", 1)),
		int(stamp.get("hour", 0)), int(stamp.get("minute", 0)), int(stamp.get("second", 0)),
	]


## {"ok": bool, "path": user:// path or "", "gallery": gallery path or ""}.
static func save(image: Image, uid: int, stamp: Dictionary = {}) -> Dictionary:
	var out: Dictionary = {"ok": false, "path": "", "gallery": ""}
	if image == null or image.is_empty():
		return out
	var when: Dictionary = stamp if not stamp.is_empty() else Time.get_datetime_dict_from_system()
	var file: String = file_name(uid, when)
	DirAccess.make_dir_recursive_absolute(DIR)
	var path: String = DIR.path_join(file)
	if image.save_png(path) != OK:
		return out
	out["ok"] = true
	out["path"] = path
	var gallery: String = gallery_dir()
	if gallery != "":
		DirAccess.make_dir_recursive_absolute(gallery)
		var g_path: String = gallery.path_join(file)
		if image.save_png(g_path) == OK:
			out["gallery"] = g_path
	return out


## The phone gallery folder (Android only), else "".
static func gallery_dir() -> String:
	if OS.get_name() != "Android":
		return ""
	var pictures: String = OS.get_system_dir(OS.SYSTEM_DIR_PICTURES)
	return "" if pictures == "" else pictures.path_join(GALLERY_FOLDER)


## Desktop only: opens the cards folder in the file manager (false elsewhere or on failure).
static func can_open_folder() -> bool:
	return OS.get_name() in ["Windows", "macOS", "Linux", "FreeBSD"]


static func open_folder() -> bool:
	if not can_open_folder():
		return false
	DirAccess.make_dir_recursive_absolute(DIR)
	return OS.shell_open(ProjectSettings.globalize_path(DIR)) == OK
