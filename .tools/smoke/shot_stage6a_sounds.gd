extends "res://__smoke/smoke_base.gd"

const SHEET_SIZE := Vector2i(1552, 1018)
const BINS: int = 344


func _ready() -> void:
	Sfx.prepare_audio(false)
	var out: String = "user://shots"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			out = arg.trim_prefix("--shots=")
	var sounds: String = out.path_join("sounds")
	check(DirAccess.make_dir_recursive_absolute(sounds) == OK, "sound export directory")
	var deadline: int = Time.get_ticks_msec() + 12000
	while Time.get_ticks_msec() < deadline and Sfx._tracks.size() < 2:
		await get_tree().process_frame
	if Sfx._tracks.size() < 2 or Sfx._bank.size() != SfxBank.IDS.size():
		check(false, "all waveforms ready")
		finish()
		return
	var cards: Array[Dictionary] = []
	for id in SfxBank.IDS:
		cards.append(_export(id, Sfx._bank[id], SfxBank.recipe(id), sounds))
	for slot in SfxMusic.SLOTS:
		cards.append(_export(slot, Sfx._tracks[slot], SfxMusic.recipe(slot), sounds))

	var viewport := SubViewport.new()
	viewport.size = SHEET_SIZE
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	var sheet := Sheet.new()
	sheet.cards = cards
	viewport.add_child(sheet)
	await RenderingServer.frame_post_draw
	var image: Image = viewport.get_texture().get_image()
	check(image.save_png(out.path_join("stage6a_sounds.png")) == OK, "saved waveform sheet")
	finish()


func _export(id: String, loaded: Dictionary, recipe: Dictionary, folder: String) -> Dictionary:
	var wav: AudioStreamWAV = loaded["stream"] as AudioStreamWAV
	if wav == null:
		# The sheet always documents the built-in patches, even with a local Ogg replacement.
		var rate: int = int(recipe.get("rate", SfxSynth.RATE))
		wav = SfxSynth.stream(SfxSynth.render_pcm(recipe), rate, bool(recipe.get("loop", false)))
	check(wav.save_to_wav(folder.path_join(id + ".wav")) == OK, id + ".wav")
	var stats: Dictionary = _measure(wav, id)
	print("SMOKE stat: %s %d ms, peak %.2f dBFS, RMS %.2f dBFS, ZCR %.0f/s, edge %d/%d, seam %d" % [
		id, roundi(float(stats["seconds"]) * 1000.0), stats["peak_db"], stats["rms_db"],
		stats["zcr"], stats["first"], stats["last"], stats["seam"],
	])
	return stats


func _measure(wav: AudioStreamWAV, id: String) -> Dictionary:
	var pcm: PackedByteArray = wav.data
	var length: int = pcm.size() / 2
	var seconds: float = float(length) / wav.mix_rate
	var lo := PackedFloat32Array()
	var hi := PackedFloat32Array()
	var env := PackedFloat32Array()
	lo.resize(BINS)
	hi.resize(BINS)
	env.resize(BINS)
	var energy: float = 0.0
	var peak: float = 0.0
	var crosses: int = 0
	var previous: int = 0
	var edge_samples: int = wav.mix_rate / 1000
	var first: int = 0
	var last: int = 0
	for x in BINS:
		var from: int = x * length / BINS
		var until: int = (x + 1) * length / BINS
		var bin_energy: float = 0.0
		for i in range(from, until):
			var s: int = pcm.decode_s16(i * 2)
			if s != 0:
				if previous != 0 and signi(previous) != signi(s):
					crosses += 1
				previous = s
			if i < edge_samples:
				first = maxi(first, absi(s))
			if i >= length - edge_samples:
				last = maxi(last, absi(s))
			var v: float = s / 32767.0
			lo[x] = minf(lo[x], v)
			hi[x] = maxf(hi[x], v)
			bin_energy += v * v
		energy += bin_energy
		peak = maxf(peak, maxf(-lo[x], hi[x]))
		env[x] = sqrt(bin_energy / (until - from))
	return {
		"id": id, "seconds": seconds, "peak": peak, "peak_db": linear_to_db(peak),
		"rms_db": linear_to_db(sqrt(energy / length)), "zcr": crosses / seconds,
		"first": first, "last": last, "seam": absi(pcm.decode_s16(0) - pcm.decode_s16((length - 1) * 2)),
		"lo": lo, "hi": hi, "env": env, "loop": wav.loop_mode == AudioStreamWAV.LOOP_FORWARD,
	}


class Sheet extends Control:
	const PAPER := Color("#141b27")
	const PANEL := Color("#202b38")
	const GRID := Color("#435365")
	const INK := Color("#e9f0f6")
	const SOFT := Color("#b9c9d6")
	const WAVE := Color("#82dbca")
	const ENV := Color("#ffc97f")

	var cards: Array[Dictionary] = []

	func _draw() -> void:
		var font: Font = ThemeDB.fallback_font
		draw_rect(Rect2(Vector2.ZERO, Vector2(SHEET_SIZE)), PAPER)
		draw_string(font, Vector2(28, 45), "Телепузтопия · Звуки и музыка", 0, -1, 28, INK)
		var legend: String = "Зелёный: звуковая волна   /   Золотой: огибающая   /   Масштаб по пику"
		draw_string(font, Vector2(28, 75), legend, 0, -1, 17, SOFT)
		for i in cards.size():
			var at: Vector2 = Vector2(28 + (i % 4) * 378, 98 + (i / 4) * 129)
			_draw_card(font, cards[i], at)

	func _draw_card(font: Font, card: Dictionary, at: Vector2) -> void:
		var accent: Color = ENV if bool(card["loop"]) else WAVE
		draw_rect(Rect2(at, Vector2(362, 115)), PANEL)
		draw_rect(Rect2(at, Vector2(3, 115)), accent)
		var title: String = "music / " + str(card["id"]) if bool(card["loop"]) else str(card["id"])
		draw_string(font, at + Vector2(10, 24), title, 0, -1, 18, INK)
		var origin: Vector2 = at + Vector2(9, 62)
		for y: int in [-22, 0, 22]:
			draw_line(origin + Vector2(0, y), origin + Vector2(BINS - 1, y), GRID, 1.0)
		var peak: float = float(card["peak"])
		var lo: PackedFloat32Array = card["lo"]
		var hi: PackedFloat32Array = card["hi"]
		var env: PackedFloat32Array = card["env"]
		var points := PackedVector2Array()
		for x in BINS:
			var xp: Vector2 = origin + Vector2(x, 0.0)
			draw_line(xp - Vector2(0, hi[x] * 24.0 / peak), xp - Vector2(0, lo[x] * 24.0 / peak), WAVE)
			points.append(xp - Vector2(0, env[x] * 24.0 / peak))
		draw_polyline(points, ENV, 1.3, true)
		var text: String = "%.3f с   /   %.1f dBFS   /   %.0f пер./с" % [
			card["seconds"], card["peak_db"], card["zcr"],
		]
		draw_string(font, at + Vector2(10, 106), text, 0, -1, 16, SOFT)
