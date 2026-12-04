class_name Tubby3DKit
extends RefCounted
## Static kit-assembly and toon-material helpers for Tubby3D (mirrors LegendLook
## for Legend3D): part selection, pruning, per-slot ShaderMaterial assignment,
## and bone/part node collection.

const VALID_WINGS: Dictionary = {
	"cosmic": "wings_cosmic", "bat_flame": "wings_bat_flame",
	"radiant": "wings_radiant", "emerald": "wings_emerald", "aurora": "wings_aurora",
}

const VALID_ANTS: Dictionary = {
	"circle": "ant_circle", "loop": "ant_loop", "triangle": "ant_triangle",
	"dipstick": "ant_dipstick", "curly": "ant_curly", "arrow": "ant_arrow",
	"cross": "ant_cross", "double": "ant_double", "star": "ant_star",
	"heart": "ant_heart", "bolt": "ant_bolt", "moon": "ant_moon",
	"crown": "ant_crown", "twin": "ant_twin",
}

const OPTIONAL_PARTS: Dictionary = {
	"ears_0": true, "ears_1": true, "ears_2": true, "ears_3": true,
	"ant_circle": true, "ant_loop": true, "ant_triangle": true, "ant_dipstick": true,
	"ant_curly": true, "ant_arrow": true, "ant_cross": true, "ant_double": true,
	"ant_star": true, "ant_heart": true, "ant_bolt": true, "ant_moon": true,
	"ant_crown": true, "ant_twin": true,
	"hat": true, "crown": true, "cloak": true, "rune_ring": true,
	"wings_cosmic": true, "wings_bat_flame": true, "wings_radiant": true,
	"wings_emerald": true, "wings_aurora": true,
	"mut_horns": true, "mut_halo_glitch": true, "mut_eyes3": true, "mut_pumpkin": true,
	"mut_claws_l": true, "mut_claws_r": true, "mut_wings_bat": true,
	"mut_tentacles": true, "mut_crystal_spikes": true, "mut_twin_tail": true,
	"mut_custard_aura": true,
}

const MUT_PART_NAMES: Dictionary = {
	"horns": ["mut_horns"], "halo_glitch": ["mut_halo_glitch"],
	"eyes3": ["mut_eyes3"], "pumpkin": ["mut_pumpkin"],
	"claws": ["mut_claws_l", "mut_claws_r"], "tentacles": ["mut_tentacles"],
	"crystal_spikes": ["mut_crystal_spikes"], "twin_tail": ["mut_twin_tail"],
	"custard_aura": ["mut_custard_aura"],
}


static func compute_keep_parts(p: Dictionary, look: Dictionary) -> Dictionary:
	var keep: Dictionary = {}
	var ear_type: int = clampi(int(p.get("ear_type", 0)), 0, 3)
	var ant: String = str(p.get("ant", "triangle"))

	keep["ears_%d" % ear_type] = true
	if ant != "none" and ant != "" and VALID_ANTS.has(ant):
		keep[str(VALID_ANTS[ant])] = true
	if bool(look["hat"]):
		keep["hat"] = true
	if bool(look["crown"]):
		keep["crown"] = true
	if bool(look["ring"]):
		keep["rune_ring"] = true
	var muts: Array = look["muts"]
	match str(look["back"]):
		"cloak":
			keep["cloak"] = true
		"wings":
			# Both bat meshes have the same palette; use only the mutation-sized pair if present.
			var wings: String = str(VALID_WINGS.get(look["wing_key"], "wings_cosmic"))
			keep["mut_wings_bat" if "wings_bat" in muts else wings] = true
	for id: String in muts:
		for part: String in MUT_PART_NAMES.get(id, []) as Array:
			keep[part] = true
	return keep


static func fallback_part_list(keep: Dictionary) -> PackedStringArray:
	var list: PackedStringArray = PackedStringArray([
		"body", "screen", "screen_face", "arm_l", "arm_r", "leg_l", "leg_r",
		"tail", "head", "face", "hair",
	])
	for k in keep.keys():
		list.append(str(k))
	return list


static func prune_unused_parts(node: Node, keep: Dictionary) -> void:
	var children: Array[Node] = node.get_children()
	for ch: Node in children:
		var cname: String = String(ch.name)
		if OPTIONAL_PARTS.has(cname) and not keep.has(cname):
			node.remove_child(ch)
			ch.queue_free()
		else:
			prune_unused_parts(ch, keep)


static func apply_materials(
	root: Node, p: Dictionary, look: Dictionary, shaders: Dictionary,
	screen_ids: Dictionary, fallback_outline: ShaderMaterial
) -> Dictionary:
	var fur_c: Color = Color(str(p.get("fur", "#7c3aed")))
	var has_zones: bool = p.has("fur_b")
	var fur_b_c: Color = Color(str(p.get("fur_b", p.get("fur", "#7c3aed"))))
	var fur2_c: Color = Color(str(p.get("fur2", "#00e5ff")))
	var hair_c: Color = Color(str(p.get("hair", "#7c3aed")))
	var eye_c: Color = Color(str(p.get("eye", "#3b82f6")))
	var skin_c: Color = Color(str(p.get("skin", "#ffe8dc")))
	var tier: int = int(p.get("tier", 0))
	var sup: bool = bool(p.get("supreme", false))
	var spooky: bool = bool(p.get("spooky", false))
	var pat: int = clampi(int(p.get("pat", 0)), 0, 4)
	var e1: int = clampi(int(p.get("e1", 0)), 0, GameData.ELEMENTS.size() - 1)
	var el_c: Color = Color(str(GameData.ELEMENTS[e1]["c"]))
	var accent_c: Color = fur2_c if (sup and fur2_c.get_luminance() >= 0.25) else el_c
	var glow_c: Color = fur2_c if fur2_c.get_luminance() >= 0.25 else el_c

	var sh_toon: Shader = shaders["toon"] as Shader
	var sh_outline: Shader = shaders["outline"] as Shader
	var sh_face: Shader = shaders["face"] as Shader
	var sh_screen: Shader = shaders["screen"] as Shader
	var mats: Array[ShaderMaterial] = []

	var inst_outline: ShaderMaterial = null
	if sh_outline != null:
		inst_outline = ShaderMaterial.new()
		inst_outline.shader = sh_outline
		inst_outline.set_shader_parameter("dissolve", 0.0)
	var out_pass: ShaderMaterial = inst_outline if inst_outline != null else fallback_outline

	# Retain patterned plush without brushing the other parent's colour over the body.
	var fur_pattern: Color = fur_c.lightened(0.23) if has_zones else fur2_c
	var slot_mats: Dictionary = {
		"fur": _make_toon(sh_toon, fur_c, fur_pattern, pat, 0.32, 0.0, out_pass, mats),
		"fur2": _make_toon(sh_toon, fur2_c, fur2_c, 0, 0.34, 0.0, out_pass, mats),
		"hair": _make_toon(sh_toon, hair_c, hair_c, 0, 0.38, 0.0, out_pass, mats),
		"skin": _make_toon(sh_toon, skin_c, skin_c, 0, 0.20, 0.0, out_pass, mats),
		"eye": _make_toon(sh_toon, eye_c, eye_c, 0, 0.30, 0.25, out_pass, mats),
		"accent": _make_toon(sh_toon, accent_c, accent_c, 0, 0.38, 0.0, out_pass, mats),
		"dark": _make_toon(sh_toon, Color("#231338"), Color("#231338"), 0, 0.18, 0.0, out_pass, mats),
		"gold": _make_toon(sh_toon, Color("#ffd23f"), Color("#ffd23f"), 0, 0.62, 0.08, out_pass, mats),
		"glow": _make_toon(sh_toon, glow_c, glow_c, 0, 0.45, 0.90, null, mats),
	}
	slot_mats["fur_b"] = slot_mats["fur"]
	if has_zones:
		slot_mats["fur_b"] = _make_toon(sh_toon, fur_b_c, fur_b_c, 0, 0.32, 0.0, out_pass, mats)
	if bool(look["hat"]):
		slot_mats["_hat_white"] = _make_toon(
			sh_toon, Color("#f8f6fc"), Color("#f8f6fc"), 0, 0.25, 0.0, out_pass, mats
		)
	var muts_arr: Array = look["muts"]
	if "pumpkin" in muts_arr:
		slot_mats["_pumpkin_shell"] = _make_toon(
			sh_toon, Color("#ff7b1c"), Color("#ff7b1c"), 0, 0.35, 0.05, out_pass, mats
		)
		slot_mats["_pumpkin_glow"] = _make_toon(
			sh_toon, Color("#ffe45e"), Color("#ffe45e"), 0, 0.40, 0.95, null, mats
		)

	var face_mat := ShaderMaterial.new()
	face_mat.shader = sh_face
	face_mat.set_shader_parameter("skin_color", skin_c)
	face_mat.set_shader_parameter("eye_color", eye_c)
	face_mat.set_shader_parameter("spooky", 1.0 if spooky else 0.0)
	face_mat.set_shader_parameter("starry", 1.0 if (tier >= 3 or sup) else 0.0)
	face_mat.set_shader_parameter("expression", 0)
	face_mat.set_shader_parameter("blink", 0.0)
	face_mat.set_shader_parameter("gaze", Vector2.ZERO)
	slot_mats["face"] = face_mat
	mats.append(face_mat)

	var screen_mat := ShaderMaterial.new()
	screen_mat.shader = sh_screen
	var tv_str: String = str(p.get("tv", "classic"))
	var tv_id: int = int(screen_ids.get(tv_str, 0))
	screen_mat.set_shader_parameter("screen_style", tv_id)
	screen_mat.set_shader_parameter("accent_color", fur2_c)
	screen_mat.set_shader_parameter("tier_shine", bool(look["shine"]))
	slot_mats["screen"] = screen_mat
	mats.append(screen_mat)

	_assign_mats_recursive(root, slot_mats, face_mat, screen_mat)
	return {
		"face_mat": face_mat, "screen_mat": screen_mat,
		"inst_outline_mat": inst_outline, "mats": mats,
	}


static func collect_parts(root: Node, kit_root: Node) -> Dictionary:
	var parts := PackedStringArray()
	var refs: Dictionary = {}
	_collect_recursive(root, kit_root, parts, refs)
	return {"parts": parts, "refs": refs}


static func _make_toon(
	sh_toon: Shader, albedo: Color, secondary: Color, pat: int,
	rim_str: float, emissive: float, outline_pass: ShaderMaterial,
	mats: Array[ShaderMaterial]
) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = sh_toon
	mat.set_shader_parameter("albedo_color", albedo)
	mat.set_shader_parameter("secondary_color", secondary)
	mat.set_shader_parameter("pattern_id", pat)
	mat.set_shader_parameter("rim_strength", rim_str)
	mat.set_shader_parameter("emission_strength", emissive)
	if outline_pass != null:
		mat.next_pass = outline_pass
	mats.append(mat)
	return mat


static func _assign_mats_recursive(
	node: Node, slot_mats: Dictionary, face_mat: ShaderMaterial, screen_mat: ShaderMaterial
) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		var nname: String = String(mi.name)
		var is_tail: bool = nname == "tail" or nname == "mut_twin_tail"
		var is_ear: bool = nname.begins_with("ears_")
		var mesh: Mesh = mi.mesh
		if mesh != null:
			for si in range(mesh.get_surface_count()):
				if nname == "face":
					mi.set_surface_override_material(si, face_mat)
					continue
				if nname == "screen_face":
					mi.set_surface_override_material(si, screen_mat)
					continue
				var src_mat: Material = mesh.surface_get_material(si)
				var slot: String = "fur"
				if src_mat != null and src_mat.resource_name != "":
					slot = src_mat.resource_name.to_lower().split(".")[0]
				if nname == "hat" and slot == "fur":
					slot = "_hat_white"
				elif is_tail or (is_ear and slot == "fur"):
					slot = "fur_b"
				elif nname == "mut_pumpkin" and slot == "accent":
					slot = "_pumpkin_shell"
				elif nname == "mut_pumpkin" and slot == "glow":
					slot = "_pumpkin_glow"
				var m: ShaderMaterial = (
					slot_mats[slot] if slot_mats.has(slot) else slot_mats["fur"]
				)
				mi.set_surface_override_material(si, m)
	for ch: Node in node.get_children():
		_assign_mats_recursive(ch, slot_mats, face_mat, screen_mat)


static func _collect_recursive(
	node: Node, kit_root: Node, parts: PackedStringArray, refs: Dictionary
) -> void:
	var nname: String = String(node.name)
	if node != kit_root and nname != "tubby":
		parts.append(nname)
	if node is Node3D:
		var n3: Node3D = node as Node3D
		if nname.begins_with("ears_"):
			refs["ears"] = n3
		elif nname.begins_with("ant_"):
			refs["ant"] = n3
		elif nname.begins_with("wings_") or nname == "mut_wings_bat":
			refs["wings"] = n3
		else:
			refs[nname] = n3
	for ch: Node in node.get_children():
		_collect_recursive(ch, kit_root, parts, refs)


## Material controls shared by the animated rig and its bespoke Legend3D variant.
class Appearance extends Node3D:
	const EXPR_IDS: Dictionary = {"normal": 0, "happy": 1, "hurt": 2, "ko": 3, "sleep": 4}

	var _expr: String = "normal"
	var _expr_timer: float = 0.0
	var _is_ko: bool = false
	var _look_glow: float = 0.0
	var _base_glow: float = 0.0
	var _cast_glow: float = 0.0
	var _face_mat: ShaderMaterial = null
	var _screen_mat: ShaderMaterial = null
	var _mats: Array[ShaderMaterial] = []
	var _n_third_eye: Node3D = null
	var _rest_third_eye_y: float = 1.0


	func set_expression(e: String, dur: float = 0.8) -> void:
		var key: String = e if EXPR_IDS.has(e) else "normal"
		_expr = key
		_expr_timer = maxf(dur, 0.0)
		if key != "ko":
			_is_ko = false
		if _face_mat != null:
			_face_mat.set_shader_parameter("expression", int(EXPR_IDS[key]))
		if _n_third_eye != null and (key == "sleep" or _n_third_eye.scale.y != _rest_third_eye_y):
			_n_third_eye.scale.y = _rest_third_eye_y * (0.18 if key == "sleep" else 1.0)


	func set_status_tint(col: Color, amount: float) -> void:
		var clamped: float = clampf(amount, 0.0, 1.0)
		for m: ShaderMaterial in _mats:
			m.set_shader_parameter("tint_color", col)
			m.set_shader_parameter("tint_amount", clamped)


	func set_glow(amount: float) -> void:
		_base_glow = clampf(amount, 0.0, 1.0)
		_apply_glow()


	func _apply_glow() -> void:
		var total: float = clampf(_look_glow + _base_glow + _cast_glow, 0.0, 1.0)
		for m: ShaderMaterial in _mats:
			m.set_shader_parameter("glow_boost", total)
		if _screen_mat != null:
			_screen_mat.set_shader_parameter("glow_boost", clampf(total + _cast_glow * 0.25, 0.0, 1.0))
