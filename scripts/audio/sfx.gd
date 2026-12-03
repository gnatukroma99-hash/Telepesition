extends Node
## Playback and scene hooks live here. Only worker jobs touch the PCM cache and synthesizer.

const POOL_SIZE: int = 8
const MIN_INTERVAL_MS: int = 40
const COIN_INTERVAL_MS: int = 230
const PITCH_JITTER: float = 0.08
const CROSSFADE_SEC: float = 1.0
const SILENCE_DB: float = -80.0
const UI_IDS: Array[String] = ["tap", "tab"]

var _rng := RandomNumberGenerator.new()
var _effects: Array[AudioStreamPlayer] = []
var _stamps: Array[int] = []
var _serial: int = 0
var _last_play: Dictionary = {}
var _pending: Dictionary = {}
var _bank: Dictionary = {}
var _queue: Array[String] = []
var _effect_job: SfxRender
var _effect_task: int = -1
var _effect_id: String
var _playback_enabled: bool = false

var _music: Array[AudioStreamPlayer] = []
var _tracks: Dictionary = {}
var _slots: Array[String] = ["", ""]
var _levels: Array[float] = [0.0, 0.0]
var _fade_from: Array[float] = [0.0, 0.0]
var _fade_start: int = -1
var _fade_to: int = -1
var _wanted_slot: String = "home"
var _paused: bool = false
var _music_job: SfxRender
var _music_task: int = -1
var _music_id: String


func _ready() -> void:
	_rng.randomize()
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in POOL_SIZE:
		_effects.append(_new_player(&"SFX", "Effect%d" % i))
		_stamps.append(-1)
	for i in 2:
		_music.append(_new_player(&"Music", "Music%d" % i))
	Settings.changed.connect(_on_settings_changed)
	get_tree().node_added.connect(_on_node_added)
	if DisplayServer.get_name() != "headless":
		prepare_audio()


func _exit_tree() -> void:
	stop_playback()
	if _effect_job != null:
		_effect_job.cancel()
		WorkerThreadPool.wait_for_task_completion(_effect_task)
	if _music_job != null:
		_music_job.cancel()
		WorkerThreadPool.wait_for_task_completion(_music_task)


## Windowed games prepare automatically; offline checks explicitly opt in.
func prepare_audio(playback: bool = true) -> void:
	_playback_enabled = playback
	for id in SfxBank.IDS:
		if not _bank.has(id) and id not in _queue and (_effect_job == null or id != _effect_id):
			_queue.append(id)
	_start_effect_job()


## Use before a controlled shutdown; the mixer releases stopped streams on its next update.
func stop_playback() -> void:
	_playback_enabled = false
	_pending.clear()
	for player: AudioStreamPlayer in _effects:
		player.stop()
	_stop_music()


func _new_player(bus_name: StringName, player_name: String) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.name = player_name
	player.bus = bus_name
	add_child(player)
	return player


func play(id: String, opts: Dictionary = {}) -> void:
	if not _playback_enabled or not Settings.sound or _paused or id not in SfxBank.IDS:
		return
	var now: int = Time.get_ticks_msec()
	var interval: int = COIN_INTERVAL_MS if id == "coins" else MIN_INTERVAL_MS
	if now - int(_last_play.get(id, -interval)) < interval:
		return
	if not _bank.has(id):
		if not _pending.has(id):
			_pending[id] = {"at": now, "opts": opts.duplicate()}
		if id in _queue and id not in UI_IDS:
			_queue.erase(id)
			var priority: int = 1 if "tab" in _queue else 0
			_queue.insert(priority, id)
		return
	_last_play[id] = now
	var voice: int = _pick_player()
	var clip: Dictionary = _bank[id]
	var player: AudioStreamPlayer = _effects[voice]
	player.stop()
	player.stream = clip["stream"]
	player.pitch_scale = maxf(0.01, float(opts.get("pitch", 1.0))) * _jitter()
	player.volume_db = clampf(float(clip["db"]) + float(opts.get("volume_db", 0.0)), -80.0, 6.0)
	player.play()
	_stamps[voice] = _serial
	_serial += 1


func _jitter() -> float:
	return _rng.randf_range(1.0 - PITCH_JITTER, 1.0 + PITCH_JITTER)


func _pick_player() -> int:
	var oldest: int = 0
	for i in _effects.size():
		if not _effects[i].playing:
			return i
		if _stamps[i] < _stamps[oldest]:
			oldest = i
	return oldest


func _on_node_added(node: Node) -> void:
	if node is BaseButton:
		var button: BaseButton = node
		var listener: Callable = _on_button_pressed.bind(button)
		if not button.pressed.is_connected(listener):
			button.pressed.connect(listener)


func _on_button_pressed(button: BaseButton) -> void:
	play("tab" if button.theme_type_variation == &"NavButton" else "tap")


func _start_effect_job() -> void:
	if _effect_job != null or _queue.is_empty():
		return
	_effect_id = _queue.pop_front()
	_effect_job = SfxRender.new()
	_effect_task = WorkerThreadPool.add_task(_effect_job.run.bind(_effect_id, false), true)


func _poll_effect_job() -> void:
	if _effect_job == null or not WorkerThreadPool.is_task_completed(_effect_task):
		return
	WorkerThreadPool.wait_for_task_completion(_effect_task)
	if not _effect_job.result.is_empty():
		_bank[_effect_id] = _effect_job.result
		if _pending.has(_effect_id):
			var cue: Dictionary = _pending[_effect_id]
			_pending.erase(_effect_id)
			if Time.get_ticks_msec() - int(cue["at"]) < 200:
				play(_effect_id, cue["opts"])
	_effect_job = null
	_start_effect_job()


func play_music(slot: String) -> void:
	if slot not in SfxMusic.SLOTS:
		return
	_wanted_slot = slot
	_update_music()


func _process(_delta: float) -> void:
	_poll_effect_job()
	_poll_music_job()
	if Settings.music and not _paused:
		_step_fade(Time.get_ticks_usec())
		_update_music()


func _update_music() -> void:
	if not Settings.music or _paused or not (_bank.has("tap") and _bank.has("tab")):
		return
	if _tracks.has(_wanted_slot):
		if _playback_enabled:
			_switch_music(_wanted_slot)
		if _queue.is_empty() and _effect_job == null:
			# Warm the other mood once the requested track and the effects are ready.
			_start_music_job("battle" if _wanted_slot == "home" else "home")
	else:
		_start_music_job(_wanted_slot)


func _start_music_job(slot: String) -> void:
	if _music_job != null or _tracks.has(slot):
		return
	_music_id = slot
	_music_job = SfxRender.new()
	_music_task = WorkerThreadPool.add_task(_music_job.run.bind(slot, true))


func _poll_music_job() -> void:
	if _music_job == null or not WorkerThreadPool.is_task_completed(_music_task):
		return
	WorkerThreadPool.wait_for_task_completion(_music_task)
	if not _music_job.is_cancelled() and not _music_job.result.is_empty():
		_tracks[_music_id] = _music_job.result
	_music_job = null


func _switch_music(slot: String) -> void:
	var target: int = _slots.find(slot)
	if target != -1 and _fade_to == target:
		return
	if target == -1:
		target = 0 if _slots[0].is_empty() or _levels[0] <= _levels[1] else 1
		if _slots[1].is_empty() and not _slots[0].is_empty():
			target = 1
		var track: Dictionary = _tracks[slot]
		var player: AudioStreamPlayer = _music[target]
		player.stop()
		player.stream = track["stream"]
		_slots[target] = slot
		_set_level(target, 0.0)
		player.play()
	_fade_to = target
	_begin_fade()


func _begin_fade() -> void:
	_fade_from.assign(_levels)
	_fade_start = Time.get_ticks_usec()


func _step_fade(now_usec: int) -> void:
	if _fade_start < 0:
		return
	# Wall-clock duration: battle hitstop or fast-forward must not retime the music.
	var t: float = clampf(float(now_usec - _fade_start) / (CROSSFADE_SEC * 1000000.0), 0.0, 1.0)
	for i in _music.size():
		if _slots[i].is_empty():
			continue
		var angle: float = lerpf(asin(_fade_from[i]), PI * 0.5 if i == _fade_to else 0.0, t)
		_set_level(i, sin(angle))
		if t == 1.0 and i != _fade_to:
			_music[i].stop()
			_slots[i] = ""
	if t == 1.0:
		_fade_start = -1


func _set_level(index: int, linear: float) -> void:
	_levels[index] = clampf(linear, 0.0, 1.0)
	var track: Dictionary = _tracks[_slots[index]]
	_music[index].volume_db = maxf(SILENCE_DB, linear_to_db(maxf(linear, 0.0001)) + float(track["db"]))


func _on_settings_changed(key: String) -> void:
	if key == "sound" and not Settings.sound:
		_pending.clear()
		for player: AudioStreamPlayer in _effects:
			player.stop()
	if key != "music":
		return
	if Settings.music:
		_update_music()
		return
	if _music_job != null:
		_music_job.cancel()
	_stop_music()


func _stop_music() -> void:
	for i in _music.size():
		_music[i].stop()
		_music[i].stream_paused = false
		_slots[i] = ""
		_levels[i] = 0.0
	_fade_start = -1
	_fade_to = -1


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED:
		_paused = true
		_pending.clear()
		for player: AudioStreamPlayer in _effects:
			player.stop()
		for player: AudioStreamPlayer in _music:
			if player.playing:
				player.stream_paused = true
	elif what == NOTIFICATION_APPLICATION_RESUMED and _paused:
		_paused = false
		for i in _music.size():
			if not _slots[i].is_empty():
				_set_level(i, 0.0)
				_music[i].stream_paused = false
		if _fade_to >= 0:
			_begin_fade()
		_update_music()
