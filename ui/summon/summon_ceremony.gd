class_name SummonCeremony
extends RefCounted
## Pure reproducible rarity-jump planner for the ×1 summon ceremony (AFK-2).
## A Common (1) never jumps; higher rarities may start lower and step up to their real rarity,
## seeded deterministically by pet uid. Every sequence is strictly ascending and ends on real_rar.

const POP_DUR: float = 0.22
const STEP_DUR_PLAIN: float = 0.30
const STEP_DUR_JUMP: float = 0.44


## Returns the sequence of rarities shown by the capsule, e.g. [2, 3, 4] for a Legendary.
static func jump_sequence(uid: int, real_rarity: int) -> Array[int]:
	var target: int = clampi(real_rarity, 1, 5)
	var out: Array[int] = []
	if target <= 1:
		out.append(1)
		return out
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("afk2_ceremony_%d_%d" % [uid, target])
	var roll: float = rng.randf()
	if target == 2:
		if roll < 0.45:
			out.append_array([1, 2])
		else:
			out.append(2)
	elif target == 3:
		if roll < 0.28:
			out.append_array([1, 2, 3])
		elif roll < 0.68:
			out.append_array([2, 3])
		else:
			out.append(3)
	elif target == 4:
		if roll < 0.44:
			out.append_array([2, 3, 4])
		elif roll < 0.80:
			out.append_array([3, 4])
		else:
			out.append(4)
	else:
		# Supreme Legend (5): always at least one dramatic upgrade jump into pink!
		if roll < 0.48:
			out.append_array([3, 4, 5])
		elif roll < 0.80:
			out.append_array([2, 4, 5])
		else:
			out.append_array([4, 5])
	return out


static func rarity_color(rar: int) -> Color:
	var r: int = clampi(rar, 1, 5)
	var cfg: Dictionary = GameData.RARITIES.get(r, GameData.RARITIES[1])
	return Color(str(cfg["c"]))


static func step_duration(seq: Array[int]) -> float:
	return STEP_DUR_JUMP if seq.size() > 1 else STEP_DUR_PLAIN


static func total_wobble_duration(seq: Array[int]) -> float:
	var beats: int = maxi(2, seq.size())
	return POP_DUR + step_duration(seq) * float(beats)
