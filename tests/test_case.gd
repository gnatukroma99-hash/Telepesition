extends Node
## Base class for tests/test_*.gd. Each func test_*() is one test; failures go to `fails`.

var fails: PackedStringArray = []


func ok(cond: bool, msg: String) -> void:
	if not cond:
		fails.append(msg)


func eq(got: Variant, want: Variant, msg: String) -> void:
	var nums: Array[int] = [TYPE_INT, TYPE_FLOAT]
	var comparable: bool = (
		typeof(got) == typeof(want) or (typeof(got) in nums and typeof(want) in nums)
	)
	if not comparable or got != want:
		fails.append("%s: got %s, want %s" % [msg, str(got), str(want)])


func near(got: float, want: float, tol: float, msg: String) -> void:
	if absf(got - want) > tol:
		fails.append("%s: got %.4f, want %.4f ±%.4f" % [msg, got, want, tol])


func info(msg: String) -> void:
	print("TEST info: ", msg)


## Founder instance of the given element (0..9).
func founder(e: int) -> Dictionary:
	for f in GameData.FOUNDERS:
		if int(f["e"]) == e:
			return GameData.make_founder_instance(f)
	return GameData.make_founder_instance(GameData.FOUNDERS[0])


## The AFK new game has three founders; a test that needs more pets adds the other founders
## (level 1, in FOUNDERS order) until the roster has `n` pets. They are not in the team.
func fill_roster(n: int = 10) -> void:
	for f: Dictionary in GameData.FOUNDERS:
		if GameData.roster.size() >= n:
			return
		if int(f["e"]) in GameData.START_FOUNDERS:
			continue
		var p: Dictionary = GameData.make_founder_instance(f)
		p["lvl"] = 1
		p["stars"] = AfkRules.start_stars(int(p["rar"]))
		GameData.roster.append(p)


func with_passives(p: Dictionary, st: Array = [], u: Array = [], m: String = "") -> Dictionary:
	p["pass"] = {"st": st, "u": u, "m": m}
	return p


func skill(id: String) -> Dictionary:
	for sk in GameData.SKILLS:
		if sk["id"] == id:
			return sk
	return {}


## Achievements pay custard the moment they unlock; tests that check exact custard turn that off
## (the runner starts every test with a new game, so this never leaks into the next one).
func without_achievement_rewards() -> void:
	for a: Dictionary in Achievements.LIST:
		var id: String = str(a["id"])
		if not id in GameData.goals_state.unlocked:
			GameData.goals_state.unlocked.append(id)


func make_rng(s: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = s
	return r


func events_of(evs: Array, kind: String) -> Array:
	var out: Array = []
	for ev in evs:
		if str(ev["type"]) == kind:
			out.append(ev)
	return out
