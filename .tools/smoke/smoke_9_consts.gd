extends "res://__smoke/smoke_base.gd"
## Guard against accidental edits: every constant of game_data.gd must be deep-equal to the snapshot
## (fixtures/old_game_data.gd), except the explicitly listed additions, value changes and removals.

## Added since the snapshot: stage 3 (nicks, sorting) and AFK-1 (AFK save layout, starting founders, mutate price).
const ADDED: Array = [
	"NICK_MAX", "SORT_KEYS", "AFK_VERSION", "START_FOUNDERS", "MUTATE_CURRENCY",
	"VALLEY_CHEST_DOT_MIN",
]
## Deliberate value changes: stage 5 save version (hybrid recolour), AFK-1 save file and level cap 200.
const CHANGED: Dictionary = {
	"SAVE_VERSION": 3, "SAVE_PATH": "user://afk_save.json", "MAX_LVL": 200,
}
## Removed with breeding, trials, mutagen and the random arena enemies in AFK-1.
const REMOVED: Array = [
	"PITY_EVERY", "BREED_COST", "MUTAGEN_COST", "WILD_ELEMENT_CHANCE", "WILD_ELEMENT_CHANCE_MUTAGEN",
	"TIER_BUMP_CHANCE", "TIER_BUMP_CHANCE_MUTAGEN", "RELEASE_REFUNDS", "WILD_ENEMY_COUNT",
	"WILD_LVL_SPREAD", "WILD_LVL_OFFSET", "WILD_TIER_LVL_OFFSET", "WILD_ENEMY_TIER_DOWN_CH",
	"WILD_ENEMY_TIER_UP_CH", "WILD_TIER_THRESHOLDS", "TRIALS", "TRIAL_ESCORT_COUNTS",
	"TRIAL_ESCORT_TIERS", "TRIAL_ESCORT_LVL_DROP",
]


func _ready() -> void:
	var old_map: Dictionary = load("res://__smoke/fixtures/old_game_data.gd").get_script_constant_map()
	var new_map: Dictionary = load("res://scripts/game_data.gd").get_script_constant_map()
	check(
		old_map.size() + ADDED.size() - REMOVED.size() == new_map.size(),
		"expected number of constants (%d + %d - %d vs %d)" % [
			old_map.size(), ADDED.size(), REMOVED.size(), new_map.size()
		]
	)
	for k in old_map:
		if REMOVED.has(k):
			check(not new_map.has(k), "constant %s removed" % k)
			continue
		if CHANGED.has(k):
			check(new_map.get(k) == CHANGED[k], "constant %s changed to %s" % [k, CHANGED[k]])
			continue
		check(new_map.has(k) and new_map[k] == old_map[k], "constant %s unchanged" % k)
	for k in ADDED:
		check(new_map.has(k), "added constant %s present" % k)
	finish()
