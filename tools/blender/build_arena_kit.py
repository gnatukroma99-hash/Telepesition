"""Procedural 3D battle arena environment kit generator for Telepuztopia (Stage 3D-2).

Builds the Teletubby-land battle stage kit under a single `arena` root empty and
exports a clean Y-up GLB with exact fixed names, pivots, smooth normals, and
material slots for Godot 4.3 (`assets/models/arena_kit.glb`).

Headless usage:
    blender --background --factory-startup --python tools/blender/build_arena_kit.py -- <out.glb>

Optional EEVEE preview renders (with temporary ~1 m fighter placeholders, never exported):
    blender --background --factory-startup --python tools/blender/build_arena_kit.py -- <out.glb> --renders <shots_dir>
"""

import math
import os
import sys
import bpy
import bmesh
from mathutils import Matrix, Vector


# ---------------------------------------------------------------------------
# Coordinate Conversion (Godot Y-up -> Blender Z-up)
# Godot +X = right, +Y = up, +Z = towards camera
# Blender +X = right, -Y = towards camera, +Z = up
# ---------------------------------------------------------------------------

def g2b(gx, gy, gz):
    """Convert Godot (X, Y, Z) metres to Blender (X, Y, Z) metres."""
    return (float(gx), float(-gz), float(gy))


def b2g(bx, by, bz):
    """Convert Blender (X, Y, Z) metres to Godot (X, Y, Z) metres."""
    return (float(bx), float(bz), float(-by))


# ---------------------------------------------------------------------------
# Fixed Contract Constants (DO NOT RENAME OBJECTS, SLOTS, OR PIVOTS)
# ---------------------------------------------------------------------------

# Allowed material slot names ONLY (17 slots from contract §2)
# (sRGB RGBA, roughness, metallic, emission_strength)
MATERIAL_SPECS = {
    "grass":         ((0.285, 0.720, 0.235, 1.0), 0.80, 0.00, 0.00),  # Lush Teletubby meadow green
    "grass2":        ((0.395, 0.805, 0.275, 1.0), 0.78, 0.00, 0.00),  # Sunlit spring-meadow patch
    "sand":          ((0.895, 0.815, 0.615, 1.0), 0.82, 0.00, 0.00),  # Warm stepping-stone sand
    "stone":         ((0.805, 0.835, 0.875, 1.0), 0.70, 0.00, 0.00),  # Soft pastel light grey stone
    "rune":          ((0.220, 0.840, 1.000, 1.0), 0.48, 0.00, 1.45),  # Glowing arena rune ring
    "crystal":       ((0.540, 0.390, 1.000, 1.0), 0.20, 0.05, 0.95),  # Faceted element crystal
    "dome_trim":     ((0.915, 0.925, 0.945, 1.0), 0.58, 0.00, 0.00),  # Crisp cream-white Superdome concrete
    "window":        ((0.460, 0.860, 1.000, 1.0), 0.16, 0.05, 0.85),  # Bright glowing porthole glass
    "metal":         ((0.680, 0.735, 0.815, 1.0), 0.34, 0.58, 0.00),  # Toy-like brushed silver metal
    "wood":          ((0.585, 0.385, 0.235, 1.0), 0.80, 0.00, 0.00),  # Warm storybook tree trunk
    "leaf":          ((0.185, 0.650, 0.265, 1.0), 0.74, 0.00, 0.00),  # Rich cartoon foliage green
    "petal":         ((0.985, 0.475, 0.695, 1.0), 0.55, 0.00, 0.00),  # Cheerful pastel rose-pink petal
    "petal2":        ((0.620, 0.545, 0.990, 1.0), 0.55, 0.00, 0.00),  # Soft pastel lavender petal
    "flower_center": ((1.000, 0.815, 0.205, 1.0), 0.52, 0.00, 0.05),  # Sunny buttercup yellow center
    "gold":          ((0.990, 0.775, 0.215, 1.0), 0.28, 0.65, 0.12),  # Warm toy gold
    "cloud":         ((0.975, 0.985, 1.000, 1.0), 0.86, 0.00, 0.14),  # Fluffy bright white cloud
    "dark":          ((0.145, 0.125, 0.225, 1.0), 0.60, 0.05, 0.00),  # Soft cartoon navy-charcoal shadow
}

# Slot coordinates in Godot space (origin = TOP centre at y = 0.12)
PLATFORM_SPECS = [
    ("platform_pl_0", (-1.55, 0.12,  0.65), 0.62, True),
    ("platform_pl_1", (-2.85, 0.12,  0.05), 0.50, False),
    ("platform_pl_2", (-2.75, 0.12,  1.45), 0.50, False),
    ("platform_en_0", ( 1.55, 0.12, -0.65), 0.62, True),
    ("platform_en_1", ( 2.85, 0.12, -1.35), 0.50, False),
    ("platform_en_2", ( 2.95, 0.12,  0.00), 0.50, False),
]

# Landmark coordinates (Godot space)
SUPERDOME_GODOT_POS = (-8.8, 0.0, -14.8)
WINDMILL_GODOT_XZ = (9.6, -16.8)
SPEAKER_GODOT_POS = (-1.95, 0.0, -3.85)  # r = 4.32 m, clean back-left gap between pl_0 and center

# Clouds in Godot space (y in 9..16, behind the battle)
# Lower row (y 9.2..10.2 at z -66..-74) floats cleanly in the 3:1 overview sky;
# upper row (y 13.5..15.2) enriches low-angle attack/intro/victory shots.
CLOUD_SPECS = [
    ("cloud_0", (-29.0,  9.5, -68.0), 1.15, 101),
    ("cloud_1", ( -2.0, 10.1, -74.0), 1.30, 202),
    ("cloud_2", ( 25.0,  9.3, -66.0), 1.12, 303),
    ("cloud_3", (-17.0, 13.8, -56.0), 1.00, 404),
    ("cloud_4", ( 13.5, 15.0, -58.0), 1.05, 505),
]

COLLECTION_NAME = "ArenaKit"
PREVIEW_COLLECTION_NAME = "ArenaKitPreview"


# ---------------------------------------------------------------------------
# Math & Terrain Height Functions (shared across terrain & props)
# ---------------------------------------------------------------------------

def srgb_to_linear(c):
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def hex_to_rgba(hex_str):
    h = hex_str.lstrip("#")
    r = srgb_to_linear(int(h[0:2], 16) / 255.0)
    g = srgb_to_linear(int(h[2:4], 16) / 255.0)
    b = srgb_to_linear(int(h[4:6], 16) / 255.0)
    return (r, g, b, 1.0)


def smoothstep(edge0, edge1, x):
    if edge1 == edge0:
        return 0.0
    t = max(0.0, min(1.0, (x - edge0) / (edge1 - edge0)))
    return t * t * (3.0 - 2.0 * t)


def gauss2d(x, y, cx, cy, sx, sy):
    dx = (x - cx) / sx
    dy = (y - cy) / sy
    return math.exp(-0.5 * (dx * dx + dy * dy))


def ground_height_b(bx, by):
    """Height (Blender Z) of the meadow disc `ground` (r <= 16.5 m).
    Strictly flat (0.0) inside r <= 4.65 m; gentle rolling swell outside;
    stays very low on the camera side (by < 0) and forms a clean terrace in front of Superdome.
    """
    r = math.hypot(bx, by)
    if r <= 4.65:
        return 0.0

    t = smoothstep(4.65, 15.0, r)
    front_atten = 0.18 + 0.82 * smoothstep(-6.0, 4.0, by)

    wave = (
        0.24 * math.sin(bx * 0.22 + 0.5) * math.cos(by * 0.20 - 0.3)
        + 0.18 * math.sin((bx - by) * 0.15 + 0.8)
        + 0.18
    )
    h = t * front_atten * max(0.0, wave)

    # Gentle natural rise near the outer back edge
    h += smoothstep(10.0, 16.5, by) * 0.35

    # Clean flat cradle in front of and beneath Superdome (-8.8, +14.8)
    dome_clear = gauss2d(bx, by, -8.8, 13.6, 5.2, 4.6)
    h *= (1.0 - 0.92 * dome_clear)

    return h


def hills_height_b(bx, by):
    """Height (Blender Z) of the surrounding rolling hills ring `hills_far` (r = 12..34 m).
    Designed so the 3:1 overview camera sees layered rolling hills (2..5.5 m) WITH open blue sky
    above them, Superdome nestled in a back-left hill, and Windmill perched on a back-right hill.
    Front (+Z Godot = -Y Blender) stays very low so no camera is blocked.
    """
    r = math.hypot(bx, by)
    inner_blend = smoothstep(13.0, 22.0, r)
    outer_blend = 1.0 - 0.42 * smoothstep(29.0, 34.5, r)

    # Full height in back/sides (by > -2), very low in front of camera (by < -4)
    cam_clear = smoothstep(-7.5, 4.0, by)
    front_factor = 0.16 + 0.84 * cam_clear

    ang = math.atan2(by, bx)
    # Soft rolling hills rising to ~1.8..2.9 m across the mid-back horizon
    base_rolls = (
        1.55
        + 0.55 * math.sin(ang * 3.0 + 0.5)
        + 0.38 * math.cos(ang * 5.0 - 0.8)
    )
    h = inner_blend * outer_blend * front_factor * max(0.25, base_rolls)

    # Sculpted Teletubby-land hero hills (Blender +Y = Godot -Z):
    # 1) Far-left sweeping rolling hill (-24, 21) -> peaks ~4.6 m framing left sky edge
    h += 2.60 * gauss2d(bx, by, -24.5, 21.5, 6.8, 6.2) * outer_blend
    # 2) Hill behind the BACK half of Superdome (-11.2, 20.5) so it's half-in-a-hill
    h += 1.55 * gauss2d(bx, by, -11.4, 20.8, 5.4, 4.4) * outer_blend
    # 3) Center-back soft gentle twin swells (-3.5, 27.5) & (5.5, 28.0) -> ~3.0 m so sky + clouds shine above
    h += 1.25 * gauss2d(bx, by, -3.5, 27.5, 7.2, 5.2) * outer_blend
    h += 1.15 * gauss2d(bx, by,  5.5, 28.0, 6.8, 5.0) * outer_blend
    # 4) Windmill hillock directly under (9.6, 16.8) -> soft ~1.1 m crest so full pinwheel sits against sky!
    h += 0.65 * gauss2d(bx, by,  9.6, 16.8, 4.5, 3.8)
    # 5) Far-right sweeping high hill (24.0, 22.0) -> peaks ~4.5 m framing right sky edge
    h += 2.55 * gauss2d(bx, by, 24.0, 22.0, 6.8, 6.0) * outer_blend
    # 6) Mid-left and mid-right gentle side hills framing wide shots
    h += 1.20 * gauss2d(bx, by, -23.0,  2.5, 6.0, 6.0) * outer_blend
    h += 1.20 * gauss2d(bx, by,  23.5,  3.0, 6.0, 6.0) * outer_blend

    # Carve clean meadow valley in front of Superdome (-9.0, 12.8) so door & windows are 100% clear
    dome_valley = gauss2d(bx, by, -9.0, 12.8, 5.2, 4.0)
    h *= (1.0 - 0.94 * dome_valley)

    # Gentle saddle dip around windmill base (9.6, 16.8) so it sits at ~1.20 m with sky headroom even at 12-o'clock blade spin
    wm_saddle = gauss2d(bx, by, 9.6, 16.8, 5.8, 4.8)
    h = h * (1.0 - 0.56 * wm_saddle) + 0.48 * wm_saddle

    # Tuck the inner lip cleanly underneath `ground` at r <= 13.8 m
    lip_dip = (1.0 - smoothstep(12.0, 14.5, r)) * 0.32
    h = h - lip_dip

    # Strictly low in front of the camera (+Z Godot = -Y Blender)
    if by < -3.0:
        cap = 0.70 + 0.45 * smoothstep(-9.0, -3.0, by)
        h = min(h, cap)

    return h


def surface_height_b(bx, by):
    """Combined terrain height for placing props accurately on ground/hills."""
    r = math.hypot(bx, by)
    gh = ground_height_b(bx, by)
    if r <= 12.0:
        return gh
    hh = hills_height_b(bx, by)
    if r >= 16.5:
        return hh
    return max(gh, hh)


# ---------------------------------------------------------------------------
# Scene & Material Setup (Safe in BOTH Headless and Interactive Blender MCP)
# ---------------------------------------------------------------------------

def ensure_node_tree(mat_or_world):
    if mat_or_world.node_tree is None:
        mat_or_world.use_nodes = True
    return mat_or_world.node_tree


def reset_scene():
    if bpy.app.background:
        bpy.ops.wm.read_homefile(use_empty=True, use_factory_startup=True)
    else:
        for cname in (COLLECTION_NAME, PREVIEW_COLLECTION_NAME):
            if cname in bpy.data.collections:
                old_col = bpy.data.collections[cname]
                for obj in list(old_col.objects):
                    bpy.data.objects.remove(obj, do_unlink=True)
                bpy.data.collections.remove(old_col)
        for mname in list(MATERIAL_SPECS.keys()):
            if mname in bpy.data.materials:
                bpy.data.materials.remove(bpy.data.materials[mname])
        for mat in list(bpy.data.materials):
            if mat.name.startswith("_preview_"):
                bpy.data.materials.remove(mat)
        for mesh in list(bpy.data.meshes):
            if mesh.users == 0:
                bpy.data.meshes.remove(mesh)
    scene = bpy.context.scene
    scene.unit_settings.system = "METRIC"
    scene.unit_settings.scale_length = 1.0


def create_materials():
    mats = {}
    for name, (rgba_srgb, rough, metallic, emit) in MATERIAL_SPECS.items():
        mat = bpy.data.materials.new(name=name)
        nt = ensure_node_tree(mat)
        bsdf = nt.nodes.get("Principled BSDF")
        lin = (
            srgb_to_linear(rgba_srgb[0]),
            srgb_to_linear(rgba_srgb[1]),
            srgb_to_linear(rgba_srgb[2]),
            rgba_srgb[3],
        )
        bsdf.inputs["Base Color"].default_value = lin
        bsdf.inputs["Roughness"].default_value = rough
        bsdf.inputs["Metallic"].default_value = metallic
        if emit > 0.0:
            bsdf.inputs["Emission Color"].default_value = lin
            bsdf.inputs["Emission Strength"].default_value = emit
        mats[name] = mat
    return mats


def create_empty(name, parent, location_b, collection):
    obj = bpy.data.objects.new(name, None)
    obj.empty_display_type = "PLAIN_AXES"
    obj.empty_display_size = 0.5
    collection.objects.link(obj)
    if parent is not None:
        obj.parent = parent
        obj.matrix_parent_inverse.identity()
    obj.location = Vector(location_b)
    obj.rotation_euler = (0.0, 0.0, 0.0)
    obj.scale = (1.0, 1.0, 1.0)
    return obj


def finalize_mesh(name, bm, mat_list, parent, location_b, collection, smooth=True):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    for mat in mat_list:
        mesh.materials.append(mat)
    if len(mesh.polygons) > 0:
        mesh.polygons.foreach_set("use_smooth", [smooth] * len(mesh.polygons))
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    collection.objects.link(obj)
    if parent is not None:
        obj.parent = parent
        obj.matrix_parent_inverse.identity()
    obj.location = Vector(location_b)
    obj.rotation_euler = (0.0, 0.0, 0.0)
    obj.scale = (1.0, 1.0, 1.0)
    return obj


# ---------------------------------------------------------------------------
# BMesh Geometry Primitives
# ---------------------------------------------------------------------------

def assign_faces_mat(bm, verts, mat_idx):
    vset = set(verts)
    for f in bm.faces:
        if all(v in vset for v in f.verts):
            f.material_index = mat_idx


def add_ellipsoid(bm, center, radii, segs=12, rings=8, mat_idx=0, rot_euler=(0.0, 0.0, 0.0), deform_fn=None):
    res = bmesh.ops.create_uvsphere(bm, u_segments=segs, v_segments=rings, radius=1.0)
    verts = res["verts"]
    cx, cy, cz = center
    rx, ry, rz = radii
    rot_m = (
        Matrix.Rotation(rot_euler[2], 3, "Z")
        @ Matrix.Rotation(rot_euler[1], 3, "Y")
        @ Matrix.Rotation(rot_euler[0], 3, "X")
    )
    for v in verts:
        ux, uy, uz = v.co.x, v.co.y, v.co.z
        x, y, z = ux * rx, uy * ry, uz * rz
        if deform_fn is not None:
            x, y, z = deform_fn(x, y, z, ux, uy, uz)
        p = rot_m @ Vector((x, y, z))
        v.co = Vector((cx + p.x, cy + p.y, cz + p.z))
    assign_faces_mat(bm, verts, mat_idx)
    return verts


def add_lathe(bm, profile_rz, segs=20, center=(0.0, 0.0, 0.0), cap_bottom=True, cap_top=True, mat_idx=0, rot_euler=(0.0, 0.0, 0.0)):
    """Revolve a list of (radius, z) profile points around local Z."""
    cx, cy, cz = center
    rot_m = (
        Matrix.Rotation(rot_euler[2], 3, "Z")
        @ Matrix.Rotation(rot_euler[1], 3, "Y")
        @ Matrix.Rotation(rot_euler[0], 3, "X")
    )
    rings = []
    all_verts = []
    for r, z in profile_rz:
        ring = []
        for s in range(segs):
            ang = 2.0 * math.pi * s / segs
            p = rot_m @ Vector((r * math.cos(ang), r * math.sin(ang), z))
            v = bm.verts.new((cx + p.x, cy + p.y, cz + p.z))
            ring.append(v)
            all_verts.append(v)
        rings.append(ring)

    for i in range(len(rings) - 1):
        r0 = rings[i]
        r1 = rings[i + 1]
        for s in range(segs):
            s_next = (s + 1) % segs
            f = bm.faces.new((r0[s], r0[s_next], r1[s_next], r1[s]))
            f.material_index = mat_idx

    if cap_bottom and profile_rz[0][0] > 1e-5:
        p = rot_m @ Vector((0.0, 0.0, profile_rz[0][1]))
        vc = bm.verts.new((cx + p.x, cy + p.y, cz + p.z))
        all_verts.append(vc)
        r0 = rings[0]
        for s in range(segs):
            s_next = (s + 1) % segs
            f = bm.faces.new((vc, r0[s_next], r0[s]))
            f.material_index = mat_idx

    if cap_top and profile_rz[-1][0] > 1e-5:
        p = rot_m @ Vector((0.0, 0.0, profile_rz[-1][1]))
        vc = bm.verts.new((cx + p.x, cy + p.y, cz + p.z))
        all_verts.append(vc)
        rt = rings[-1]
        for s in range(segs):
            s_next = (s + 1) % segs
            f = bm.faces.new((vc, rt[s], rt[s_next]))
            f.material_index = mat_idx

    return all_verts


def add_flat_ring(bm, r_inner, r_outer, z_bot, z_top, segs=32, center=(0.0, 0.0, 0.0), mat_idx=0):
    """Create a clean solid annulus ring centered at `center`."""
    cx, cy, cz = center
    in_bot, out_bot, out_top, in_top = [], [], [], []
    for s in range(segs):
        ang = 2.0 * math.pi * s / segs
        ca, sa = math.cos(ang), math.sin(ang)
        in_bot.append(bm.verts.new((cx + r_inner * ca, cy + r_inner * sa, cz + z_bot)))
        out_bot.append(bm.verts.new((cx + r_outer * ca, cy + r_outer * sa, cz + z_bot)))
        out_top.append(bm.verts.new((cx + r_outer * ca, cy + r_outer * sa, cz + z_top)))
        in_top.append(bm.verts.new((cx + r_inner * ca, cy + r_inner * sa, cz + z_top)))

    for s in range(segs):
        sn = (s + 1) % segs
        for quad in (
            (in_top[s], out_top[s], out_top[sn], in_top[sn]),
            (out_bot[s], out_bot[sn], out_top[sn], out_top[s]),
            (in_bot[sn], in_bot[s], in_top[s], in_top[sn]),
        ):
            f = bm.faces.new(quad)
            f.material_index = mat_idx


def add_tube(bm, points, radii, segs=8, cap_ends=True, closed=False, mat_idx=0):
    """Sweep a circular tube along a 3D polyline `points` with per-point `radii`."""
    pts = [Vector(p) for p in points]
    n = len(pts)
    rings = []
    prev_nrm = None

    for i in range(n):
        if closed:
            tangent = (pts[(i + 1) % n] - pts[(i - 1) % n]).normalized()
        elif i == 0:
            tangent = (pts[1] - pts[0]).normalized()
        elif i == n - 1:
            tangent = (pts[-1] - pts[-2]).normalized()
        else:
            tangent = (pts[i + 1] - pts[i - 1]).normalized()

        if prev_nrm is None:
            ref = Vector((0.0, 0.0, 1.0)) if abs(tangent.z) < 0.9 else Vector((1.0, 0.0, 0.0))
            nrm = tangent.cross(ref).normalized()
        else:
            nrm = prev_nrm - tangent * prev_nrm.dot(tangent)
            if nrm.length < 1e-5:
                ref = Vector((0.0, 0.0, 1.0)) if abs(tangent.z) < 0.9 else Vector((1.0, 0.0, 0.0))
                nrm = tangent.cross(ref).normalized()
            else:
                nrm.normalize()
        binrm = tangent.cross(nrm).normalized()
        prev_nrm = nrm

        r = radii[i]
        ring = []
        for s in range(segs):
            ang = 2.0 * math.pi * s / segs
            offset = (math.cos(ang) * nrm + math.sin(ang) * binrm) * r
            ring.append(bm.verts.new(pts[i] + offset))
        rings.append(ring)

    seg_count = n if closed else n - 1
    for i in range(seg_count):
        r0, r1 = rings[i], rings[(i + 1) % n]
        for s in range(segs):
            sn = (s + 1) % segs
            f = bm.faces.new((r0[s], r0[sn], r1[sn], r1[s]))
            f.material_index = mat_idx

    if cap_ends and not closed:
        vc0 = bm.verts.new(pts[0])
        vc1 = bm.verts.new(pts[-1])
        for s in range(segs):
            sn = (s + 1) % segs
            f0 = bm.faces.new((vc0, rings[0][sn], rings[0][s]))
            f0.material_index = mat_idx
            f1 = bm.faces.new((vc1, rings[-1][s], rings[-1][sn]))
            f1.material_index = mat_idx

    return rings


def add_crystal_prism(bm, base, tip, r_base, sides=5, mid_t=0.66, mid_scale=0.84, mat_idx=0):
    """Faceted tapered crystal shard from `base` to `tip`."""
    p0 = Vector(base)
    p1 = Vector(tip)
    axis = p1 - p0
    length = axis.length
    if length < 1e-5:
        return
    u = axis / length
    ref = Vector((0.0, 0.0, 1.0)) if abs(u.z) < 0.9 else Vector((1.0, 0.0, 0.0))
    e1 = u.cross(ref).normalized()
    e2 = u.cross(e1).normalized()

    p_mid = p0.lerp(p1, mid_t)
    ring0 = []
    ring1 = []
    for s in range(sides):
        ang = 2.0 * math.pi * s / sides
        d = math.cos(ang) * e1 + math.sin(ang) * e2
        ring0.append(bm.verts.new(p0 + d * r_base))
        ring1.append(bm.verts.new(p_mid + d * (r_base * mid_scale)))
    v_tip = bm.verts.new(p1)

    for s in range(sides):
        sn = (s + 1) % sides
        f_side = bm.faces.new((ring0[s], ring0[sn], ring1[sn], ring1[s]))
        f_side.material_index = mat_idx
        f_tip = bm.faces.new((ring1[s], ring1[sn], v_tip))
        f_tip.material_index = mat_idx


def add_petal_disc(bm, center, rot_m, rx, ry, thick, mat_idx=0):
    """Low-poly plump 6-sided pillowy cartoon flower petal (only 24 tris vs 80+ for UV sphere)."""
    # 6 perimeter verts + top & bottom dome centers = 12 triangles (or 2-ring = 24 tris? 12 tris is super crisp!)
    # Let's use 7 perimeter verts + top & bottom centers = 14 tris, smooth shaded -> cute pillowy petal!
    segs = 7
    v_top = bm.verts.new(center + rot_m @ Vector((0.0, 0.0, thick)))
    v_bot = bm.verts.new(center + rot_m @ Vector((0.0, 0.0, -thick * 0.6)))
    ring = []
    for s in range(segs):
        ang = 2.0 * math.pi * s / segs
        # Slight teardrop fullness toward outer tip (+X)
        ca, sa = math.cos(ang), math.sin(ang)
        widen = 1.0 + 0.16 * max(0.0, ca)
        lp = Vector((ca * rx, sa * ry * widen, 0.0))
        ring.append(bm.verts.new(center + rot_m @ lp))
    for s in range(segs):
        sn = (s + 1) % segs
        ft = bm.faces.new((v_top, ring[s], ring[sn]))
        ft.material_index = mat_idx
        fb = bm.faces.new((v_bot, ring[sn], ring[s]))
        fb.material_index = mat_idx


# ---------------------------------------------------------------------------
# Arena Component Builders
# ---------------------------------------------------------------------------

def build_ground(root, mats, col):
    """Meadow disc r~16.5 m, flat inside r <= 4.65 m, gentle undulation outside.
    Clean radial grass + sunlit grass2 clearing + rounded sandy stepping stones toward Superdome.
    Material slots: grass (0), grass2 (1), sand (2).
    """
    bm = bmesh.new()
    ang_segs = 44
    radii = [0.0, 1.4, 2.7, 3.76, 4.65, 6.0, 7.6, 9.4, 11.4, 13.4, 15.0, 16.6]

    v_center = bm.verts.new((0.0, 0.0, ground_height_b(0.0, 0.0)))
    rings = []
    for r in radii[1:]:
        ring = []
        for s in range(ang_segs):
            ang = 2.0 * math.pi * s / ang_segs
            bx = r * math.cos(ang)
            by = r * math.sin(ang)
            bz = ground_height_b(bx, by)
            ring.append(bm.verts.new((bx, by, bz)))
        rings.append(ring)

    # Center fan: bright sunlit inner battle meadow (grass2 = 1)
    r0 = rings[0]
    for s in range(ang_segs):
        sn = (s + 1) % ang_segs
        f = bm.faces.new((v_center, r0[s], r0[sn]))
        f.material_index = 1

    # Concentric quads: clean ring-aligned transitions (no jagged sawtooth boundaries!)
    # Rings 0..2 (r <= 3.76): sunlit inner arena meadow (grass2)
    # Rings 3..5 (r 3.76..7.6): rich framing meadow (grass)
    # Rings 6..8 (r 7.6..13.4): gentle sunlit outer meadow sweep (grass2 on sunlit half)
    # Rings 9..10 (r 13.4..16.6): rich green transition into hills_far (grass)
    for ri in range(len(rings) - 1):
        ra, rb = rings[ri], rings[ri + 1]
        for s in range(ang_segs):
            sn = (s + 1) % ang_segs
            f = bm.faces.new((ra[s], rb[s], rb[sn], ra[sn]))
            if ri <= 1:
                f.material_index = 1  # bright sunlit arena center inside battle_ring
            elif ri in (5, 6, 7):
                # Smooth crescent meadow patch on the outer sunlit meadow
                ang = 2.0 * math.pi * (s + 0.5) / ang_segs
                f.material_index = 1 if math.sin(ang - 0.35) > -0.15 else 0
            else:
                f.material_index = 0

    # Cute rounded sandy stepping stones (`sand`, mat 2) curving from arena edge toward Superdome (-8.8, -14.8)
    stepping_stones_godot = [
        (-2.95, -4.70, 0.44, 0.34,  0.35),
        (-3.65, -5.85, 0.48, 0.36,  0.55),
        (-4.50, -7.05, 0.46, 0.35,  0.42),
        (-5.25, -8.30, 0.50, 0.38,  0.65),
        (-6.05, -9.55, 0.48, 0.36,  0.48),
        (-6.85, -10.80, 0.52, 0.40, 0.52),
    ]
    for gx, gz, rx, ry, yaw in stepping_stones_godot:
        bx, by, _ = g2b(gx, 0.0, gz)
        bz = ground_height_b(bx, by)
        add_ellipsoid(
            bm,
            (bx, by, bz + 0.010),
            (rx, ry, 0.032),
            segs=10,
            rings=4,
            mat_idx=2,
            rot_euler=(0.0, 0.0, yaw),
        )

    return finalize_mesh(
        "ground",
        bm,
        [mats["grass"], mats["grass2"], mats["sand"]],
        root,
        (0.0, 0.0, 0.0),
        col,
        smooth=True,
    )


def build_battle_ring(root, mats, col):
    """Thin rune circle on the ground r~3.76 m (~1 cm above ground), slot `rune`."""
    bm = bmesh.new()
    # Main glowing battle ring (clears pl_2/en_1 outer edge at 3.65 m)
    add_flat_ring(bm, 3.69, 3.84, 0.004, 0.015, segs=44, mat_idx=0)
    # Delicate center arena emblem circle
    add_flat_ring(bm, 0.54, 0.62, 0.004, 0.013, segs=24, mat_idx=0)

    # 8 crisp diamond rune markers around outer rim
    for i in range(8):
        ang = 2.0 * math.pi * i / 8.0 + math.pi / 8.0
        ca, sa = math.cos(ang), math.sin(ang)
        rc = 3.97
        cx, cy = rc * ca, rc * sa
        rad_dir = Vector((ca, sa, 0.0))
        tan_dir = Vector((-sa, ca, 0.0))
        pts_2d = [
            rad_dir * 0.15,
            tan_dir * 0.095,
            -rad_dir * 0.10,
            -tan_dir * 0.095,
        ]
        bot = [bm.verts.new(Vector((cx, cy, 0.004)) + p) for p in pts_2d]
        top = [bm.verts.new(Vector((cx, cy, 0.015)) + p) for p in pts_2d]
        f_top = bm.faces.new(top)
        f_top.material_index = 0
        for k in range(4):
            kn = (k + 1) % 4
            fs = bm.faces.new((bot[k], bot[kn], top[kn], top[k]))
            fs.material_index = 0

    return finalize_mesh(
        "battle_ring",
        bm,
        [mats["rune"]],
        root,
        (0.0, 0.0, 0.0),
        col,
        smooth=False,
    )


def build_platforms(root, mats, col):
    """6 rounded stone pads at the exact §1 slot positions.
    Origin = TOP centre at Godot y = 0.12 (Blender z = 0.12).
    Material slots: stone (0), rune (1).
    """
    objs = []
    for name, gpos, radius, is_active in PLATFORM_SPECS:
        bm = bmesh.new()
        segs = 24 if is_active else 20

        # Chunky stepped stone pad: flat top strictly at local z = 0.0 (world y = 0.12),
        # base anchored at local z = -0.145 (world y = -0.025).
        profile = [
            (radius * 1.10, -0.145),
            (radius * 1.08, -0.082),
            (radius * 1.01, -0.056),
            (radius * 1.00, -0.018),
            (radius * 0.96,  0.000),
        ]
        add_lathe(bm, profile, segs=segs, cap_bottom=False, cap_top=True, mat_idx=0)

        # Glowing inset rune ring sitting cleanly 3 mm proud of top face
        r_in = radius * 0.74
        r_out = radius * 0.85
        add_flat_ring(bm, r_in, r_out, -0.002, 0.003, segs=segs, mat_idx=1)

        if is_active:
            for k in range(4):
                ang = k * math.pi * 0.5 + math.pi * 0.25
                ca, sa = math.cos(ang), math.sin(ang)
                c = Vector((radius * 0.90 * ca, radius * 0.90 * sa, 0.0))
                rd = Vector((ca, sa, 0.0))
                td = Vector((-sa, ca, 0.0))
                q = [
                    c + rd * 0.032 + td * 0.025,
                    c - rd * 0.032 + td * 0.025,
                    c - rd * 0.032 - td * 0.025,
                    c + rd * 0.032 - td * 0.025,
                ]
                vb = [bm.verts.new(p + Vector((0.0, 0.0, -0.002))) for p in q]
                vt = [bm.verts.new(p + Vector((0.0, 0.0,  0.0035))) for p in q]
                f = bm.faces.new(vt)
                f.material_index = 1
                for j in range(4):
                    jn = (j + 1) % 4
                    fs = bm.faces.new((vb[j], vb[jn], vt[jn], vt[j]))
                    fs.material_index = 1

        obj = finalize_mesh(
            name,
            bm,
            [mats["stone"], mats["rune"]],
            root,
            g2b(*gpos),
            col,
            smooth=True,
        )
        objs.append(obj)
    return objs


def build_hills_far(root, mats, col):
    """Ring of soft rolling Teletubby-land hills r = 12..34 m, LOW in front of camera (+Z Godot).
    Material slots: grass (0), grass2 (1).
    """
    bm = bmesh.new()
    ang_segs = 56
    radii = [12.0, 14.5, 17.5, 20.8, 24.2, 27.6, 31.0, 34.5]

    rings = []
    for r in radii:
        ring = []
        for s in range(ang_segs):
            ang = 2.0 * math.pi * s / ang_segs
            bx = r * math.cos(ang)
            by = r * math.sin(ang)
            bz = hills_height_b(bx, by)
            ring.append(bm.verts.new((bx, by, bz)))
        rings.append(ring)

    for ri in range(len(rings) - 1):
        ra, rb = rings[ri], rings[ri + 1]
        for s in range(ang_segs):
            sn = (s + 1) % ang_segs
            f = bm.faces.new((ra[s], rb[s], rb[sn], ra[sn]))
            # Clean banded rolling-hill color separation (sunlit mid-ridge in grass2, deeper back hills in grass)
            f.material_index = 1 if ri in (2, 3) else 0

    return finalize_mesh(
        "hills_far",
        bm,
        [mats["grass"], mats["grass2"]],
        root,
        (0.0, 0.0, 0.0),
        col,
        smooth=True,
    )


def build_superdome(root, mats, col):
    """Супердом (Tubbytronic Superdome) at Godot ~(-8.8, 0.0, -14.8), half nestled in a hill.
    Clean iconic grassy mound dome, sweeping white concrete entrance arch, recessed round door,
    3 crisp glowing round porthole windows, and rooftop periscope dome vent.
    Material slots: grass (0), dome_trim (1), window (2), metal (3), dark (4).
    """
    bm = bmesh.new()

    # 1. Main lush grass-covered Teletubby dome mound (`grass`, mat 0)
    # Wide, cozy half-sphere dome (rx=3.25, ry=2.85, rz=2.45) extending down -0.60 m into terrain
    def dome_deform(x, y, z, ux, uy, uz):
        if uz < -0.10:
            z = -0.60
        else:
            z = max(-0.60, z * (1.0 + 0.06 * (1.0 - uz * uz)))
        return x, y, z

    add_ellipsoid(bm, (0.0, 0.0, 0.05), (3.25, 2.85, 2.45), segs=22, rings=12, mat_idx=0, deform_fn=dome_deform)

    # 2. Iconic sweeping white concrete entrance eyebrow/arch (`dome_trim`, mat 1)
    # Clean arch rib framing the front doorway without bloating over the windows!
    arch_pts = []
    arch_rads = []
    for i in range(11):
        t = i / 10.0
        ang = math.pi * (0.02 + 0.96 * t)
        ax = -1.32 * math.cos(ang)
        az = 0.04 + 1.62 * math.sin(ang)
        # Hug the front curvature of the grass dome (sticks cleanly proud of the grass!)
        ay = -2.66 + 0.34 * (ax / 1.32) ** 2 + 0.24 * (az / 1.62) ** 2
        arch_pts.append((ax, ay, az))
        arch_rads.append(0.20 - 0.02 * abs(t - 0.5))
    add_tube(bm, arch_pts, arch_rads, segs=8, cap_ends=True, mat_idx=1)

    # Recessed front white concrete threshold apron & neat entrance vestibule wall (`dome_trim`, mat 1)
    add_ellipsoid(bm, (0.0, -2.88, 0.02), (1.38, 0.58, 0.16), segs=14, rings=5, mat_idx=1)

    # 3. Crisp round doorway opening (`dome_trim` ring mat 1, `dark` recessed portal mat 4, `metal` frame/door mat 3)
    door_c = Vector((0.0, -2.74, 0.80))
    door_pts = []
    for i in range(14):
        ang = 2.0 * math.pi * i / 14.0
        door_pts.append((
            door_c.x + 0.68 * math.cos(ang),
            door_c.y - 0.05,
            door_c.z + 0.72 * math.sin(ang),
        ))
    add_tube(bm, door_pts, [0.11] * len(door_pts), segs=6, closed=True, mat_idx=1)

    # Deep dark round portal opening (protrudes slightly ahead of grass, inside the white door ring)
    add_ellipsoid(bm, (0.0, -2.76, 0.80), (0.64, 0.18, 0.68), segs=14, rings=7, mat_idx=4)

    # Cute metallic curved sliding door hatch half-panel & central valve accent (`metal`, mat 3)
    add_lathe(
        bm,
        [(0.62, -0.02), (0.62, 0.04), (0.50, 0.04), (0.50, -0.02)],
        segs=14,
        center=(0.0, -2.85, 0.80),
        cap_bottom=False,
        cap_top=False,
        mat_idx=3,
        rot_euler=(math.radians(90.0), 0.0, 0.0),
    )
    add_ellipsoid(bm, (0.0, -2.92, 0.80), (0.18, 0.05, 0.18), segs=10, rings=5, mat_idx=3)

    # 4. Three big unmistakable glowing round porthole windows (`dome_trim` mat 1 + `window` mat 2)
    # Positioned cleanly ON the front-facing grass dome so ALL three glowing windows read clearly!
    portholes = [
        # (center_xyz, radius, rot_euler_xyz)
        ((-1.72, -2.14, 1.12), 0.44, (0.20, 0.0, -0.46)),  # left side porthole
        (( 1.72, -2.14, 1.12), 0.44, (0.20, 0.0,  0.46)),  # right side porthole
        (( 0.00, -1.52, 2.02), 0.40, (0.68, 0.0,  0.00)),  # upper brow skylight porthole
    ]
    for p_pos, p_rad, p_rot in portholes:
        rot_m = (
            Matrix.Rotation(p_rot[2], 3, "Z")
            @ Matrix.Rotation(p_rot[1], 3, "Y")
            @ Matrix.Rotation(p_rot[0], 3, "X")
        )
        # Clean circular white concrete bezel ring (`dome_trim`, mat 1)
        pts = []
        for i in range(12):
            ang = 2.0 * math.pi * i / 12.0
            lp = Vector((p_rad * math.cos(ang), -0.04, p_rad * math.sin(ang)))
            pts.append(Vector(p_pos) + rot_m @ lp)
        add_tube(bm, pts, [0.095] * len(pts), segs=6, closed=True, mat_idx=1)

        # Bright convex glowing window glass (`window`, mat 2) clearly proud of the dome wall
        glass_c = Vector(p_pos) + rot_m @ Vector((0.0, -0.07, 0.0))
        add_ellipsoid(
            bm,
            glass_c,
            (p_rad * 0.90, 0.15, p_rad * 0.90),
            segs=12,
            rings=6,
            mat_idx=2,
            rot_euler=p_rot,
        )

    # 5. Iconic rooftop cupola & periscope vent (`dome_trim` mat 1 + `metal` mat 3)
    # Kept compact so total height reaches ~3.15 m (super clean inside overview frame!)
    add_lathe(
        bm,
        [(0.66, 2.34), (0.60, 2.58), (0.44, 2.66)],
        segs=14,
        center=(0.0, 0.05, 0.0),
        cap_bottom=False,
        cap_top=True,
        mat_idx=1,
    )
    add_ellipsoid(bm, (0.0, 0.05, 2.74), (0.36, 0.36, 0.24), segs=12, rings=7, mat_idx=3)
    # Cute curved metallic rooftop horn/chimney
    add_tube(
        bm,
        [(0.32, 0.08, 2.58), (0.60, 0.00, 2.94), (0.56, -0.26, 3.04)],
        [0.095, 0.085, 0.115],
        segs=7,
        cap_ends=True,
        mat_idx=3,
    )

    # Bake friendly 16 deg yaw toward the battle arena (+X, -Y) while keeping object rotation (0,0,0)
    bmesh.ops.rotate(
        bm,
        verts=bm.verts,
        cent=(0.0, 0.0, 0.0),
        matrix=Matrix.Rotation(math.radians(-16.0), 3, "Z"),
    )

    bx, by, _ = g2b(*SUPERDOME_GODOT_POS)
    bz = 0.24
    return finalize_mesh(
        "superdome",
        bm,
        [mats["grass"], mats["dome_trim"], mats["window"], mats["metal"], mats["dark"]],
        root,
        (bx, by, bz),
        col,
        smooth=True,
    )


def build_windmill(root, mats, col):
    """Teletubby pinwheel windmill on a hill (~(9.6, y_hill, -16.8)).
    `windmill`: slots stone (0), metal (1).
    `windmill_rotor` (child of `windmill`): origin at hub, spins around local Z in Godot
        (= Blender local -Y axis, blades lie in Blender XZ plane = Godot XY plane);
        slots petal (0), petal2 (1), gold (2).
    """
    gx, gz = WINDMILL_GODOT_XZ
    bx, by, _ = g2b(gx, 0.0, gz)
    hill_z = surface_height_b(bx, by)
    windmill_z = round(hill_z - 0.12, 3)

    # --- Tower (`windmill`) ---
    bm_t = bmesh.new()

    # Chunky tiered stone pedestal (anchors -0.85 m into hillock)
    stone_profile = [
        (1.08, -0.85),
        (0.95,  0.00),
        (0.84,  0.30),
        (0.88,  0.36),
        (0.74,  0.46),
        (0.62,  0.68),
        (0.54,  0.74),
    ]
    add_lathe(bm_t, stone_profile, segs=16, cap_bottom=False, cap_top=True, mat_idx=0)

    # Sleek tapered metallic pylon with decorative rings; hub placed so full rotor clears 3:1 frame even straight up!
    hub_z = 1.98
    mast_profile = [
        (0.45, 0.70),
        (0.41, 0.80),
        (0.35, 1.15),
        (0.40, 1.21),
        (0.34, 1.27),
        (0.28, 1.66),
        (0.32, 1.72),
        (0.26, 1.78),
        (0.22, hub_z + 0.04),
    ]
    add_lathe(bm_t, mast_profile, segs=14, cap_bottom=False, cap_top=True, mat_idx=1)

    # Rounded top nacelle housing & front axle collar pointing toward -Y (Godot +Z)
    add_ellipsoid(bm_t, (0.0, 0.04, hub_z), (0.29, 0.42, 0.29), segs=12, rings=8, mat_idx=1)
    add_lathe(
        bm_t,
        [(0.16, 0.0), (0.14, 0.22), (0.11, 0.32)],
        segs=10,
        center=(0.0, -0.22, hub_z),
        cap_bottom=False,
        cap_top=True,
        mat_idx=1,
        rot_euler=(math.radians(90.0), 0.0, 0.0),
    )

    windmill_obj = finalize_mesh(
        "windmill",
        bm_t,
        [mats["stone"], mats["metal"]],
        root,
        (bx, by, windmill_z),
        col,
        smooth=True,
    )

    # --- Rotor (`windmill_rotor`, child of `windmill`) ---
    bm_r = bmesh.new()

    # Chunky gold central hub cap (`gold`, mat 2)
    add_ellipsoid(bm_r, (0.0, -0.06, 0.0), (0.24, 0.18, 0.24), segs=12, rings=7, mat_idx=2)
    add_lathe(
        bm_r,
        [(0.28, -0.04), (0.30, 0.03), (0.24, 0.07)],
        segs=14,
        center=(0.0, 0.02, 0.0),
        cap_bottom=True,
        cap_top=True,
        mat_idx=2,
        rot_euler=(math.radians(90.0), 0.0, 0.0),
    )

    # 4 chunky curved Teletubby pinwheel blades in Blender XZ plane (= Godot XY plane)
    num_blades = 4
    blade_len = 1.08
    for i in range(num_blades):
        base_ang = i * (2.0 * math.pi / num_blades) + math.pi * 0.25
        mat_idx = 0 if (i % 2 == 0) else 1

        sections = [
            (0.16,  0.00, 0.08, 0.045,  0.00, 0.05),
            (0.38,  0.06, 0.22, 0.055, -0.04, 0.16),
            (0.65,  0.14, 0.33, 0.055, -0.08, 0.24),
            (0.90,  0.17, 0.27, 0.045, -0.09, 0.28),
            (1.06,  0.13, 0.12, 0.032, -0.06, 0.26),
        ]
        c_ang = math.cos(base_ang)
        s_ang = math.sin(base_ang)
        sec_segs = 8
        rings = []
        for u, v_off, w, th, y_cup, twist in sections:
            ring = []
            ct, st = math.cos(twist), math.sin(twist)
            for s in range(sec_segs):
                a = 2.0 * math.pi * s / sec_segs
                lv = math.cos(a) * w
                ly = math.sin(a) * th
                tv = lv * ct - ly * st + v_off
                ty = lv * st + ly * ct + y_cup
                x = u * c_ang - tv * s_ang
                z = u * s_ang + tv * c_ang
                ring.append(bm_r.verts.new((x, ty, z)))
            rings.append(ring)

        for ri in range(len(rings) - 1):
            r0, r1 = rings[ri], rings[ri + 1]
            for s in range(sec_segs):
                sn = (s + 1) % sec_segs
                f = bm_r.faces.new((r0[s], r0[sn], r1[sn], r1[s]))
                f.material_index = mat_idx

        tip_x = (blade_len + 0.05) * c_ang - 0.09 * s_ang
        tip_z = (blade_len + 0.05) * s_ang + 0.09 * c_ang
        v_tip = bm_r.verts.new((tip_x, -0.04, tip_z))
        for s in range(sec_segs):
            sn = (s + 1) % sec_segs
            f = bm_r.faces.new((rings[-1][s], rings[-1][sn], v_tip))
            f.material_index = mat_idx

        # Gold spoke accent along each blade spine
        p_s0 = (0.14 * c_ang, -0.05, 0.14 * s_ang)
        p_s1 = (0.60 * c_ang - 0.07 * s_ang, -0.09, 0.60 * s_ang + 0.07 * c_ang)
        add_tube(bm_r, [p_s0, p_s1], [0.036, 0.022], segs=6, cap_ends=True, mat_idx=2)

    rotor_obj = finalize_mesh(
        "windmill_rotor",
        bm_r,
        [mats["petal"], mats["petal2"], mats["gold"]],
        windmill_obj,
        (0.0, -0.46, hub_z),
        col,
        smooth=True,
    )
    return windmill_obj, rotor_obj


def build_speaker(root, mats, col):
    """Periscope 'voice trumpet' sticking out of the ground near the back-left ring edge.
    Material slots: metal (0), dark (1).
    """
    bm = bmesh.new()

    # Ground flange collar (`metal`, mat 0)
    add_lathe(
        bm,
        [(0.23, -0.08), (0.21, 0.02), (0.16, 0.07), (0.11, 0.10)],
        segs=14,
        cap_bottom=False,
        cap_top=True,
        mat_idx=0,
    )

    # Curved periscope neck rising up and curving forward (-Y in Blender)
    neck_pts = [
        (0.0,  0.00, 0.06),
        (0.0,  0.00, 0.42),
        (0.0, -0.03, 0.66),
        (0.0, -0.14, 0.80),
        (0.0, -0.28, 0.83),
    ]
    neck_rads = [0.095, 0.088, 0.086, 0.090, 0.105]
    add_tube(bm, neck_pts, neck_rads, segs=10, cap_ends=True, mat_idx=0)

    # Flared voice trumpet bell pointing toward -Y
    bell_profile = [
        (0.10, 0.00),
        (0.14, 0.10),
        (0.22, 0.22),
        (0.29, 0.30),
        (0.30, 0.34),
        (0.26, 0.35),
        (0.21, 0.28),
    ]
    add_lathe(
        bm,
        bell_profile,
        segs=16,
        center=(0.0, -0.26, 0.83),
        cap_bottom=False,
        cap_top=False,
        mat_idx=0,
        rot_euler=(math.radians(90.0), 0.0, 0.0),
    )

    # Recessed dark acoustic grille (`dark`, mat 1) + center acoustic cone (`metal`, mat 0)
    add_ellipsoid(bm, (0.0, -0.53, 0.83), (0.21, 0.06, 0.21), segs=12, rings=6, mat_idx=1)
    add_ellipsoid(bm, (0.0, -0.58, 0.83), (0.065, 0.045, 0.065), segs=8, rings=5, mat_idx=0)

    # Aim the trumpet nicely toward the center of the arena
    bx, by, bz = g2b(*SPEAKER_GODOT_POS)
    aim_yaw = math.atan2(-bx, by)
    bmesh.ops.rotate(
        bm,
        verts=bm.verts,
        cent=(0.0, 0.0, 0.0),
        matrix=Matrix.Rotation(aim_yaw, 3, "Z"),
    )

    return finalize_mesh(
        "speaker",
        bm,
        [mats["metal"], mats["dark"]],
        root,
        (bx, by, bz),
        col,
        smooth=True,
    )


def build_crystals(root, mats, col):
    """4 element crystal clusters on the back half of the ring edge (r~4.32 m).
    Positioned cleanly in the sightline gaps so none overlaps awkwardly behind fighters.
    Material slot: crystal (0). Flat-shaded for crisp cel facets!
    """
    bm = bmesh.new()

    clusters_godot = [
        (-3.35, -2.72, 0.95),   # back-left gap between pl_1 and pl_0
        (-0.82, -4.24, 1.04),   # center-back-left (right of speaker)
        ( 1.05, -4.20, 1.04),   # center-back-right (clear of en_0)
        ( 4.22, -0.92, 0.98),   # far back-right (clear outside en_2 silhouette)
    ]

    shard_templates = [
        ( 0.00,  0.00,  0.04,  0.06, 0.72, 0.145, 5),
        (-0.18,  0.08, -0.18,  0.14, 0.50, 0.115, 5),
        ( 0.19,  0.06,  0.20,  0.10, 0.44, 0.105, 5),
        ( 0.04, -0.15,  0.08, -0.18, 0.34, 0.095, 5),
    ]

    for idx, (gx, gz, sc) in enumerate(clusters_godot):
        cx, cy, cz = g2b(gx, 0.0, gz)
        rot_z = idx * 1.15 + 0.35
        cr, sr = math.cos(rot_z), math.sin(rot_z)
        for dx, dy, tx, ty, h, rad, sides in shard_templates:
            rx = (dx * cr - dy * sr) * sc
            ry = (dx * sr + dy * cr) * sc
            rtx = (tx * cr - ty * sr) * sc
            rty = (tx * sr + ty * cr) * sc
            base = (cx + rx, cy + ry, cz - 0.05)
            tip = (cx + rx + rtx, cy + ry + rty, cz + h * sc)
            add_crystal_prism(bm, base, tip, rad * sc, sides=sides, mid_t=0.66, mid_scale=0.84, mat_idx=0)

    return finalize_mesh(
        "crystals",
        bm,
        [mats["crystal"]],
        root,
        (0.0, 0.0, 0.0),
        col,
        smooth=False,
    )


def build_flowers(root, mats, col):
    """Big cartoon Teletubby-land flowers around the arena edge (r > 4.9 m), MERGED into 1 object.
    Optimized pillowy cartoon petals keep the whole meadow lush yet phone-friendly (~3k tris).
    Material slots: petal (0), petal2 (1), flower_center (2), leaf (3).
    """
    bm = bmesh.new()

    flower_specs = [
        # Left foreground/midground framing clump
        (-5.15,  2.35, 0.92, 0, 0.2, 0.10),
        (-5.70,  1.80, 0.78, 1, 1.4, 0.14),
        (-4.95,  3.15, 0.72, 1, 2.5, 0.08),
        # Mid-left meadow cluster
        (-6.20, -0.60, 1.05, 0, 0.6, 0.12),
        (-6.85, -1.25, 0.85, 1, 2.1, 0.10),
        (-5.55, -2.10, 0.88, 0, 3.4, 0.12),
        # Back-left meadow flanking path
        (-4.60, -4.35, 1.02, 1, 0.8, 0.11),
        (-5.30, -5.05, 0.86, 0, 2.3, 0.09),
        (-2.25, -5.65, 1.08, 0, 1.1, 0.10),
        (-1.45, -6.10, 0.82, 1, 2.9, 0.13),
        # Back-center & back-right meadow
        ( 0.65, -5.85, 0.96, 1, 0.5, 0.09),
        ( 2.35, -5.45, 1.05, 0, 1.8, 0.11),
        ( 3.10, -5.95, 0.80, 1, 3.1, 0.10),
        ( 5.10, -3.75, 1.02, 0, 0.9, 0.12),
        ( 5.85, -4.35, 0.84, 1, 2.4, 0.09),
        # Right midground framing cluster
        ( 5.45, -0.90, 0.98, 1, 0.4, 0.11),
        ( 6.15, -0.25, 0.82, 0, 1.9, 0.13),
        ( 5.15,  1.95, 0.92, 0, 1.2, 0.10),
        ( 5.85,  2.55, 0.76, 1, 2.8, 0.08),
        # Mid-distance pops of colour
        (-8.60, -7.80, 1.15, 0, 0.7, 0.08),
        ( 7.90, -8.50, 1.18, 1, 1.6, 0.09),
        ( 0.20, -9.20, 1.12, 0, 2.2, 0.07),
    ]

    for gx, gz, sc, p_mat, yaw, lean in flower_specs:
        bx, by, _ = g2b(gx, 0.0, gz)
        bz = surface_height_b(bx, by)

        stem_h = 0.48 * sc
        lx = math.cos(yaw) * lean * stem_h
        ly = -abs(math.sin(yaw)) * 0.4 * lean * stem_h - 0.04 * sc

        # Curved green stem (`leaf`, mat 3)
        p0 = (bx, by, bz - 0.04)
        p1 = (bx + lx * 0.45, by + ly * 0.45, bz + stem_h * 0.55)
        p2 = (bx + lx, by + ly, bz + stem_h)
        add_tube(bm, [p0, p1, p2], [0.036 * sc, 0.028 * sc, 0.024 * sc], segs=5, cap_ends=True, mat_idx=3)

        # Two plump basal cartoon leaves (`leaf`, mat 3) using lightweight pillow discs
        for side in (-1.0, 1.0):
            lang = yaw + side * 1.15
            ldir_x, ldir_y = math.cos(lang), math.sin(lang)
            leaf_c = Vector((bx + ldir_x * 0.13 * sc, by + ldir_y * 0.13 * sc, bz + 0.06 * sc))
            leaf_rot = Matrix.Rotation(lang, 3, "Z") @ Matrix.Rotation(-0.26, 3, "Y")
            add_petal_disc(bm, leaf_c, leaf_rot, 0.15 * sc, 0.08 * sc, 0.030 * sc, mat_idx=3)

        # Flower head tilted gently toward the camera (-Y in Blender)
        head_c = Vector(p2)
        tilt_x = math.radians(38.0)
        head_rot = Matrix.Rotation(yaw * 0.25, 3, "Z") @ Matrix.Rotation(tilt_x, 3, "X")

        # Sunny center button (`flower_center`, mat 2)
        add_ellipsoid(
            bm,
            head_c,
            (0.095 * sc, 0.095 * sc, 0.055 * sc),
            segs=7,
            rings=4,
            mat_idx=2,
            rot_euler=(tilt_x, 0.0, yaw * 0.25),
        )

        # 5 plump rounded toy petals (`petal` or `petal2`)
        n_petals = 5
        for k in range(n_petals):
            pang = 2.0 * math.pi * k / n_petals + yaw
            local_off = Vector((math.cos(pang) * 0.15 * sc, math.sin(pang) * 0.15 * sc, -0.008 * sc))
            world_p = head_c + head_rot @ local_off
            p_rot = head_rot @ Matrix.Rotation(pang, 3, "Z")
            add_petal_disc(bm, world_p, p_rot, 0.11 * sc, 0.085 * sc, 0.032 * sc, mat_idx=p_mat)

    return finalize_mesh(
        "flowers",
        bm,
        [mats["petal"], mats["petal2"], mats["flower_center"], mats["leaf"]],
        root,
        (0.0, 0.0, 0.0),
        col,
        smooth=True,
    )


def build_rocks(root, mats, col):
    """A few smooth, rounded cartoon boulders outside the battle area, merged.
    Material slot: stone (0).
    """
    bm = bmesh.new()

    rock_specs = [
        (-5.65,  1.25, 0.48, 0.36, 0.28,  0.4),
        (-6.15,  1.65, 0.28, 0.24, 0.19,  1.2),
        (-5.25, -3.55, 0.52, 0.42, 0.32, -0.6),
        (-5.75, -3.95, 0.30, 0.25, 0.21,  0.9),
        ( 4.95, -4.45, 0.56, 0.44, 0.34,  0.7),
        ( 5.55, -4.10, 0.32, 0.26, 0.22, -0.3),
        ( 5.80,  1.10, 0.50, 0.38, 0.29,  1.1),
        ( 6.30,  1.50, 0.26, 0.22, 0.18,  2.1),
        (-2.60, -7.80, 0.68, 0.52, 0.38,  0.3),
        ( 3.80, -8.60, 0.72, 0.56, 0.40, -0.5),
    ]

    for gx, gz, rx, ry, rz, yaw in rock_specs:
        bx, by, _ = g2b(gx, 0.0, gz)
        bz = surface_height_b(bx, by)

        def rock_deform(x, y, z, ux, uy, uz):
            if uz < -0.2:
                z *= 0.55
            bump = 1.0 + 0.08 * math.sin(ux * 3.1 + uy * 2.3) * math.cos(uz * 2.5)
            return x * bump, y * bump, z * bump

        add_ellipsoid(
            bm,
            (bx, by, bz + rz * 0.42),
            (rx, ry, rz),
            segs=8,
            rings=5,
            mat_idx=0,
            rot_euler=(0.0, 0.0, yaw),
            deform_fn=rock_deform,
        )

    return finalize_mesh(
        "rocks",
        bm,
        [mats["stone"]],
        root,
        (0.0, 0.0, 0.0),
        col,
        smooth=True,
    )


def build_trees(root, mats, col):
    """5 chunky round 'lollipop' cartoon trees on the hills, merged.
    Sized and positioned so their full round crowns frame the landmarks cleanly inside the 3:1 view!
    Material slots: leaf (0), wood (1).
    """
    bm = bmesh.new()

    # (gx, gz, scale, yaw) — framing Superdome (-8.8, -14.8) and Windmill (9.6, -16.8)
    # Sized/positioned so all crowns sit cleanly inside the 3:1 overview frame!
    tree_specs = [
        (-14.8, -15.5, 0.80, 0.3),
        ( -2.8, -18.5, 0.92, 2.4),
        (  3.8, -19.2, 0.86, 0.9),
        ( 15.8, -17.5, 0.82, 2.0),
        ( 13.6, -13.2, 0.72, 3.6),
    ]

    for gx, gz, sc, yaw in tree_specs:
        bx, by, _ = g2b(gx, 0.0, gz)
        bz = surface_height_b(bx, by)

        # Slightly curved cute cartoon trunk (`wood`, mat 1)
        lean_x = math.cos(yaw) * 0.12 * sc
        lean_y = math.sin(yaw) * 0.09 * sc
        trunk_pts = [
            (bx, by, bz - 0.45),
            (bx + lean_x * 0.35, by + lean_y * 0.35, bz + 0.50 * sc),
            (bx + lean_x, by + lean_y, bz + 1.45 * sc),
        ]
        trunk_rads = [0.30 * sc, 0.21 * sc, 0.15 * sc]
        add_tube(bm, trunk_pts, trunk_rads, segs=7, cap_ends=True, mat_idx=1)

        # Fluffy multi-puff lollipop crown (`leaf`, mat 0)
        crown_c = Vector(trunk_pts[-1]) + Vector((0.0, 0.0, 0.52 * sc))
        add_ellipsoid(
            bm,
            crown_c,
            (1.05 * sc, 1.00 * sc, 0.92 * sc),
            segs=10,
            rings=6,
            mat_idx=0,
        )
        puffs = [
            (( 0.48 * sc,  0.14 * sc, -0.16 * sc), (0.70 * sc, 0.68 * sc, 0.62 * sc)),
            ((-0.46 * sc, -0.16 * sc, -0.12 * sc), (0.68 * sc, 0.66 * sc, 0.60 * sc)),
            (( 0.05 * sc, -0.08 * sc,  0.42 * sc), (0.64 * sc, 0.62 * sc, 0.54 * sc)),
        ]
        cy_a, sy_a = math.cos(yaw), math.sin(yaw)
        for (px, py, pz), prad in puffs:
            rx = px * cy_a - py * sy_a
            ry = px * sy_a + py * cy_a
            add_ellipsoid(
                bm,
                crown_c + Vector((rx, ry, pz)),
                prad,
                segs=8,
                rings=5,
                mat_idx=0,
            )

    return finalize_mesh(
        "trees",
        bm,
        [mats["leaf"], mats["wood"]],
        root,
        (0.0, 0.0, 0.0),
        col,
        smooth=True,
    )


def build_clouds(root, mats, col):
    """5 separate puffy cloud objects `cloud_0 .. cloud_4` high and far behind the battle.
    Origin at each cloud's centre so Godot can drift them smoothly. Material slot: cloud (0).
    """
    objs = []
    puff_sets = [
        [
            ( 0.0,  0.0,  0.35, 3.2, 1.9, 1.45),
            (-2.7,  0.1, -0.15, 2.3, 1.6, 1.10),
            ( 2.6, -0.1, -0.10, 2.5, 1.7, 1.15),
            (-1.1, -0.2,  0.78, 1.9, 1.5, 1.05),
            ( 1.2,  0.2,  0.68, 1.8, 1.4, 0.95),
        ],
        [
            ( 0.0,  0.0,  0.40, 3.5, 2.0, 1.55),
            (-3.2,  0.2, -0.15, 2.5, 1.6, 1.12),
            ( 3.1, -0.2, -0.18, 2.4, 1.6, 1.08),
            ( 0.7, -0.2,  0.90, 2.0, 1.5, 1.10),
            (-1.5,  0.1,  0.70, 1.9, 1.5, 1.00),
        ],
    ]

    for idx, (name, gpos, sc, _seed) in enumerate(CLOUD_SPECS):
        bm = bmesh.new()
        puffs = puff_sets[idx % len(puff_sets)]
        flip_x = -1.0 if (idx % 2 == 1) else 1.0

        def cloud_deform(x, y, z, ux, uy, uz):
            if uz < -0.1:
                z *= 0.62
            return x, y, z

        for px, py, pz, rx, ry, rz in puffs:
            add_ellipsoid(
                bm,
                (px * sc * flip_x, py * sc, pz * sc),
                (rx * sc, ry * sc, rz * sc),
                segs=8,
                rings=5,
                mat_idx=0,
                deform_fn=cloud_deform,
            )

        obj = finalize_mesh(
            name,
            bm,
            [mats["cloud"]],
            root,
            g2b(*gpos),
            col,
            smooth=True,
        )
        objs.append(obj)
    return objs


# ---------------------------------------------------------------------------
# Kit Assembly, Export & Stats
# ---------------------------------------------------------------------------

def build_kit():
    reset_scene()
    mats = create_materials()
    col = bpy.data.collections.new(COLLECTION_NAME)
    bpy.context.scene.collection.children.link(col)

    root = create_empty("arena", None, (0.0, 0.0, 0.0), col)
    build_ground(root, mats, col)
    build_battle_ring(root, mats, col)
    build_platforms(root, mats, col)
    build_hills_far(root, mats, col)
    build_superdome(root, mats, col)
    build_windmill(root, mats, col)
    build_speaker(root, mats, col)
    build_crystals(root, mats, col)
    build_flowers(root, mats, col)
    build_rocks(root, mats, col)
    build_trees(root, mats, col)
    build_clouds(root, mats, col)

    bpy.context.view_layer.update()
    return root, col, mats


def export_glb(out_path, col):
    os.makedirs(os.path.dirname(os.path.abspath(out_path)), exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    for obj in col.objects:
        obj.hide_viewport = False
        obj.hide_render = False
        obj.select_set(True)
    bpy.context.view_layer.objects.active = bpy.data.objects["arena"]

    bpy.ops.export_scene.gltf(
        filepath=os.path.abspath(out_path),
        export_format="GLB",
        use_selection=True,
        export_apply=True,
        export_yup=True,
        export_normals=True,
        export_texcoords=False,
        export_materials="EXPORT",
        export_animations=False,
        export_cameras=False,
        export_lights=False,
    )


def collect_stats(col):
    objs = []
    total_tris = 0
    for obj in sorted(col.objects, key=lambda o: o.name):
        tris = 0
        mats = []
        if obj.type == "MESH":
            obj.data.calc_loop_triangles()
            tris = len(obj.data.loop_triangles)
            mats = [m.name for m in obj.data.materials]
        total_tris += tris
        wloc = obj.matrix_world.translation
        objs.append({
            "name": obj.name,
            "type": obj.type,
            "parent": obj.parent.name if obj.parent else None,
            "godot_world": [round(c, 3) for c in b2g(wloc.x, wloc.y, wloc.z)],
            "tris": tris,
            "mats": mats,
        })
    return {
        "count": len(objs),
        "total_tris": total_tris,
        "objects": objs,
    }


# ---------------------------------------------------------------------------
# EEVEE Preview Renderer (Overview 3:1 + Wide Establishing Shot)
# ---------------------------------------------------------------------------

def add_preview_placeholders(preview_col):
    """Add temporary ~1 m toy-capsule fighter placeholders on the 6 slots (NEVER exported)."""
    pl_mat = bpy.data.materials.new("_preview_pl_fighter")
    nt_pl = ensure_node_tree(pl_mat)
    nt_pl.nodes["Principled BSDF"].inputs["Base Color"].default_value = hex_to_rgba("#6a32e8")
    nt_pl.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.55

    en_mat = bpy.data.materials.new("_preview_en_fighter")
    nt_en = ensure_node_tree(en_mat)
    nt_en.nodes["Principled BSDF"].inputs["Base Color"].default_value = hex_to_rgba("#ff5a3c")
    nt_en.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.55

    for name, gpos, _rad, is_active in PLATFORM_SPECS:
        is_pl = "_pl_" in name
        sc = 1.0 if is_active else 0.82
        bm = bmesh.new()
        add_ellipsoid(bm, (0.0, 0.0, 0.30 * sc), (0.20 * sc, 0.18 * sc, 0.30 * sc), segs=12, rings=8, mat_idx=0)
        add_ellipsoid(bm, (0.0, 0.0, 0.72 * sc), (0.24 * sc, 0.22 * sc, 0.22 * sc), segs=12, rings=8, mat_idx=0)
        add_tube(
            bm,
            [(0.0, 0.0, 0.90 * sc), (0.0, 0.0, 1.04 * sc)],
            [0.025 * sc, 0.020 * sc],
            segs=6,
            cap_ends=True,
            mat_idx=0,
        )
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        mesh = bpy.data.meshes.new(f"_preview_{name}")
        bm.to_mesh(mesh)
        bm.free()
        mesh.materials.append(pl_mat if is_pl else en_mat)
        mesh.polygons.foreach_set("use_smooth", [True] * len(mesh.polygons))
        obj = bpy.data.objects.new(f"_preview_{name}", mesh)
        preview_col.objects.link(obj)
        obj.location = Vector(g2b(*gpos))


def render_previews(shots_dir, col, mats):
    os.makedirs(shots_dir, exist_ok=True)
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.film_transparent = False
    scene.render.image_settings.file_format = "PNG"
    scene.view_settings.view_transform = "Standard"

    preview_col = bpy.data.collections.new(PREVIEW_COLLECTION_NAME)
    scene.collection.children.link(preview_col)

    # Cheerful bright daytime sky gradient
    world = bpy.data.worlds.new("ArenaPreviewWorld")
    scene.world = world
    nt = ensure_node_tree(world)
    nt.nodes.clear()
    out_n = nt.nodes.new("ShaderNodeOutputWorld")
    bg_n = nt.nodes.new("ShaderNodeBackground")
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    tex_coord = nt.nodes.new("ShaderNodeTexCoord")

    ramp.color_ramp.elements[0].position = 0.0
    ramp.color_ramp.elements[0].color = hex_to_rgba("#d2f0ff")  # Soft sunny horizon
    e_mid = ramp.color_ramp.elements.new(0.10)
    e_mid.color = hex_to_rgba("#72ccf8")  # Cheerful sky blue
    ramp.color_ramp.elements[1].position = 0.45
    ramp.color_ramp.elements[1].color = hex_to_rgba("#3e9bf0")  # Crisp sky zenith

    bg_n.inputs["Strength"].default_value = 0.72
    nt.links.new(tex_coord.outputs["Generated"], sep.inputs["Vector"])
    nt.links.new(sep.outputs["Z"], ramp.inputs["Fac"])
    nt.links.new(ramp.outputs["Color"], bg_n.inputs["Color"])
    nt.links.new(bg_n.outputs["Background"], out_n.inputs["Surface"])

    # Balanced warm sunlight + cool sky fill (keeps white stone/trim shaded, not blown out)
    sun_data = bpy.data.lights.new("_PreviewSun", type="SUN")
    sun_data.energy = 2.05
    sun_data.color = (1.0, 0.96, 0.88)
    sun_obj = bpy.data.objects.new("_PreviewSun", sun_data)
    preview_col.objects.link(sun_obj)
    sun_obj.rotation_euler = (math.radians(46.0), math.radians(16.0), math.radians(-36.0))

    fill_data = bpy.data.lights.new("_PreviewFill", type="SUN")
    fill_data.energy = 0.48
    fill_data.color = (0.76, 0.89, 1.0)
    fill_obj = bpy.data.objects.new("_PreviewFill", fill_data)
    preview_col.objects.link(fill_obj)
    fill_obj.rotation_euler = (math.radians(65.0), math.radians(-10.0), math.radians(145.0))

    # Add temporary ~1 m fighter placeholders
    add_preview_placeholders(preview_col)

    cam_data = bpy.data.cameras.new("_PreviewCam")
    cam_data.clip_start = 0.1
    cam_data.clip_end = 250.0
    cam_data.sensor_fit = "VERTICAL"
    cam_obj = bpy.data.objects.new("_PreviewCam", cam_data)
    preview_col.objects.link(cam_obj)
    scene.camera = cam_obj

    def shoot(filename, res_x, res_y, vfov_deg, g_pos, g_target):
        scene.render.resolution_x = res_x
        scene.render.resolution_y = res_y
        cam_data.sensor_fit = "VERTICAL"
        cam_data.angle = math.radians(vfov_deg)
        cam_obj.location = Vector(g2b(*g_pos))
        direction = Vector(g2b(*g_target)) - cam_obj.location
        cam_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = os.path.join(shots_dir, filename)
        bpy.ops.render.render(write_still=True)

    # 1. Exact §1 Overview Camera (3:1 aspect, 1500x500, vfov 38 deg)
    shoot(
        "arena_kit_overview.png",
        1500,
        500,
        38.0,
        g_pos=(0.0, 1.75, 5.7),
        g_target=(0.0, 0.55, -0.1),
    )

    # 2. Wide Establishing Shot (16:9, 1280x720) showing full arena + landmarks + hills + clouds
    shoot(
        "arena_kit_wide.png",
        1280,
        720,
        42.0,
        g_pos=(-7.5, 6.2, 13.5),
        g_target=(0.5, 1.0, -5.0),
    )


# ---------------------------------------------------------------------------
# Entrypoint
# ---------------------------------------------------------------------------

def parse_cli_args():
    argv = sys.argv
    if "--" not in argv:
        return None, None
    args = argv[argv.index("--") + 1 :]
    out_glb = None
    renders_dir = None
    i = 0
    while i < len(args):
        if args[i] == "--renders" and i + 1 < len(args):
            renders_dir = args[i + 1]
            i += 2
        elif out_glb is None:
            out_glb = args[i]
            i += 1
        else:
            i += 1
    return out_glb, renders_dir


def main():
    out_glb, renders_dir = parse_cli_args()
    if out_glb is None:
        repo_root = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
        out_glb = os.path.join(repo_root, "assets", "models", "arena_kit.glb")

    _, col, mats = build_kit()
    stats = collect_stats(col)
    export_glb(out_glb, col)

    print(
        f"ARENA_KIT_BUILT objects={stats['count']} total_tris={stats['total_tris']} out={out_glb}"
    )
    for item in stats["objects"]:
        print(
            f"  {item['name']:<16} type={item['type']:<5} parent={str(item['parent']):<14} "
            f"tris={item['tris']:<5} godot={item['godot_world']} mats={item['mats']}"
        )

    if renders_dir:
        render_previews(renders_dir, col, mats)
        print(f"RENDERS_SAVED dir={renders_dir}")


if __name__ == "__main__":
    main()
