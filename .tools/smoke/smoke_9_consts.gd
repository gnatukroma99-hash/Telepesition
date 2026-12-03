extends "res://__smoke/smoke_base.gd"
## Formatting-only guard: every constant of game_data.gd must be deep-equal to the last committed version,
## plus explicitly allowed Stage 3 additions and deliberate value changes.

const STAGE3_ADDED: Array = ["NICK_MAX", "SORT_KEYS"]
## Deliberate value changes since the snapshot: stage 5 bumped the save version (hybrid recolour migration).
const CHANGED: Dictionary = {"SAVE_VERSION": 3}


func _ready() -> void:
	var old_map: Dictionary = load("res://__smoke/fixtures/old_game_data.gd").get_script_constant_map()
	var new_map: Dictionary = load("res://scripts/game_data.gd").get_script_constant_map()
	check(
		old_map.size() + STAGE3_ADDED.size() == new_map.size(),
		"expected number of constants (%d + %d vs %d)" % [
			old_map.size(), STAGE3_ADDED.size(), new_map.size()
		]
	)
	for k in old_map:
		if CHANGED.has(k):
			check(new_map.get(k) == CHANGED[k], "constant %s changed to %s" % [k, CHANGED[k]])
			continue
		check(new_map.has(k) and new_map[k] == old_map[k], "constant %s unchanged" % k)
	for k in STAGE3_ADDED:
		check(new_map.has(k), "stage 3 constant %s present" % k)
	finish()
