extends "res://__smoke/smoke_base.gd"
## Windowed (real renderer) screenshots for visual review. Saves PNGs to the --shots=<dir> user arg.

var out_dir: String = ""


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			out_dir = a.substr(8)
	var main = await spawn_main()
	await wait(1.2)
	await shot("s0_home_night")
	main._toggle_night()
	await wait(0.5)
	await shot("s0_home_day")
	main._toggle_night()
	main._show_tab("campaign")
	await wait(0.8)
	var marker := ColorRect.new()  # red dot = exact target point of pop_text
	marker.color = Color.RED
	marker.size = Vector2(6, 6)
	marker.position = Vector2(637, 297)
	get_tree().root.add_child(marker)
	main.fx.pop_text(Vector2(640, 300), "-123", Color.WHITE, true)
	await frames(2)
	await shot("s0_arena_poptext")
	main.fx.show_mega_seal("ЛЕГЕНДАРКА: Проверка!", Color("#f59e0b"))
	await wait(0.08)
	await shot("s0_cutin_early")
	await wait(0.35)
	await shot("s0_cutin_mid")
	finish()


func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	img.save_png(out_dir.path_join(name + ".png"))
	print("SMOKE pass: shot ", name)
