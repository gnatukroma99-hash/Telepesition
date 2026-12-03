class_name HybridPalette
extends RefCounted
## The two founder colours occupy separate zones, even on tinted variants.


static func palette(lo: int, hi: int, v: int) -> Dictionary:
	var a: Dictionary = GameData.FOUNDERS[lo]
	var b: Dictionary = GameData.FOUNDERS[hi]
	var fur: String = _tint(str(a["fur"]), v)
	var accent: String = _tint(str(b["fur"]), v, true)
	# Variant looks kept from before stage 5: pale skin for v3 / v5, red eyes for v5.
	return {
		"fur": fur, "fur_b": accent, "fur2": accent,
		"hair": _tint(str(b["hair"]), v, true),
		"eye": "#ff2a5f" if v == 5 else str(b["eye"]),
		"skin": "#e8e0f0" if v in [3, 5] else str(a["skin"]),
	}


static func _tint(hex: String, v: int, accent: bool = false) -> String:
	match v:
		1:
			return "#" + ColorMix.lighten(Color(hex), 0.42).to_html(false)
		5:
			return "#" + ColorMix.darken(Color(hex), 0.35).to_html(false)
		6:
			return "#00f0ff" if accent else "#1e1538"
	return hex
