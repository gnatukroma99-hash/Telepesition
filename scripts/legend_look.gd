class_name LegendLook
extends RefCounted
## Per-legend canon palettes and cel-shaded material builders for Legend3D.
## Calibrated from assets/art/<slug>.jpg and Blender previews; keeps all 24 contract slots
## matte/plush on fur & cloth, glossy/emissive on gold/crystal/glow/halo, angel-ring on hair.

# Per-slug palettes: every §1 material slot + shading, hover and face options.
const PALETTES: Dictionary = {
	"astral_winky": {
		"fur": "#743ec7", "fur2": "#312170", "hair": "#9a7cff", "hair2": "#5af2ff",
		"skin": "#e8dcfa", "pad": "#b48cff", "eye": "#2cf4ff",
		"dark": "#1d1433", "gold": "#ffcf4a", "accent": "#c86dff", "glow": "#5ef4ff",
		"cape": "#24358c", "cape2": "#141a4d", "wing": "#784dff", "wing2": "#5cf6ff",
		"membrane": "#231747", "mem2": "#140d2b", "bandage": "#dce6ff", "metal": "#7e8ec2",
		"crystal": "#7df6ff", "pumpkin": "#ff8826", "claw": "#62f0ff", "halo": "#5ef4ff",
		"shadow_tint": "#57378a", "outline": "#180d2e", "ring": "#d8f8ff", "sparkle": "#d8fbff",
		"wing_emit": 0.34, "mem_emit": 0.04, "fur_sparkle": 0.40,
		"hover_amp": 0.075, "hover_base": 0.10,
		"lashes": 1.0, "star_pupil": 1.0, "black_sclera": 1.0, "fangs": 0.0, "third_eye": 0.0,
	},
	"inferno_po": {
		"fur": "#b8162e", "fur2": "#1c1218", "hair": "#eb261e", "hair2": "#ff9124",
		"skin": "#ebd4e0", "pad": "#3d1621", "eye": "#ff263c",
		"dark": "#26161b", "gold": "#f0b93c", "accent": "#ff5b24", "glow": "#ff6a24",
		"cape": "#1e1219", "cape2": "#61101d", "wing": "#4d0e17", "wing2": "#ff521c",
		"membrane": "#6e111b", "mem2": "#ff521c", "bandage": "#e6ded5", "metal": "#6e5c64",
		"crystal": "#ff6a2b", "pumpkin": "#ff8424", "claw": "#ff3824", "halo": "#ff4024",
		"shadow_tint": "#5c273b", "outline": "#210a12", "ring": "#ffe2b0", "sparkle": "#ffdd78",
		"wing_emit": 0.26, "mem_emit": 0.28, "fur_sparkle": 0.25,
		"hover_amp": 0.0, "hover_base": 0.0,
		"lashes": 1.0, "star_pupil": 0.0, "black_sclera": 1.0, "fangs": 1.0, "third_eye": 0.0,
	},
	"solar_po": {
		"fur": "#f5c542", "fur2": "#e84a7e", "hair": "#fad05c", "hair2": "#ff6b96",
		"skin": "#fae6d8", "pad": "#ffe08a", "eye": "#ffba29",
		"dark": "#52243b", "gold": "#ffd94d", "accent": "#ff7ab0", "glow": "#ffe87a",
		"cape": "#c42759", "cape2": "#87173f", "wing": "#fae68e", "wing2": "#ff7aa6",
		"membrane": "#ff9ec2", "mem2": "#ff7ea8", "bandage": "#f5ebe0", "metal": "#ffe38f",
		"crystal": "#ff8ec0", "pumpkin": "#ffa63b", "claw": "#ff6b98", "halo": "#ffd8f0",
		"shadow_tint": "#8f5278", "outline": "#381429", "ring": "#fff8d6", "sparkle": "#fff7b8",
		"wing_emit": 0.30, "mem_emit": 0.22, "fur_sparkle": 0.85,
		"hover_amp": 0.080, "hover_base": 0.11,
		"lashes": 1.0, "star_pupil": 1.0, "black_sclera": 0.0, "fangs": 0.0, "third_eye": 0.0,
	},
	"cave_dipsy": {
		"fur": "#469e40", "fur2": "#593820", "hair": "#42bd47", "hair2": "#cc2d35",
		"skin": "#c2a296", "pad": "#ff2454", "eye": "#cc3bff",
		"dark": "#1f1824", "gold": "#e8ba3c", "accent": "#38ff7a", "glow": "#5eff96",
		"cape": "#5e3099", "cape2": "#381a63", "wing": "#15141c", "wing2": "#33ff77",
		"membrane": "#26e86c", "mem2": "#33ff77", "bandage": "#e8e4dc", "metal": "#7c7088",
		"crystal": "#4dff88", "pumpkin": "#ff6624", "claw": "#ff2452", "halo": "#5eff96",
		"shadow_tint": "#3d3354", "outline": "#160f21", "ring": "#b8ffbe", "sparkle": "#7dffaa",
		"wing_emit": 0.35, "mem_emit": 0.52, "fur_sparkle": 0.30,
		"hover_amp": 0.0, "hover_base": 0.0,
		"lashes": 1.0, "star_pupil": 0.0, "black_sclera": 1.0, "fangs": 1.0, "third_eye": 0.0,
	},
	"cryo_walten": {
		"fur": "#d8ecfc", "fur2": "#54dafc", "hair": "#c8e6fc", "hair2": "#66d8ff",
		"skin": "#f5e4dc", "pad": "#75dcf5", "eye": "#22dcff",
		"dark": "#263b5e", "gold": "#f2cc59", "accent": "#8cf2ff", "glow": "#78f5ff",
		"cape": "#d2e6f8", "cape2": "#8ec4e8", "wing": "#56e8ff", "wing2": "#c48aff",
		"membrane": "#8ceeff", "mem2": "#c48aff", "bandage": "#e2f0fa", "metal": "#b8dff5",
		"crystal": "#72efff", "pumpkin": "#ff9c42", "claw": "#6ef0ff", "halo": "#7ef6ff",
		"shadow_tint": "#4b66a6", "outline": "#1a2a54", "ring": "#ffffff", "sparkle": "#d8fbff",
		"wing_emit": 0.28, "mem_emit": 0.22, "fur_sparkle": 0.40,
		"hover_amp": 0.065, "hover_base": 0.09,
		"lashes": 1.0, "star_pupil": 1.0, "black_sclera": 0.0, "fangs": 0.0, "third_eye": 1.0,
	},
}


static func palette_for(slug: String, p: Dictionary) -> Dictionary:
	if PALETTES.has(slug):
		return PALETTES[slug]
	var pal: Dictionary = (PALETTES["astral_winky"] as Dictionary).duplicate()
	for k: String in ["fur", "fur2", "hair", "skin", "eye"]:
		pal[k] = str(p.get(k, pal[k]))
	pal["hair2"] = pal["fur2"]
	pal["black_sclera"] = 0.0
	return pal


## Builds all 24 legend slot ShaderMaterials + outlines + face + screen materials.
static func build_materials(
	p: Dictionary, pal: Dictionary, shaders: Dictionary, screen_ids: Dictionary
) -> Dictionary:
	var mats: Array[ShaderMaterial] = []
	var sh_toon: Shader = shaders["toon"] as Shader
	var sh_hair: Shader = shaders["hair"] as Shader
	var sh_out: Shader = shaders["outline"] as Shader
	var sh_face: Shader = shaders["face"] as Shader
	var sh_screen: Shader = shaders["screen"] as Shader

	var sh_tint: Color = Color(str(pal["shadow_tint"]))
	var out_col: Color = Color(str(pal["outline"]))
	var spk_col: Color = Color(str(pal["sparkle"]))
	var ring_col: Color = Color(str(pal["ring"]))
	var wing_emit: float = float(pal["wing_emit"])
	var mem_emit: float = float(pal.get("mem_emit", wing_emit * 0.85))
	var fur_spk: float = float(pal["fur_sparkle"])

	var out_body: ShaderMaterial = _make_outline(sh_out, out_col, 0.0046, 0.65)
	var out_hair: ShaderMaterial = _make_outline(sh_out, out_col, 0.0038, 0.65)

	var c_fur: Color = Color(str(pal["fur"]))
	var c_fur2: Color = Color(str(pal["fur2"]))
	var c_hair: Color = Color(str(pal["hair"]))
	var c_hair2: Color = Color(str(pal["hair2"]))
	var c_skin: Color = Color(str(pal["skin"]))
	var c_eye: Color = Color(str(pal["eye"]))
	var c_cape: Color = Color(str(pal["cape"]))
	var c_cape2: Color = Color(str(pal["cape2"]))
	var c_wing: Color = Color(str(pal["wing"]))
	var c_wing2: Color = Color(str(pal["wing2"]))
	var c_mem2: Color = Color(str(pal.get("mem2", pal["wing2"])))
	var c_glow: Color = Color(str(pal["glow"]))
	var c_halo: Color = Color(str(pal["halo"]))
	var fur_tint: Color = sh_tint.lerp(Color(1.0, 1.0, 1.0), 0.24)
	var gold_tint: Color = sh_tint.lerp(Color("#7a5522"), 0.5)
	var ice_tint: Color = sh_tint.lerp(Color("#6cb8e6"), 0.5)

	var b: Dictionary = {
		"toon": sh_toon, "hair": sh_hair, "out": out_body, "hout": out_hair, "mats": mats,
	}
	var slot_mats: Dictionary = {
		"fur": _toon(b, c_fur, c_fur2, fur_tint, spk_col, {
			"rim": 0.10, "sec": 0.92, "spk": fur_spk, "crev": 0.48, "fuzz": 0.55, "soft": 0.14,
		}),
		"fur2": _toon(b, c_fur2, c_fur, fur_tint, spk_col, {
			"rim": 0.10, "sec": 0.85, "spk": fur_spk * 0.7, "crev": 0.48, "fuzz": 0.55, "soft": 0.14,
		}),
		"hair": _hair(b, c_hair, c_hair2, sh_tint, ring_col, spk_col, 0.82),
		"hair2": _hair(b, c_hair2, c_hair, sh_tint, ring_col, spk_col, 0.78),
		"skin": _toon(b, c_skin, c_skin, sh_tint.lerp(Color("#e8b8c8"), 0.45), spk_col, {
			"rim": 0.16, "sec": 0.0, "spk": 0.0, "crev": 0.28, "fuzz": 0.25, "soft": 0.10,
		}),
		"pad": _toon(b, Color(str(pal["pad"])), c_glow, sh_tint, spk_col, {
			"rim": 0.16, "emit": 0.08, "sec": 0.5, "spk": 0.2, "crev": 0.35, "fuzz": 0.30, "soft": 0.10,
		}),
		"eye": _toon(b, c_eye, c_glow, sh_tint, spk_col, {
			"rim": 0.45, "emit": 0.35, "sec": 0.5, "spk": 0.6,
			"crev": 0.1, "spec": 0.6, "wrap": 0.4, "outline": false,
		}),
		"dark": _toon(b, Color(str(pal["dark"])), c_fur2, sh_tint, spk_col, {
			"rim": 0.24, "sec": 0.45, "spk": 0.15, "crev": 0.55, "spec": 0.16,
		}),
		"gold": _toon(b, Color(str(pal["gold"])), Color("#fff2a6"), gold_tint, spk_col, {
			"rim": 0.62, "emit": 0.12, "sec": 0.5, "spk": 0.5,
			"crev": 0.45, "spec": 1.15, "wrap": 0.2, "matte": 0.4,
		}),
		"accent": _toon(b, Color(str(pal["accent"])), c_glow, sh_tint, spk_col, {
			"rim": 0.44, "emit": 0.16, "sec": 0.8, "spk": 0.6, "crev": 0.4, "spec": 0.4, "wrap": 0.25,
		}),
		"glow": _toon(b, c_glow, Color("#ffffff"), sh_tint, spk_col, {
			"rim": 0.55, "emit": 1.35, "sec": 0.6, "spk": 0.9,
			"crev": 0.0, "spec": 0.4, "wrap": 1.0, "outline": false,
		}),
		"cape": _toon(b, c_cape, c_cape2, sh_tint, spk_col, {
			"rim": 0.28, "emit": 0.04, "sec": 0.90, "spk": 0.60, "crev": 0.58, "wrap": 0.10, "soft": 0.09,
		}),
		"cape2": _toon(b, c_cape2, c_cape, sh_tint, spk_col, {
			"rim": 0.22, "emit": 0.02, "sec": 0.85, "spk": 0.50, "crev": 0.58, "soft": 0.09,
		}),
		"wing": _toon(b, c_wing, c_wing2, sh_tint, spk_col, {
			"rim": 0.50, "emit": wing_emit, "sec": 0.95, "spk": 1.20,
			"crev": 0.45, "spec": 0.18, "wrap": 0.65,
		}),
		"wing2": _toon(b, c_wing2, c_wing, sh_tint, spk_col, {
			"rim": 0.55, "emit": wing_emit * 1.15, "sec": 0.90, "spk": 1.30,
			"crev": 0.35, "spec": 0.20, "wrap": 0.75,
		}),
		"membrane": _toon(b, Color(str(pal["membrane"])), c_mem2, sh_tint, spk_col, {
			"rim": 0.38, "emit": mem_emit, "sec": 0.95, "spk": 0.85,
			"crev": 0.48, "spec": 0.12, "wrap": 0.45,
		}),
		"bandage": _toon(b, Color(str(pal["bandage"])), Color("#d6ccc4"), fur_tint, spk_col, {
			"rim": 0.16, "sec": 0.4, "spk": 0.0, "crev": 0.55, "fuzz": 0.25, "soft": 0.11,
		}),
		"metal": _toon(b, Color(str(pal["metal"])), Color("#eef4ff"), sh_tint, spk_col, {
			"rim": 0.52, "emit": 0.06, "sec": 0.5, "spk": 0.3,
			"crev": 0.50, "spec": 1.05, "wrap": 0.15, "matte": 0.4,
		}),
		"crystal": _toon(b, Color(str(pal["crystal"])), Color("#ffffff"), ice_tint, spk_col, {
			"rim": 0.80, "emit": 0.52, "sec": 0.8, "spk": 1.15,
			"crev": 0.22, "spec": 1.30, "wrap": 0.85, "matte": 0.4,
		}),
		"pumpkin": _toon(b, Color(str(pal["pumpkin"])), Color("#ffe86b"), sh_tint, Color("#ffe86b"), {
			"rim": 0.38, "emit": 0.14, "sec": 0.8, "spk": 1.10, "crev": 0.50, "spec": 0.28,
		}),
		"claw": _toon(b, Color(str(pal["claw"])), Color("#fff0f5"), sh_tint, spk_col, {
			"rim": 0.62, "emit": 0.78, "sec": 0.7, "spk": 0.6,
			"crev": 0.20, "spec": 0.95, "wrap": 0.70, "matte": 0.5,
		}),
		"halo": _toon(b, c_halo, Color("#ffffff"), sh_tint, spk_col, {
			"rim": 0.65, "emit": 1.45, "sec": 0.8, "spk": 1.1,
			"crev": 0.0, "spec": 0.45, "wrap": 1.0, "outline": false,
		}),
	}

	var face_mat := ShaderMaterial.new()
	face_mat.shader = sh_face
	face_mat.set_shader_parameter("skin_color", c_skin)
	face_mat.set_shader_parameter("eye_color", c_eye)
	face_mat.set_shader_parameter("outline_color", out_col)
	face_mat.set_shader_parameter("shadow_tint", sh_tint.lerp(Color("#e8c8dc"), 0.48))
	face_mat.set_shader_parameter("spooky", 1.0 if bool(p.get("spooky", false)) else 0.0)
	face_mat.set_shader_parameter("starry", 1.0)
	face_mat.set_shader_parameter("lashes", float(pal["lashes"]))
	face_mat.set_shader_parameter("star_pupil", float(pal["star_pupil"]))
	face_mat.set_shader_parameter("black_sclera", float(pal["black_sclera"]))
	face_mat.set_shader_parameter("fangs", float(pal["fangs"]))
	face_mat.set_shader_parameter("third_eye", float(pal["third_eye"]))
	face_mat.set_shader_parameter("eye_glow", 0.0)
	face_mat.set_shader_parameter("expression", 0)
	face_mat.set_shader_parameter("blink", 0.0)
	face_mat.set_shader_parameter("gaze", Vector2.ZERO)
	slot_mats["face"] = face_mat
	mats.append(face_mat)

	var screen_mat := ShaderMaterial.new()
	screen_mat.shader = sh_screen
	var tv_str: String = str(p.get("tv", "classic"))
	screen_mat.set_shader_parameter("screen_style", int(screen_ids.get(tv_str, 0)))
	screen_mat.set_shader_parameter("accent_color", c_glow)
	screen_mat.set_shader_parameter("hdr_boost", 0.55)
	slot_mats["screen"] = screen_mat
	mats.append(screen_mat)

	return {
		"slot_mats": slot_mats,
		"mats": mats,
		"face_mat": face_mat,
		"screen_mat": screen_mat,
		"outline_mat": out_body,
		"hair_outline_mat": out_hair,
		"eye_slot_mat": slot_mats["eye"],
	}


static func assign_recursive(node: Node, bundle: Dictionary) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		var nname: String = String(mi.name).to_lower()
		var mesh: Mesh = mi.mesh
		if mesh != null:
			var slot_mats: Dictionary = bundle["slot_mats"]
			var face_mat: ShaderMaterial = bundle["face_mat"] as ShaderMaterial
			var screen_mat: ShaderMaterial = bundle["screen_mat"] as ShaderMaterial
			var no_vcol: Dictionary = bundle["no_vcol"]
			var mats: Array[ShaderMaterial] = bundle["mats"]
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
				if slot == "face":
					mi.set_surface_override_material(si, face_mat)
					continue
				if slot == "screen":
					mi.set_surface_override_material(si, screen_mat)
					continue
				var base_mat: ShaderMaterial = (
					slot_mats[slot] if slot_mats.has(slot) else slot_mats["fur"]
				)
				var has_vcol: bool = (mesh.surface_get_format(si) & Mesh.ARRAY_FORMAT_COLOR) != 0
				if has_vcol:
					mi.set_surface_override_material(si, base_mat)
				else:
					mi.set_surface_override_material(si, _no_vcol(slot, base_mat, no_vcol, mats))
	for ch: Node in node.get_children():
		assign_recursive(ch, bundle)


static func _make_outline(
	sh: Shader, col: Color, width: float, dist_scale: float
) -> ShaderMaterial:
	if sh == null:
		return null
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("outline_color", col)
	mat.set_shader_parameter("outline_width", width)
	mat.set_shader_parameter("distance_scale", dist_scale)
	mat.set_shader_parameter("dissolve", 0.0)
	return mat


static func _toon(
	b: Dictionary, albedo: Color, secondary: Color,
	sh_tint: Color, spk_col: Color, opts: Dictionary
) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = b["toon"] as Shader
	mat.set_shader_parameter("albedo_color", albedo)
	mat.set_shader_parameter("secondary_color", secondary)
	mat.set_shader_parameter("shadow_tint", sh_tint)
	mat.set_shader_parameter("rim_strength", float(opts.get("rim", 0.34)))
	mat.set_shader_parameter("emission_strength", float(opts.get("emit", 0.0)))
	mat.set_shader_parameter("use_vcol_mask", 1.0)
	mat.set_shader_parameter("vcol_secondary_strength", float(opts.get("sec", 0.85)))
	mat.set_shader_parameter("vcol_sparkle_strength", float(opts.get("spk", 0.0)))
	mat.set_shader_parameter("sparkle_color", spk_col)
	mat.set_shader_parameter("vcol_crevice_strength", float(opts.get("crev", 0.45)))
	mat.set_shader_parameter("spec_strength", float(opts.get("spec", 0.0)))
	mat.set_shader_parameter("rim_wrap", float(opts.get("wrap", 0.0)))
	mat.set_shader_parameter("matte", float(opts.get("matte", 1.0)))
	mat.set_shader_parameter("fuzz_strength", float(opts.get("fuzz", 0.0)))
	mat.set_shader_parameter("cel_smoothness", float(opts.get("soft", 0.05)))
	var out_m: ShaderMaterial = b["out"] as ShaderMaterial
	if bool(opts.get("outline", true)) and out_m != null:
		mat.next_pass = out_m
	(b["mats"] as Array[ShaderMaterial]).append(mat)
	return mat


static func _hair(
	b: Dictionary, albedo: Color, secondary: Color,
	sh_tint: Color, ring_col: Color, spk_col: Color, ring_str: float
) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	var sh_h: Shader = b["hair"] as Shader
	mat.shader = sh_h if sh_h != null else b["toon"] as Shader
	mat.set_shader_parameter("albedo_color", albedo)
	mat.set_shader_parameter("secondary_color", secondary)
	mat.set_shader_parameter("shadow_tint", sh_tint)
	mat.set_shader_parameter("ring_color", ring_col)
	mat.set_shader_parameter("ring_strength", ring_str)
	mat.set_shader_parameter("use_vcol_mask", 1.0)
	mat.set_shader_parameter("vcol_secondary_strength", 0.94)
	mat.set_shader_parameter("vcol_sparkle_strength", 0.60)
	mat.set_shader_parameter("sparkle_color", spk_col)
	mat.set_shader_parameter("vcol_crevice_strength", 0.62)
	var hout: ShaderMaterial = b["hout"] as ShaderMaterial
	if hout != null:
		mat.next_pass = hout
	(b["mats"] as Array[ShaderMaterial]).append(mat)
	return mat


static func _no_vcol(
	slot: String, base_mat: ShaderMaterial, cache: Dictionary, mats: Array[ShaderMaterial]
) -> ShaderMaterial:
	if cache.has(slot):
		return cache[slot] as ShaderMaterial
	var dup: ShaderMaterial = base_mat.duplicate() as ShaderMaterial
	dup.set_shader_parameter("use_vcol_mask", 0.0)
	cache[slot] = dup
	mats.append(dup)
	return dup
