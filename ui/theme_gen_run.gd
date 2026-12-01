extends SceneTree
## Headless runner that regenerates ui/theme.tres and ui/theme_light.tres.
## Usage:
##   Godot_v4.3-stable_win64_console.exe --headless --path . --script res://ui/theme_gen_run.gd

const THEME_GEN_SCRIPT: GDScript = preload("res://ui/theme_gen.gd")


func _initialize() -> void:
	var gen: ProgrammaticTheme = THEME_GEN_SCRIPT.new()
	gen._run()
	quit(0)
