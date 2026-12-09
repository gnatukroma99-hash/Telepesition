extends "res://__smoke/smoke_base.gd"

var _out_dir: String = ""


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			_out_dir = arg.substr(8)
	GameData.new_game()
	GameData.afk.auto_battle = false
	GameData.skip_tutorial()
	GameData.claim_daily_gift()
	Settings.set_fullscreen(false)
	Settings.set_graphics_3d(false)
	Settings.set_battle_speed(1)
	Settings.set_reduce_shake(true)
	var main: Control = await spawn_main()
	var hero: Dictionary = GameData.make_founder_instance(GameData.FOUNDERS[0])
	var foe: Dictionary = GameData.make_founder_instance(GameData.FOUNDERS[4])
	main._launch_arena_battle([hero], [foe])
	await frames(8)
	for use_3d: bool in [false, true]:
		Settings.set_graphics_3d(use_3d)
		await frames(6)
		for compact: bool in [false, true]:
			Platform.force_phone(compact)
			UiWindow.set_override(compact, 1.5 if compact else 1.0)
			UiWindow.set_safe_area_override(Vector4i(76, 0, 76, 0) if compact else Vector4i.ZERO)
			get_window().size = Vector2i(1600, 720) if compact else Vector2i(1280, 820)
			await frames(6)
			for phase: String in ["day", "night"]:
				Settings.set_value("time_mode", phase)
				GameData.day_phase = phase
				await _capture(main, hero, foe, compact, use_3d, phase)
	Portraits.clear()
	ParticlePresets.clear_caches()
	await frames(4)
	Platform.clear_force()
	UiWindow.clear_override()
	finish()


func _capture(
	main: Control, hero: Dictionary, foe: Dictionary, compact: bool, use_3d: bool, phase: String
) -> void:
	var arena: BattleArena = main.arena
	arena.start_battle([hero], [foe])
	await frames(8)
	arena._presenting = true
	arena._disp_hp = {"pl": int(arena.pl_team[0]["hp"]), "en": int(arena.en_team[0]["hp"])}
	var miss: bool = phase == "night"
	var ev: Dictionary = {
		"type": "miss" if miss else "hit", "actor": "pl", "target": "en", "phase": "skill",
		"dmg": 5, "crit": true, "text": "Чуть-чуть мимо!" if miss else "Критическое попадание!",
	}
	var quip: Dictionary = {
		"index": 0, "side": "pl" if miss else "en", "text": "Ещё разочек!" if miss else "Ой!",
	}
	var sk: Dictionary = {"id": "hoof", "n": "Удар копытцем", "e": -1, "k": "p", "pw": 45}
	await arena._presenter.play_events([ev], {"pl": sk}, quip)
	await wait(0.15)
	var bubble: QuipBubble = arena._presenter.quip_bubbles[quip["side"]]
	check(bubble.visible, "bubble visible in capture")
	for plate: Control in [arena.pl_plate, arena.en_plate]:
		check(not bubble.get_global_rect().intersects(plate.get_global_rect()), "bubble avoids HP")
	await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
	var tag: String = "%s_%sd_%s" % ["compact" if compact else "normal", 3 if use_3d else 2, phase]
	check(image.save_png(_out_dir.path_join("stage6g_quips_" + tag + ".png")) == OK, tag)
	arena._clear_disp_hp()
	arena._presenter.clear_quips()
