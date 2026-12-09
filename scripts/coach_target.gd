class_name CoachTarget
extends RefCounted
## Tags controls the tutorial can point at. Ids: "team" (Home team card), "fight" (Поход «В бой»),
## "chest" (the Поход chest), "summon" (the x10 summon), "level_up" (the pet's «Улучшить»),
## "legends" (the Supreme Legends grid), "tab_<id>" (NavBar buttons).

const GROUP: StringName = &"coach_target"
const META: StringName = &"coach_id"


static func tag(node: Control, id: String) -> void:
	node.add_to_group(GROUP)
	node.set_meta(META, id)


static func tab_id(tab: String) -> String:
	return "tab_" + tab


## The tagged control with this id that is visible on screen now, else null.
static func find(tree: SceneTree, id: String) -> Control:
	if tree == null or id == "":
		return null
	for node in tree.get_nodes_in_group(GROUP):
		var ctrl: Control = node as Control
		if ctrl != null and str(ctrl.get_meta(META, "")) == id and ctrl.is_visible_in_tree():
			return ctrl
	return null
