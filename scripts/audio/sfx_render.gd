class_name SfxRender
extends RefCounted
## One worker job. The caller reads result only once it has joined the task.

const CACHE_DIR: String = "user://audio_cache"
const MAGIC: int = 0x31584653 # SFX1
const HEADER_BYTES: int = 36

var result: Dictionary = {}
var _cancelled: bool = false
var _mutex := Mutex.new()


func run(id: String, music: bool) -> void:
	var folder: String = "music" if music else "sfx"
	var recipe: Dictionary = SfxMusic.recipe(id) if music else SfxBank.recipe(id)
	result = load_audio("res://assets/%s/%s.ogg" % [folder, id], recipe, is_cancelled)


func cancel() -> void:
	_mutex.lock()
	_cancelled = true
	_mutex.unlock()


func is_cancelled() -> bool:
	_mutex.lock()
	var value: bool = _cancelled
	_mutex.unlock()
	return value


static func load_audio(
	ogg: String, recipe: Dictionary, cancelled: Callable = Callable(),
	probe: Callable = Callable(), cache_dir: String = CACHE_DIR
) -> Dictionary:
	var start: int = Time.get_ticks_usec()
	if cancelled.is_valid() and cancelled.call():
		return {}
	var replacement: AudioStream = _find_override(ogg, probe)
	var loop: bool = bool(recipe.get("loop", false))
	if replacement != null:
		if loop and replacement is AudioStreamOggVorbis:
			replacement = replacement.duplicate() as AudioStream
			(replacement as AudioStreamOggVorbis).loop = true
		var db: float = -18.0 if loop else linear_to_db(float(recipe["peak"]) / SfxSynth.PEAK)
		return _result(replacement, db, "ogg", start)
	var signature: String = "%d:%s" % [SfxSynth.VERSION, JSON.stringify(recipe, "", true, true)]
	var path: String = cache_dir.path_join(signature.sha256_text() + ".pcm")
	var rate: int = int(recipe.get("rate", SfxSynth.RATE))
	var pcm: PackedByteArray = _read_pcm(path, 2 * roundi(rate * float(recipe["length"])))
	var source: String = "cache"
	if pcm.is_empty():
		source = "render"
		pcm = SfxSynth.render_pcm(recipe, cancelled)
		if pcm.is_empty() or (cancelled.is_valid() and cancelled.call()):
			return {}
		_write_pcm(path, pcm)
	return _result(SfxSynth.stream(pcm, rate, loop), 0.0, source, start)


static func _find_override(path: String, probe: Callable) -> AudioStream:
	if probe.is_valid():
		return probe.call(path) as AudioStream
	if ResourceLoader.exists(path, "AudioStreamOggVorbis"):
		return ResourceLoader.load(path, "AudioStreamOggVorbis") as AudioStreamOggVorbis
	return null


static func _result(stream: AudioStream, db: float, source: String, start_usec: int) -> Dictionary:
	return {"stream": stream, "db": db, "source": source, "usec": Time.get_ticks_usec() - start_usec}


static func _read_pcm(path: String, expected: int) -> PackedByteArray:
	if not FileAccess.file_exists(path):
		return PackedByteArray()
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() != expected + HEADER_BYTES or file.get_32() != MAGIC:
		return PackedByteArray()
	var digest: PackedByteArray = file.get_buffer(HEADER_BYTES - 4)
	var pcm: PackedByteArray = file.get_buffer(expected)
	return pcm if _checksum(pcm) == digest else PackedByteArray()


static func _write_pcm(path: String, pcm: PackedByteArray) -> void:
	var absolute: String = ProjectSettings.globalize_path(path)
	if DirAccess.make_dir_recursive_absolute(absolute.get_base_dir()) != OK:
		return
	var temp: String = "%s.%d.tmp" % [absolute, OS.get_process_id()]
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		return
	file.store_32(MAGIC)
	file.store_buffer(_checksum(pcm))
	file.store_buffer(pcm)
	file.close()
	if DirAccess.rename_absolute(temp, absolute) != OK:
		DirAccess.remove_absolute(temp)


static func _checksum(pcm: PackedByteArray) -> PackedByteArray:
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(pcm)
	return context.finish()
