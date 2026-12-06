class_name GoalsDaily
extends RefCounted
## One persisted quest set and one gift per local calendar day. Backward clocks never reroll.

var day_key: String = ""
var quests: Array[Dictionary] = []
var streak: int = 0
var best_streak: int = 0
var gift_claimed_day: String = ""


func refresh(today: String, units: Array) -> bool:
	if today.is_empty() or today <= day_key:
		return false
	streak = DailyQuests.next_streak(day_key, today, streak)
	best_streak = maxi(best_streak, streak)
	day_key = today
	var elements: Array[int] = []
	for p: Dictionary in units:
		for field: String in ["e1", "e2"]:
			var element: int = int(p.get(field, 0))
			if not element in elements:
				elements.append(element)
	quests = DailyQuests.generate(day_key, elements)
	return gift_ready()


func views() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for q in quests:
		var view: Dictionary = q.duplicate(true)
		view.merge(DailyQuests.reward(q), true)
		view["text"] = DailyQuests.text(q)
		view["done"] = DailyQuests.is_complete(q)
		out.append(view)
	return out


func gift_ready() -> bool:
	return not day_key.is_empty() and gift_claimed_day < day_key


func gift() -> Dictionary:
	var out: Dictionary = DailyQuests.gift_for(streak)
	out["day"] = (maxi(1, streak) - 1) % DailyQuests.STREAK_GIFTS.size() + 1
	return out


func claim_gift() -> Dictionary:
	if not gift_ready():
		return {}
	gift_claimed_day = day_key
	return gift()


func claim_quest(index: int) -> Dictionary:
	if index < 0 or index >= quests.size() or not DailyQuests.can_claim(quests[index]):
		return {}
	quests[index]["claimed"] = true
	return DailyQuests.reward(quests[index])


func event(kind: String, data: Dictionary) -> int:
	return DailyQuests.add_event(quests, kind, data).size()


func claimable_count() -> int:
	var out: int = 1 if gift_ready() else 0
	for q in quests:
		if DailyQuests.can_claim(q):
			out += 1
	return out


func to_dict() -> Dictionary:
	return {
		"day": day_key, "quests": quests.duplicate(true), "streak": streak,
		"best_streak": best_streak, "gift_claimed_day": gift_claimed_day,
	}


func from_dict(raw: Dictionary) -> void:
	day_key = GoalsCodec.day(raw.get("day"))
	streak = maxi(1, GoalsCodec.number(raw.get("streak"))) if not day_key.is_empty() else 0
	best_streak = maxi(streak, GoalsCodec.number(raw.get("best_streak")))
	gift_claimed_day = GoalsCodec.day(raw.get("gift_claimed_day"))
	quests.clear()
	var kinds: Array[String] = []
	for item in GoalsCodec.array(raw.get("quests")):
		var q: Dictionary = GoalsCodec.object(item)
		var kind: String = str(q.get("kind", ""))
		if not kind in DailyQuests.KINDS or kind in kinds or quests.size() >= DailyQuests.PER_DAY:
			continue
		kinds.append(kind)
		var goal: int = int(DailyQuests.POOL[kind]["goal"])
		var progress: int = mini(goal, GoalsCodec.number(q.get("progress")))
		quests.append({
			"kind": kind, "goal": goal, "progress": progress,
			"el": mini(CollectionBook.ELEMENT_COUNT - 1, GoalsCodec.number(q.get("el")))
				if kind == "win_element" else -1,
			"claimed": progress == goal and GoalsCodec.flag(q.get("claimed")),
		})
	if not day_key.is_empty() and quests.size() != DailyQuests.PER_DAY:
		quests = DailyQuests.generate(day_key, [])
