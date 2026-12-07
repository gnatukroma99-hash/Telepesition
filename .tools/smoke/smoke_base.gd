extends Node
## Base for orchestrator smoke scenes (run by .tools/check.ps1, copied to res://__smoke/).
## Prints "SMOKE pass:" / "SMOKE FAIL:" lines, then "SMOKE OK" and quits with exit code.

const TABS: Array[String] = ["home", "lab", "arena", "supremes", "goals"]

var failures: PackedStringArray = []


func _enter_tree() -> void:
	# Results never depend on the real month; season checks set Season.month_override themselves.
	Season.month_override = Season.NEUTRAL_MONTH


func check(cond: bool, what: String) -> void:
	if cond:
		print("SMOKE pass: ", what)
	else:
		failures.append(what)
		print("SMOKE FAIL: ", what)


func finish() -> void:
	Engine.time_scale = 1.0
	if failures.is_empty():
		print("SMOKE OK")
	else:
		print("SMOKE FAILED %d check(s)" % failures.size())
	get_tree().quit(0 if failures.is_empty() else 1)


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout


func spawn_main():
	await get_tree().process_frame  # root is busy while the smoke scene itself is being added
	var main = load("res://scenes/Main.tscn").instantiate()
	get_tree().root.add_child(main)
	await frames(3)
	return main


func find_all(root: Node, cls: String) -> Array[Node]:
	var out: Array[Node] = []
	for c in root.get_children():
		if c.is_class(cls):
			out.append(c)
		out.append_array(find_all(c, cls))
	return out


func find_buttons(root: Node, needle: String) -> Array[Button]:
	var out: Array[Button] = []
	for n in find_all(root, "Button"):
		var b: Button = n
		if b.is_visible_in_tree() and b.text.findn(needle) != -1:
			out.append(b)
	return out


## Every user-visible text under root (labels + buttons).
func ui_texts(root: Node) -> PackedStringArray:
	var out: PackedStringArray = []
	for n in find_all(root, "Label"):
		out.append((n as Label).text)
	for n in find_all(root, "Button"):
		out.append((n as Button).text)
	return out


func pick_skill(arena) -> int:
	var pl: Dictionary = arena.pl_team[arena.pi]
	var skills: Array = pl["skills"]
	for i in skills.size():
		if int(pl["locked"]) != i:
			return i
	return 0


## Plays a battle to the end by pressing the first usable skill whenever it is our turn.
func autoplay(arena, timeout_s: float = 120.0) -> Dictionary:
	var res: Dictionary = {"emits": 0, "won": false, "reward": -1, "english_status": false, "turns": 0}
	var on_done := func(won: bool, reward: int) -> void:
		res["emits"] = int(res["emits"]) + 1
		res["won"] = won
		res["reward"] = reward
	arena.battle_finished.connect(on_done)
	var en_re := RegEx.create_from_string("\\b(burn|stun|freeze|curse)\\b")
	var t0: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < int(timeout_s * 1000.0):
		if not is_instance_valid(arena):
			break
		for lbl in [arena.pl_hp_lbl, arena.en_hp_lbl]:
			if en_re.search((lbl as Label).text) != null:
				res["english_status"] = true
		if bool(arena.over):
			break
		if not bool(arena.busy):
			res["turns"] = int(res["turns"]) + 1
			arena._on_player_skill(pick_skill(arena))
		await get_tree().process_frame
	res["timed_out"] = Time.get_ticks_msec() - t0 >= int(timeout_s * 1000.0)
	await wait(1.5)  # let trailing tweens / timers finish
	return res


func script_const(obj: Object, name: String, fallback: Variant = null) -> Variant:
	var map: Dictionary = obj.get_script().get_script_constant_map()
	return map.get(name, fallback)


func read_save() -> Dictionary:
	if not FileAccess.file_exists("user://tubbytopia_save.json"):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://tubbytopia_save.json"))
	return parsed if parsed is Dictionary else {}
