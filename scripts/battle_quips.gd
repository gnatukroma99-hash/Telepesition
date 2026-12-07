class_name BattleQuips
extends RefCounted
## Short speech bubbles in battle («Ой!», «Ещё разочек!», «Бррр…»): at most one line per turn,
## picked from the turn's events, never more often than once every COOLDOWN_TURNS turns and
## never on a turn with an ultimate. Own RNG: the battle's random numbers never change.

const COOLDOWN_TURNS: int = 3
const SHOW_SEC: float = 0.8
## Chance to speak for the triggers that are not in ALWAYS.
const CHANCE: float = 0.6
## Priority: the first trigger of this list found in a turn wins.
const ORDER: Array[String] = ["freeze", "revive", "crit", "miss", "dodge", "burn", "stun", "heal"]
const ALWAYS: Array[String] = ["freeze", "revive"]
const LINES: Dictionary = {
	"freeze": ["Бррр…", "Холодно!"],
	"revive": ["Я ещё тут!"],
	"crit": ["Ой!", "Ай-ай!"],
	"miss": ["Ещё разочек!"],
	"dodge": ["Не попал!", "Хи-хи!"],
	"burn": ["Горячо!"],
	"stun": ["Ой-ой…"],
	"heal": ["Так-то лучше!"],
}

var turn: int = 0
var _last_turn: int = -COOLDOWN_TURNS
var _rng := RandomNumberGenerator.new()


func begin(seed_value: int) -> void:
	turn = 0
	_last_turn = -COOLDOWN_TURNS
	_rng.seed = seed_value


## Call once per resolved turn with its events (as tagged by BattleRules.resolve_turn).
## Returns {} or {"trigger", "side": "pl"|"en", "index": event index, "text"}.
func next_turn(events: Array) -> Dictionary:
	turn += 1
	if turn - _last_turn < COOLDOWN_TURNS:
		return {}
	var found: Dictionary = find_trigger(events)
	if found.is_empty():
		return {}
	var trig: String = str(found["trigger"])
	if not (trig in ALWAYS) and _rng.randf() >= CHANCE:
		return {}
	var lines: Array = LINES[trig]
	found["text"] = str(lines[_rng.randi() % lines.size()])
	_last_turn = turn
	return found


## The highest-priority trigger of a turn: {"trigger", "side", "index"}, or {} when there is
## none or the turn has an ultimate.
static func find_trigger(events: Array) -> Dictionary:
	var best: Dictionary = {}
	var best_rank: int = ORDER.size()
	for i in range(events.size()):
		var ev: Dictionary = events[i]
		if str(ev.get("type", "")) == "ult" or bool(ev.get("ult", false)):
			return {}
		var hit: Array = _trigger_of(ev)
		if hit.is_empty():
			continue
		var rank: int = ORDER.find(str(hit[0]))
		if rank < best_rank:
			best_rank = rank
			best = {"trigger": str(hit[0]), "side": _side(ev, str(hit[1])), "index": i}
	if best.is_empty() or str(best["side"]) == "":
		return {}
	return best


## [trigger, who] for one event, [] when it says nothing. who: "a" actor / "d" target.
static func _trigger_of(ev: Dictionary) -> Array:
	var kind: String = str(ev.get("type", ""))
	var who: String = str(ev.get("who", "a"))
	match kind:
		"skip":
			return ["freeze" if str(ev.get("reason", "")) == "freeze" else "stun", who]
		"status":
			var st: String = str(ev.get("status", ""))
			if st == "freeze":
				return ["freeze", who]
			if st == "burn":
				return ["burn", who]
			if st == "stun" or st == "curse":
				return ["stun", who]
		"hit":
			if bool(ev.get("crit", false)):
				return ["crit", "d"]
		"miss":
			return ["miss", who]
		"dodge":
			return ["dodge", who]
		"revive":
			return ["revive", who]
		"heal":
			return ["heal", who]
	return []


static func _side(ev: Dictionary, who: String) -> String:
	if who == "a" or who == "self":
		return str(ev.get("actor", ""))
	return str(ev.get("target", ""))
