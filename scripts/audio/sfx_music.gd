class_name SfxMusic
extends RefCounted
## Eight bars per mood. Notes share the SFX oscillator and are cached per patch/pitch in the mixer.

const SLOTS: Array[String] = ["home", "battle"]
const HOME_RHYTHM: Array[float] = [0.0, 0.9, 2.0, 3.15]
const BATTLE_RHYTHM: Array[float] = [0.0, 0.5, 1.25, 2.0, 2.75, 3.5]
const HOME_CHORDS: Array[Array] = [
	[48, 64, 67, 71], [45, 60, 64, 67], [41, 60, 64, 69], [43, 59, 62, 69],
	[40, 59, 62, 67], [41, 60, 64, 67], [38, 57, 60, 65], [43, 59, 62, 67],
]
const HOME_MELODY: Array[Array] = [
	[76, 79, 74, 72], [72, 76, 79, 81], [77, 76, 72, 69], [74, 71, 67, 0],
	[71, 74, 79, 76], [72, 76, 81, 79], [77, 74, 72, 69], [71, 74, 67, 0],
]
const BATTLE_CHORDS: Array[Array] = [
	[38, 62, 65, 69], [46, 58, 62, 65], [41, 60, 65, 69], [48, 60, 64, 67],
	[38, 62, 65, 69], [43, 58, 62, 67], [46, 58, 65, 69], [45, 57, 61, 64],
]
const BATTLE_MELODY: Array[Array] = [
	[74, 77, 81, 77, 76, 74], [70, 74, 77, 79, 77, 0],
	[72, 77, 81, 84, 81, 77], [76, 79, 84, 79, 76, 0],
	[74, 77, 81, 84, 81, 77], [79, 82, 86, 82, 81, 79],
	[77, 81, 82, 81, 77, 74], [76, 73, 69, 73, 76, 0],
]


static func recipe(slot: String) -> Dictionary:
	var battle: bool = slot == "battle"
	var beat: float = 60.0 / (124.0 if battle else 96.0)
	var chords: Array[Array] = BATTLE_CHORDS if battle else HOME_CHORDS
	var melodies: Array[Array] = BATTLE_MELODY if battle else HOME_MELODY
	var voices: Array[Dictionary] = []
	for bar in chords.size():
		var t: float = bar * beat * 4.0
		var chord: Array = chords[bar]
		if battle:
			_battle_bar(voices, chord, t, beat)
		else:
			_home_bar(voices, chord, t, beat)
		var melody: Array = melodies[bar]
		var rhythm: Array[float] = BATTLE_RHYTHM if battle else HOME_RHYTHM
		for i in melody.size():
			var note: int = melody[i]
			if note == 0:
				continue
			var at: float = t + beat * rhythm[i]
			var amp: float = 0.75 if i % 2 == 0 else 0.58
			var patch: Dictionary = {
				"wave": "triangle", "hz": SfxBank.midi(note), "attack": 0.012 if battle else 0.026,
				"sustain": beat * (0.12 if battle else 0.21), "decay": beat * (0.51 if battle else 1.09),
				"low_pass": 1700.0 if battle else 1430.0, "vibrato": 0.004, "vibrato_hz": 4.3,
			}
			voices.append(SfxBank.voice(at, amp, patch))
			voices.append(SfxBank.voice(at + beat * 0.75, amp * 0.14, patch))
	return {"rate": 16000, "length": beat * 32.0, "loop": true, "peak": 0.12, "voices": voices}


static func _home_bar(out: Array[Dictionary], chord: Array, at: float, beat: float) -> void:
	_bass(out, chord[0], at, beat * 1.8, 0.42)
	_bass(out, int(chord[0]) + 12, at + beat * 2.0, beat * 1.6, 0.27)
	for i in range(1, 4):
		out.append(SfxBank.voice(at + i * beat * 0.67, 0.20, {
			"hz": SfxBank.midi(chord[i]), "attack": 0.13, "sustain": 0.14,
			"decay": beat * 2.75, "low_pass": 970.0,
		}))


static func _battle_bar(out: Array[Dictionary], chord: Array, at: float, beat: float) -> void:
	var steps: Array[float] = [0.0, 1.5, 2.0, 3.0]
	for i in steps.size():
		var note: int = chord[0]
		_bass(out, note + (12 if i == 1 or i == 3 else 0), at + steps[i] * beat, beat * 0.61, 0.44)
	for step: float in [0.75, 2.75]:
		for i in range(1, 4):
			out.append(SfxBank.voice(at + step * beat, 0.13, {
				"wave": "triangle", "hz": SfxBank.midi(chord[i]), "attack": 0.010,
				"decay": beat * 0.47, "low_pass": 1160.0,
			}))
	for i in 4:
		var downbeat: bool = i % 2 == 0
		var patch: Dictionary = {
			"wave": "sine" if downbeat else "noise", "hz": 149.0, "slide": -870.0,
			"attack": 0.005, "sustain": 0.002, "decay": 0.114 if downbeat else 0.073,
			"low_pass": 700.0 if downbeat else 1450.0, "high_pass": 18.0 if downbeat else 400.0,
			"seed": 6 + i,
		}
		out.append(SfxBank.voice(at + beat * i, 0.32 if downbeat else 0.18, patch))


static func _bass(out: Array[Dictionary], note: int, at: float, tail: float, amp: float) -> void:
	out.append(SfxBank.voice(at, amp, {
		"wave": "triangle", "hz": SfxBank.midi(note), "attack": 0.024,
		"sustain": 0.04, "decay": tail, "low_pass": 690.0,
	}))
