class_name CreatureLook
extends RefCounted
## Stage 5: which extra details a creature shows. One source for the 2D rig, the 3D model and
## the portrait bakes. The tier reads from ONE signal (II shiny screen, III cloak or wings,
## IV crown + small rune ring) and a character never carries more than MAX_LARGE big extras.

## Big extra details per character (crown, rune ring, wings/cloak, big mutations).
const MAX_LARGE: int = 3
## Portraits drawn smaller than this skip the rune ring and the cloak.
const SMALL_PORTRAIT_PX: int = 120
## Data key a bake sets on its copy of the creature so the rig / 3D model draw the small set.
const SMALL_KEY: String = "look_small"
## Mutations that add a big shape to the silhouette (count toward MAX_LARGE).
const LARGE_MUTS: Array[String] = [
	"wings_bat", "tentacles", "crystal_spikes", "pumpkin", "custard_aura", "halo_glitch",
	"twin_tail",
]
## Mutations small enough to always show.
const SMALL_MUTS: Array[String] = ["horns", "claws", "eyes3"]


## Details to draw for creature `p` (`small` = portrait under SMALL_PORTRAIT_PX):
## "shine": bool - shiny screen (tier II and up, Supreme Legends);
## "back": "none" | "wings" | "cloak";
## "wing_key": palette key of the wings ("bat_flame" for the bat-wing mutation, "" without wings);
## "crown": bool; "ring": bool - small rune ring;
## "hat": bool - the cow-print hat (never under a crown);
## "muts": Array[String] - visual mutations to draw (small ones always, big ones within the limit);
## "glow": bool - soft additive glow (legendary rarity and Supreme Legends);
## "large": int - big details actually drawn, never above MAX_LARGE.
static func details(p: Dictionary, small: bool = false) -> Dictionary:
	var tier: int = clampi(int(p.get("tier", 0)), 0, 4)
	var sup: bool = bool(p.get("supreme", false))
	var vis: Array[String] = visual_muts(p)
	var crown: bool = tier >= 4 or sup
	var ring: bool = tier >= 4 and not sup
	var back: String = "none"
	if sup:
		back = "wings" if _has_wing_data(p) else "cloak"
	elif tier == 3:
		back = back_piece(p)
	var used: int = int(crown) + int(ring) + int(back != "none")
	var allowed: Array[String] = []
	for m: String in vis:
		if m in SMALL_MUTS:
			allowed.append(m)
		elif m == "wings_bat" and back != "none":
			# Bat wings replace the tier wings / cloak: same slot, no extra detail.
			back = "wings"
			allowed.append(m)
		elif used < MAX_LARGE:
			allowed.append(m)
			used += 1
			if m == "wings_bat":
				back = "wings"
	# A free slot: a Supreme Legend gets its rune ring, tier IV keeps the tier III back piece.
	if used < MAX_LARGE:
		if sup:
			ring = true
			used += 1
		elif tier >= 4 and back == "none":
			back = back_piece(p)
			used += 1
	if small or bool(p.get(SMALL_KEY, false)):
		if ring:
			ring = false
			used -= 1
		if back == "cloak":
			back = "none"
			used -= 1
	var wing_key: String = ""
	if back == "wings":
		wing_key = "bat_flame" if "wings_bat" in allowed else _wing_palette(p)
	return {
		"shine": tier >= 2 or sup,
		"back": back,
		"wing_key": wing_key,
		"crown": crown,
		"ring": ring,
		"hat": bool(p.get("hat", false)) and not crown,
		"muts": allowed,
		"glow": sup or int(p.get("rar", 1)) >= 4,
		"large": used,
	}


## The tier III back piece of a regular creature: wings or a cloak, stable per uid.
static func back_piece(p: Dictionary) -> String:
	return "wings" if posmod(int(p.get("uid", 0)), 2) == 0 else "cloak"


## Visual mutations of `p` in data order (stat mutations and unknown ids are skipped).
static func visual_muts(p: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var raw: Variant = p.get("muts", [])
	if not raw is Array:
		return out
	for m: Variant in raw as Array:
		var id: String = str(m)
		if (id in LARGE_MUTS or id in SMALL_MUTS) and not out.has(id):
			out.append(id)
	return out


static func _has_wing_data(p: Dictionary) -> bool:
	var w: String = str(p.get("wings", "none"))
	return w != "none" and w != ""


static func _wing_palette(p: Dictionary) -> String:
	return str(p.get("wings", "none")) if _has_wing_data(p) else "cosmic"
