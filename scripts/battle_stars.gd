class_name BattleStars
extends RefCounted
## Stage 6В shared rules (orchestrator): 1-3 stars for a won battle. Star 1 = the win, star 2 = no
## fighter of the player fainted, star 3 = the win took at most turn_limit(enemies) turns. A lost
## battle gets 0. Pure functions on a BattleTally summary, no state.

## Third star: at most TURNS_PER_ENEMY * enemies + TURNS_EXTRA turns (3 enemies -> 10, a lone boss
## -> 4). Calibrated on simulated battles: about half of an on-curve team's wins are that fast,
## while only ~15 % of wins are without losses (the hard star).
const TURNS_PER_ENEMY: int = 3
const TURNS_EXTRA: int = 1
const MAX_STARS: int = 3


static func turn_limit(enemy_count: int) -> int:
	return TURNS_PER_ENEMY * maxi(1, enemy_count) + TURNS_EXTRA


## [won, no losses, fast] for a summary {"won", "turns", "pl_lost", "en_count"}.
static func flags(summary: Dictionary) -> Array[bool]:
	var won: bool = bool(summary.get("won", false))
	var turns: int = int(summary.get("turns", 0))
	var limit: int = turn_limit(int(summary.get("en_count", 3)))
	var no_loss: bool = won and int(summary.get("pl_lost", 0)) <= 0
	var fast: bool = won and turns > 0 and turns <= limit
	return [won, no_loss, fast]


static func count(summary: Dictionary) -> int:
	var n: int = 0
	for f: bool in flags(summary):
		if f:
			n += 1
	return n


## Captions under the three stars: «Победа», «Без потерь», «За 10 ходов».
static func labels(enemy_count: int) -> Array[String]:
	var limit: int = turn_limit(enemy_count)
	return ["Победа", "Без потерь", "За " + RuPlural.count(limit, "ход", "хода", "ходов")]
