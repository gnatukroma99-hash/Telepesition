"""Procedural modular 3D kit generator for Telepuztopia (Stage 3D-1).

Builds the single-hierarchy 50-object chibi Teletubby kit and exports a clean
GLB with exact fixed names, pivots, UVs, smooth normals, and material slots.

Headless usage:
    blender --background --factory-startup --python tools/blender/build_tubby_kit.py -- <out.glb>

Optional render previews:
    blender --background --factory-startup --python tools/blender/build_tubby_kit.py -- <out.glb> --renders <shots_dir>
"""

import math
import os
import sys
import bpy
import bmesh
from mathutils import Vector


# ---------------------------------------------------------------------------
# Fixed Contract Constants (DO NOT RENAME OR ALTER PIVOTS)
# ---------------------------------------------------------------------------

MATERIAL_SPECS = {
    "fur":    ((0.416, 0.196, 0.910, 1.0), 0.72, 0.0, 0.0),   # Tinky-Winky purple preview
    "fur2":   ((0.000, 0.898, 1.000, 1.0), 0.55, 0.0, 0.0),   # Secondary cyan preview
    "hair":   ((0.486, 0.302, 1.000, 1.0), 0.60, 0.0, 0.0),   # Hair preview
    "skin":   ((1.000, 0.910, 0.863, 1.0), 0.65, 0.0, 0.0),   # Peach skin preview
    "eye":    ((0.231, 0.510, 0.965, 1.0), 0.25, 0.0, 0.0),   # Eye preview
    "screen": ((0.722, 0.761, 0.820, 1.0), 0.20, 0.0, 0.35),  # Belly TV screen preview
    "face":   ((1.000, 0.910, 0.863, 1.0), 0.65, 0.0, 0.0),   # Face shader patch preview
    "accent": ((1.000, 0.373, 0.784, 1.0), 0.45, 0.0, 0.15),  # Element colour preview
    "dark":   ((0.137, 0.075, 0.220, 1.0), 0.50, 0.0, 0.0),   # #231338 dark detail
    "gold":   ((1.000, 0.824, 0.247, 1.0), 0.30, 0.55, 0.10), # Royal gold
    "glow":   ((0.000, 0.941, 1.000, 1.0), 0.25, 0.0, 2.20),  # Emissive halo / aura / runes
}

# Locked pivots (parent-local positions in Blender metres, Z-up, front = -Y)
PIVOTS = {
    "tubby":              (0.000,  0.000, 0.000),
    "body":               (0.000,  0.000, 0.240),
    "screen":             (0.000, -0.175, 0.095),
    "screen_face":        (0.000, -0.028, 0.000),
    "arm_l":              (0.210, -0.010, 0.215),
    "arm_r":              (-0.210, -0.010, 0.215),
    "mut_claws_l":        (0.045, -0.020, -0.185),
    "mut_claws_r":        (-0.045, -0.020, -0.185),
    "leg_l":              (0.112,  0.000, 0.000),
    "leg_r":              (-0.112, 0.000, 0.000),
    "tail":               (0.045,  0.165, 0.040),
    "mut_twin_tail":      (-0.045, 0.165, 0.040),
    "mut_tentacles":      (0.000,  0.155, 0.065),
    "mut_crystal_spikes": (0.000,  0.135, 0.215),
    "mut_wings_bat":      (0.000,  0.150, 0.205),
    "mut_custard_aura":   (0.000,  0.000, 0.100),
    "wings_cosmic":       (0.000,  0.150, 0.205),
    "wings_bat_flame":    (0.000,  0.150, 0.205),
    "wings_radiant":      (0.000,  0.150, 0.205),
    "wings_emerald":      (0.000,  0.150, 0.205),
    "wings_aurora":       (0.000,  0.150, 0.205),
    "cloak":              (0.000,  0.105, 0.255),
    "head":               (0.000,  0.000, 0.285),
    "face":               (0.000, -0.245, 0.195),
    "hair":               (0.000, -0.100, 0.415),
    "ears_0":             (0.000,  0.000, 0.250),
    "ears_1":             (0.000,  0.000, 0.250),
    "ears_2":             (0.000,  0.000, 0.250),
    "ears_3":             (0.000,  0.000, 0.250),
    "ant_base":           (0.000,  0.000, 0.465),
    "hat":                (0.000,  0.000, 0.435),
    "crown":              (0.000,  0.000, 0.495),
    "mut_horns":          (0.000, -0.020, 0.390),
    "mut_halo_glitch":    (0.000,  0.000, 0.565),
    "mut_eyes3":          (0.000, -0.232, 0.310),
    "mut_pumpkin":        (0.400, -0.030, 0.250),
    "rune_ring":          (0.000,  0.000, 0.030),
}

HEAD_CENTER_Z = 0.230
HEAD_RADII = (0.275, 0.245, 0.245)


# ---------------------------------------------------------------------------
# Math & Spline Helpers
# ---------------------------------------------------------------------------

def srgb_to_linear(c):
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def hex_to_rgba(hex_str):
    h = hex_str.lstrip("#")
    r = srgb_to_linear(int(h[0:2], 16) / 255.0)
    g = srgb_to_linear(int(h[2:4], 16) / 255.0)
    b = srgb_to_linear(int(h[4:6], 16) / 255.0)
    return (r, g, b, 1.0)


def sample_catmull_rom(ctrl_pts, steps_per_seg=3):
    """Return a smooth interpolated list of Vectors passing through ctrl_pts."""
    pts = [Vector(p) for p in ctrl_pts]
    n = len(pts)
    if n <= 2:
        return pts
    out = []
    for i in range(n - 1):
        p0 = pts[max(0, i - 1)]
        p1 = pts[i]
        p2 = pts[i + 1]
        p3 = pts[min(n - 1, i + 2)]
        count = steps_per_seg + (1 if i == n - 2 else 0)
        for s in range(count):
            t = s / steps_per_seg
            t2 = t * t
            t3 = t2 * t
            pt = 0.5 * (
                (2.0 * p1)
                + (-p0 + p2) * t
                + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2
                + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3
            )
            out.append(pt)
    return out


def sample_scalars(vals, total_count):
    """Linearly resample a scalar profile to total_count samples."""
    n = len(vals)
    if n == 1:
        return [float(vals[0])] * total_count
    out = []
    for i in range(total_count):
        u = (i / max(1, total_count - 1)) * (n - 1)
        idx = min(n - 2, int(u))
        frac = u - idx
        out.append(vals[idx] * (1.0 - frac) + vals[idx + 1] * frac)
    return out


# ---------------------------------------------------------------------------
# Scene & Material Helpers (Safe in BOTH Headless and Interactive MCP)
# ---------------------------------------------------------------------------

def reset_scene():
    if bpy.app.background:
        bpy.ops.wm.read_homefile(use_empty=True, use_factory_startup=True)
    else:
        # Non-destructive cleanup of owned TubbyKit collection + preview objects
        scene = bpy.context.scene
        if "TubbyKit" in bpy.data.collections:
            old_col = bpy.data.collections["TubbyKit"]
            for obj in list(old_col.objects):
                bpy.data.objects.remove(obj, do_unlink=True)
            bpy.data.collections.remove(old_col)
        for pname in ("PreviewDisc", "PreviewCam", "Key", "Fill", "Rim"):
            if pname in bpy.data.objects:
                bpy.data.objects.remove(bpy.data.objects[pname], do_unlink=True)
        for mname in list(MATERIAL_SPECS.keys()) + ["_preview_disc"]:
            if mname in bpy.data.materials:
                bpy.data.materials.remove(bpy.data.materials[mname])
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
        if mat.node_tree is None:
            mat.use_nodes = True
        bsdf = mat.node_tree.nodes.get("Principled BSDF")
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


def create_empty(name, parent, location, collection):
    obj = bpy.data.objects.new(name, None)
    obj.empty_display_type = "PLAIN_AXES"
    obj.empty_display_size = 0.15
    collection.objects.link(obj)
    if parent is not None:
        obj.parent = parent
        obj.matrix_parent_inverse.identity()
    obj.location = Vector(location)
    obj.rotation_euler = (0.0, 0.0, 0.0)
    obj.scale = (1.0, 1.0, 1.0)
    return obj


def finalize_mesh(name, bm, mat_list, parent, location, collection, smooth=True):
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
    obj.location = Vector(location)
    obj.rotation_euler = (0.0, 0.0, 0.0)
    obj.scale = (1.0, 1.0, 1.0)
    return obj


# ---------------------------------------------------------------------------
# BMesh Geometry Primitives
# ---------------------------------------------------------------------------

def add_ellipsoid(bm, center, radii, segs=14, rings=10, mat_idx=0, deform_fn=None):
    res = bmesh.ops.create_uvsphere(bm, u_segments=segs, v_segments=rings, radius=1.0)
    verts = res["verts"]
    cx, cy, cz = center
    rx, ry, rz = radii
    vset = set(verts)
    for v in verts:
        x, y, z = v.co.x * rx, v.co.y * ry, v.co.z * rz
        if deform_fn is not None:
            x, y, z = deform_fn(x, y, z, v.co.x, v.co.y, v.co.z)
        v.co = Vector((cx + x, cy + y, cz + z))
    for f in bm.faces:
        if all(v in vset for v in f.verts):
            f.material_index = mat_idx
    return verts


def add_capsule(bm, p0, p1, r0, r1=None, segs=10, cap_rings=3, body_rings=2, mat_idx=0):
    """Smooth rounded pill/capsule from p0 to p1 with optional taper r0 -> r1."""
    if r1 is None:
        r1 = r0
    v0 = Vector(p0)
    v1 = Vector(p1)
    axis = v1 - v0
    length = axis.length
    if length < 1e-6:
        return add_ellipsoid(bm, p0, (r0, r0, r0), segs=segs, rings=cap_rings * 2, mat_idx=mat_idx)
    z_dir = axis.normalized()
    up_ref = Vector((0.0, 1.0, 0.0)) if abs(z_dir.y) < 0.9 else Vector((1.0, 0.0, 0.0))
    x_dir = up_ref.cross(z_dir).normalized()
    y_dir = z_dir.cross(x_dir).normalized()

    ring_loops = []
    bot_pole = bm.verts.new(v0 - z_dir * r0)
    for i in range(1, cap_rings):
        ang = -math.pi * 0.5 + (math.pi * 0.5) * (i / cap_rings)
        rad = math.cos(ang) * r0
        z_off = math.sin(ang) * r0
        ring_loops.append([
            bm.verts.new(v0 + z_dir * z_off + (x_dir * math.cos(2 * math.pi * s / segs) + y_dir * math.sin(2 * math.pi * s / segs)) * rad)
            for s in range(segs)
        ])
    for k in range(body_rings + 1):
        t = k / max(1, body_rings)
        pt_c = v0.lerp(v1, t)
        rad = r0 + (r1 - r0) * t
        ring_loops.append([
            bm.verts.new(pt_c + (x_dir * math.cos(2 * math.pi * s / segs) + y_dir * math.sin(2 * math.pi * s / segs)) * rad)
            for s in range(segs)
        ])
    for i in range(1, cap_rings):
        ang = (math.pi * 0.5) * (i / cap_rings)
        rad = math.cos(ang) * r1
        z_off = math.sin(ang) * r1
        ring_loops.append([
            bm.verts.new(v1 + z_dir * z_off + (x_dir * math.cos(2 * math.pi * s / segs) + y_dir * math.sin(2 * math.pi * s / segs)) * rad)
            for s in range(segs)
        ])
    top_pole = bm.verts.new(v1 + z_dir * r1)

    faces = []
    first_ring = ring_loops[0]
    for s in range(segs):
        sn = (s + 1) % segs
        faces.append(bm.faces.new((bot_pole, first_ring[sn], first_ring[s])))
    for ri in range(len(ring_loops) - 1):
        r_a, r_b = ring_loops[ri], ring_loops[ri + 1]
        for s in range(segs):
            sn = (s + 1) % segs
            faces.append(bm.faces.new((r_a[s], r_a[sn], r_b[sn], r_b[s])))
    last_ring = ring_loops[-1]
    for s in range(segs):
        sn = (s + 1) % segs
        faces.append(bm.faces.new((last_ring[s], last_ring[sn], top_pole)))
    for f in faces:
        f.material_index = mat_idx
    return faces


def add_tube(bm, points, radii, segs=8, closed=False, cap_ends=True, mat_idx=0):
    """Sweep a circular tube along a 3D polyline with parallel-transport framing."""
    pts = [Vector(p) for p in points]
    n = len(pts)
    if n < 2:
        return []
    if isinstance(radii, (int, float)):
        rads = [float(radii)] * n
    else:
        rads = [float(r) for r in radii]

    tangents = []
    for i in range(n):
        if closed:
            t_vec = pts[(i + 1) % n] - pts[(i - 1) % n]
        elif i == 0:
            t_vec = pts[1] - pts[0]
        elif i == n - 1:
            t_vec = pts[-1] - pts[-2]
        else:
            t_vec = pts[i + 1] - pts[i - 1]
        if t_vec.length < 1e-6:
            t_vec = Vector((0.0, 0.0, 1.0))
        tangents.append(t_vec.normalized())

    ref = Vector((0.0, 1.0, 0.0)) if abs(tangents[0].y) < 0.9 else Vector((1.0, 0.0, 0.0))
    norm = ref.cross(tangents[0]).normalized()
    binorm = tangents[0].cross(norm).normalized()

    rings = []
    for i in range(n):
        if i > 0:
            rot_q = tangents[i - 1].rotation_difference(tangents[i])
            norm = (rot_q @ norm).normalized()
            binorm = tangents[i].cross(norm).normalized()
        r = rads[i]
        rings.append([
            bm.verts.new(pts[i] + (norm * math.cos(2 * math.pi * s / segs) + binorm * math.sin(2 * math.pi * s / segs)) * r)
            for s in range(segs)
        ])

    faces = []
    count = n if closed else n - 1
    for i in range(count):
        ra = rings[i]
        rb = rings[(i + 1) % n]
        for s in range(segs):
            sn = (s + 1) % segs
            faces.append(bm.faces.new((ra[s], ra[sn], rb[sn], rb[s])))

    if not closed and cap_ends:
        v_start = bm.verts.new(pts[0] - tangents[0] * (rads[0] * 0.72))
        for s in range(segs):
            sn = (s + 1) % segs
            faces.append(bm.faces.new((v_start, rings[0][sn], rings[0][s])))
        v_end = bm.verts.new(pts[-1] + tangents[-1] * (rads[-1] * 0.72))
        for s in range(segs):
            sn = (s + 1) % segs
            faces.append(bm.faces.new((rings[-1][s], rings[-1][sn], v_end)))

    for f in faces:
        f.material_index = mat_idx
    return faces


def add_extruded_poly(bm, poly_xz, y_center, thickness, mat_idx=0, bevel_inset=0.0):
    """Create a 3D slab in the XZ plane extruded symmetrically along Y around y_center."""
    half_t = thickness * 0.5
    n = len(poly_xz)
    if bevel_inset > 0.0:
        cx = sum(p[0] for p in poly_xz) / n
        cz = sum(p[1] for p in poly_xz) / n
        front_outer = [bm.verts.new((x, y_center - half_t * 0.5, z)) for (x, z) in poly_xz]
        back_outer = [bm.verts.new((x, y_center + half_t * 0.5, z)) for (x, z) in poly_xz]
        front_inner = [
            bm.verts.new((cx + (x - cx) * (1.0 - bevel_inset), y_center - half_t, cz + (z - cz) * (1.0 - bevel_inset)))
            for (x, z) in poly_xz
        ]
        back_inner = [
            bm.verts.new((cx + (x - cx) * (1.0 - bevel_inset), y_center + half_t, cz + (z - cz) * (1.0 - bevel_inset)))
            for (x, z) in poly_xz
        ]
        faces = []
        for i in range(n):
            j = (i + 1) % n
            faces.append(bm.faces.new((front_outer[i], front_outer[j], back_outer[j], back_outer[i])))
            faces.append(bm.faces.new((front_inner[i], front_inner[j], front_outer[j], front_outer[i])))
            faces.append(bm.faces.new((back_outer[i], back_outer[j], back_inner[j], back_inner[i])))
        faces.append(bm.faces.new(front_inner))
        faces.append(bm.faces.new(list(reversed(back_inner))))
    else:
        front = [bm.verts.new((x, y_center - half_t, z)) for (x, z) in poly_xz]
        back = [bm.verts.new((x, y_center + half_t, z)) for (x, z) in poly_xz]
        faces = []
        for i in range(n):
            j = (i + 1) % n
            faces.append(bm.faces.new((front[i], front[j], back[j], back[i])))
        faces.append(bm.faces.new(front))
        faces.append(bm.faces.new(list(reversed(back))))
    for f in faces:
        f.material_index = mat_idx
    return faces


def add_rounded_box(bm, center, size_xyz, bevel_r=0.012, segs=2, mat_idx=0):
    cx, cy, cz = center
    sx, sy, sz = size_xyz
    res = bmesh.ops.create_cube(bm, size=1.0)
    verts = res["verts"]
    vset = set(verts)
    for v in verts:
        v.co = Vector((cx + v.co.x * sx, cy + v.co.y * sy, cz + v.co.z * sz))
    edges = [e for e in bm.edges if e.verts[0] in vset and e.verts[1] in vset]
    if bevel_r > 0.0:
        bmesh.ops.bevel(
            bm,
            geom=edges,
            offset=bevel_r,
            offset_type="OFFSET",
            segments=segs,
            profile=0.5,
            affect="EDGES",
            clamp_overlap=True,
        )
    for f in bm.faces:
        if any(v in vset for v in f.verts) or all(
            abs(v.co.x - cx) <= sx * 0.51 and abs(v.co.y - cy) <= sy * 0.51 and abs(v.co.z - cz) <= sz * 0.51
            for v in f.verts
        ):
            f.material_index = mat_idx


def add_crystal_prism(bm, base, tip, r_base, sides=5, mid_scale=1.18, mid_t=0.35, mat_idx=0):
    vb = Vector(base)
    vt = Vector(tip)
    z_dir = (vt - vb).normalized()
    ref = Vector((0.0, 1.0, 0.0)) if abs(z_dir.y) < 0.9 else Vector((1.0, 0.0, 0.0))
    x_dir = ref.cross(z_dir).normalized()
    y_dir = z_dir.cross(x_dir).normalized()

    vm = vb.lerp(vt, mid_t)
    ring_b = []
    ring_m = []
    for s in range(sides):
        th = 2.0 * math.pi * s / sides
        d = x_dir * math.cos(th) + y_dir * math.sin(th)
        ring_b.append(bm.verts.new(vb + d * r_base))
        ring_m.append(bm.verts.new(vm + d * (r_base * mid_scale)))
    v_tip = bm.verts.new(vt)
    v_bot = bm.verts.new(vb - z_dir * (r_base * 0.28))

    faces = []
    for s in range(sides):
        sn = (s + 1) % sides
        faces.append(bm.faces.new((v_bot, ring_b[sn], ring_b[s])))
        faces.append(bm.faces.new((ring_b[s], ring_b[sn], ring_m[sn], ring_m[s])))
        faces.append(bm.faces.new((ring_m[s], ring_m[sn], v_tip)))
    for f in faces:
        f.material_index = mat_idx
    return faces


def add_wing_blade(bm, spine_pts, width_pts, thick_pts, mat_idx=0, mirror_x=False, tip_point=True):
    """Build a sculpted 3D wing vane / feather blade with crisp tapered tip."""
    n = len(spine_pts)
    rings = []
    for i in range(n):
        sx, sy, sz = spine_pts[i]
        wx, wy, wz = width_pts[i]
        th = thick_pts[i]
        if mirror_x:
            sx, wx = -sx, -wx
        p_lead = Vector((sx, sy, sz))
        p_trail = Vector((wx, wy, wz))
        p_mid = p_lead.lerp(p_trail, 0.42)
        span = p_trail - p_lead
        fwd = Vector((0.0, -1.0, 0.0))
        if span.length > 1e-5:
            t_vec = Vector((
                spine_pts[min(i + 1, n - 1)][0] - spine_pts[max(i - 1, 0)][0],
                spine_pts[min(i + 1, n - 1)][1] - spine_pts[max(i - 1, 0)][1],
                spine_pts[min(i + 1, n - 1)][2] - spine_pts[max(i - 1, 0)][2],
            ))
            if mirror_x:
                t_vec.x = -t_vec.x
            nrm = span.cross(t_vec)
            if nrm.length > 1e-5:
                fwd = nrm.normalized()
                if fwd.y > 0.0:
                    fwd = -fwd
        rings.append((
            bm.verts.new(p_lead),
            bm.verts.new(p_mid + fwd * th),
            bm.verts.new(p_trail),
            bm.verts.new(p_mid - fwd * th),
        ))

    faces = []
    for i in range(n - 1):
        a, b = rings[i], rings[i + 1]
        for k in range(4):
            kn = (k + 1) % 4
            faces.append(bm.faces.new((a[k], a[kn], b[kn], b[k])))
    faces.append(bm.faces.new((rings[0][3], rings[0][2], rings[0][1], rings[0][0])))
    if tip_point:
        p_last = Vector(spine_pts[-1])
        p_prev = Vector(spine_pts[-2])
        if mirror_x:
            p_last.x = -p_last.x
            p_prev.x = -p_prev.x
        ext = (p_last - p_prev).normalized() * 0.028
        v_tip = bm.verts.new(p_last + ext)
        for k in range(4):
            kn = (k + 1) % 4
            faces.append(bm.faces.new((rings[-1][k], rings[-1][kn], v_tip)))
    else:
        faces.append(bm.faces.new((rings[-1][0], rings[-1][1], rings[-1][2], rings[-1][3])))
    for f in faces:
        f.material_index = mat_idx
    return faces


# ---------------------------------------------------------------------------
# Part Builders
# ---------------------------------------------------------------------------

def build_body(parent, mats, col):
    bm = bmesh.new()

    def egg_deform(x, y, z, ux, uy, uz):
        # Plush chibi egg onesie: fuller lower belly, gently tapered shoulders/neck
        taper = 1.0 - 0.14 * uz - 0.05 * (uz ** 2)
        y_mod = y * taper
        if y_mod < -0.14:
            y_mod = -0.14 + (y_mod + 0.14) * 0.72
        return (x * taper, y_mod, z)

    add_ellipsoid(
        bm,
        center=(0.0, 0.0, 0.095),
        radii=(0.215, 0.188, 0.222),
        segs=16,
        rings=12,
        mat_idx=0,
        deform_fn=egg_deform,
    )
    return finalize_mesh("body", bm, [mats["fur"]], parent, PIVOTS["body"], col)


def build_screen(parent, mats, col):
    bm = bmesh.new()
    add_rounded_box(
        bm,
        center=(0.0, 0.0, 0.0),
        size_xyz=(0.256, 0.052, 0.184),
        bevel_r=0.016,
        segs=2,
        mat_idx=0,
    )
    screen_obj = finalize_mesh("screen", bm, [mats["dark"]], parent, PIVOTS["screen"], col)

    # Flat screen_face with exact 0..1 planar UV facing -Y
    bm_f = bmesh.new()
    uv_layer = bm_f.loops.layers.uv.new("UVMap")
    hw, hh = 0.110, 0.074
    nx, nz = 2, 2
    grid = []
    for iz in range(nz + 1):
        row = []
        z = -hh + 2.0 * hh * (iz / nz)
        for ix in range(nx + 1):
            x = -hw + 2.0 * hw * (ix / nx)
            row.append(bm_f.verts.new((x, 0.0, z)))
        grid.append(row)
    for iz in range(nz):
        for ix in range(nx):
            f = bm_f.faces.new((grid[iz][ix], grid[iz][ix + 1], grid[iz + 1][ix + 1], grid[iz + 1][ix]))
            f.material_index = 0
            u0, u1 = ix / nx, (ix + 1) / nx
            v0, v1 = iz / nz, (iz + 1) / nz
            for loop, uv in zip(f.loops, ((u0, v0), (u1, v0), (u1, v1), (u0, v1))):
                loop[uv_layer].uv = uv
    finalize_mesh("screen_face", bm_f, [mats["screen"]], screen_obj, PIVOTS["screen_face"], col, smooth=False)
    return screen_obj


def build_arms_and_claws(body, mats, col):
    for side, sgn in (("l", 1.0), ("r", -1.0)):
        bm = bmesh.new()
        # Tucked slightly into sloped torso shoulder so plush onesie arms never look detached
        add_capsule(
            bm,
            p0=(-sgn * 0.022, 0.002, -0.012),
            p1=(sgn * 0.044, -0.020, -0.156),
            r0=0.058,
            r1=0.064,
            segs=10,
            cap_rings=3,
            body_rings=2,
            mat_idx=0,
        )
        arm = finalize_mesh(f"arm_{side}", bm, [mats["fur"]], body, PIVOTS[f"arm_{side}"], col)

        # Claws mutation under the paw
        bm_c = bmesh.new()
        for ci, x_off in enumerate((-0.025, 0.0, 0.025)):
            z_len = -0.072 if ci == 1 else -0.058
            pts = [
                (x_off, 0.006, 0.022),
                (x_off * 1.15, -0.018, z_len * 0.55),
                (x_off * 1.32, -0.040, z_len),
            ]
            add_tube(bm_c, pts, [0.011, 0.008, 0.002], segs=5, cap_ends=True, mat_idx=0)
        finalize_mesh(f"mut_claws_{side}", bm_c, [mats["accent"]], arm, PIVOTS[f"mut_claws_{side}"], col)


def build_legs(body, mats, col):
    for side in ("l", "r"):
        bm = bmesh.new()
        add_capsule(
            bm,
            p0=(0.0, 0.0, 0.010),
            p1=(0.0, -0.014, -0.172),
            r0=0.080,
            r1=0.074,
            segs=12,
            cap_rings=3,
            body_rings=2,
            mat_idx=0,
        )

        def foot_deform(x, y, z, ux, uy, uz):
            if uz < -0.55:
                z = -0.052 * (0.55 + (abs(uz) - 0.55) * 0.30)
            return (x, y, z)

        add_ellipsoid(
            bm,
            center=(0.0, -0.032, -0.194),
            radii=(0.082, 0.104, 0.052),
            segs=12,
            rings=8,
            mat_idx=0,
            deform_fn=foot_deform,
        )
        # Clamp lowest contact to exact local Z = -0.240 (world Z = 0.000)
        min_z = min(v.co.z for v in bm.verts)
        if abs(min_z - (-0.240)) > 1e-6:
            shift = -0.240 - min_z
            for v in bm.verts:
                w = max(0.0, min(1.0, -v.co.z / 0.240))
                v.co.z += shift * w
        finalize_mesh(f"leg_{side}", bm, [mats["fur"]], body, PIVOTS[f"leg_{side}"], col)


def build_tails(body, mats, col):
    def make_tail(name, sgn, mat):
        bm = bmesh.new()
        # Smooth fluffy pony-teletubby tail with organic S-curve & plump tuft
        ctrl = [
            (0.000, 0.000,  0.000),
            (sgn * 0.085, 0.055,  0.028),
            (sgn * 0.185, 0.068,  0.038),
            (sgn * 0.255, 0.035, -0.005),
            (sgn * 0.238, 0.018, -0.068),
            (sgn * 0.180, 0.020, -0.090),
        ]
        pts = sample_catmull_rom(ctrl, steps_per_seg=2)
        rads = sample_scalars([0.040, 0.064, 0.080, 0.072, 0.044, 0.016], len(pts))
        add_tube(bm, pts, rads, segs=8, cap_ends=True, mat_idx=0)
        return finalize_mesh(name, bm, [mat], body, PIVOTS[name], col)

    make_tail("tail", 1.0, mats["hair"])
    make_tail("mut_twin_tail", -1.0, mats["fur2"])


def build_head_and_face(body, mats, col):
    bm_h = bmesh.new()

    def head_deform(x, y, z, ux, uy, uz):
        cheek = 1.0 + 0.05 * max(0.0, -uz) * (1.0 - abs(uz))
        return (x * cheek, y * cheek, z)

    add_ellipsoid(
        bm_h,
        center=(0.0, 0.0, HEAD_CENTER_Z),
        radii=HEAD_RADII,
        segs=18,
        rings=14,
        mat_idx=0,
        deform_fn=head_deform,
    )
    head = finalize_mesh("head", bm_h, [mats["fur"]], body, PIVOTS["head"], col)

    # Curved oval face patch with linear planar UV 0..1
    bm_f = bmesh.new()
    uv_layer = bm_f.loops.layers.uv.new("UVMap")
    rx_f, rz_f = 0.212, 0.186
    face_y0 = PIVOTS["face"][1]
    face_z0 = PIVOTS["face"][2]
    hrx, hry, hrz = HEAD_RADII
    srx, sry, srz = hrx + 0.006, hry + 0.007, hrz + 0.006

    def project_to_head_front(x_loc, z_loc, rim_tuck=0.0):
        z_head = face_z0 + z_loc - HEAD_CENTER_Z
        uz = max(-1.0, min(1.0, z_head / hrz))
        cheek = 1.0 + 0.05 * max(0.0, -uz) * (1.0 - abs(uz))
        a = x_loc / (srx * cheek)
        b = z_head / srz
        val = max(0.04, 1.0 - a * a - b * b)
        y_head = -(sry * cheek) * math.sqrt(val) + rim_tuck
        return Vector((x_loc, y_head - face_y0, z_loc))

    n_seg = 20
    n_rings = 4
    center_v = bm_f.verts.new(project_to_head_front(0.0, 0.0))
    rings = []
    for ri in range(1, n_rings + 1):
        frac = ri / n_rings
        tuck = 0.005 if ri == n_rings else (0.0015 if ri == n_rings - 1 else 0.0)
        rings.append([
            bm_f.verts.new(project_to_head_front(math.cos(2 * math.pi * s / n_seg) * rx_f * frac, math.sin(2 * math.pi * s / n_seg) * rz_f * frac, rim_tuck=tuck))
            for s in range(n_seg)
        ])

    r0 = rings[0]
    for s in range(n_seg):
        sn = (s + 1) % n_seg
        bm_f.faces.new((center_v, r0[s], r0[sn])).material_index = 0
    for ri in range(n_rings - 1):
        ra, rb = rings[ri], rings[ri + 1]
        for s in range(n_seg):
            sn = (s + 1) % n_seg
            bm_f.faces.new((ra[s], rb[s], rb[sn], ra[sn])).material_index = 0

    for f in bm_f.faces:
        for loop in f.loops:
            co = loop.vert.co
            u = 0.5 + 0.5 * (co.x / rx_f)
            v = 0.5 + 0.5 * (co.z / rz_f)
            loop[uv_layer].uv = (max(0.0, min(1.0, u)), max(0.0, min(1.0, v)))

    bmesh.ops.recalc_face_normals(bm_f, faces=bm_f.faces)
    if sum(f.normal.y for f in bm_f.faces) > 0.0:
        bmesh.ops.reverse_faces(bm_f, faces=bm_f.faces)

    mesh_f = bpy.data.meshes.new("face")
    bm_f.to_mesh(mesh_f)
    bm_f.free()
    mesh_f.materials.append(mats["face"])
    mesh_f.polygons.foreach_set("use_smooth", [True] * len(mesh_f.polygons))
    mesh_f.update()
    face_obj = bpy.data.objects.new("face", mesh_f)
    col.objects.link(face_obj)
    face_obj.parent = head
    face_obj.matrix_parent_inverse.identity()
    face_obj.location = Vector(PIVOTS["face"])
    face_obj.rotation_euler = (0.0, 0.0, 0.0)
    face_obj.scale = (1.0, 1.0, 1.0)
    return head


def build_hair(head, mats, col):
    """Clean, sleek sculpted anime fringe curving snugly under hat brim and framing face."""
    bm = bmesh.new()
    # Head center in hair-local coords is (0, +0.100, -0.185)
    hc = Vector((0.0, 0.100, -0.185))
    hrx, hry, hrz = HEAD_RADII

    def on_head_shell(ang_x, ang_z, lift):
        # Spherical coordinates around front (-Y) of head hood
        cx = math.sin(ang_x) * math.cos(ang_z) * (hrx + lift)
        cy = -math.cos(ang_x) * math.cos(ang_z) * (hry + lift)
        cz = math.sin(ang_z) * (hrz + lift)
        return hc + Vector((cx, cy, cz))

    # 5 sleek anime fringe locks hugging the forehead cleanly below the hat line
    # (start_ax, end_ax, start_az, end_az, max_width, max_thick)
    locks = [
        (0.00,  0.00, 0.96, 0.42, 0.056, 0.022),   # center lock
        (0.24,  0.33, 0.92, 0.28, 0.054, 0.022),   # mid-left lock
        (-0.24, -0.33, 0.92, 0.28, 0.054, 0.022),  # mid-right lock
        (0.50,  0.74, 0.80, 0.08, 0.052, 0.022),   # outer left cheek lock
        (-0.50, -0.74, 0.80, 0.08, 0.052, 0.022),  # outer right cheek lock
    ]
    for (ax0, ax1, az0, az1, w_max, th_max) in locks:
        stations = 5
        pts = []
        for i in range(stations):
            t = i / (stations - 1)
            ax = ax0 + (ax1 - ax0) * (t ** 1.1)
            az = az0 + (az1 - az0) * t
            # Slight lift at mid-bangs, tucked cleanly at root & tip
            lift = 0.002 + 0.018 * math.sin(t * math.pi)
            pts.append(on_head_shell(ax, az, lift))
        widths = [w_max * 0.58, w_max * 0.98, w_max * 0.86, w_max * 0.48, 0.005]
        thicks = [th_max * 0.55, th_max, th_max * 0.85, th_max * 0.48, 0.004]
        rings = []
        for i in range(stations):
            c = pts[i]
            tang = (pts[min(i + 1, stations - 1)] - pts[max(i - 1, 0)]).normalized()
            out_n = (c - hc).normalized()
            side_v = tang.cross(out_n)
            if side_v.length < 1e-5:
                side_v = Vector((1.0, 0.0, 0.0))
            else:
                side_v.normalize()
            out_n = side_v.cross(tang).normalized()
            if (out_n.dot(c - hc)) < 0.0:
                out_n = -out_n
            hw, ht = widths[i], thicks[i]
            rings.append([
                bm.verts.new(c - side_v * hw),
                bm.verts.new(c + out_n * ht),
                bm.verts.new(c + side_v * hw),
                bm.verts.new(c - out_n * (ht * 0.45)),
            ])
        for i in range(stations - 1):
            ra, rb = rings[i], rings[i + 1]
            for k in range(4):
                kn = (k + 1) % 4
                bm.faces.new((ra[k], ra[kn], rb[kn], rb[k])).material_index = 0
        tip_v = bm.verts.new(pts[-1] + (pts[-1] - pts[-2]).normalized() * 0.012)
        for k in range(4):
            kn = (k + 1) % 4
            bm.faces.new((rings[-1][k], rings[-1][kn], tip_v)).material_index = 0
        bm.faces.new((rings[0][3], rings[0][2], rings[0][1], rings[0][0])).material_index = 0

    return finalize_mesh("hair", bm, [mats["hair"]], head, PIVOTS["hair"], col)


def build_ears(head, mats, col):
    """4 distinct adorable ear pairs with outer fur (mat 0) and strictly-inset inner skin pad (mat 1)."""

    def make_pointy_ear_pair(name, reach_x, reach_z, sweep_y):
        bm = bmesh.new()
        for sgn in (-1.0, 1.0):
            # 5-ring sculpted plush pointed ear with rounded back and clean front bevel
            stations = [
                (sgn * 0.205, 0.005, 0.010, 0.092, 0.040),
                (sgn * (0.205 + reach_x * 0.32), sweep_y * 0.25, 0.010 + reach_z * 0.28, 0.086, 0.036),
                (sgn * (0.205 + reach_x * 0.64), sweep_y * 0.58, 0.010 + reach_z * 0.60, 0.060, 0.027),
                (sgn * (0.205 + reach_x * 0.88), sweep_y * 0.84, 0.010 + reach_z * 0.86, 0.028, 0.016),
                (sgn * (0.205 + reach_x * 0.98), sweep_y * 0.96, 0.010 + reach_z * 0.97, 0.008, 0.007),
            ]
            rings = []
            for (ex, ey, ez, wz, ty) in stations:
                rings.append([
                    bm.verts.new((ex, ey - ty * 0.45, ez + wz)),
                    bm.verts.new((ex, ey - ty * 0.35, ez)),
                    bm.verts.new((ex, ey - ty * 0.45, ez - wz)),
                    bm.verts.new((ex, ey + ty * 0.85, ez - wz * 0.80)),
                    bm.verts.new((ex, ey + ty * 1.15, ez)),
                    bm.verts.new((ex, ey + ty * 0.85, ez + wz * 0.80)),
                ])
            for i in range(len(rings) - 1):
                ra, rb = rings[i], rings[i + 1]
                for k in range(6):
                    kn = (k + 1) % 6
                    bm.faces.new((ra[k], ra[kn], rb[kn], rb[k])).material_index = 0
            tip_v = bm.verts.new((sgn * (0.205 + reach_x * 1.04), sweep_y * 1.03, 0.010 + reach_z * 1.04))
            for k in range(6):
                kn = (k + 1) % 6
                bm.faces.new((rings[-1][k], rings[-1][kn], tip_v)).material_index = 0
            bm.faces.new(list(reversed(rings[0]))).material_index = 0

            # Inner skin pad strictly nested INSIDE the front ear boundary (visible fur border all around!)
            p_top = (sgn * (0.205 + reach_x * 0.72), sweep_y * 0.65 - 0.015, 0.010 + reach_z * 0.72)
            p_in  = (sgn * (0.205 + reach_x * 0.16), sweep_y * 0.12 - 0.022, 0.010 + reach_z * 0.16 + 0.024)
            p_bot = (sgn * (0.205 + reach_x * 0.38), sweep_y * 0.32 - 0.021, 0.010 + reach_z * 0.24 - 0.036)
            p_mid = (
                (p_top[0] + p_in[0] + p_bot[0]) / 3.0,
                (p_top[1] + p_in[1] + p_bot[1]) / 3.0 - 0.004,
                (p_top[2] + p_in[2] + p_bot[2]) / 3.0,
            )
            in_pts = [p_in, p_top, p_bot]
            in_back = [(p[0], p[1] + 0.018, p[2]) for p in in_pts]
            vf = [bm.verts.new(p) for p in in_pts]
            vb = [bm.verts.new(p) for p in in_back]
            vm = bm.verts.new(p_mid)
            order = (0, 1, 2) if sgn > 0 else (2, 1, 0)
            for idx_k in range(3):
                a, b = order[idx_k], order[(idx_k + 1) % 3]
                bm.faces.new((vm, vf[a], vf[b])).material_index = 1
                bm.faces.new((vf[a], vf[b], vb[b], vb[a])).material_index = 1
            bm.faces.new([vb[order[2]], vb[order[1]], vb[order[0]]]).material_index = 1
        return finalize_mesh(name, bm, [mats["fur"], mats["skin"]], head, PIVOTS[name], col)

    # ears_0: Classic 2D pointy anime/cat ears (Founders default!)
    make_pointy_ear_pair("ears_0", reach_x=0.215, reach_z=0.235, sweep_y=-0.008)

    # ears_1: Classic round plush bear / Teletubby side ears
    bm1 = bmesh.new()
    for sgn in (-1.0, 1.0):
        add_ellipsoid(bm1, (sgn * 0.285, 0.005, 0.035), (0.088, 0.042, 0.112), segs=12, rings=8, mat_idx=0)
        add_ellipsoid(bm1, (sgn * 0.294, -0.024, 0.032), (0.056, 0.024, 0.074), segs=10, rings=6, mat_idx=1)
    finalize_mesh("ears_1", bm1, [mats["fur"], mats["skin"]], head, PIVOTS["ears_1"], col)

    # ears_2: Long sleek swept-back lynx/elf anime ears (Supreme Legends default!)
    make_pointy_ear_pair("ears_2", reach_x=0.305, reach_z=0.298, sweep_y=0.078)

    # ears_3: Smooth curved plush floppy bunny/puppy ears (Catmull-Rom curve!)
    bm3 = bmesh.new()
    for sgn in (-1.0, 1.0):
        ctrl = [
            (sgn * 0.215,  0.005,  0.075),
            (sgn * 0.295, -0.002,  0.140),
            (sgn * 0.362, -0.012,  0.085),
            (sgn * 0.382, -0.020, -0.035),
            (sgn * 0.360, -0.018, -0.145),
        ]
        pts = sample_catmull_rom(ctrl, steps_per_seg=2)
        rads = sample_scalars([0.040, 0.054, 0.062, 0.066, 0.046], len(pts))
        add_tube(bm3, pts, rads, segs=8, cap_ends=True, mat_idx=0)
        add_ellipsoid(bm3, (sgn * 0.368, -0.056, -0.045), (0.034, 0.022, 0.078), segs=8, rings=6, mat_idx=1)
    finalize_mesh("ears_3", bm3, [mats["fur"], mats["skin"]], head, PIVOTS["ears_3"], col)


def build_antennas(head, mats, col):
    """Build all 14 contract antennas pivoted at (0, 0, 0.465) on top of head."""
    base_loc = PIVOTS["ant_base"]
    r_stem = 0.018

    # 1. ant_circle (Po)
    bm = bmesh.new()
    add_capsule(bm, (0, 0, -0.015), (0, 0, 0.078), r_stem, r_stem, segs=8, cap_rings=2, body_rings=1, mat_idx=0)
    ring_pts = [(math.cos(2 * math.pi * i / 16) * 0.068, 0.0, 0.145 + math.sin(2 * math.pi * i / 16) * 0.068) for i in range(16)]
    add_tube(bm, ring_pts, r_stem * 0.94, segs=7, closed=True, mat_idx=0)
    finalize_mesh("ant_circle", bm, [mats["fur"]], head, base_loc, col)

    # 2. ant_loop (Mi-Mi)
    bm = bmesh.new()
    add_capsule(bm, (0, 0, -0.015), (0, 0, 0.065), r_stem, r_stem, segs=8, cap_rings=2, body_rings=1, mat_idx=0)
    loop_pts = [(math.cos(2 * math.pi * i / 16) * 0.048, 0.0, 0.135 + math.sin(2 * math.pi * i / 16) * 0.072) for i in range(16)]
    add_tube(bm, loop_pts, r_stem * 0.88, segs=7, closed=True, mat_idx=0)
    add_ellipsoid(bm, (0, 0, 0.140), (0.032, 0.032, 0.032), segs=10, rings=6, mat_idx=1)
    finalize_mesh("ant_loop", bm, [mats["fur"], mats["gold"]], head, base_loc, col)

    # 3. ant_triangle (Tinky-Winky)
    bm = bmesh.new()
    add_capsule(bm, (0, 0, -0.015), (0, 0, 0.072), r_stem, r_stem, segs=8, cap_rings=2, body_rings=1, mat_idx=0)
    tri = [Vector((0.0, 0.0, 0.072)), Vector((-0.088, 0.0, 0.210)), Vector((0.088, 0.0, 0.210))]
    for i in range(3):
        add_capsule(bm, tri[i], tri[(i + 1) % 3], r_stem * 0.92, r_stem * 0.92, segs=7, cap_rings=2, body_rings=1, mat_idx=0)
    finalize_mesh("ant_triangle", bm, [mats["fur"]], head, base_loc, col)

    # 4. ant_dipstick (Dipsy)
    bm = bmesh.new()
    add_capsule(bm, (0, 0, -0.015), (0.026, 0.0, 0.225), r_stem * 1.15, r_stem * 1.05, segs=8, cap_rings=3, body_rings=2, mat_idx=0)
    finalize_mesh("ant_dipstick", bm, [mats["fur"]], head, base_loc, col)

    # 5. ant_curly (Laa-Laa)
    bm = bmesh.new()
    curl_pts = [(0.0, 0.0, -0.015), (0.0, 0.0, 0.045)]
    for i in range(16):
        t = i / 15.0
        ang = -0.55 * math.pi + t * 1.85 * math.pi
        rad = 0.076 * (1.0 - 0.35 * t)
        curl_pts.append((math.cos(ang) * rad, 0.014 * math.sin(t * math.pi), 0.130 + math.sin(ang) * rad))
    add_tube(bm, curl_pts, r_stem * 0.95, segs=7, closed=False, cap_ends=True, mat_idx=0)
    finalize_mesh("ant_curly", bm, [mats["fur"]], head, base_loc, col)

    # 6. ant_arrow (Arrow-Tubby)
    bm = bmesh.new()
    add_capsule(bm, (0, 0, -0.015), (0, 0, 0.215), r_stem, r_stem, segs=8, cap_rings=2, body_rings=1, mat_idx=0)
    add_capsule(bm, (-0.072, 0, 0.145), (0, 0, 0.222), r_stem, r_stem, segs=7, cap_rings=2, body_rings=1, mat_idx=0)
    add_capsule(bm, (0.072, 0, 0.145), (0, 0, 0.222), r_stem, r_stem, segs=7, cap_rings=2, body_rings=1, mat_idx=0)
    finalize_mesh("ant_arrow", bm, [mats["fur"]], head, base_loc, col)

    # 7. ant_cross (Cave-Tubby)
    bm = bmesh.new()
    add_capsule(bm, (0, 0, -0.015), (0, 0, 0.225), r_stem * 1.05, r_stem * 1.05, segs=8, cap_rings=2, body_rings=1, mat_idx=0)
    add_capsule(bm, (-0.088, 0, 0.145), (0.088, 0, 0.145), r_stem, r_stem, segs=8, cap_rings=2, body_rings=1, mat_idx=0)
    finalize_mesh("ant_cross", bm, [mats["fur"]], head, base_loc, col)

    # 8. ant_double (Walten)
    bm = bmesh.new()
    add_capsule(bm, (-0.036, 0, -0.015), (-0.082, 0, 0.205), r_stem * 0.95, r_stem * 0.88, segs=8, cap_rings=2, body_rings=1, mat_idx=0)
    add_capsule(bm, (0.036, 0, -0.015), (0.078, 0, 0.165), r_stem * 0.95, r_stem * 0.88, segs=8, cap_rings=2, body_rings=1, mat_idx=0)
    finalize_mesh("ant_double", bm, [mats["fur"]], head, base_loc, col)

    # 9. ant_star (Solar-Po)
    bm = bmesh.new()
    add_capsule(bm, (0, 0, -0.015), (0, 0, 0.095), r_stem, r_stem * 0.9, segs=8, cap_rings=2, body_rings=1, mat_idx=0)
    star_poly = [
        (math.cos(math.pi * 0.5 + i * math.pi / 5.0) * (0.086 if i % 2 == 0 else 0.038),
         0.162 + math.sin(math.pi * 0.5 + i * math.pi / 5.0) * (0.086 if i % 2 == 0 else 0.038))
        for i in range(10)
    ]
    ring_v = [bm.verts.new((x, 0.0, z)) for (x, z) in star_poly]
    vf = bm.verts.new((0.0, -0.030, 0.162))
    vb = bm.verts.new((0.0,  0.030, 0.162))
    for i in range(10):
        j = (i + 1) % 10
        bm.faces.new((vf, ring_v[i], ring_v[j])).material_index = 1
        bm.faces.new((vb, ring_v[j], ring_v[i])).material_index = 1
    finalize_mesh("ant_star", bm, [mats["fur"], mats["gold"]], head, base_loc, col)

    # 10. ant_heart
    bm = bmesh.new()
    add_capsule(bm, (0, 0, -0.015), (0, 0, 0.082), r_stem, r_stem * 0.85, segs=8, cap_rings=2, body_rings=1, mat_idx=0)
    h_pts = []
    for i in range(14):
        th = 2.0 * math.pi * i / 14.0
        hx = 0.0046 * (16.0 * (math.sin(th) ** 3))
        hz = 0.0046 * (13.0 * math.cos(th) - 5.0 * math.cos(2 * th) - 2.0 * math.cos(3 * th) - math.cos(4 * th))
        h_pts.append((hx, 0.155 + hz))
    add_extruded_poly(bm, h_pts, 0.0, 0.044, mat_idx=1, bevel_inset=0.25)
    finalize_mesh("ant_heart", bm, [mats["fur"], mats["accent"]], head, base_loc, col)

    # 11. ant_bolt
    bm = bmesh.new()
    bolt_poly = [
        (-0.014, -0.015), (0.022, -0.015), (0.056, 0.105), (0.012, 0.112),
        (0.068, 0.232), (-0.028, 0.125), (0.010, 0.118),
    ]
    add_extruded_poly(bm, bolt_poly, 0.0, 0.036, mat_idx=0, bevel_inset=0.22)
    finalize_mesh("ant_bolt", bm, [mats["gold"]], head, base_loc, col)

    # 12. ant_moon
    bm = bmesh.new()
    add_capsule(bm, (0, 0, -0.015), (0, 0, 0.082), r_stem, r_stem * 0.85, segs=8, cap_rings=2, body_rings=1, mat_idx=0)
    moon_pts = []
    for i in range(11):
        t = i / 10.0
        ang = -0.68 * math.pi + t * 1.36 * math.pi
        thickness = 0.008 + 0.024 * math.sin(t * math.pi)
        moon_pts.append(((math.cos(ang) * 0.072 - 0.015, 0.0, 0.155 + math.sin(ang) * 0.072), thickness))
    add_tube(bm, [p for (p, _) in moon_pts], [r for (_, r) in moon_pts], segs=7, cap_ends=True, mat_idx=1)
    finalize_mesh("ant_moon", bm, [mats["fur"], mats["gold"]], head, base_loc, col)

    # 13. ant_crown
    bm = bmesh.new()
    add_capsule(bm, (0, 0, -0.015), (0, 0, 0.090), r_stem, r_stem * 0.85, segs=8, cap_rings=2, body_rings=1, mat_idx=0)
    cr_pts = [(math.cos(2 * math.pi * i / 10) * 0.058, math.sin(2 * math.pi * i / 10) * 0.058, 0.095) for i in range(10)]
    add_tube(bm, cr_pts, 0.014, segs=5, closed=True, mat_idx=1)
    for k in range(5):
        ang = 2.0 * math.pi * k / 5.0 - math.pi * 0.5
        bx, by = math.cos(ang) * 0.056, math.sin(ang) * 0.056
        add_crystal_prism(bm, (bx, by, 0.098), (bx * 1.15, by * 1.15, 0.172), 0.017, sides=4, mid_scale=0.85, mat_idx=1)
    finalize_mesh("ant_crown", bm, [mats["fur"], mats["gold"]], head, base_loc, col)

    # 14. ant_twin (Cryo-Walten)
    bm = bmesh.new()
    for sgn in (-1.0, 1.0):
        pts = [(sgn * 0.028, 0.0, -0.015), (sgn * 0.058, 0.0, 0.088), (sgn * 0.098, 0.0, 0.195)]
        add_tube(bm, pts, [r_stem * 0.95, r_stem * 0.82, r_stem * 0.65], segs=7, cap_ends=True, mat_idx=0)
        add_ellipsoid(bm, (sgn * 0.102, 0.0, 0.210), (0.024, 0.024, 0.028), segs=8, rings=6, mat_idx=1)
    finalize_mesh("ant_twin", bm, [mats["fur"], mats["glow"]], head, base_loc, col)


def build_hat_and_crown(head, mats, col):
    # Cow-print hat (Dipsy / Walten / Cave-Dipsy) — sits cleanly above sleek bangs with conformal cow spots!
    bm = bmesh.new()
    segs = 18
    z_lift = 0.014  # Clears hairline cleanly while pivot stays locked!
    brim_rings = [
        (0.148, -0.008 + z_lift),
        (0.222, -0.006 + z_lift),
        (0.232,  0.006 + z_lift),
        (0.222,  0.018 + z_lift),
        (0.156,  0.022 + z_lift),
    ]
    crown_rings = [
        (0.160, 0.020 + z_lift),
        (0.165, 0.088 + z_lift),
        (0.162, 0.144 + z_lift),
        (0.140, 0.162 + z_lift),
        (0.080, 0.168 + z_lift),
    ]
    b_loops = [
        [bm.verts.new((math.cos(2 * math.pi * s / segs) * rad, math.sin(2 * math.pi * s / segs) * rad * 0.94, z)) for s in range(segs)]
        for (rad, z) in brim_rings
    ]
    for ri in range(len(b_loops) - 1):
        ra, rb = b_loops[ri], b_loops[ri + 1]
        for s in range(segs):
            sn = (s + 1) % segs
            bm.faces.new((ra[s], ra[sn], rb[sn], rb[s])).material_index = 0
    c_loops = [
        [bm.verts.new((math.cos(2 * math.pi * s / segs) * rad, math.sin(2 * math.pi * s / segs) * rad * 0.94, z)) for s in range(segs)]
        for (rad, z) in crown_rings
    ]
    for ri in range(len(c_loops) - 1):
        ra, rb = c_loops[ri], c_loops[ri + 1]
        for s in range(segs):
            sn = (s + 1) % segs
            bm.faces.new((ra[s], ra[sn], rb[sn], rb[s])).material_index = 0
    top_v = bm.verts.new((0.0, 0.0, 0.170 + z_lift))
    bot_v = bm.verts.new((0.0, 0.0, -0.008 + z_lift))
    for s in range(segs):
        sn = (s + 1) % segs
        bm.faces.new((c_loops[-1][s], c_loops[-1][sn], top_v)).material_index = 0
        bm.faces.new((bot_v, b_loops[0][sn], b_loops[0][s])).material_index = 0

    # Crisp cylindrical-conformal cow-print spots wrapping flush 3mm proud of crown wall!
    spot_specs = [
        (-0.52, 0.092 + z_lift, 0.28, 0.032),
        ( 0.44, 0.106 + z_lift, 0.30, 0.034),
        ( 0.06, 0.052 + z_lift, 0.24, 0.024),
        (-1.38, 0.078 + z_lift, 0.28, 0.034),
        ( 1.38, 0.084 + z_lift, 0.28, 0.032),
        ( 2.38, 0.100 + z_lift, 0.32, 0.034),
        (-2.38, 0.068 + z_lift, 0.28, 0.030),
    ]
    for (ang_c, z_c, d_ang, d_z) in spot_specs:
        th0 = -math.pi * 0.5 + ang_c
        r_surf = 0.168
        r_in = 0.161
        ring_out = []
        ring_in = []
        n_sp = 8
        for s in range(n_sp):
            a = 2.0 * math.pi * s / n_sp
            # Slight organic cow-spot wobble
            wob = 1.0 + 0.12 * math.sin(2.0 * a + ang_c)
            th = th0 + math.cos(a) * d_ang * wob
            zz = z_c + math.sin(a) * d_z * wob
            ring_out.append(bm.verts.new((math.cos(th) * r_surf, math.sin(th) * r_surf * 0.94, zz)))
            ring_in.append(bm.verts.new((math.cos(th) * r_in, math.sin(th) * r_in * 0.94, zz)))
        vc = bm.verts.new((math.cos(th0) * (r_surf + 0.002), math.sin(th0) * (r_surf + 0.002) * 0.94, z_c))
        for s in range(n_sp):
            sn = (s + 1) % n_sp
            bm.faces.new((vc, ring_out[s], ring_out[sn])).material_index = 1
            bm.faces.new((ring_out[s], ring_in[s], ring_in[sn], ring_out[sn])).material_index = 1
    finalize_mesh("hat", bm, [mats["fur"], mats["dark"]], head, PIVOTS["hat"], col)

    # Royal Tier IV / Supreme Crown (clean 15-seg = 5 peaks, compact polycount!)
    bm_cr = bmesh.new()
    n_pts = 5
    segs = 15
    band_pts = [
        (math.cos(2 * math.pi * s / segs) * 0.102, math.sin(2 * math.pi * s / segs) * 0.102, 0.014)
        for s in range(segs)
    ]
    add_tube(bm_cr, band_pts, 0.015, segs=6, closed=True, mat_idx=0)
    low_ring, high_ring = [], []
    for s in range(segs):
        th = -math.pi * 0.5 + 2.0 * math.pi * s / segs
        h = 0.052 + 0.078 * (max(0.0, math.cos(n_pts * (th + math.pi * 0.5))) ** 1.5)
        r_top = 0.120 if h > 0.095 else 0.106
        low_ring.append(bm_cr.verts.new((math.cos(th) * 0.100, math.sin(th) * 0.100, 0.014)))
        high_ring.append(bm_cr.verts.new((math.cos(th) * r_top, math.sin(th) * r_top, h)))
    in_low = [bm_cr.verts.new((v.co.x * 0.85, v.co.y * 0.85, v.co.z)) for v in low_ring]
    in_high = [bm_cr.verts.new((v.co.x * 0.87, v.co.y * 0.87, v.co.z)) for v in high_ring]
    for s in range(segs):
        sn = (s + 1) % segs
        bm_cr.faces.new((low_ring[s], low_ring[sn], high_ring[sn], high_ring[s])).material_index = 0
        bm_cr.faces.new((in_low[sn], in_low[s], in_high[s], in_high[sn])).material_index = 0
        bm_cr.faces.new((high_ring[s], high_ring[sn], in_high[sn], in_high[s])).material_index = 0
        bm_cr.faces.new((in_low[s], in_low[sn], low_ring[sn], low_ring[s])).material_index = 0
    for k in range(n_pts):
        th = -math.pi * 0.5 + 2.0 * math.pi * k / n_pts
        add_ellipsoid(bm_cr, (math.cos(th) * 0.121, math.sin(th) * 0.121, 0.136), (0.016, 0.016, 0.016), segs=6, rings=5, mat_idx=0)
    add_ellipsoid(bm_cr, (0.0, -0.110, 0.050), (0.022, 0.014, 0.028), segs=6, rings=5, mat_idx=1)
    finalize_mesh("crown", bm_cr, [mats["gold"], mats["accent"]], head, PIVOTS["crown"], col)


def build_head_mutations(head, mats, col):
    # 1. mut_horns: Smoothly curved demon horns
    bm = bmesh.new()
    for sgn in (-1.0, 1.0):
        ctrl = [
            (sgn * 0.112,  0.005, -0.005),
            (sgn * 0.160, -0.010,  0.068),
            (sgn * 0.198, -0.025,  0.148),
            (sgn * 0.172, -0.032,  0.222),
        ]
        pts = sample_catmull_rom(ctrl, steps_per_seg=2)
        rads = sample_scalars([0.042, 0.033, 0.019, 0.004], len(pts))
        add_tube(bm, pts, rads, segs=7, cap_ends=True, mat_idx=0)
        ring_pts = [(sgn * 0.120 + math.cos(2 * math.pi * i / 10) * 0.044, 0.002 + math.sin(2 * math.pi * i / 10) * 0.044, 0.010) for i in range(10)]
        add_tube(bm, ring_pts, 0.009, segs=5, closed=True, mat_idx=1)
    finalize_mesh("mut_horns", bm, [mats["dark"], mats["fur2"]], head, PIVOTS["mut_horns"], col)

    # 2. mut_halo_glitch: Raised cleanly ABOVE crown & framing antenna!
    bm = bmesh.new()
    z_off = 0.095
    for (a0, a1) in ((0.0, 2.2), (2.5, 4.4), (4.7, 6.0)):
        pts = [(math.cos(a0 + (a1 - a0) * i / 7.0) * 0.172, math.sin(a0 + (a1 - a0) * i / 7.0) * 0.172, z_off) for i in range(8)]
        add_tube(bm, pts, 0.013, segs=5, cap_ends=True, mat_idx=0)
    pts2 = [(0.018 + math.cos(0.4 + 4.4 * i / 10.0) * 0.180, math.sin(0.4 + 4.4 * i / 10.0) * 0.180, z_off + 0.024) for i in range(11)]
    add_tube(bm, pts2, 0.009, segs=5, cap_ends=True, mat_idx=1)
    for (gx, gy, gz, gs) in ((0.205, -0.04, z_off + 0.032, 0.022), (-0.195, 0.05, z_off - 0.016, 0.018), (0.04, -0.20, z_off + 0.028, 0.016)):
        add_rounded_box(bm, (gx, gy, gz), (gs, gs, gs), bevel_r=0.0, segs=1, mat_idx=1)
    finalize_mesh("mut_halo_glitch", bm, [mats["glow"], mats["accent"]], head, PIVOTS["mut_halo_glitch"], col)

    # 3. mut_eyes3: Mystical third eye on forehead
    bm = bmesh.new()
    add_ellipsoid(bm, (0.0, -0.018, 0.0), (0.054, 0.020, 0.034), segs=12, rings=6, mat_idx=0)
    add_ellipsoid(bm, (0.0, -0.033, 0.0), (0.026, 0.014, 0.026), segs=10, rings=6, mat_idx=1)
    finalize_mesh("mut_eyes3", bm, [mats["dark"], mats["glow"]], head, PIVOTS["mut_eyes3"], col)

    # 4. mut_pumpkin: Floating ribbed jack-o'-lantern spirit (shifted +0.06m outward to clear ears_2!)
    bm = bmesh.new()
    px = 0.065

    def pumpkin_deform(x, y, z, ux, uy, uz):
        ang = math.atan2(y, x)
        rib = 1.0 + 0.08 * math.cos(8.0 * ang) * (1.0 - uz * uz)
        return (x * rib, y * rib, z)

    add_ellipsoid(bm, (px, 0.0, 0.0), (0.095, 0.092, 0.080), segs=14, rings=8, mat_idx=0, deform_fn=pumpkin_deform)
    add_tube(bm, [(px, 0.0, 0.072), (px + 0.010, 0.005, 0.108), (px + 0.032, 0.010, 0.125)], [0.015, 0.012, 0.008], segs=5, cap_ends=True, mat_idx=2)
    for sgn in (-1.0, 1.0):
        add_ellipsoid(bm, (px + sgn * 0.032, -0.088, 0.016), (0.017, 0.012, 0.018), segs=6, rings=4, mat_idx=1)
    grin_pts = [(px - 0.042, -0.086, -0.020), (px - 0.015, -0.092, -0.032), (px + 0.015, -0.092, -0.032), (px + 0.042, -0.086, -0.020)]
    add_tube(bm, grin_pts, 0.010, segs=5, cap_ends=True, mat_idx=1)
    finalize_mesh("mut_pumpkin", bm, [mats["accent"], mats["glow"], mats["dark"]], head, PIVOTS["mut_pumpkin"], col)


def build_body_mutations(body, mats, col):
    # 1. mut_tentacles: Smooth sinuous Catmull-Rom shadow tentacles!
    bm = bmesh.new()
    for sgn in (-1.0, 1.0):
        ctrl1 = [
            (sgn * 0.08,  0.00,  0.02),
            (sgn * 0.24,  0.05,  0.10),
            (sgn * 0.42,  0.02,  0.05),
            (sgn * 0.50, -0.04, -0.07),
            (sgn * 0.42, -0.06, -0.15),
        ]
        pts1 = sample_catmull_rom(ctrl1, steps_per_seg=2)
        rads1 = sample_scalars([0.040, 0.036, 0.028, 0.016, 0.005], len(pts1))
        add_tube(bm, pts1, rads1, segs=6, cap_ends=True, mat_idx=0)

        ctrl2 = [
            (sgn * 0.09,  0.01, -0.04),
            (sgn * 0.25,  0.06, -0.06),
            (sgn * 0.39,  0.01, -0.13),
            (sgn * 0.34, -0.05, -0.22),
        ]
        pts2 = sample_catmull_rom(ctrl2, steps_per_seg=2)
        rads2 = sample_scalars([0.032, 0.026, 0.018, 0.005], len(pts2))
        add_tube(bm, pts2, rads2, segs=6, cap_ends=True, mat_idx=0)

        for idx in (3, 5, 7):
            p = pts1[min(idx, len(pts1) - 1)]
            add_ellipsoid(bm, (p.x, p.y - 0.024, p.z), (0.014, 0.014, 0.014), segs=6, rings=4, mat_idx=1)
    finalize_mesh("mut_tentacles", bm, [mats["dark"], mats["glow"]], body, PIVOTS["mut_tentacles"], col)

    # 2. mut_crystal_spikes: Faceted ice-crystal shards
    bm = bmesh.new()
    for sgn in (-1.0, 1.0):
        add_crystal_prism(bm, (sgn * 0.11, 0.00, 0.00), (sgn * 0.33, 0.06, 0.22), 0.042, sides=5, mat_idx=0)
        add_crystal_prism(bm, (sgn * 0.14, 0.01, -0.04), (sgn * 0.38, 0.04, 0.03), 0.034, sides=5, mat_idx=1)
        add_crystal_prism(bm, (sgn * 0.12, 0.02, -0.09), (sgn * 0.29, 0.06, -0.11), 0.026, sides=5, mat_idx=0)
    finalize_mesh("mut_crystal_spikes", bm, [mats["glow"], mats["fur2"]], body, PIVOTS["mut_crystal_spikes"], col, smooth=False)

    # 3. mut_custard_aura: Orbiting glowing custard orbs
    bm = bmesh.new()
    for i in range(6):
        th = 2.0 * math.pi * i / 6.0
        ox, oy = math.cos(th) * 0.36, math.sin(th) * 0.31
        oz = math.sin(th * 2.0) * 0.09 + 0.02
        r = 0.034 if i % 2 == 0 else 0.025
        add_ellipsoid(bm, (ox, oy, oz), (r, r, r * 1.15), segs=8, rings=6, mat_idx=0)
    finalize_mesh("mut_custard_aura", bm, [mats["glow"]], body, PIVOTS["mut_custard_aura"], col)


def build_cloak(body, mats, col):
    """Flowing royal cape draping behind torso with gold collar & bottom trim."""
    bm = bmesh.new()
    cols, rows = 9, 5
    outer, inner = [], []
    for ir in range(rows):
        t = ir / (rows - 1)
        z = -0.430 * t
        half_w = 0.155 + 0.185 * (t ** 0.85)
        y_base = 0.045 + 0.155 * (t ** 1.15)
        o_row, i_row = [], []
        for ic in range(cols):
            u = (ic / (cols - 1)) * 2.0 - 1.0
            x = u * half_w
            wrap = -0.055 * (1.0 - t * 0.65) * (u * u)
            pleat = 0.018 * t * math.cos(u * math.pi * 2.0)
            y = y_base + wrap + pleat
            z_hem = z - 0.035 * t * (1.0 - u * u)
            o_row.append(bm.verts.new((x, y + 0.011, z_hem)))
            i_row.append(bm.verts.new((x, y - 0.009, z_hem)))
        outer.append(o_row)
        inner.append(i_row)

    for ir in range(rows - 1):
        m_idx = 1 if ir == rows - 2 else 0
        for ic in range(cols - 1):
            bm.faces.new((outer[ir][ic], outer[ir][ic + 1], outer[ir + 1][ic + 1], outer[ir + 1][ic])).material_index = m_idx
            bm.faces.new((inner[ir][ic + 1], inner[ir][ic], inner[ir + 1][ic], inner[ir + 1][ic + 1])).material_index = m_idx
    for ic in range(cols - 1):
        bm.faces.new((inner[0][ic], inner[0][ic + 1], outer[0][ic + 1], outer[0][ic])).material_index = 1
        bm.faces.new((outer[-1][ic], outer[-1][ic + 1], inner[-1][ic + 1], inner[-1][ic])).material_index = 1
    for ir in range(rows - 1):
        m_idx = 1 if ir == rows - 2 else 0
        bm.faces.new((inner[ir][0], outer[ir][0], outer[ir + 1][0], inner[ir + 1][0])).material_index = m_idx
        bm.faces.new((outer[ir][-1], inner[ir][-1], inner[ir + 1][-1], outer[ir + 1][-1])).material_index = m_idx

    collar_pts = [
        (math.cos(math.pi * 0.10 + math.pi * 0.80 * i / 8.0) * 0.145, -0.050 + math.sin(math.pi * 0.10 + math.pi * 0.80 * i / 8.0) * 0.115, 0.008)
        for i in range(9)
    ]
    add_tube(bm, collar_pts, 0.019, segs=5, cap_ends=True, mat_idx=1)
    return finalize_mesh("cloak", bm, [mats["fur2"], mats["gold"]], body, PIVOTS["cloak"], col)


def build_wings(body, mats, col):
    """Build all 6 wing sets at upper back pivot with sleek scalloped/curved silhouettes."""
    loc = PIVOTS["wings_cosmic"]

    def make_bat_wings(name, scale, mat_outer, mat_inner, extra_flame=False):
        bm = bmesh.new()
        s = scale
        for mirror in (False, True):
            sgn = -1.0 if mirror else 1.0
            # Sleek curved leading wing bone
            arm_ctrl = [
                (sgn * 0.07 * s, 0.00,  0.00),
                (sgn * 0.24 * s, 0.06,  0.16 * s),
                (sgn * 0.44 * s, 0.09,  0.26 * s),
                (sgn * 0.57 * s, 0.11,  0.19 * s),
            ]
            arm_pts = sample_catmull_rom(arm_ctrl, steps_per_seg=2)
            arm_rads = sample_scalars([0.018 * s, 0.016 * s, 0.013 * s, 0.006 * s], len(arm_pts))
            add_tube(bm, arm_pts, arm_rads, segs=5, cap_ends=True, mat_idx=0)

            # Scalloped bat-wing membrane (thin sleek sheet with dramatic arch scallops!)
            spine = [
                (0.08 * s, 0.01,  0.00),
                (0.18 * s, 0.04,  0.10 * s),
                (0.28 * s, 0.06,  0.18 * s),
                (0.38 * s, 0.08,  0.23 * s),
                (0.46 * s, 0.09,  0.25 * s),
                (0.55 * s, 0.11,  0.18 * s),
            ]
            # Scalloped trailing edge: dips inward between rib points!
            trail = [
                (0.10 * s, 0.02, -0.15 * s),
                (0.21 * s, 0.05, -0.07 * s),  # scallop 1 arch up
                (0.30 * s, 0.07, -0.16 * s),  # rib 1 tip down
                (0.39 * s, 0.08, -0.04 * s),  # scallop 2 arch up
                (0.47 * s, 0.10, -0.09 * s),  # rib 2 tip down
                (0.51 * s, 0.11,  0.05 * s),  # outer arch
            ]
            add_wing_blade(bm, spine, trail, [0.008, 0.009, 0.009, 0.008, 0.007, 0.004], mat_idx=0, mirror_x=mirror, tip_point=True)

            # Crisp inner glowing/flame web (slightly proud of membrane)
            in_spine = [
                (0.12 * s, 0.014,  0.00),
                (0.26 * s, 0.054,  0.12 * s),
                (0.42 * s, 0.085,  0.17 * s),
            ]
            in_trail = [
                (0.14 * s, 0.018, -0.09 * s),
                (0.28 * s, 0.058, -0.05 * s),
                (0.40 * s, 0.086,  0.03 * s),
            ]
            add_wing_blade(bm, in_spine, in_trail, [0.012, 0.012, 0.006], mat_idx=1, mirror_x=mirror, tip_point=True)

            if extra_flame:
                for (fx, fy, fz, tx, ty, tz) in (
                    (0.44 * s, 0.09, 0.25 * s, 0.56 * s, 0.10, 0.36 * s),
                    (0.55 * s, 0.11, 0.18 * s, 0.68 * s, 0.12, 0.25 * s),
                ):
                    add_crystal_prism(bm, (sgn * fx, fy, fz), (sgn * tx, ty, tz), 0.022, sides=4, mat_idx=1)
        return finalize_mesh(name, bm, [mat_outer, mat_inner], body, loc, col)

    make_bat_wings("mut_wings_bat", 0.90, mats["dark"], mats["accent"], extra_flame=False)
    make_bat_wings("wings_bat_flame", 1.05, mats["dark"], mats["accent"], extra_flame=True)

    # wings_cosmic: Graceful curved celestial energy wings (Catmull-Rom curved blades!)
    bm = bmesh.new()
    for mirror in (False, True):
        sgn = -1.0 if mirror else 1.0
        sp1 = sample_catmull_rom([(0.08, 0.01, 0.03), (0.28, 0.06, 0.17), (0.50, 0.10, 0.27), (0.64, 0.12, 0.25)], 2)
        tr1 = sample_catmull_rom([(0.10, 0.02, -0.05), (0.29, 0.06, 0.04), (0.46, 0.10, 0.15), (0.58, 0.12, 0.20)], 2)
        add_wing_blade(bm, sp1, tr1, sample_scalars([0.012, 0.014, 0.010, 0.004], len(sp1)), mat_idx=0, mirror_x=mirror)

        sp2 = sample_catmull_rom([(0.10, 0.02, -0.01), (0.30, 0.06, 0.06), (0.50, 0.10, 0.09)], 2)
        tr2 = sample_catmull_rom([(0.11, 0.02, -0.09), (0.28, 0.06, -0.04), (0.44, 0.10, 0.03)], 2)
        add_wing_blade(bm, sp2, tr2, sample_scalars([0.010, 0.012, 0.005], len(sp2)), mat_idx=1, mirror_x=mirror)

        sp3 = [(0.09, 0.02, -0.07), (0.24, 0.06, -0.11), (0.38, 0.09, -0.15)]
        tr3 = [(0.10, 0.02, -0.14), (0.23, 0.06, -0.17), (0.33, 0.09, -0.19)]
        add_wing_blade(bm, sp3, tr3, [0.009, 0.010, 0.004], mat_idx=0, mirror_x=mirror)

        add_ellipsoid(bm, (sgn * 0.67, 0.11, 0.28), (0.025, 0.018, 0.025), segs=6, rings=4, mat_idx=1)
    finalize_mesh("wings_cosmic", bm, [mats["fur2"], mats["glow"]], body, loc, col)

    # wings_radiant: Majestic sunlit angelic feathered wings
    bm = bmesh.new()
    feather_tiers = [
        (0.06,  0.28, 0.60, 0),
        (0.01,  0.16, 0.56, 1),
        (-0.04, 0.02, 0.48, 1),
        (-0.09, -0.11, 0.36, 0),
    ]
    for mirror in (False, True):
        for (z0, z1, reach, m_idx) in feather_tiers:
            sp = sample_catmull_rom([(0.08, 0.01, z0 + 0.04), (reach * 0.50, 0.07, (z0 + z1) * 0.5 + 0.055), (reach, 0.11, z1 + 0.02)], 2)
            tr = sample_catmull_rom([(0.09, 0.02, z0 - 0.04), (reach * 0.48, 0.07, (z0 + z1) * 0.5 - 0.035), (reach * 0.90, 0.11, z1 - 0.03)], 2)
            add_wing_blade(bm, sp, tr, sample_scalars([0.012, 0.013, 0.005], len(sp)), mat_idx=m_idx, mirror_x=mirror)
    finalize_mesh("wings_radiant", bm, [mats["gold"], mats["glow"]], body, loc, col)

    # wings_emerald: Sharp crystalline draconic emerald blades
    bm = bmesh.new()
    for mirror in (False, True):
        sgn = -1.0 if mirror else 1.0
        add_tube(bm, [(sgn * 0.08, 0.01, 0.00), (sgn * 0.28, 0.07, 0.16), (sgn * 0.48, 0.11, 0.24)], [0.020, 0.016, 0.009], segs=5, cap_ends=True, mat_idx=0)
        for (bx, bz, tx, tz) in ((0.24, 0.12, 0.60, 0.29), (0.20, 0.04, 0.54, 0.08), (0.15, -0.05, 0.42, -0.14)):
            add_crystal_prism(bm, (sgn * bx, 0.05, bz), (sgn * tx, 0.12, tz), 0.034, sides=4, mat_idx=1)
    finalize_mesh("wings_emerald", bm, [mats["dark"], mats["glow"]], body, loc, col, smooth=False)

    # wings_aurora: Smooth flowing northern-lights ribbons (Catmull-Rom curves!)
    bm = bmesh.new()
    for mirror in (False, True):
        sp1 = sample_catmull_rom([(0.08, 0.01, 0.03), (0.26, 0.06, 0.16), (0.46, 0.09, 0.21), (0.62, 0.06, 0.14)], 2)
        tr1 = sample_catmull_rom([(0.09, 0.02, -0.05), (0.26, 0.07, 0.05), (0.44, 0.10, 0.11), (0.58, 0.08, 0.07)], 2)
        add_wing_blade(bm, sp1, tr1, sample_scalars([0.010, 0.012, 0.009, 0.004], len(sp1)), mat_idx=0, mirror_x=mirror)

        sp2 = sample_catmull_rom([(0.09, 0.02, -0.03), (0.28, 0.07, -0.01), (0.48, 0.10, -0.08), (0.59, 0.07, -0.16)], 2)
        tr2 = sample_catmull_rom([(0.10, 0.02, -0.10), (0.27, 0.08, -0.09), (0.44, 0.11, -0.15), (0.54, 0.08, -0.21)], 2)
        add_wing_blade(bm, sp2, tr2, sample_scalars([0.009, 0.011, 0.008, 0.004], len(sp2)), mat_idx=1, mirror_x=mirror)
    finalize_mesh("wings_aurora", bm, [mats["fur2"], mats["glow"]], body, loc, col)


def build_rune_ring(root, mats, col):
    """Floating arcane magic rune ring around feet (Tier IV / Supreme)."""
    bm = bmesh.new()
    n_seg = 24
    outer_pts = [(math.cos(2 * math.pi * i / n_seg) * 0.42, math.sin(2 * math.pi * i / n_seg) * 0.42, 0.0) for i in range(n_seg)]
    add_tube(bm, outer_pts, 0.013, segs=5, closed=True, mat_idx=0)
    for k in range(4):
        a0 = k * math.pi * 0.5 + 0.16
        a1 = (k + 1) * math.pi * 0.5 - 0.16
        arc_pts = [(math.cos(a0 + (a1 - a0) * i / 5.0) * 0.34, math.sin(a0 + (a1 - a0) * i / 5.0) * 0.34, 0.006) for i in range(6)]
        add_tube(bm, arc_pts, 0.009, segs=5, cap_ends=True, mat_idx=1)
    for k in range(4):
        ang = k * math.pi * 0.5 + math.pi * 0.25
        rx, ry = math.cos(ang) * 0.42, math.sin(ang) * 0.42
        add_ellipsoid(bm, (rx, ry, 0.034), (0.030, 0.030, 0.042), segs=6, rings=4, mat_idx=(1 if k % 2 == 0 else 0))
    return finalize_mesh("rune_ring", bm, [mats["glow"], mats["gold"]], root, PIVOTS["rune_ring"], col)


# ---------------------------------------------------------------------------
# Full Kit Assembly & Export
# ---------------------------------------------------------------------------

def build_kit():
    reset_scene()
    mats = create_materials()
    col = bpy.data.collections.new("TubbyKit")
    bpy.context.scene.collection.children.link(col)

    root = create_empty("tubby", None, PIVOTS["tubby"], col)
    body = build_body(root, mats, col)
    build_screen(body, mats, col)
    build_arms_and_claws(body, mats, col)
    build_legs(body, mats, col)
    build_tails(body, mats, col)
    build_body_mutations(body, mats, col)
    build_wings(body, mats, col)
    build_cloak(body, mats, col)

    head = build_head_and_face(body, mats, col)
    build_hair(head, mats, col)
    build_ears(head, mats, col)
    build_antennas(head, mats, col)
    build_hat_and_crown(head, mats, col)
    build_head_mutations(head, mats, col)

    build_rune_ring(root, mats, col)

    bpy.context.view_layer.update()
    return root, col, mats


def export_glb(out_path, col):
    os.makedirs(os.path.dirname(os.path.abspath(out_path)), exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    for obj in col.objects:
        obj.hide_viewport = False
        obj.hide_render = False
        obj.select_set(True)
    bpy.context.view_layer.objects.active = bpy.data.objects["tubby"]

    bpy.ops.export_scene.gltf(
        filepath=os.path.abspath(out_path),
        export_format="GLB",
        use_selection=True,
        export_apply=True,
        export_yup=True,
        export_normals=True,
        export_texcoords=True,
        export_materials="EXPORT",
        export_animations=False,
        export_cameras=False,
        export_lights=False,
    )


def collect_stats(col):
    objs = []
    tri_map = {}
    for obj in sorted(col.objects, key=lambda o: o.name):
        tris = 0
        mats = []
        if obj.type == "MESH":
            obj.data.calc_loop_triangles()
            tris = len(obj.data.loop_triangles)
            mats = [m.name for m in obj.data.materials]
        tri_map[obj.name] = tris
        objs.append({
            "name": obj.name,
            "type": obj.type,
            "parent": obj.parent.name if obj.parent else None,
            "loc": [round(c, 4) for c in obj.location],
            "tris": tris,
            "mats": mats,
        })
    base_parts = [
        "body", "screen", "screen_face", "arm_l", "arm_r", "leg_l", "leg_r",
        "tail", "head", "face", "hair", "ears_0", "ant_triangle",
    ]
    typical_parts = base_parts + ["hat"]
    legend_parts = [
        "body", "screen", "screen_face", "arm_l", "arm_r", "leg_l", "leg_r",
        "tail", "head", "face", "hair", "ears_2", "ant_triangle",
        "wings_cosmic", "cloak", "crown", "rune_ring", "mut_tentacles", "mut_halo_glitch",
    ]
    worst_parts = [
        "body", "screen", "screen_face", "arm_l", "arm_r", "leg_l", "leg_r",
        "tail", "head", "face", "hair", "ears_3", "ant_curly", "hat",
        "wings_bat_flame", "cloak", "crown", "rune_ring", "mut_tentacles", "mut_pumpkin",
    ]
    return {
        "count": len(objs),
        "base_tris": sum(tri_map.get(p, 0) for p in base_parts),
        "typical_tris": sum(tri_map.get(p, 0) for p in typical_parts),
        "legend_tris": sum(tri_map.get(p, 0) for p in legend_parts),
        "worst_tris": sum(tri_map.get(p, 0) for p in worst_parts),
        "total_kit_tris": sum(tri_map.values()),
        "objects": objs,
    }


# ---------------------------------------------------------------------------
# EEVEE Preview Renderer (Front + 3/4 Shots)
# ---------------------------------------------------------------------------

def set_material_preview_palette(mats, palette):
    for slot, hex_col in palette.items():
        if slot not in mats:
            continue
        bsdf = mats[slot].node_tree.nodes.get("Principled BSDF")
        rgba = hex_to_rgba(hex_col)
        bsdf.inputs["Base Color"].default_value = rgba
        if slot in ("glow", "screen"):
            bsdf.inputs["Emission Color"].default_value = rgba


def render_previews(shots_dir, col, mats):
    os.makedirs(shots_dir, exist_ok=True)
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x = 768
    scene.render.resolution_y = 768
    scene.render.film_transparent = False
    scene.render.image_settings.file_format = "PNG"
    scene.view_settings.view_transform = "Standard"

    world = bpy.data.worlds.new("PreviewWorld")
    scene.world = world
    if world.node_tree is None:
        world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs["Color"].default_value = hex_to_rgba("#181130")
    bg.inputs["Strength"].default_value = 0.85

    def add_light(name, ltype, loc, rot_deg, energy, size=1.5, color=(1, 1, 1)):
        ldata = bpy.data.lights.new(name, type=ltype)
        ldata.energy = energy
        ldata.color = color
        if ltype == "AREA":
            ldata.size = size
        lobj = bpy.data.objects.new(name, ldata)
        scene.collection.objects.link(lobj)
        lobj.location = loc
        lobj.rotation_euler = tuple(math.radians(a) for a in rot_deg)
        return lobj

    add_light("Key", "AREA", (-1.8, -2.4, 2.2), (55, 0, -36), 190.0, size=1.8, color=(1.0, 0.97, 0.94))
    add_light("Fill", "AREA", (2.0, -1.8, 1.3), (70, 0, 48), 85.0, size=2.2, color=(0.75, 0.85, 1.0))
    add_light("Rim", "AREA", (0.2, 2.2, 1.8), (118, 0, 180), 150.0, size=1.6, color=(0.85, 0.80, 1.0))

    bm_g = bmesh.new()
    bmesh.ops.create_cone(bm_g, cap_ends=True, cap_tris=False, segments=32, radius1=0.65, radius2=0.65, depth=0.012)
    for v in bm_g.verts:
        v.co.z -= 0.006
    m_g = bpy.data.meshes.new("PreviewDisc")
    bm_g.to_mesh(m_g)
    bm_g.free()
    mat_g = bpy.data.materials.new("_preview_disc")
    if mat_g.node_tree is None:
        mat_g.use_nodes = True
    mat_g.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = hex_to_rgba("#241845")
    mat_g.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.85
    m_g.materials.append(mat_g)
    disc = bpy.data.objects.new("PreviewDisc", m_g)
    scene.collection.objects.link(disc)

    cam_data = bpy.data.cameras.new("PreviewCam")
    cam_data.lens = 50.0
    cam = bpy.data.objects.new("PreviewCam", cam_data)
    scene.collection.objects.link(cam)
    scene.camera = cam

    def point_cam(pos, target=(0.0, 0.0, 0.56)):
        cam.location = Vector(pos)
        direction = Vector(target) - cam.location
        cam.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()

    always_on = {"tubby", "body", "screen", "screen_face", "arm_l", "arm_r", "leg_l", "leg_r", "tail", "head", "face", "hair"}

    presets = [
        (
            "base_tinky",
            {"ears_0", "ant_triangle"},
            {"fur": "#6a32e8", "fur2": "#e5253c", "hair": "#6a32e8", "skin": "#ffe8dc", "face": "#ffe8dc", "screen": "#b8c2d1", "accent": "#ff5fc8"},
        ),
        (
            "dipsy_hat",
            {"ears_0", "ant_dipstick", "hat"},
            {"fur": "#49c932", "fur2": "#2b1631", "hair": "#49c932", "skin": "#9e6b4f", "face": "#9e6b4f", "screen": "#b8c2d1", "accent": "#2fb35a"},
        ),
        (
            "laalaa_curly",
            {"ears_1", "ant_curly", "mut_custard_aura", "mut_twin_tail"},
            {"fur": "#ffd53d", "fur2": "#ff8a2a", "hair": "#ffd53d", "skin": "#ffe5d4", "face": "#ffe5d4", "screen": "#ff8fc4", "glow": "#ff74b7"},
        ),
        (
            "legend_astral",
            {"ears_2", "ant_triangle", "wings_cosmic", "cloak", "crown", "rune_ring", "mut_tentacles", "mut_halo_glitch"},
            {"fur": "#4b239e", "fur2": "#00e5ff", "hair": "#7c5cff", "skin": "#ede7ff", "face": "#ede7ff", "screen": "#0b2747", "accent": "#ff5fc8", "glow": "#00f0ff"},
        ),
        (
            "legend_inferno",
            {"ears_2", "ant_circle", "wings_bat_flame", "cloak", "crown", "rune_ring", "mut_horns", "mut_pumpkin"},
            {"fur": "#b8142c", "fur2": "#1c1018", "hair": "#ff3b1f", "skin": "#f2e8f0", "face": "#f2e8f0", "screen": "#ff6a1a", "accent": "#ff5a3c", "glow": "#ff9e2c"},
        ),
        (
            "legend_cryo",
            {"ears_3", "ant_twin", "wings_aurora", "cloak", "crown", "rune_ring", "mut_crystal_spikes", "mut_eyes3", "mut_claws_l", "mut_claws_r"},
            {"fur": "#f4f8ff", "fur2": "#4ce8ff", "hair": "#b8f3ff", "skin": "#fff2ee", "face": "#fff2ee", "screen": "#48e5ff", "accent": "#00d9ff", "glow": "#4ce8ff"},
        ),
        (
            "legend_solar",
            {"ears_2", "ant_star", "wings_radiant", "cloak", "crown", "rune_ring", "mut_custard_aura"},
            {"fur": "#ffd24a", "fur2": "#ff4f8b", "hair": "#ff9e5e", "skin": "#fff0e6", "face": "#fff0e6", "screen": "#ff8fc4", "accent": "#ff5a3c", "glow": "#ffd23f"},
        ),
    ]

    for preset_name, extras, palette in presets:
        visible = always_on | extras
        for obj in col.objects:
            show = obj.name in visible
            obj.hide_viewport = not show
            obj.hide_render = not show
        set_material_preview_palette(mats, palette)
        point_cam((0.0, -2.55, 0.64), (0.0, 0.0, 0.58))
        scene.render.filepath = os.path.join(shots_dir, f"kit_{preset_name}_front.png")
        bpy.ops.render.render(write_still=True)
        point_cam((1.55, -2.05, 0.92), (0.0, 0.0, 0.56))
        scene.render.filepath = os.path.join(shots_dir, f"kit_{preset_name}_3q.png")
        bpy.ops.render.render(write_still=True)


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
        out_glb = os.path.join(repo_root, "assets", "models", "tubby_kit.glb")

    _, col, mats = build_kit()
    stats = collect_stats(col)
    export_glb(out_glb, col)
    print(
        f"KIT_BUILT objects={stats['count']} base_tris={stats['base_tris']} "
        f"typical_tris={stats['typical_tris']} legend_tris={stats['legend_tris']} "
        f"worst_tris={stats['worst_tris']} total_kit_tris={stats['total_kit_tris']} out={out_glb}"
    )

    if renders_dir:
        render_previews(renders_dir, col, mats)
        print(f"RENDERS_SAVED dir={renders_dir}")


if __name__ == "__main__":
    main()
