extends "res://__smoke/smoke_base.gd"


func _ready() -> void:
	Sfx.prepare_audio()
	Sfx.play("tap")
	var ready_start: int = Time.get_ticks_msec()
	while Sfx._tracks.size() < 2 and Time.get_ticks_msec() - ready_start < 12000:
		await get_tree().process_frame
	check(Sfx._last_play.has("tap"), "first tap queued and played")
	check(Sfx._bank.size() == SfxBank.IDS.size() and Sfx._tracks.size() == 2, "workers ready")
	if Sfx._bank.size() != SfxBank.IDS.size() or Sfx._tracks.size() != 2:
		await _finish_audio()
		return
	var sfx_usec: int = 0
	var ui_usec: int = 0
	var longest_usec: int = 0
	for id in SfxBank.IDS:
		var serial: int = Sfx._serial
		Sfx.play(id)
		check(Sfx._serial == serial + 1, "%s through SFX pool" % id)
		var clip: Dictionary = Sfx._bank[id]
		var usec: int = int(clip["usec"])
		sfx_usec += usec
		longest_usec = maxi(longest_usec, usec)
		if id in Sfx.UI_IDS:
			ui_usec += usec
	print("SMOKE timing: effects %.2f ms; tap+tab %.2f ms; slowest %.2f ms (%s)" % [
		sfx_usec / 1000.0, ui_usec / 1000.0, longest_usec / 1000.0, Sfx._bank["tap"]["source"],
	])
	for slot in SfxMusic.SLOTS:
		var track: Dictionary = Sfx._tracks[slot]
		print("SMOKE timing: %s %.2f ms (%s)" % [slot, float(track["usec"]) / 1000.0, track["source"]])
	await wait(1.08)
	check("home" in Sfx._slots, "home running")
	Sfx.play_music("battle")
	check("home" in Sfx._slots and "battle" in Sfx._slots, "crossfade home to battle starts")
	await wait(1.08)
	var battle: int = Sfx._slots.find("battle")
	check(battle >= 0 and "home" not in Sfx._slots, "battle alone after crossfade")
	if battle < 0:
		await _finish_audio()
		return
	var player: AudioStreamPlayer = Sfx._music[battle]
	Sfx.notification(NOTIFICATION_APPLICATION_PAUSED)
	check(player.stream_paused, "application pause pauses music")
	await wait(0.15)
	Sfx.notification(NOTIFICATION_APPLICATION_RESUMED)
	check(not player.stream_paused and Sfx._levels[battle] == 0.0, "resume begins muted")
	await wait(0.35)
	check(Sfx._levels[battle] > 0.2 and Sfx._levels[battle] < 0.9, "resume fades in")
	Sfx.play_music("home")
	await wait(1.08)
	check("home" in Sfx._slots and "battle" not in Sfx._slots, "returns to home")
	await _finish_audio()


func _finish_audio() -> void:
	Sfx.stop_playback()
	await wait(0.1)
	finish()
