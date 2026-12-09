class_name SfxBank
extends RefCounted

const IDS: Array[String] = [
	"tap", "tab", "hit", "hit_fire", "hit_water", "hit_leaf", "hit_bolt", "hit_ice",
	"hit_wind", "hit_earth", "hit_light", "hit_shadow", "hit_star", "crit", "miss", "heal",
	"faint", "victory", "defeat", "coins", "level_up", "reveal_1", "reveal_2", "reveal_3",
	"reveal_4", "reveal_5", "pet", "capsule_jump", "capsule_crack", "card_flip", "star_stamp",
]


static func voice(at: float, amp: float, tone: Dictionary) -> Dictionary:
	return {"at": at, "amp": amp, "tone": tone}


static func midi(note: int) -> float:
	return 440.0 * pow(2.0, (note - 69) / 12.0)


static func bell(at: float, note: int, tail: float, amp: float = 1.0) -> Dictionary:
	return voice(at, amp, {
		"wave": "triangle", "hz": midi(note), "attack": 0.009, "sustain": 0.012,
		"decay": tail, "low_pass": 2050.0,
	})


static func _sweep(
	wave: String, hz: float, slide: float, tail: float, lp: float, extras: Dictionary = {}
) -> Dictionary:
	var tone: Dictionary = {
		"wave": wave, "hz": hz, "slide": slide, "decay": tail, "low_pass": lp, "sustain": 0.006,
	}
	tone.merge(extras, true)
	return voice(0.0, 1.0, tone)


static func _air(tail: float, lp: float, hp: float, tone_seed: int) -> Dictionary:
	return {
		"wave": "noise", "attack": 0.013, "sustain": 0.006, "decay": tail,
		"low_pass": lp, "high_pass": hp, "low_sweep": -1100.0, "seed": tone_seed,
	}


static func _phrase(notes: Array[int], step: float, tail: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in notes.size():
		var is_last: bool = i == notes.size() - 1
		out.append(bell(step * i, notes[i], tail * (1.5 if is_last else 1.0), 1.0 if is_last else 0.75))
	return out


static func recipe(id: String) -> Dictionary:
	var voices: Array[Dictionary] = []
	var peak: float = 0.53
	match id:
		"tap":
			peak = 0.16
			voices = [_sweep("sine", 525.0, -2750.0, 0.052, 1650.0, {"punch": 0.14})]
		"tab":
			peak = 0.20
			voices = [bell(0.0, 69, 0.078, 0.73), bell(0.045, 76, 0.11)]
		"pet":
			peak = 0.24
			voices = [_sweep("sine", 485.0, 1550.0, 0.095, 1460.0, {"delta_slide": -6800.0}),
				bell(0.052, 81, 0.12, 0.32)]
		"hit":
			voices = [_sweep("triangle", 253.0, -910.0, 0.126, 1500.0),
				voice(0.0, 0.16, _air(0.046, 1800.0, 300.0, 41))]
		"hit_fire":
			voices = [_sweep("saw", 318.0, -820.0, 0.158, 1240.0, {"low_sweep": -3800.0}),
				voice(0.011, 0.65, _air(0.115, 2350.0, 500.0, 23))]
		"hit_water":
			voices = [_sweep("sine", 295.0, 2900.0, 0.093, 1450.0, {"delta_slide": -11000.0}),
				voice(0.055, 0.64, {"hz": 510.0, "slide": 3600.0, "decay": 0.095, "low_pass": 1700.0})]
		"hit_leaf":
			voices = [voice(0.0, 0.95, _air(0.11, 1680.0, 345.0, 63)),
				bell(0.010, 58, 0.106, 0.35), bell(0.063, 62, 0.10, 0.28)]
		"hit_bolt":
			voices = [_sweep("square", 510.0, -4300.0, 0.145, 1800.0, {
				"repeat": 0.031, "duty": 0.29, "duty_sweep": -1.25, "arpeggio_at": 0.019,
				"arpeggio": -5.0, "high_pass": 100.0, "punch": 0.21,
			})]
		"hit_ice":
			voices = [bell(0.0, 80, 0.21), bell(0.017, 87, 0.16, 0.42),
				voice(0.003, 0.35, _air(0.078, 2880.0, 850.0, 12))]
		"hit_wind":
			var gust: Dictionary = _air(0.189, 1530.0, 440.0, 54)
			gust.merge({"attack": 0.037, "high_sweep": -1400.0, "phaser": -0.003,
				"phaser_sweep": 0.18}, true)
			voices = [voice(0.0, 1.0, gust),
				_sweep("sine", 445.0, -930.0, 0.15, 1350.0, {"attack": 0.028, "volume": 0.14})]
		"hit_earth":
			voices = [_sweep("sine", 225.0, -1020.0, 0.185, 880.0, {"punch": 0.35}),
				voice(0.005, 0.29, _air(0.109, 850.0, 100.0, 33))]
		"hit_light":
			voices = [bell(0.0, 72, 0.122, 0.76), bell(0.036, 81, 0.152)]
		"hit_shadow":
			voices = [_sweep("triangle", 321.0, -680.0, 0.218, 1100.0, {
				"vibrato": 0.086, "vibrato_hz": 23.0, "phaser": -0.007, "phaser_sweep": -0.11,
				"attack": 0.014,
			})]
		"hit_star":
			voices = _phrase([76, 83, 79], 0.043, 0.103)
		"crit":
			peak = SfxSynth.PEAK
			voices = [_sweep("triangle", 375.0, -2240.0, 0.155, 2200.0, {"punch": 0.46}),
				bell(0.021, 79, 0.158, 0.54), bell(0.047, 84, 0.17, 0.46)]
		"miss":
			peak = 0.31
			voices = [voice(0.0, 0.65, _air(0.104, 1980.0, 540.0, 68)),
				_sweep("sine", 539.0, -2900.0, 0.083, 1700.0, {"volume": 0.30})]
		"heal":
			peak = 0.49
			voices = _phrase([67, 72, 76], 0.074, 0.156)
		"faint":
			peak = 0.47
			voices = [_sweep("triangle", 363.0, -440.0, 0.3, 1240.0, {
				"arpeggio": -5.0, "arpeggio_at": 0.112, "vibrato": 0.014, "vibrato_hz": 8.0,
			})]
		"victory":
			peak = 0.65
			voices = _phrase([67, 72, 76, 79, 84], 0.11, 0.24)
			voices.append(bell(0.44, 76, 0.27, 0.45))
		"defeat":
			peak = 0.51
			voices = _phrase([69, 65, 64, 57], 0.15, 0.23)
			voices.append(bell(0.45, 64, 0.27, 0.35))
		"coins":
			peak = 0.34
			voices = [bell(0.0, 82, 0.078, 0.65), bell(0.045, 89, 0.128)]
		"level_up":
			peak = 0.60
			voices = _phrase([67, 71, 74, 79], 0.086, 0.185)
		"reveal_1":
			voices = _phrase([65, 69], 0.086, 0.185)
		"reveal_2":
			voices = _phrase([67, 71, 74], 0.087, 0.197)
		"reveal_3":
			voices = _phrase([69, 73, 76, 81], 0.098, 0.204)
		"reveal_4":
			peak = 0.60
			voices = _phrase([72, 76, 79, 83, 84], 0.107, 0.231)
			voices.append(bell(0.428, 76, 0.30, 0.45))
		"reveal_5":
			peak = 0.64
			voices = _phrase([72, 76, 79, 84, 83, 86, 88, 91], 0.119, 0.253)
			voices.append(bell(0.833, 79, 0.34, 0.60))
			voices.append(bell(0.833, 84, 0.37, 0.49))
			voices.append(bell(0.0, 60, 0.40, 0.45))
		"capsule_jump":
			peak = 0.48
			voices = [
				_sweep("sine", 340.0, 2400.0, 0.14, 2100.0, {"attack": 0.010}),
				bell(0.045, 76, 0.13, 0.68),
				bell(0.095, 83, 0.16, 0.85),
			]
		"capsule_crack":
			peak = 0.50
			voices = [
				voice(0.0, 0.82, _air(0.11, 2700.0, 620.0, 77)),
				_sweep("triangle", 460.0, -1800.0, 0.095, 2100.0, {"punch": 0.28}),
				bell(0.035, 86, 0.135, 0.58),
			]
		"card_flip":
			peak = 0.36
			voices = [
				voice(0.0, 0.72, _air(0.085, 2200.0, 520.0, 91)),
				bell(0.032, 79, 0.095, 0.58),
			]
		"star_stamp":
			peak = 0.44
			voices = [bell(0.0, 84, 0.14, 0.90), bell(0.022, 91, 0.15, 0.52)]
	var length: float = 0.0
	for v in voices:
		var t: Dictionary = v["tone"]
		var end: float = float(v["at"]) + float(t.get("attack", 0.004)) + float(t.get("sustain", 0.02))
		length = maxf(length, end + float(t.get("decay", 0.10)))
	return {"length": length + 0.003, "peak": peak, "voices": voices}
