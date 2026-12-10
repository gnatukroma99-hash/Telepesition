extends "res://__smoke/smoke_base.gd"
## Stage 1 screenshots (real renderer): Супердом with the team block, lab preview, battle result, trials.

var out_dir: String = ""


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			out_dir = a.substr(8)
	var main = await spawn_main()
	await wait(1.0)
	await shot("s1_home")
	main._show_tab("summon")
	await wait(0.5)
	await shot("s1_lab")
	main._show_tab("supremes")
	await wait(0.5)
	await shot("s1_trials")
	Engine.time_scale = 8.0
	main._show_tab("campaign")
	await wait(0.3)
	var arena_scr: ScreenBase = main.get_screen("campaign")
	if arena_scr != null and arena_scr.has_method("start_campaign_battle"):
		arena_scr.call("start_campaign_battle")
	await wait(0.5)
	if main.arena != null:
		await autoplay(main.arena)
	Engine.time_scale = 1.0
	await wait(0.8)
	await shot("s1_arena_result")
	finish()


func shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	img.save_png(out_dir.path_join(shot_name + ".png"))
	print("SMOKE pass: shot ", shot_name)
