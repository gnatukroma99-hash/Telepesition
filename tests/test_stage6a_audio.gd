extends "res://tests/test_case.gd"


func test_every_effect_has_clean_deterministic_pcm() -> void:
	var lengths: Array[float] = []
	var finale_pitches: Array[float] = []
	var hashes: Dictionary = {}
	for element: Dictionary in GameData.ELEMENTS:
		ok("hit_" + str(element["id"]) in SfxBank.IDS, "element is in bank: %s" % element["id"])
	for id in SfxBank.IDS:
		var recipe: Dictionary = SfxBank.recipe(id)
		var pcm: PackedByteArray = SfxSynth.render_pcm(recipe)
		ok(pcm == SfxSynth.render_pcm(recipe), "%s is deterministic" % id)
		var key: int = hash(pcm)
		ok(not hashes.has(key), "%s is unique" % id)
		hashes[key] = true
		ok(pcm.size() >= 2400 and pcm.size() <= 72000, "%s length 50–1500 ms" % id)
		if pcm.is_empty():
			continue
		_check_shape(id, pcm)
		if id.begins_with("reveal_"):
			lengths.append(float(recipe["length"]))
			var highest: float = 0.0
			for voice: Dictionary in recipe["voices"]:
				var tone: Dictionary = voice["tone"]
				highest = maxf(highest, float(tone["hz"]))
			finale_pitches.append(highest)
	for i in range(1, lengths.size()):
		ok(lengths[i] > lengths[i - 1], "rarer fanfare is longer")
		ok(finale_pitches[i] > finale_pitches[i - 1], "rarer fanfare reaches a higher note")


func _check_shape(id: String, pcm: PackedByteArray) -> void:
	var peak: float = 0.0
	var sum: float = 0.0
	var edge: int = 0
	for i in range(0, pcm.size(), 2):
		var sample: int = pcm.decode_s16(i)
		peak = maxf(peak, absf(sample))
		sum += sample
		if i < 48 or i >= pcm.size() - 48:
			edge = maxi(edge, absi(sample))
	ok(is_finite(peak) and peak > 2000 and peak <= db_to_linear(-1.0) * 32767.0, id + " peak")
	near(sum / (pcm.size() / 2.0), 0.0, 0.07, id + " has no DC")
	eq(pcm.decode_s16(0), 0, id + " starts at zero")
	eq(pcm.decode_s16(pcm.size() - 2), 0, id + " ends at zero")
	ok(edge < peak * 0.15, id + " first and last millisecond below 15% of peak")


func test_pitch_jitter_and_player_pool() -> void:
	await _wait_ready(false)
	var players: Array[AudioStreamPlayer] = Sfx._effects
	for p in players:
		p.stop()
	Sfx._last_play.clear()
	var serial: int = Sfx._serial
	var lowest: float = 1.0
	var highest: float = 1.0
	for i in 256:
		var pitch: float = Sfx._jitter()
		lowest = minf(lowest, pitch)
		highest = maxf(highest, pitch)
	ok(lowest >= 0.92 and highest <= 1.08, "jitter stays within ±8%")
	ok(lowest < 0.94 and highest > 1.06, "jitter varies in both directions")
	Sfx.play("reveal_4", {"pitch": 1.25, "volume_db": -3.0})
	ok(players[0].pitch_scale >= 1.15 and players[0].pitch_scale <= 1.35, "jitter on requested pitch")
	near(players[0].volume_db, -3.0, 0.001, "volume option applied")
	Sfx.play("reveal_4")
	eq(Sfx._serial, serial + 1, "per-id interval rejects immediate repeats")
	players[0].stop()
	for i in Sfx.POOL_SIZE:
		Sfx.play(SfxBank.IDS[i])
		eq(Sfx._stamps[i], serial + i + 1, "first free player reused")
	Sfx.play("reveal_5")
	eq(Sfx._stamps[0], serial + Sfx.POOL_SIZE + 1, "full pool steals oldest")
	eq(Sfx._effects.size(), Sfx.POOL_SIZE, "pool stays fixed")
	for p in players:
		p.stop()


func test_button_signal_selects_one_sound_even_after_reparenting() -> void:
	await _wait_ready(false)
	var btn := Button.new()
	add_child(btn)
	remove_child(btn)
	add_child(btn)
	eq(btn.pressed.get_connections().size(), 1, "only one audio hook connected")
	Sfx._last_play.clear()
	btn.pressed.emit()
	ok(Sfx._last_play.has("tap") and not Sfx._last_play.has("tab"), "regular button has one tap")
	Sfx._last_play.clear()
	btn.theme_type_variation = &"NavButton"
	btn.pressed.emit()
	ok(Sfx._last_play.has("tab") and not Sfx._last_play.has("tap"), "NavBar button has one tab")
	btn.queue_free()


func test_override_wins_and_cache_repairs_bad_pcm() -> void:
	var dir: String = "user://stage6a_test_%d" % Time.get_ticks_usec()
	var recipe: Dictionary = SfxBank.recipe("tap")
	var path: String = "res://assets/sfx/tap.ogg"
	var fallback: Callable = func(_path: String) -> AudioStream: return null
	var cold: Dictionary = SfxRender.load_audio(path, recipe, Callable(), fallback, dir)
	eq(cold.get("source"), "render", "first load renders")
	var warm: Dictionary = SfxRender.load_audio(path, recipe, Callable(), fallback, dir)
	eq(warm.get("source"), "cache", "second load hits PCM cache")
	var wav: AudioStreamWAV = cold["stream"]
	var cached: AudioStreamWAV = warm["stream"]
	ok(wav.data == cached.data, "cache preserves exact samples")
	var replacement := AudioStreamOggVorbis.new()
	var probe: Callable = func(ogg: String) -> AudioStream:
		eq(ogg, path, "look up exact override path")
		return replacement
	var override: Dictionary = SfxRender.load_audio(path, recipe, Callable(), probe, dir)
	eq(override.get("source"), "ogg", "override beats even existing cache")
	ok(override.get("stream") == replacement, "supplied override is used")
	for file in DirAccess.get_files_at(dir):
		var pcm_path: String = dir.path_join(file)
		var handle := FileAccess.open(pcm_path, FileAccess.READ_WRITE)
		handle.seek(handle.get_length() - 1)
		handle.store_8(1)
		handle.close()
		var repaired: Dictionary = SfxRender.load_audio(path, recipe, Callable(), fallback, dir)
		eq(repaired.get("source"), "render", "same-size corruption does not pass cache check")
		var repaired_again: Dictionary = SfxRender.load_audio(path, recipe, Callable(), fallback, dir)
		eq(repaired_again.get("source"), "cache", "broken file was replaced")
		DirAccess.remove_absolute(pcm_path)
	DirAccess.remove_absolute(dir)


func test_music_crossfade_and_settings() -> void:
	var previous: bool = Settings.music
	_music_enabled(true)
	Sfx.play_music("home")
	await _wait_ready(true)
	if Sfx._tracks.size() != 2:
		_music_enabled(previous)
		await _stop_audio()
		return
	Sfx._step_fade(Sfx._fade_start + 1000000)
	Sfx.play_music("battle")
	var battle: int = Sfx._slots.find("battle")
	var home: int = Sfx._slots.find("home")
	ok(battle >= 0 and home >= 0, "both slots play during crossfade")
	if battle >= 0 and home >= 0:
		var start: int = Sfx._fade_start
		Sfx._step_fade(start + 500000)
		near(Sfx._levels[battle], sqrt(0.5), 0.004, "incoming gain after half a second")
		near(Sfx._levels[home], sqrt(0.5), 0.004, "outgoing gain after half a second")
		Sfx._step_fade(start + 999999)
		ok(Sfx._music[home].playing, "old player still on just before one second")
		Sfx._step_fade(start + 1000000)
		ok(not Sfx._music[home].playing, "old player stops at one second")
		near(Sfx._levels[battle], 1.0, 0.001, "new player at full gain after one second")
	_music_enabled(false)
	Sfx.play_music("home")
	for player: AudioStreamPlayer in Sfx._music:
		ok(not player.playing, "music off stops player immediately")
	_music_enabled(true)
	ok("home" in Sfx._slots, "music on starts the latest requested mood")
	_music_enabled(previous)
	await _stop_audio()


func _wait_ready(music: bool) -> void:
	Sfx.prepare_audio()
	var deadline: int = Time.get_ticks_msec() + 12000
	while Time.get_ticks_msec() < deadline:
		if Sfx._bank.size() == SfxBank.IDS.size() and (not music or Sfx._tracks.size() == 2):
			return
		await get_tree().process_frame
	ok(false, "worker jobs finish in time")


func _stop_audio() -> void:
	Sfx.stop_playback()
	await get_tree().create_timer(0.1).timeout


func _music_enabled(on: bool) -> void:
	Settings.music = on
	Settings.apply_audio()
	Settings.changed.emit("music")
