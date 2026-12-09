extends Node
## Check harness only: check.ps1 makes this the first autoload of its windowed runs (winrun and
## shots). Godot clamps a new window onto the screen, so those runs start as a 1x1 no-focus window
## pushed into the bottom-right corner; here, before any other script runs, the window gets the
## project's size and moves far off-screen. Rendering and viewport screenshots work the same, and
## the window never covers the desktop, takes the focus or catches the user's cursor.

const PARK := Vector2i(-20000, -20000)


func _enter_tree() -> void:
	var w: int = int(ProjectSettings.get_setting("display/window/size/window_width_override", 0))
	var h: int = int(ProjectSettings.get_setting("display/window/size/window_height_override", 0))
	if w <= 0 or h <= 0:
		w = int(ProjectSettings.get_setting("display/window/size/viewport_width", 1280))
		h = int(ProjectSettings.get_setting("display/window/size/viewport_height", 820))
	# Park first: growing in the corner would show a strip of the window for a moment.
	DisplayServer.window_set_position(PARK)
	DisplayServer.window_set_size(Vector2i(w, h))
