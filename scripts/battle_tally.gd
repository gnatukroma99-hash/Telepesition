class_name BattleTally
extends RefCounted
## Stage 6В shared rules (orchestrator): what happened in one real (not practice) battle, for the
## stars, the daily quests and the achievements. BattleArena calls begin() when the battle starts,
## note_turn() after every BattleRules.resolve_turn() and summary() when check_faints() says it is
## over. Plain bookkeeping, no nodes.

var turns: int = 0
## Critical hits landed by the player's fighters.
var crits: int = 0
## Ultimates used by the player's fighters.
var ults: int = 0
## Element ids (0-9) of the player's skills that knocked an enemy out (generic skills not listed).
var ko_elements: Array[int] = []
var pl_count: int = 0
var en_count: int = 0


func begin(player_count: int, enemy_count: int) -> void:
	turns = 0
	crits = 0
	ults = 0
	ko_elements.clear()
	pl_count = player_count
	en_count = enemy_count


## events: the Array returned by BattleRules.resolve_turn (events carry "actor" "pl" / "en");
## enemy_hp_after: hp of the enemy fighter that was on the field in this turn, read right after it.
func note_turn(events: Array, enemy_hp_after: int) -> void:
	turns += 1
	var last_hit_e: int = -1
	for ev: Dictionary in events:
		if str(ev.get("actor", "")) != "pl":
			continue
		var kind: String = str(ev.get("type", ""))
		if kind == "ult":
			ults += 1
		elif kind == "hit":
			if bool(ev.get("crit", false)):
				crits += 1
			last_hit_e = int(ev.get("skill_e", -1))
	if enemy_hp_after <= 0 and last_hit_e >= 0:
		ko_elements.append(last_hit_e)


## pl_team: the player's fighter dicts ({"hp": ...}) at the end; a fighter at 0 hp is a loss.
func summary(won: bool, pl_team: Array) -> Dictionary:
	var lost: int = 0
	for f: Dictionary in pl_team:
		if int(f.get("hp", 0)) <= 0:
			lost += 1
	return {
		"won": won,
		"turns": turns,
		"pl_count": pl_count,
		"en_count": en_count,
		"pl_lost": lost,
		"crits": crits,
		"ults": ults,
		"ko_elements": ko_elements.duplicate(),
	}
