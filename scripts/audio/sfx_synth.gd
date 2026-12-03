class_name SfxSynth
extends RefCounted
## Recipe units: Hz, semitones, seconds and linear gain. No scene or audio server access.

const RATE: int = 24000
const PEAK: float = 0.7079
const VERSION: int = 1


static func tone(p: Dictionary, rate: int) -> PackedFloat32Array:
	var wave: String = p.get("wave", "sine")
	var base: float = float(p.get("hz", 440.0))
	var slide: float = float(p.get("slide", 0.0)) / rate
	var delta_slide: float = float(p.get("delta_slide", 0.0)) / (rate * rate)
	var attack: int = maxi(1, roundi(float(p.get("attack", 0.004)) * rate))
	var sustain: int = maxi(0, roundi(float(p.get("sustain", 0.02)) * rate))
	var decay: int = maxi(2, roundi(float(p.get("decay", 0.10)) * rate))
	var length: int = attack + sustain + decay
	var punch: float = float(p.get("punch", 0.0))
	var lp_hz: float = float(p.get("low_pass", 3500.0))
	var hp_hz: float = float(p.get("high_pass", 18.0))
	var lp: float = _filter(lp_hz, rate)
	var hp: float = _filter(hp_hz, rate)
	var dur: float = float(length) / rate
	var lp_step: float = (_filter(lp_hz + float(p.get("low_sweep", 0)) * dur, rate) - lp) / length
	var hp_step: float = (_filter(hp_hz + float(p.get("high_sweep", 0)) * dur, rate) - hp) / length
	var duty: float = float(p.get("duty", 0.5))
	var duty_step: float = float(p.get("duty_sweep", 0.0)) / rate
	var vib_hz: float = float(p.get("vibrato_hz", 0.0)) * TAU / rate
	var vib: float = float(p.get("vibrato", 0.0))
	var arp: float = pow(2.0, float(p.get("arpeggio", 0.0)) / 12.0)
	var arp_at: int = roundi(float(p.get("arpeggio_at", 0.0)) * rate)
	var repeat_at: int = roundi(float(p.get("repeat", 0.0)) * rate)
	var phaser: float = float(p.get("phaser", 0.0))
	var phaser_at: float = absf(phaser) * rate
	var phaser_step: float = float(p.get("phaser_sweep", 0.0))
	var volume: float = float(p.get("volume", 1.0))
	var fade: int = mini(roundi(rate * 0.004), length / 2)
	var out: PackedFloat32Array = []
	out.resize(length)
	var phase: float = 0.0
	var hz: float = base
	var hz_step: float = slide
	var base_duty: float = duty
	var lo: float = 0.0
	var slow: float = 0.0
	var age: int = 0
	var rng := RandomNumberGenerator.new()
	rng.seed = int(p.get("seed", 1))
	for i in length:
		if repeat_at > 0 and age >= repeat_at:
			age = 0
			hz = base
			hz_step = slide
			duty = base_duty
		var pitch: float = hz * (arp if age >= arp_at else 1.0)
		if vib != 0.0:
			pitch *= 1.0 + vib * sin(i * vib_hz)
		phase = fposmod(phase + clampf(pitch, 20.0, rate * 0.23) / rate, 1.0)
		hz += hz_step
		hz_step += delta_slide
		age += 1
		var sample: float = _oscillate(wave, phase, duty, rng)
		duty = clampf(duty + duty_step, 0.08, 0.92)
		lo += (sample - lo) * lp
		slow += (lo - slow) * hp
		lp += lp_step
		hp += hp_step
		var shaped: float = lo - slow
		if phaser != 0.0:
			var offset: int = maxi(1, roundi(absf(phaser_at + i * phaser_step)))
			if i >= offset:
				shaped += signf(phaser) * 0.34 * out[i - offset]
		var env: float = _envelope(i, attack, sustain, decay, punch)
		if i < fade or i >= length - fade:
			env *= _edge(i, length, fade)
		out[i] = shaped * env * volume
	return out


static func _oscillate(
	wave: String, phase: float, duty: float, rng: RandomNumberGenerator
) -> float:
	match wave:
		"square":
			return 1.0 if phase < duty else -1.0
		"saw":
			return 2.0 * phase - 1.0
		"triangle":
			return 1.0 - 4.0 * absf(phase - 0.5)
		"noise":
			return rng.randf_range(-1.0, 1.0)
		_:
			return sin(TAU * phase)


static func _filter(hz: float, rate: int) -> float:
	return 1.0 - exp(-TAU * clampf(hz, 0.0, rate * 0.44) / rate)


static func _envelope(i: int, attack: int, sustain: int, decay: int, punch: float) -> float:
	if i < attack:
		var t: float = float(i) / attack
		return t * t * (3.0 - 2.0 * t)
	var step: int = i - attack
	if step < sustain:
		var tail: float = 1.0 - float(step) / sustain
		return 1.0 + punch * tail * tail
	var release: float = 1.0 - float(step - sustain) / (decay - 1)
	return release * release


static func _edge(i: int, size: int, fade: int) -> float:
	return minf(1.0, float(mini(i, size - 1 - i)) / fade)


static func render_pcm(recipe: Dictionary, cancelled: Callable = Callable()) -> PackedByteArray:
	var rate: int = int(recipe.get("rate", RATE))
	var length: int = roundi(float(recipe["length"]) * rate)
	var loop: bool = bool(recipe.get("loop", false))
	var mix: PackedFloat32Array = []
	mix.resize(length)
	var tones: Dictionary = {}
	for voice: Dictionary in recipe["voices"]:
		if cancelled.is_valid() and cancelled.call():
			return PackedByteArray()
		var p: Dictionary = voice["tone"]
		var key: String = JSON.stringify(p)
		if not tones.has(key):
			tones[key] = tone(p, rate)
		var samples: PackedFloat32Array = tones[key]
		var offset: int = roundi(float(voice["at"]) * rate)
		var amp: float = float(voice["amp"])
		var first: int = mini(samples.size(), length - offset)
		for i in first:
			mix[offset + i] += samples[i] * amp
		if loop:
			for i in range(first, samples.size()):
				mix[i - first] += samples[i] * amp
	return _encode(mix, float(recipe.get("peak", PEAK)), loop, rate, cancelled)


static func _encode(
	mix: PackedFloat32Array, peak: float, loop: bool, rate: int, cancelled: Callable
) -> PackedByteArray:
	var length: int = mix.size()
	var fade: int = maxi(1, mini(roundi(rate * 0.003), length / 2))
	var sum: float = 0.0
	var weights: float = float(length if loop else length - fade - 1)
	for i in length:
		if i % 4096 == 0 and cancelled.is_valid() and cancelled.call():
			return PackedByteArray()
		sum += mix[i]
	var dc: float = sum / maxf(weights, 1.0)
	var max_amp: float = 0.0
	for i in length:
		if i % 4096 == 0 and cancelled.is_valid() and cancelled.call():
			return PackedByteArray()
		if loop or (i >= fade and i < length - fade):
			mix[i] -= dc
		else:
			mix[i] -= dc * _edge(i, length, fade)
		max_amp = maxf(max_amp, absf(mix[i]))
	var gain: float = 32767.0 * peak / maxf(max_amp, 0.00001)
	var pcm: PackedByteArray = []
	pcm.resize(length * 2)
	for i in length:
		if i % 4096 == 0 and cancelled.is_valid() and cancelled.call():
			return PackedByteArray()
		pcm.encode_s16(i * 2, roundi(mix[i] * gain))
	return pcm


static func stream(pcm: PackedByteArray, rate: int = RATE, loop: bool = false) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.stereo = false
	wav.data = pcm
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_end = pcm.size() / 2
	return wav
