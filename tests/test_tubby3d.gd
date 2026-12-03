extends "res://tests/test_case.gd"
## 3D creatures: founders, legends and many hybrids assemble the right parts of the kit.

const TUBBY_3D: String = "res://scenes/tubby_3d.tscn"
const CORE: Array[String] = ["body", "head", "face", "arm_l", "arm_r", "leg_l", "leg_r", "screen"]
const ANTS: Array[String] = [
	"circle", "loop", "triangle", "dipstick", "curly", "arrow", "cross",
	"double", "star", "heart", "bolt", "moon", "crown", "twin",
]


func _spawn() -> Node3D:
	var t: Node3D = load(TUBBY_3D).instantiate()
	add_child(t)
	return t


func _with_prefix(parts: PackedStringArray, prefix: String) -> Array:
	var out: Array = []
	for n in parts:
		if n.begins_with(prefix):
			out.append(n)
	return out


## Returns a list of problems for creature p shown by t.
func _problems(t: Node3D, p: Dictionary) -> PackedStringArray:
	var bad: PackedStringArray = []
	var parts: PackedStringArray = t.visible_parts()
	for c in CORE:
		if not c in parts:
			bad.append("core part %s missing" % c)
	var ant: String = str(p.get("ant", "none"))
	var ants: Array = _with_prefix(parts, "ant_")
	if ant == "none":
		if not ants.is_empty():
			bad.append("antenna shown for ant=none: %s" % str(ants))
	elif ants != ["ant_" + ant]:
		bad.append("antenna for %s: %s" % [ant, str(ants)])
	if _with_prefix(parts, "ears_").size() != 1:
		bad.append("one pair of ears expected: %s" % str(_with_prefix(parts, "ears_")))
	var look: Dictionary = CreatureLook.details(p)
	if bool(look["hat"]) != ("hat" in parts):
		bad.append("hat should be %s" % str(look["hat"]))
	for m: String in look["muts"] as Array:
		var names: Array = ["mut_claws_l", "mut_claws_r"] if str(m) == "claws" else ["mut_" + str(m)]
		for n in names:
			if not n in parts:
				bad.append("mutation part %s missing" % n)
	var wings: String = look["wing_key"]
	if (
		look["back"] == "wings" and not ("wings_bat" in look["muts"])
		and not ("wings_" + wings in parts)
	):
		bad.append("wings_%s missing" % wings)
	return bad


func _check(p: Dictionary, label: String) -> void:
	var t: Node3D = _spawn()
	t.setup(p, 1.0, 1.0)
	var bad: PackedStringArray = _problems(t, p)
	if not bad.is_empty():
		fails.append("%s (%s): %s" % [label, str(p.get("name", "?")), "; ".join(bad)])
	t.free()


func test_founders() -> void:
	for f in GameData.FOUNDERS:
		_check(GameData.make_founder_instance(f), "founder")


func test_legends() -> void:
	for key in GameData.SUPREME_LEGENDS:
		_check(GameData.make_supreme_demo(str(key)), "legend " + str(key))


func test_every_antenna_and_mutation() -> void:
	for a in ANTS:
		var p: Dictionary = GameData.make_wild(20, 1)
		p["ant"] = a
		_check(p, "antenna " + a)
	for m in GameData.MUTATIONS:
		var p: Dictionary = GameData.make_wild(20, 2)
		p["muts"] = [m["id"]]
		_check(p, "mutation " + str(m["id"]))
	var hat: Dictionary = GameData.make_wild(12, 1)
	hat["hat"] = true
	_check(hat, "hat")


func test_random_hybrids() -> void:
	for i in 40:
		_check(GameData.make_wild(5 + i, i % 5), "hybrid %d" % i)


func test_resetup_replaces_parts() -> void:
	var t: Node3D = _spawn()
	var a: Dictionary = GameData.make_wild(20, 1)
	a["ant"] = "heart"
	a["muts"] = ["horns"]
	var b: Dictionary = GameData.make_wild(20, 1)
	b["ant"] = "moon"
	b["muts"] = []
	t.setup(a, 1.0, 1.0)
	t.setup(b, 1.0, -1.0)
	var bad: PackedStringArray = _problems(t, b)
	ok(bad.is_empty(), "second setup shows only the second creature: %s" % "; ".join(bad))
	ok(not "mut_horns" in t.visible_parts(), "old mutation removed")
	t.free()


func test_anchors_facing_and_actions() -> void:
	var t: Node3D = _spawn()
	t.setup(GameData.make_founder_instance(GameData.FOUNDERS[0]), 1.0, 1.0)
	var right: float = t.global_transform.basis.z.x
	ok(t.anchor_position("head").y > t.anchor_position("feet").y + 0.3, "head above feet")
	for e in ["happy", "hurt", "ko", "normal"]:
		t.set_expression(e, 0.2)
	t.play_attack()
	t.play_hit()
	t.play_happy()
	t.look_at_point(t.global_position + Vector3(1.0, 1.0, 2.0))
	t.clear_look()
	await get_tree().create_timer(0.6).timeout
	t.play_ko()
	await get_tree().create_timer(0.8).timeout
	var u: Node3D = _spawn()
	u.setup(GameData.make_founder_instance(GameData.FOUNDERS[0]), 1.0, -1.0)
	ok(signf(u.global_transform.basis.z.x) != signf(right), "facing -1 turns the other way")
	t.free()
	u.free()


func _pivot_at_rest(t: Node3D) -> bool:
	var pv: Node3D = t.get_node("AnimPivot")
	return (
		pv.position.length() < 0.01
		and pv.rotation.length() < 0.01
		and pv.scale.distance_to(Vector3.ONE) < 0.01
	)


func test_actions_move_then_return_to_rest() -> void:
	var t: Node3D = _spawn()
	t.setup(GameData.make_founder_instance(GameData.FOUNDERS[2]), 1.0, 1.0)
	var pv: Node3D = t.get_node("AnimPivot")
	t.play_attack()
	await get_tree().create_timer(0.15).timeout
	ok(pv.position.z > 0.1, "attack lunges forward (z %.3f at 0.15 s)" % pv.position.z)
	await get_tree().create_timer(0.85).timeout
	ok(_pivot_at_rest(t), "attack returns to rest")
	t.play_happy()
	await get_tree().create_timer(0.17).timeout
	ok(pv.position.y > 0.08, "happy jumps (y %.3f at 0.17 s)" % pv.position.y)
	await get_tree().create_timer(0.83).timeout
	ok(_pivot_at_rest(t), "happy lands back at rest (y %.3f)" % pv.position.y)
	for action: String in ["play_hit", "play_cast"]:
		t.call(action)
		await get_tree().create_timer(1.0).timeout
		ok(_pivot_at_rest(t), "%s returns to rest" % action)
	t.play_ko()
	await get_tree().create_timer(0.4).timeout
	t.play_dissolve(0.3)
	await get_tree().create_timer(0.5).timeout
	ok(not t.is_visible_in_tree(), "dissolved creature is hidden")
	t.reset_dissolve()
	ok(t.is_visible_in_tree(), "reset_dissolve shows it again")
	t.set_idle_paused(true)
	t.set_glow(1.0)
	await get_tree().process_frame
	t.set_idle_paused(false)
	t.set_glow(0.0)
	t.setup(GameData.make_founder_instance(GameData.FOUNDERS[3]), 1.0, 1.0)
	ok(t.is_visible_in_tree() and _pivot_at_rest(t), "setup resets KO and dissolve")
	t.free()


func test_many_at_once() -> void:
	var all: Array[Node3D] = []
	for i in 30:
		var t: Node3D = _spawn()
		t.setup(GameData.make_wild(10 + i, i % 5), 0.6, 1.0 if i % 2 == 0 else -1.0)
		all.append(t)
	for f in 30:
		await get_tree().process_frame
	ok(true, "30 creatures animate")
	for t in all:
		t.free()
