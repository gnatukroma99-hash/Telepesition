extends "res://tests/test_case.gd"

const MAIN: PackedScene = preload("res://scenes/Main.tscn")
const CRIT: Dictionary = {
	"type": "hit", "actor": "pl", "target": "en", "phase": "skill", "dmg": 5,
	"crit": true, "mult": 1.0, "text": "Критическое попадание!",
}
const QUIP: Dictionary = {"index": 0, "side": "en", "text": "Ой!", "trigger": "crit"}


class SilentQuips:
	extends BattleQuips

	func next_turn(events: Array) -> Dictionary:
		super.next_turn(events)
		return {}


func _wall_until(until_usec: int) -> void:
	while Time.get_ticks_usec() < until_usec:
		await get_tree().process_frame


func _frames(count: int = 4) -> void:
	for i in count:
		await get_tree().process_frame


func _arena(use_3d: bool = false, compact: bool = false) -> BattleArena:
	Settings.set_graphics_3d(use_3d)
	var arena: BattleArena = BattleArena.new()
	arena.size = Vector2(1100.0, 700.0)
	add_child(arena)
	arena.init_arena(null)
	arena.set_compact(compact)
	return arena


func _duel(arena: BattleArena, practice: bool = false) -> void:
	GameData.afk.auto_battle = false
	var hero: Dictionary = with_passives(founder(4))
	var foe: Dictionary = with_passives(founder(1))
	arena.start_battle([hero], [foe], practice)
	for fighter: Dictionary in [arena.pl_team[0], arena.en_team[0]]:
		fighter["max"] = 90
		fighter["hp"] = 90
		fighter["st"] = [180, 55, 55, 55, 50]
		fighter["skills"] = [{
			"id": "hoof", "n": "Удар копытцем", "e": -1, "k": "p", "pw": 45, "acc": 100,
			"st": "freeze", "ch": 1.0,
		}]
	arena._rng.seed = 6262
	arena._quips.begin(91)
	arena._refresh_stage()
	arena._refresh_moves()


func test_bubble_wall_timing_at_all_speeds_and_no_input() -> void:
	var host: Control = Control.new()
	host.size = Vector2(1000, 700)
	add_child(host)
	var bubble: QuipBubble = QuipBubble.new()
	host.add_child(bubble)
	var follow: Callable = func() -> Vector2: return Vector2(450, 350)
	for speed: float in [1.0, 2.0, 5.0]:
		Engine.time_scale = speed
		bubble.say("Ещё разочек!", speed > 1.0, follow, [])
		var t0: int = Time.get_ticks_usec()
		await _wall_until(t0 + 160_000)
		ok(bubble.visible and bubble.modulate.a > 0.99, "pops in and holds at speed %s" % speed)
		ok(bubble.font_size >= 18, "bold legible text at every size")
		var saw_fade: bool = false
		while Time.get_ticks_usec() < t0 + 820_000:
			await get_tree().process_frame
			if bubble.visible and bubble.modulate.a > 0.0 and bubble.modulate.a < 0.95:
				saw_fade = true
				break
		ok(saw_fade, "fades at speed %s" % speed)
		await _wall_until(t0 + 860_000)
		await get_tree().process_frame
		ok(not bubble.visible and not bubble.is_processing(), "stops at speed %s" % speed)
	eq(bubble.mouse_filter, Control.MOUSE_FILTER_IGNORE, "bubble never blocks a tap")
	eq(bubble.focus_mode, Control.FOCUS_NONE, "bubble never steals focus")
	Engine.time_scale = 1.0
	host.queue_free()
	await _frames()


func test_scripted_crit_tracks_hit_side_in_2d_3d_normal_compact() -> void:
	var old_3d: bool = Settings.graphics_3d
	for use_3d: bool in [false, true]:
		for compact: bool in [false, true]:
			var arena: BattleArena = _arena(use_3d, compact)
			_duel(arena)
			await _frames()
			var presenter: BattlePresenter = arena._presenter
			var bubble: QuipBubble = presenter.quip_bubbles["en"]
			var pool_id: int = bubble.get_instance_id()
			arena._presenting = true
			arena._disp_hp = {"pl": 90, "en": 90}
			arena.en_team[0]["hp"] = 0
			ok(await presenter.play_events([CRIT], {"pl": skill("hoof")}, QUIP), "crit played")
			eq(presenter.quip_count, 1, "bubble shown even when later events will KO the fighter")
			ok(bubble.visible and bubble.text == "Ой!", "scripted crit is over the hit side")
			var anchor: Vector2 = presenter._quip_anchor("en", 0)
			ok(bubble.get_global_rect().get_center().distance_to(anchor) < 170.0, "follows head")
			for plate: Control in [arena.pl_plate, arena.en_plate]:
				ok(not bubble.get_global_rect().intersects(plate.get_global_rect()), "avoids HP")
			if not use_3d:
				var top: float = arena.fighter_stage_rect("en").position.y
				var limit_y: float = arena.stage.global_position.y + maxf(top, bubble.size.y + 8.0)
				ok(bubble.get_global_rect().end.y <= limit_y + 1.0, "above silhouette within stage")
			arena.en_team[0]["hp"] = 90
			arena._clear_disp_hp()
			presenter.show_quip(QUIP)
			eq(bubble.get_instance_id(), pool_id, "reuses the same bubble")
			eq(presenter.quip_bubbles.size(), 2, "exactly two pooled bubbles")
			arena.queue_free()
			await _frames()
	Settings.set_graphics_3d(old_3d)


func test_lethal_hit_pause_tab_end_and_restart_clear_bubbles() -> void:
	var old_3d: bool = Settings.graphics_3d
	var arena: BattleArena = _arena()
	_duel(arena)
	await _frames()
	arena._presenting = true
	arena._disp_hp = {"pl": 180, "en": 5}
	arena.en_team[0]["hp"] = 0
	await arena._presenter.play_events([CRIT], {"pl": skill("hoof")}, QUIP)
	eq(arena._presenter.quip_count, 0, "lethal crit skips the KO fighter")
	arena._clear_disp_hp()
	_duel(arena, true)
	var bubble: QuipBubble = arena._presenter.quip_bubbles["en"]
	var pool_id: int = bubble.get_instance_id()
	ok(arena._presenter.show_quip(QUIP), "practice supports speech")
	arena.set_app_paused(true)
	ok(not bubble.visible, "pause clears speech immediately")
	ok(not arena._presenter.show_quip(QUIP), "cannot speak during app pause")
	arena.set_app_paused(false)
	arena._presenter.show_quip(QUIP)
	arena.hide()
	ok(not bubble.visible, "tab hide clears speech immediately")
	arena.show()
	arena._presenter.show_quip(QUIP)
	arena.surrender()
	ok(not bubble.visible, "surrender clears speech")
	_duel(arena)
	eq(arena._quips.turn, 0, "new battle resets the quip cooldown")
	eq(bubble.get_instance_id(), pool_id, "pool persists between battles")
	arena.queue_free()
	await _frames()
	Settings.set_graphics_3d(old_3d)


func test_autoplay_cooldown_practice_and_unchanged_seeded_battle() -> void:
	var old_3d: bool = Settings.graphics_3d
	var old_speed: int = Settings.battle_speed
	Settings.set_battle_speed(2)
	var visible_result: Dictionary = await _autoplay(false, false, false)
	var silent_result: Dictionary = await _autoplay(false, false, true)
	eq(visible_result, silent_result, "same battle seed gives same result and final RNG state")
	await _autoplay(true, true, false)
	Settings.set_graphics_3d(old_3d)
	Settings.set_battle_speed(old_speed)


func _autoplay(use_3d: bool, practice: bool, silent: bool) -> Dictionary:
	var arena: BattleArena = _arena(use_3d)
	_duel(arena, practice)
	if silent:
		arena._quips = SilentQuips.new()
		arena._quips.begin(91)
	var spoke: Array[int] = []
	arena._presenter.quip_shown.connect(func(_side: String, _text: String) -> void:
		spoke.append(arena._quips.turn)
	)
	await _frames()
	var turns: int = 0
	while not arena.over and turns < 35:
		turns += 1
		arena._on_player_skill(0)
		arena._trigger_fast_forward()
		var began: int = Time.get_ticks_msec()
		while arena.busy and not arena.over and Time.get_ticks_msec() - began < 12000:
			await get_tree().process_frame
		if arena.busy and not arena.over:
			break
	ok(arena.over, "autoplay completes in %sD (practice=%s)" % [3 if use_3d else 2, practice])
	eq(arena._quips.turn, turns, "exactly one next_turn per resolved turn")
	ok(spoke.size() <= ceili(float(turns) / 3.0), "bubble count <= ceil(turns / 3)")
	ok(silent or spoke.size() > 0, "real battle emits bubbles")
	for i in range(1, spoke.size()):
		ok(spoke[i] - spoke[i - 1] >= 3, "at least three turns between bubbles")
	for bubble: QuipBubble in arena._presenter.quip_bubbles.values():
		ok(not bubble.visible, "finished battle clears bubbles")
	var result: Dictionary = {
		"hp_pl": arena.pl_team[0]["hp"], "hp_en": arena.en_team[0]["hp"],
		"rng": arena._rng.state, "turns": turns,
	}
	info("quip autoplay %sD practice=%s silent=%s: %d turns / %d bubbles" % [
		3 if use_3d else 2, practice, silent, turns, spoke.size(),
	])
	arena.queue_free()
	await _frames()
	return result


func test_ultimate_turn_counts_once_and_never_speaks() -> void:
	var old_3d: bool = Settings.graphics_3d
	var arena: BattleArena = _arena()
	var hero: Dictionary = with_passives(GameData.make_supreme_demo("4_7_4"))
	arena.start_battle([hero], [with_passives(founder(1))], true)
	arena.en_team[0]["max"] = 10000
	arena.en_team[0]["hp"] = 10000
	arena._quips.begin(91)
	await _frames()
	await arena._on_player_skill(BattleRules.ULT_ACTION)
	eq(arena._quips.turn, 1, "ultimate turn also advances quip rules exactly once")
	eq(arena._presenter.quip_count, 0, "no quips during ultimate or its followups")
	arena.queue_free()
	await _frames()
	Settings.set_graphics_3d(old_3d)


func test_season_sky_yard_banner_refresh_and_compact_fold() -> void:
	var old_month: int = Season.month_override
	var old_3d: bool = Settings.graphics_3d
	var old_size: Vector2i = get_window().size
	Settings.set_graphics_3d(false)
	GameData.skip_tutorial()
	GameData.claim_daily_gift()
	Season.month_override = 12
	var main: Control = MAIN.instantiate()
	add_child(main)
	await _frames()
	var yard: YardCard = main.get_screen("home").get_node("Content/YardCard")
	var sky: ShaderMaterial = main.sky_rect.material
	for month: int in [12, 6]:
		Season.month_override = month
		main._apply_sky()
		yard.set_home_active(true)
		var expected: float = 1.0 if month == 12 else 0.0
		eq(float(sky.get_shader_parameter("snow")), expected, "main sky follows month")
		eq(float(yard._material.get_shader_parameter("snow")), expected, "yard follows month")
	var lab: ScreenBase = main.get_screen("summon")
	for compact: bool in [false, true]:
		Platform.force_phone(compact)
		UiWindow.set_override(compact, 1.5 if compact else 1.0)
		get_window().size = Vector2i(1600, 720) if compact else Vector2i(1280, 820)
		for month: int in [10, 12, 6]:
			Season.month_override = month
			main._show_tab("home")
			main._show_tab("summon")
			await _frames(8)
			var banner: SeasonBanner = lab._season_banner
			var season: String = Season.current()
			eq(banner.visible, month != 6, "banner hides in June")
			eq(banner.title_label.text, Season.title(season), "season title on show")
			eq(banner.hint_label.text, Season.hint(season), "season hint on show")
			if month != 6:
				ok(banner._icon.texture != null, "season has a drawn icon")
				ok(banner.tooltip_text.contains(Season.hint(season)), "tooltip keeps complete hint")
			if compact:
				eq(
					banner.hint_label.autowrap_mode, TextServer.AUTOWRAP_OFF,
					"compact season stays single-line"
				)
				ok(not banner.hint_label.visible, "compact season shows the title and the days only")
				if month != 6:
					ok(banner.size.y <= 48.0, "compact season stays slim (%.1f)" % banner.size.y)
				var btn: Control = lab._btn_x10
				ok(btn.get_global_rect().end.y <= main.nav_bar.global_position.y + 1.0,
					"season does not push summon below the phone fold")
				ok(btn.size.y >= 56.0, "summon touch target preserved")
	main.queue_free()
	await _frames()
	Season.month_override = old_month
	Settings.set_graphics_3d(old_3d)
	UiWindow.clear_override()
	Platform.clear_force()
	get_window().size = old_size
