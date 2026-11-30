"""
legend_base.py - shared foundation of the premium Supreme Legends (stage 3D-3).

Import from any legend build script (headless or Blender MCP):
    import sys; sys.path.insert(0, r"<repo>/tools/blender"); import legend_base as lb

API (Blender coordinates: X = the legend's left, -Y = front (glTF +Z), Z = up, metres):
    col = lb.new_scene()                              # empty scene (headless) / owned collection (MCP)
    P = lb.params(**overrides)                        # proportions: lb.DEFAULT_PARAMS documents every key
    rig = lb.build_rig(P, col, extra_bones=None)      # armature "rig" with the contract bone set (+ extra chains)
    mats = lb.make_materials(colors)                  # slot -> material (preview colours; Godot recolours by slot)
    mb = lb.MeshBuilder("body", mats)                 # one skinned mesh made of parts:
        v0 = mb.begin(); lb.ellipsoid(mb, ...); mb.end(v0, ["hips", "spine"], mask=fn)
        primitives: ellipsoid, sweep (tube/strand along a path), card (ribbon with thickness), disc
        a part = every vertex made since the previous end() (tagged per vertex, so deleting geometry inside
        a part before its end() is safe; masks get (co, i, n) with i in creation order)
    lb.build_base_body(mb, P)                         # plush body: torso, head, ears, arms, paws, legs, feet, tail
    obj = mb.finish(col, rig)                         # mesh object skinned to rig, Col masks, smooth shading
    lb.build_face(P, mats, col, rig), lb.build_screen(P, mats, col, rig)   # UV 0..1 patches for the shaders
    lb.author_clips(rig, P, overrides={"idle": fn})   # idle intro attack cast hit ko victory ult_charge ult_release dash
    lb.export_glb(path, col)                          # skins + all clips (separate glTF animations), COLOR_0, UVs
    lb.render_previews(prefix, out_dir, col, rig, P)  # front / 3-4 / poses contact sheet (EEVEE), authored clips

Masks (vertex colour "Col"): R = 2nd-colour mix, G = sparkle/emission, B = crevice shadow, A = 1.
Chains (hair_*, cape_*, wing_*, tail_*, ant_*, extra) are left to Godot springs: clips key body bones only.
"""
import math
import os

import bmesh
import bpy
from mathutils import Euler, Vector

FPS = 30
SLOTS = [
    "fur", "fur2", "hair", "hair2", "skin", "pad", "eye", "face", "screen", "dark", "gold", "accent",
    "glow", "cape", "cape2", "wing", "wing2", "membrane", "bandage", "metal", "crystal", "pumpkin",
    "claw", "halo",
]
PREVIEW_COLORS = {
    "fur": "#8a8fa8", "fur2": "#5d6178", "hair": "#a7acc4", "hair2": "#d6d9e6", "skin": "#ffe9e0",
    "pad": "#ff9fb5", "eye": "#3b4a9e", "face": "#ffe9e0", "screen": "#b9c6db", "dark": "#231338",
    "gold": "#ffd23f", "accent": "#ff5fc8", "glow": "#7df6ff", "cape": "#3a3f78", "cape2": "#22264a",
    "wing": "#9fb4ff", "wing2": "#e6f0ff", "membrane": "#46305e", "bandage": "#f2ece4",
    "metal": "#9aa4c0", "crystal": "#8cf2ff", "pumpkin": "#ff8a2a", "claw": "#ff3d6e", "halo": "#7df6ff",
}
EMISSIVE = {"glow": 2.0, "halo": 2.5, "crystal": 0.8, "claw": 1.2}
CLIP_FRAMES = {
    "idle": 72, "intro": 36, "attack": 27, "cast": 30, "hit": 14, "ko": 27, "victory": 48,
    "ult_charge": 48, "ult_release": 36, "dash": 9,
}
DEFAULT_PARAMS = {
    # head: centre height and ellipsoid radii (x width, y depth, z height); crown = head_z + head_r[2]
    "head_z": 1.045, "head_r": (0.272, 0.248, 0.255),
    # torso egg: centre height, radii, extra belly width at the bottom
    "torso_z": 0.505, "torso_r": (0.195, 0.172, 0.27), "belly": 0.14,
    # legs: hip height, lateral offset, thickness, foot size
    "hip_z": 0.36, "leg_x": 0.094, "leg_r": 0.07, "foot_r": (0.072, 0.105, 0.058),
    # arms: shoulder / elbow / wrist positions (left side, mirrored), thickness, paw size
    "shoulder": (0.165, 0.0, 0.705), "elbow": (0.3, -0.012, 0.575), "wrist": (0.395, -0.03, 0.46),
    "arm_r": 0.056, "hand_r": 0.064,
    # cat ears: base on the head and tip
    "ear_base": (0.158, 0.012, 1.215), "ear_tip": (0.235, 0.03, 1.43), "ear_w": 0.085,
    # tail chain (back of the hips)
    "tail": [(0.0, 0.16, 0.34), (0.0, 0.26, 0.37), (0.0, 0.35, 0.45), (0.0, 0.41, 0.56)],
    "tail_r": 0.048,
    # face patch (anime eyes drawn by the face shader) and belly screen
    "face_rx": 0.205, "face_rz": 0.172, "face_dz": -0.035,
    "screen_w": 0.2, "screen_h": 0.15, "screen_z": 0.47,
    # stance: "stand" | "float" | "titan"; scale applied to motion amplitudes
    "stance": "stand", "motion": 1.0,
}


def params(**over):
    p = dict(DEFAULT_PARAMS)
    p.update(over)
    return p


def hex_rgba(h, a=1.0):
    h = h.lstrip("#")
    r, g, b = (int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4))

    def lin(c):
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4

    return (lin(r), lin(g), lin(b), a)


def smoothstep(a, b, x):
    t = max(0.0, min(1.0, (x - a) / (b - a))) if b != a else (1.0 if x >= a else 0.0)
    return t * t * (3.0 - 2.0 * t)


# ---------------------------------------------------------------------------------------------
# Scene / materials
# ---------------------------------------------------------------------------------------------
def new_scene(col_name="Legend"):
    if bpy.app.background:
        bpy.ops.wm.read_homefile(use_empty=True, use_factory_startup=True)
    else:
        old = bpy.data.collections.get(col_name)
        if old is not None:
            for obj in list(old.objects):
                bpy.data.objects.remove(obj, do_unlink=True)
            bpy.data.collections.remove(old)
        for act in list(bpy.data.actions):
            if act.get("legend_clip"):
                bpy.data.actions.remove(act)
    scene = bpy.context.scene
    scene.render.fps = FPS
    scene.unit_settings.system = "METRIC"
    col = bpy.data.collections.new(col_name)
    scene.collection.children.link(col)
    return col


SECOND_COLOR = {"fur": "fur2", "hair": "hair2", "hair2": "hair", "wing": "wing2", "cape": "cape2", "membrane": "wing2"}


def make_materials(colors=None):
    """Preview materials (Godot replaces them by slot name). Slots with a 2nd colour mix it by Col.R
    and glow by Col.G, so Blender previews show the same gradients/sparkles as the game."""
    colors = dict(PREVIEW_COLORS, **(colors or {}))
    mats = {}
    for slot in SLOTS:
        mat = bpy.data.materials.get(slot) or bpy.data.materials.new(slot)
        if mat.node_tree is None:
            mat.use_nodes = True
        nt = mat.node_tree
        bsdf = nt.nodes.get("Principled BSDF")
        col = hex_rgba(colors[slot])
        mat.diffuse_color = col
        mats[slot] = mat
        if bsdf is None:
            continue
        bsdf.inputs["Base Color"].default_value = col
        bsdf.inputs["Roughness"].default_value = 0.62
        if slot in EMISSIVE:
            bsdf.inputs["Emission Color"].default_value = col
            bsdf.inputs["Emission Strength"].default_value = EMISSIVE[slot]
        if slot in SECOND_COLOR:
            try:
                attr = nt.nodes.new("ShaderNodeAttribute")
                attr.attribute_name = "Col"
                sep = nt.nodes.new("ShaderNodeSeparateColor")
                mix = nt.nodes.new("ShaderNodeMix")
                mix.data_type = "RGBA"
                nt.links.new(attr.outputs["Color"], sep.inputs[0])
                nt.links.new(sep.outputs[0], mix.inputs["Factor"])
                mix.inputs[6].default_value = col
                mix.inputs[7].default_value = hex_rgba(colors[SECOND_COLOR[slot]])
                nt.links.new(mix.outputs[2], bsdf.inputs["Base Color"])
                bsdf.inputs["Emission Color"].default_value = (1.0, 0.95, 1.0, 1.0)
                nt.links.new(sep.outputs[1], bsdf.inputs["Emission Strength"])
            except (KeyError, IndexError, RuntimeError):
                pass
    return mats


# ---------------------------------------------------------------------------------------------
# Rig
# ---------------------------------------------------------------------------------------------
def _mirror(v):
    return (-v[0], v[1], v[2])


def bone_defs(P, extra=None):
    """name -> (head, tail, parent, deform). Left side = +X; _r bones are mirrored."""
    hz, hr = P["head_z"], P["head_r"]
    crown = hz + hr[2]
    sh, el, wr = P["shoulder"], P["elbow"], P["wrist"]
    hip = P["hip_z"]
    lx = P["leg_x"]
    d = {
        "root": ((0, 0, 0), (0, 0, 0.12), None, False),
        "hips": ((0, 0, hip), (0, 0, hip + 0.11), "root", True),
        "spine": ((0, 0, hip + 0.11), (0, 0, hip + 0.24), "hips", True),
        "chest": ((0, 0, hip + 0.24), (0, 0, hz - hr[2] - 0.0), "spine", True),
        "neck": ((0, 0, hz - hr[2]), (0, 0, hz - hr[2] + 0.07), "chest", True),
        "head": ((0, 0, hz - hr[2] + 0.07), (0, 0, crown), "neck", True),
        "fx_head": ((0, -0.06, hz + 0.12), (0, -0.06, hz + 0.2), "head", False),
        "ant_1": ((0, 0.0, crown - 0.02), (0, 0.0, crown + 0.08), "head", True),
        "ant_2": ((0, 0.0, crown + 0.08), (0, 0.0, crown + 0.19), "ant_1", True),
        "hair_f_1": ((0, -hr[1] * 0.72, hz + hr[2] * 0.72), (0, -hr[1] * 1.02, hz + hr[2] * 0.3), "head", True),
        "hair_f_2": ((0, -hr[1] * 1.02, hz + hr[2] * 0.3), (0, -hr[1] * 1.06, hz - hr[2] * 0.12), "hair_f_1", True),
        "screen": ((0, -P["torso_r"][1] - 0.02, P["screen_z"]), (0, -P["torso_r"][1] - 0.12, P["screen_z"]), "spine", False),
    }
    for s, sign in (("l", 1.0), ("r", -1.0)):
        def m(v):
            return (v[0] * sign, v[1], v[2])

        d["ear_" + s] = (m(P["ear_base"]), m(P["ear_tip"]), "head", True)
        d["shoulder_" + s] = (m((0.05, 0.0, sh[2] + 0.01)), m(sh), "chest", True)
        d["arm_" + s] = (m(sh), m(el), "shoulder_" + s, True)
        d["forearm_" + s] = (m(el), m(wr), "arm_" + s, True)
        hand_tip = (wr[0] + 0.045, wr[1] - 0.01, wr[2] - 0.075)
        d["hand_" + s] = (m(wr), m(hand_tip), "forearm_" + s, True)
        d["fx_hand_" + s] = (m((wr[0] + 0.03, wr[1] - 0.05, wr[2] - 0.05)), m((wr[0] + 0.03, wr[1] - 0.13, wr[2] - 0.05)), "hand_" + s, False)
        d["thigh_" + s] = (m((lx, 0.0, hip)), m((lx + 0.006, -0.005, hip * 0.52)), "hips", True)
        d["shin_" + s] = (m((lx + 0.006, -0.005, hip * 0.52)), m((lx + 0.008, 0.0, 0.065)), "thigh_" + s, True)
        d["foot_" + s] = (m((lx + 0.008, 0.0, 0.065)), m((lx + 0.01, -0.12, 0.03)), "shin_" + s, True)
        # side locks of hair
        hx = hr[0] * 0.86
        d["hair_%s_1" % s] = (m((hx, -0.02, hz + 0.02)), m((hx + 0.04, 0.0, hz - 0.2)), "head", True)
        d["hair_%s_2" % s] = (m((hx + 0.04, 0.0, hz - 0.2)), m((hx + 0.06, 0.02, hz - 0.42)), "hair_%s_1" % s, True)
        d["hair_%s_3" % s] = (m((hx + 0.06, 0.02, hz - 0.42)), m((hx + 0.07, 0.04, hz - 0.62)), "hair_%s_2" % s, True)
        # cape (from the shoulders, behind)
        cz = sh[2] + 0.06
        d["cape_%s_1" % s] = (m((0.13, 0.1, cz)), m((0.2, 0.16, cz - 0.2)), "chest", True)
        d["cape_%s_2" % s] = (m((0.2, 0.16, cz - 0.2)), m((0.25, 0.2, cz - 0.42)), "cape_%s_1" % s, True)
        d["cape_%s_3" % s] = (m((0.25, 0.2, cz - 0.42)), m((0.28, 0.22, cz - 0.64)), "cape_%s_2" % s, True)
        # wings (upper back)
        d["wing_%s_1" % s] = (m((0.07, 0.15, sh[2] + 0.02)), m((0.3, 0.25, sh[2] + 0.17)), "chest", True)
        d["wing_%s_2" % s] = (m((0.3, 0.25, sh[2] + 0.17)), m((0.55, 0.3, sh[2] + 0.3)), "wing_%s_1" % s, True)
        d["wing_%s_3" % s] = (m((0.55, 0.3, sh[2] + 0.3)), m((0.78, 0.33, sh[2] + 0.33)), "wing_%s_2" % s, True)
    cz = sh[2] + 0.07
    d["cape_c_1"] = ((0, 0.16, cz), (0, 0.22, cz - 0.21), "chest", True)
    d["cape_c_2"] = ((0, 0.22, cz - 0.21), (0, 0.26, cz - 0.43), "cape_c_1", True)
    d["cape_c_3"] = ((0, 0.26, cz - 0.43), (0, 0.28, cz - 0.66), "cape_c_2", True)
    back = [(0, hr[1] * 0.78, hz + 0.1), (0, hr[1] * 1.05, hz - 0.12), (0, hr[1] * 1.15, hz - 0.36),
            (0, hr[1] * 1.12, hz - 0.58), (0, hr[1] * 1.05, hz - 0.8)]
    for i in range(4):
        d["hair_b_%d" % (i + 1)] = (back[i], back[i + 1], "head" if i == 0 else "hair_b_%d" % i, True)
    t = P["tail"]
    for i in range(3):
        d["tail_%d" % (i + 1)] = (t[i], t[i + 1], "hips" if i == 0 else "tail_%d" % i, True)
    if extra:
        d.update(extra)
    return d


def build_rig(P, col, extra_bones=None):
    arm_data = bpy.data.armatures.new("rig")
    rig = bpy.data.objects.new("rig", arm_data)
    col.objects.link(rig)
    vl = bpy.context.view_layer
    vl.objects.active = rig
    rig.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    defs = bone_defs(P, extra_bones)
    ebs = {}
    for name, (h, t, _par, deform) in defs.items():
        eb = arm_data.edit_bones.new(name)
        eb.head = Vector(h)
        eb.tail = Vector(t)
        eb.use_deform = deform
        ebs[name] = eb
    for name, (_h, _t, par, _d) in defs.items():
        if par:
            ebs[name].parent = ebs[par]
            ebs[name].use_connect = False
    for name, eb in ebs.items():
        direction = (eb.tail - eb.head).normalized()
        if abs(direction.y) > 0.8:
            eb.align_roll(Vector((0.0, 0.0, 1.0)))
        else:
            eb.align_roll(Vector((0.0, -1.0, 0.0)))
    bpy.ops.object.mode_set(mode="OBJECT")
    rig["bone_defs"] = {k: [list(v[0]), list(v[1])] for k, v in defs.items()}
    for pb in rig.pose.bones:
        pb.rotation_mode = "XYZ"
    return rig


def _segments(rig, names):
    defs = rig["bone_defs"]
    return [(n, Vector(defs[n][0]), Vector(defs[n][1])) for n in names]


def _dist_to_segment(p, a, b):
    ab = b - a
    t = max(0.0, min(1.0, (p - a).dot(ab) / max(ab.length_squared, 1e-9)))
    return (p - (a + ab * t)).length, t


# ---------------------------------------------------------------------------------------------
# Mesh building
# ---------------------------------------------------------------------------------------------
class MeshBuilder:
    """One skinned mesh object assembled from parts. Each part: its vertices (tagged) + bones (+ mask fn)."""

    def __init__(self, name, mats):
        self.name = name
        self.mats = mats
        self.bm = bmesh.new()
        self.uv = self.bm.loops.layers.uv.new("UVMap")
        self.tag = self.bm.verts.layers.int.new("lb_part")  # 0 = not yet in a part, -1 = plug
        self.slots = []
        self.parts = []

    def slot(self, name):
        if name not in self.slots:
            self.slots.append(name)
        return self.slots.index(name)

    def begin(self):
        """bmesh reuses the slots of deleted vertices, which puts new vertices in the middle of the vertex
        order; plug those slots first (plugs are dropped in finish) so a part is appended in creation order."""
        bm = self.bm
        while True:
            probe = bm.verts.new()
            probe[self.tag] = -2
            bm.verts.ensure_lookup_table()
            if bm.verts[len(bm.verts) - 1][self.tag] == -2:
                bm.verts.remove(probe)
                break
            probe[self.tag] = -1
        return len(bm.verts)

    def end(self, v0, bones, mask=None, power=5.0):
        """bones: list of bone names (distance weighting) or a single name (rigid). The part takes every
        vertex made since the previous end(); v0 is kept for the scripts' own bookkeeping."""
        pid = len(self.parts) + 1
        tag = self.tag
        for v in self.bm.verts:
            if v[tag] == 0:
                v[tag] = pid
        self.parts.append((pid, bones, mask, power))

    def finish(self, col, rig, smooth=True, facing=None):
        """facing: force open patches (face, screen) to face this direction, e.g. (0, -1, 0)."""
        bm = self.bm
        plugs = [v for v in bm.verts if v[self.tag] < 0]
        if plugs:
            bmesh.ops.delete(bm, geom=plugs, context="VERTS")
        # Godot culls back faces: every closed part must face outwards.
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
        bm.normal_update()
        if facing is not None:
            fv = Vector(facing)
            if sum(f.normal.dot(fv) for f in bm.faces) < 0.0:
                bmesh.ops.reverse_faces(bm, faces=bm.faces[:])
                bm.normal_update()
        mesh = bpy.data.meshes.new(self.name)
        bm.to_mesh(mesh)
        bm.free()
        for s in self.slots:
            mesh.materials.append(self.mats[s])
        mesh.polygons.foreach_set("use_smooth", [smooth] * len(mesh.polygons))
        obj = bpy.data.objects.new(self.name, mesh)
        col.objects.link(obj)
        members = _part_members(mesh, len(self.parts))
        mesh.attributes.remove(mesh.attributes["lb_part"])
        _skin(obj, rig, self.parts, members)
        _masks(obj, self.parts, members)
        return obj


def _part_members(mesh, n_parts):
    """Vertex indices of every part (1-based ids) in mesh order = creation order."""
    vals = [0] * len(mesh.vertices)
    mesh.attributes["lb_part"].data.foreach_get("value", vals)
    members = [[] for _i in range(n_parts + 1)]
    for i, p in enumerate(vals):
        if 0 < p <= n_parts:
            members[p].append(i)
    return members


def _skin(obj, rig, parts, members):
    mesh = obj.data
    groups = {}

    def group(n):
        if n not in groups:
            groups[n] = obj.vertex_groups.new(name=n)
        return groups[n]

    for pid, bones, _mask, power in parts:
        idx = members[pid]
        if not idx:
            continue
        if isinstance(bones, str):
            group(bones).add(idx, 1.0, "REPLACE")
            continue
        segs = _segments(rig, bones)
        for i in idx:
            p = mesh.vertices[i].co
            ws = []
            for name, a, b in segs:
                dist, _t = _dist_to_segment(p, a, b)
                ws.append((1.0 / (max(dist, 0.004) ** power), name))
            ws.sort(reverse=True)
            ws = ws[:3]
            total = sum(w for w, _n in ws)
            for w, name in ws:
                if w / total > 0.02:
                    group(name).add([i], w / total, "REPLACE")
    mod = obj.modifiers.new("rig", "ARMATURE")
    mod.object = rig
    obj.parent = rig


def _masks(obj, parts, members):
    mesh = obj.data
    attr = mesh.color_attributes.new("Col", "BYTE_COLOR", "POINT")
    data = [0.0, 0.0, 0.0, 1.0] * len(mesh.vertices)
    for pid, _bones, mask, _p in parts:
        if mask is None:
            continue
        idx = members[pid]
        for k, i in enumerate(idx):
            r, g, b = mask(mesh.vertices[i].co, k, len(idx))
            data[i * 4:i * 4 + 3] = [max(0.0, min(1.0, r)), max(0.0, min(1.0, g)), max(0.0, min(1.0, b))]
    attr.data.foreach_set("color", data)
    mesh.color_attributes.active_color = attr
    try:
        mesh.color_attributes.render_color_index = mesh.color_attributes.active_color_index
    except AttributeError:
        pass


def ellipsoid(mb, center, radii, slot, segs=24, rings=16, deform=None):
    bm = mb.bm
    mi = mb.slot(slot)
    cx, cy, cz = center
    rx, ry, rz = radii
    rows = []
    top = bm.verts.new((cx, cy, cz + rz))
    for r in range(1, rings):
        phi = math.pi * r / rings
        z = math.cos(phi)
        rr = math.sin(phi)
        row = []
        for s in range(segs):
            th = 2.0 * math.pi * s / segs
            x, y = math.cos(th) * rr, math.sin(th) * rr
            co = Vector((x * rx, y * ry, z * rz))
            if deform is not None:
                co = Vector(deform(co.x, co.y, co.z, x, y, z))
            row.append(bm.verts.new((cx + co.x, cy + co.y, cz + co.z)))
        rows.append(row)
    bot = bm.verts.new((cx, cy, cz - rz))
    for s in range(segs):
        sn = (s + 1) % segs
        bm.faces.new((top, rows[0][sn], rows[0][s])).material_index = mi
        bm.faces.new((bot, rows[-1][s], rows[-1][sn])).material_index = mi
    for r in range(len(rows) - 1):
        a, b = rows[r], rows[r + 1]
        for s in range(segs):
            sn = (s + 1) % segs
            bm.faces.new((a[s], a[sn], b[sn], b[s])).material_index = mi


def _frames(points, up_hint=None):
    """Parallel-transport frames (tangent, normal, binormal) along a polyline."""
    pts = [Vector(p) for p in points]
    tans = []
    for i in range(len(pts)):
        a = pts[max(0, i - 1)]
        b = pts[min(len(pts) - 1, i + 1)]
        tans.append((b - a).normalized())
    up = Vector(up_hint) if up_hint is not None else Vector((0.0, -1.0, 0.0))
    if abs(tans[0].dot(up)) > 0.95:
        up = Vector((1.0, 0.0, 0.0))
    n = (up - tans[0] * up.dot(tans[0])).normalized()
    frames = []
    for i, t in enumerate(tans):
        if i > 0:
            n = (n - t * n.dot(t)).normalized()
        frames.append((t, n, t.cross(n).normalized()))
    return pts, frames


def sweep(mb, points, radii, slot, segs=10, flat=1.0, caps=(True, True), up=None, twist=0.0):
    """Tube along points; radii float or per-point list; flat squashes the cross-section (normal axis).
    Rounded caps. Returns nothing (vertices recorded by begin/end)."""
    bm = mb.bm
    mi = mb.slot(slot)
    pts, frames = _frames(points, up)
    if not isinstance(radii, (list, tuple)):
        radii = [radii] * len(pts)
    rings = []
    for i, p in enumerate(pts):
        t, n, b = frames[i]
        r = radii[i]
        ring = []
        tw = twist * i / max(1, len(pts) - 1)
        for s in range(segs):
            a = 2.0 * math.pi * s / segs + tw
            off = n * (math.cos(a) * r * flat) + b * (math.sin(a) * r)
            ring.append(bm.verts.new(p + off))
        rings.append(ring)
    for i in range(len(rings) - 1):
        ra, rb = rings[i], rings[i + 1]
        for s in range(segs):
            sn = (s + 1) % segs
            bm.faces.new((ra[s], ra[sn], rb[sn], rb[s])).material_index = mi
    for end, idx, sgn in ((caps[0], 0, -1.0), (caps[1], len(pts) - 1, 1.0)):
        ring = rings[idx]
        if not end:
            bm.faces.new(ring if sgn > 0 else list(reversed(ring))).material_index = mi
            continue
        t = frames[idx][0] * sgn
        r = radii[idx]
        n, b = frames[idx][1], frames[idx][2]
        mid = []
        for s in range(segs):
            a = 2.0 * math.pi * s / segs + (twist if idx else 0.0)
            off = n * (math.cos(a) * r * flat * 0.7) + b * (math.sin(a) * r * 0.7)
            mid.append(bm.verts.new(pts[idx] + off + t * r * 0.55))
        pole = bm.verts.new(pts[idx] + t * r * 0.85)
        for s in range(segs):
            sn = (s + 1) % segs
            if sgn > 0:
                bm.faces.new((ring[s], ring[sn], mid[sn], mid[s])).material_index = mi
                bm.faces.new((mid[s], mid[sn], pole)).material_index = mi
            else:
                bm.faces.new((ring[sn], ring[s], mid[s], mid[sn])).material_index = mi
                bm.faces.new((mid[sn], mid[s], pole)).material_index = mi


def card(mb, points, widths, slot, thick=0.008, side=None, across=3, bend=0.0):
    """Ribbon with thickness along points (feathers, cape strips, membranes, bangs).
    side: per-point or single vector giving the width direction; bend curls the edges (0..1)."""
    bm = mb.bm
    mi = mb.slot(slot)
    pts, frames = _frames(points)
    if not isinstance(widths, (list, tuple)):
        widths = [widths] * len(pts)
    grid_f, grid_b = [], []
    for i, p in enumerate(pts):
        t, n, b = frames[i]
        sd = Vector(side[i] if isinstance(side, list) else side).normalized() if side is not None else b
        nrm = t.cross(sd).normalized()
        row_f, row_b = [], []
        for k in range(across):
            u = (k / (across - 1)) * 2.0 - 1.0
            curl = nrm * (bend * widths[i] * 0.5 * (u * u))
            pos = p + sd * (u * widths[i] * 0.5) + curl
            row_f.append(bm.verts.new(pos - nrm * thick * 0.5))
            row_b.append(bm.verts.new(pos + nrm * thick * 0.5))
        grid_f.append(row_f)
        grid_b.append(row_b)
    rows = len(pts)
    for i in range(rows - 1):
        for k in range(across - 1):
            bm.faces.new((grid_f[i][k], grid_f[i + 1][k], grid_f[i + 1][k + 1], grid_f[i][k + 1])).material_index = mi
            bm.faces.new((grid_b[i][k], grid_b[i][k + 1], grid_b[i + 1][k + 1], grid_b[i + 1][k])).material_index = mi
    for i in range(rows - 1):
        for k in (0, across - 1):
            q = (grid_f[i][k], grid_b[i][k], grid_b[i + 1][k], grid_f[i + 1][k])
            bm.faces.new(q if k == 0 else tuple(reversed(q))).material_index = mi
    for i, edge in ((0, 1), (rows - 1, -1)):
        for k in range(across - 1):
            q = (grid_f[i][k], grid_f[i][k + 1], grid_b[i][k + 1], grid_b[i][k])
            bm.faces.new(q if edge > 0 else tuple(reversed(q))).material_index = mi


def disc(mb, center, normal, rx, rz, slot, segs=16, depth=0.006, up=(0.0, 0.0, 1.0)):
    """Flat elliptic pad (paw pads, gems, buttons) facing `normal`."""
    nrm = Vector(normal).normalized()
    upv = Vector(up)
    if abs(nrm.dot(upv)) > 0.95:
        upv = Vector((0.0, 1.0, 0.0))
    side = upv.cross(nrm).normalized()
    upv = nrm.cross(side).normalized()
    c = Vector(center)
    pts = []
    for s in range(segs):
        a = 2.0 * math.pi * s / segs
        pts.append(c + side * math.cos(a) * rx + upv * math.sin(a) * rz)
    bm = mb.bm
    mi = mb.slot(slot)
    front = [bm.verts.new(p + nrm * depth) for p in pts]
    back = [bm.verts.new(p - nrm * depth * 0.5) for p in pts]
    cf = bm.verts.new(c + nrm * depth * 1.6)
    for s in range(segs):
        sn = (s + 1) % segs
        bm.faces.new((cf, front[s], front[sn])).material_index = mi
        bm.faces.new((front[s], back[s], back[sn], front[sn])).material_index = mi
    bm.faces.new(list(reversed(back))).material_index = mi


# ---------------------------------------------------------------------------------------------
# Base body
# ---------------------------------------------------------------------------------------------
def head_surface(P, x, z, out=0.0):
    """Point on the front of the head ellipsoid for (x, z) + `out` metres outward (y < 0 = front)."""
    hz, (rx, ry, rz) = P["head_z"], P["head_r"]
    a = x / (rx + out)
    b = (z - hz) / (rz + out)
    val = max(0.02, 1.0 - a * a - b * b)
    return Vector((x, -(ry + out) * math.sqrt(val), z))


def torso_surface(P, x, z, out=0.0):
    tz, (rx, ry, rz) = P["torso_z"], P["torso_r"]
    uz = (z - tz) / rz
    widen = 1.0 + P["belly"] * max(0.0, -uz)
    a = x / ((rx + out) * widen)
    b = uz
    val = max(0.02, 1.0 - a * a - b * b)
    return Vector((x, -(ry * widen + out) * math.sqrt(val), z))


def build_base_body(mb, P, fur_mask=None):
    """Plush body parts into mb (slots fur / fur2 / skin / pad). fur_mask(co, i, n) -> (r, g, b)."""
    tz, tr = P["torso_z"], P["torso_r"]

    def torso_deform(x, y, z, ux, uy, uz):
        widen = 1.0 + P["belly"] * max(0.0, -uz)
        return (x * widen, y * widen, z)

    v0 = mb.begin()
    ellipsoid(mb, (0.0, 0.0, tz), tr, "fur", segs=24, rings=16, deform=torso_deform)
    mb.end(v0, ["hips", "spine", "chest"], mask=fur_mask, power=3.0)

    hz, hr = P["head_z"], P["head_r"]

    def head_deform(x, y, z, ux, uy, uz):
        cheek = 1.0 + 0.06 * max(0.0, -uz) * (1.0 - abs(uz))
        return (x * cheek, y * cheek, z)

    v0 = mb.begin()
    ellipsoid(mb, (0.0, 0.0, hz), hr, "fur", segs=28, rings=18, deform=head_deform)
    mb.end(v0, "head", mask=fur_mask)

    for sign in (1.0, -1.0):
        s = "l" if sign > 0 else "r"
        base = Vector((P["ear_base"][0] * sign, P["ear_base"][1], P["ear_base"][2]))
        tip = Vector((P["ear_tip"][0] * sign, P["ear_tip"][1], P["ear_tip"][2]))
        mid = base.lerp(tip, 0.5) + Vector((0.0, -0.004, 0.0))
        w = P["ear_w"]
        v0 = mb.begin()
        sweep(mb, [base, mid, tip], [w, w * 0.62, 0.006], "fur", segs=12, flat=0.42, caps=(True, True))
        mb.end(v0, ["head", "ear_" + s], mask=fur_mask, power=4.0)
        inner_off = Vector((0.0, -w * 0.3, 0.0))
        v0 = mb.begin()
        sweep(mb, [base + inner_off + Vector((0, 0, 0.02)), mid + inner_off, tip + inner_off * 0.6 - Vector((0, 0, 0.025))],
              [w * 0.62, w * 0.38, 0.004], "skin", segs=10, flat=0.3, caps=(True, True))
        mb.end(v0, ["head", "ear_" + s], power=4.0)

        sh = Vector((P["shoulder"][0] * sign, P["shoulder"][1], P["shoulder"][2]))
        el = Vector((P["elbow"][0] * sign, P["elbow"][1], P["elbow"][2]))
        wr = Vector((P["wrist"][0] * sign, P["wrist"][1], P["wrist"][2]))
        ar = P["arm_r"]
        v0 = mb.begin()
        sweep(mb, [sh - Vector((0.04 * sign, 0.0, -0.01)), sh, sh.lerp(el, 0.5), el, el.lerp(wr, 0.5), wr],
              [ar * 1.15, ar * 1.1, ar * 1.0, ar * 0.95, ar * 0.92, ar * 0.95], "fur", segs=14, caps=(True, False))
        mb.end(v0, ["chest", "shoulder_" + s, "arm_" + s, "forearm_" + s], mask=fur_mask, power=4.0)
        hand_c = wr + Vector((0.032 * sign, -0.008, -0.05))
        v0 = mb.begin()
        ellipsoid(mb, hand_c, (P["hand_r"] * 0.92, P["hand_r"] * 0.82, P["hand_r"]), "fur", segs=16, rings=12)
        mb.end(v0, ["forearm_" + s, "hand_" + s], mask=fur_mask, power=6.0)
        pad_n = Vector((0.15 * sign, -1.0, -0.35)).normalized()
        palm = hand_c + pad_n * P["hand_r"] * 0.8
        v0 = mb.begin()
        disc(mb, palm, pad_n, 0.026, 0.022, "pad", segs=14, depth=0.004)
        for k, off in enumerate((-0.022, 0.0, 0.022)):
            bean = hand_c + Vector((off * sign + 0.004 * sign, 0.0, -0.04 + abs(off) * 0.3)) + pad_n * P["hand_r"] * 0.62
            disc(mb, bean + Vector((0.0, 0.0, -0.012)), pad_n, 0.0105, 0.0105, "pad", segs=10, depth=0.003)
        mb.end(v0, "hand_" + s)

        lx, lr, hip = P["leg_x"] * sign, P["leg_r"], P["hip_z"]
        v0 = mb.begin()
        sweep(mb, [(lx, 0.0, hip + 0.04), (lx * 1.02, -0.003, hip * 0.62), (lx * 1.05, 0.0, hip * 0.3), (lx * 1.06, 0.0, 0.075)],
              [lr * 1.12, lr * 1.0, lr * 0.93, lr * 0.9], "fur", segs=14, caps=(True, False))
        mb.end(v0, ["hips", "thigh_" + s, "shin_" + s], mask=fur_mask, power=4.0)
        fr = P["foot_r"]
        fc = Vector((lx * 1.07, -0.028, fr[2] * 0.95))
        v0 = mb.begin()
        ellipsoid(mb, fc, fr, "fur", segs=16, rings=12)
        disc(mb, fc + Vector((0.0, -0.01, -fr[2] * 0.82)), (0.0, -0.25, -1.0), fr[0] * 0.62, fr[1] * 0.55, "pad", segs=14, depth=0.004)
        mb.end(v0, ["shin_" + s, "foot_" + s], mask=fur_mask, power=6.0)

    v0 = mb.begin()
    t = P["tail"]
    r = P["tail_r"]
    sweep(mb, t, [r * 0.8, r, r * 1.1, r * 0.95], "fur", segs=12, caps=(True, True))
    mb.end(v0, ["hips", "tail_1", "tail_2", "tail_3"], mask=fur_mask, power=4.0)


def build_face(P, mats, col, rig):
    """Oval face patch on the front of the head, planar UV 0..1 (like the kit), 100 % head."""
    mb = MeshBuilder("face", mats)
    bm = mb.bm
    mi = mb.slot("face")
    rx, rz = P["face_rx"], P["face_rz"]
    cz = P["head_z"] + P["face_dz"]
    n_seg, n_rings = 24, 6
    v0 = mb.begin()
    center = bm.verts.new(head_surface(P, 0.0, cz, out=0.007))
    rings = []
    for ri in range(1, n_rings + 1):
        f = ri / n_rings
        tuck = 0.0 if ri < n_rings else -0.004
        rings.append([bm.verts.new(head_surface(P, math.cos(2 * math.pi * s / n_seg) * rx * f,
                                                cz + math.sin(2 * math.pi * s / n_seg) * rz * f, out=0.007 + tuck))
                      for s in range(n_seg)])
    for s in range(n_seg):
        sn = (s + 1) % n_seg
        bm.faces.new((center, rings[0][sn], rings[0][s])).material_index = mi
    for ri in range(n_rings - 1):
        a, b = rings[ri], rings[ri + 1]
        for s in range(n_seg):
            sn = (s + 1) % n_seg
            bm.faces.new((a[s], a[sn], b[sn], b[s])).material_index = mi
    for f in bm.faces:
        for loop in f.loops:
            co = loop.vert.co
            loop[mb.uv].uv = (0.5 + 0.5 * co.x / rx, 0.5 + 0.5 * (co.z - cz) / rz)
    mb.end(v0, "head")
    return mb.finish(col, rig, facing=(0.0, -1.0, 0.0))


def build_screen(P, mats, col, rig, w=None, h=None, heart=False):
    """Belly TV: frame (dark + gold rim) and screen_face (UV 0..1) conformed to the torso."""
    w = w or P["screen_w"]
    h = h or P["screen_h"]
    zc = P["screen_z"]
    frame = MeshBuilder("screen_frame", mats)
    face = MeshBuilder("screen_face", mats)
    n = 28
    outer, inner, glass = [], [], []
    for k in range(n):
        a = 2.0 * math.pi * k / n
        c, s = math.cos(a), math.sin(a)
        ex = 2.0 / 6.0
        x = math.copysign(abs(c) ** ex, c)
        y = math.copysign(abs(s) ** ex, s)
        outer.append((x * (w * 0.5 + 0.018), y * (h * 0.5 + 0.018)))
        inner.append((x * w * 0.5, y * h * 0.5))
        glass.append((x * (w * 0.5 - 0.004), y * (h * 0.5 - 0.004)))
    bm = frame.bm
    mi_dark = frame.slot("dark")
    mi_gold = frame.slot("gold")
    v0 = frame.begin()
    o_f = [bm.verts.new(torso_surface(P, x, zc + y, out=0.012)) for x, y in outer]
    i_f = [bm.verts.new(torso_surface(P, x, zc + y, out=0.012)) for x, y in inner]
    o_b = [bm.verts.new(torso_surface(P, x, zc + y, out=-0.01)) for x, y in outer]
    for k in range(n):
        kn = (k + 1) % n
        bm.faces.new((o_f[k], o_f[kn], i_f[kn], i_f[k])).material_index = mi_gold
        bm.faces.new((o_b[k], o_b[kn], o_f[kn], o_f[k])).material_index = mi_dark
    i_b = [bm.verts.new(torso_surface(P, x, zc + y, out=0.0)) for x, y in inner]
    for k in range(n):
        kn = (k + 1) % n
        bm.faces.new((i_f[k], i_f[kn], i_b[kn], i_b[k])).material_index = mi_dark
    frame.end(v0, ["hips", "spine", "chest"], power=3.0)
    bm2 = face.bm
    mi_s = face.slot("screen")
    v1 = face.begin()
    # Concentric rings conformed to the torso: a single fan's chords dip under the curved belly.
    ctr = bm2.verts.new(torso_surface(P, 0.0, zc, out=0.003))
    rings = [[bm2.verts.new(torso_surface(P, x * f, zc + y * f, out=0.003 - 0.001 * f)) for x, y in glass]
             for f in (1.0 / 3.0, 2.0 / 3.0, 1.0)]
    for k in range(n):
        kn = (k + 1) % n
        bm2.faces.new((ctr, rings[0][k], rings[0][kn])).material_index = mi_s
        for a, b in zip(rings, rings[1:]):
            bm2.faces.new((a[k], b[k], b[kn], a[kn])).material_index = mi_s
    for f in bm2.faces:
        for loop in f.loops:
            co = loop.vert.co
            loop[face.uv].uv = (0.5 + co.x / w, 0.5 + (co.z - zc) / h)
    face.end(v1, ["hips", "spine", "chest"], power=3.0)
    return frame.finish(col, rig), face.finish(col, rig, facing=(0.0, -1.0, 0.0))


# ---------------------------------------------------------------------------------------------
# Animation clips
# ---------------------------------------------------------------------------------------------
# Pose = {bone: (rx, ry, rz) degrees in bone-local XYZ} (+ "root_loc": (x, up, fwd) metres).
# Conventions (rolls aligned to the front): vertical bones +X = bend forward, +Z = lean to the
# legend's right; arms: +Z on the left arm / -Z on the right arm = raise sideways, +X = swing forward;
# legs: +X = swing forward, knee bend = shin -X. Helpers below mirror arm/leg values.
def arm_pose(raise_deg, fwd_deg, elbow_deg=0.0, twist=0.0, side="l"):
    sgn = 1.0 if side == "l" else -1.0
    return {
        "arm_" + side: (fwd_deg, twist * sgn, raise_deg * sgn),
        "forearm_" + side: (elbow_deg, 0.0, 0.0),
    }


def legs_pose(l_fwd=0.0, l_knee=0.0, r_fwd=0.0, r_knee=0.0):
    return {
        "thigh_l": (l_fwd, 0.0, 0.0), "shin_l": (-l_knee, 0.0, 0.0), "foot_l": (l_knee * 0.4, 0.0, 0.0),
        "thigh_r": (r_fwd, 0.0, 0.0), "shin_r": (-r_knee, 0.0, 0.0), "foot_r": (r_knee * 0.4, 0.0, 0.0),
    }


def merge(*poses):
    out = {}
    for p in poses:
        out.update(p)
    return out


def _key_pose(rig, frame, pose, keyed_bones):
    for pb in rig.pose.bones:
        if pb.name not in keyed_bones:
            continue
        r = pose.get(pb.name, (0.0, 0.0, 0.0))
        pb.rotation_euler = Euler(tuple(math.radians(a) for a in r), "XYZ")
        pb.keyframe_insert("rotation_euler", frame=frame, group=pb.name)
    root = rig.pose.bones.get("root")
    if root is not None:
        x, up, fwd = pose.get("root_loc", (0.0, 0.0, 0.0))
        root.location = (x, up, -fwd)
        root.keyframe_insert("location", frame=frame, group="root")


BODY_BONES = [
    "hips", "spine", "chest", "neck", "head", "ear_l", "ear_r",
    "shoulder_l", "arm_l", "forearm_l", "hand_l", "shoulder_r", "arm_r", "forearm_r", "hand_r",
    "thigh_l", "shin_l", "foot_l", "thigh_r", "shin_r", "foot_r",
]


def rest_pose(P):
    """Neutral standing pose: arms relaxed (the mesh is modelled with arms ~45 deg down)."""
    if P["stance"] == "float":
        return merge(arm_pose(-8, 6, 12, side="l"), arm_pose(-8, 6, 12, side="r"),
                     legs_pose(14, 26, -6, 18), {"root_loc": (0.0, 0.1, 0.0)})
    if P["stance"] == "titan":
        return merge(arm_pose(8, 12, 22, side="l"), arm_pose(8, 12, 22, side="r"),
                     legs_pose(-10, 22, -10, 22), {"spine": (12, 0, 0), "chest": (6, 0, 0), "head": (-14, 0, 0),
                                                  "thigh_l": (-12, 0, 10), "thigh_r": (-12, 0, -10),
                                                  "root_loc": (0.0, -0.03, 0.0)})
    return merge(arm_pose(-6, 4, 10, side="l"), arm_pose(-6, 4, 10, side="r"))


def _rel(base, add):
    """base pose + additive degrees per bone."""
    out = dict(base)
    for k, v in add.items():
        if k == "root_loc":
            b = base.get(k, (0.0, 0.0, 0.0))
            out[k] = (b[0] + v[0], b[1] + v[1], b[2] + v[2])
        else:
            b = base.get(k, (0.0, 0.0, 0.0))
            out[k] = (b[0] + v[0], b[1] + v[1], b[2] + v[2])
    return out


def default_clips(P):
    """clip -> list of (frame, pose). Anime timing: anticipation, snappy action, overshoot, hold."""
    R = rest_pose(P)
    m = P["motion"]

    def S(v):
        return tuple(a * m for a in v)

    def add(d):
        return _rel(R, {k: (S(v) if k != "root_loc" else v) for k, v in d.items()})

    idle = [
        (0, add({})),
        (18, add({"chest": (2.5, 0, 1), "spine": (1, 0, 0.5), "head": (-2, 3, -1.5), "arm_l": (2, 0, 3), "arm_r": (2, 0, -3),
                  "root_loc": (0.0, 0.006, 0.0)})),
        (36, add({"chest": (-1.5, 0, 0), "head": (1.5, 0, 0), "arm_l": (-2, 0, 1), "arm_r": (-2, 0, -1)})),
        (54, add({"chest": (2.5, 0, -1), "spine": (1, 0, -0.5), "head": (-2, -3, 1.5), "arm_l": (2, 0, 3), "arm_r": (2, 0, -3),
                  "root_loc": (0.0, 0.006, 0.0)})),
        (72, add({})),
    ]
    intro = [
        (0, add({"spine": (18, 0, 0), "chest": (10, 0, 0), "head": (14, 0, 0), "arm_l": (10, 0, -10), "arm_r": (10, 0, 10),
                 "thigh_l": (25, 0, 0), "shin_l": (-45, 0, 0), "thigh_r": (25, 0, 0), "shin_r": (-45, 0, 0), "root_loc": (0, -0.08, 0)})),
        (9, add({"spine": (-10, 0, 0), "chest": (-8, 0, 0), "head": (-10, 0, 0), "arm_l": (-10, 0, 40), "arm_r": (-10, 0, -40),
                 "root_loc": (0, 0.08, 0)})),
        (15, add({"spine": (-4, 6, 4), "chest": (-6, 10, 2), "head": (-6, -12, -10),
                  "arm_r": (40, 0, -150), "forearm_r": (20, 0, 0), "arm_l": (20, 0, 30), "forearm_l": (60, 0, 0),
                  "root_loc": (0, 0.02, 0)})),
        (20, add({"spine": (-2, 5, 3), "chest": (-4, 8, 2), "head": (-4, -10, -8),
                  "arm_r": (35, 0, -140), "forearm_r": (15, 0, 0), "arm_l": (18, 0, 26), "forearm_l": (55, 0, 0)})),
        (36, add({"spine": (-2, 5, 3), "chest": (-4, 8, 2), "head": (-4, -10, -8),
                  "arm_r": (35, 0, -140), "forearm_r": (15, 0, 0), "arm_l": (18, 0, 26), "forearm_l": (55, 0, 0)})),
    ]
    attack = [
        (0, add({})),
        (7, add({"spine": (-6, -22, 0), "chest": (-4, -14, 0), "head": (4, 16, 0), "arm_r": (-40, 0, -60), "forearm_r": (70, 0, 0),
                 "arm_l": (25, 0, 20), "thigh_r": (-14, 0, 0), "shin_r": (-18, 0, 0), "root_loc": (0, -0.025, -0.03)})),
        (10, add({"spine": (14, 26, 0), "chest": (10, 16, 0), "head": (-6, -14, 0), "arm_r": (85, 0, -20), "forearm_r": (5, 0, 0),
                  "arm_l": (-20, 0, 25), "thigh_l": (20, 0, 0), "shin_l": (-10, 0, 0), "root_loc": (0, 0.01, 0.1)})),
        (13, add({"spine": (18, 30, 0), "chest": (12, 18, 0), "head": (-8, -16, 0), "arm_r": (95, 0, -16), "forearm_r": (0, 0, 0),
                  "arm_l": (-26, 0, 28), "thigh_l": (22, 0, 0), "shin_l": (-12, 0, 0), "root_loc": (0, 0.01, 0.12)})),
        (19, add({"spine": (6, 10, 0), "chest": (4, 6, 0), "arm_r": (40, 0, -20), "forearm_r": (20, 0, 0), "root_loc": (0, 0.0, 0.04)})),
        (27, add({})),
    ]
    cast = [
        (0, add({})),
        (9, add({"spine": (-6, 0, 0), "chest": (-6, 0, 0), "head": (8, 0, 0), "arm_l": (55, 0, -18), "forearm_l": (60, 0, 0),
                 "arm_r": (55, 0, 18), "forearm_r": (60, 0, 0), "root_loc": (0, -0.02, 0)})),
        (16, add({"spine": (-12, 0, 0), "chest": (-12, 0, 0), "head": (-18, 0, 0), "arm_l": (20, 0, 120), "forearm_l": (15, 0, 0),
                  "arm_r": (20, 0, -120), "forearm_r": (15, 0, 0), "root_loc": (0, 0.05, 0)})),
        (20, add({"spine": (10, 0, 0), "chest": (8, 0, 0), "head": (-4, 0, 0), "arm_l": (95, 0, 12), "forearm_l": (0, 0, 0),
                  "arm_r": (95, 0, -12), "forearm_r": (0, 0, 0), "root_loc": (0, 0.02, 0.05)})),
        (24, add({"spine": (8, 0, 0), "chest": (6, 0, 0), "arm_l": (88, 0, 10), "arm_r": (88, 0, -10), "root_loc": (0, 0.01, 0.04)})),
        (30, add({})),
    ]
    hit = [
        (0, add({})),
        (3, add({"spine": (-16, 0, -6), "chest": (-12, 0, -4), "head": (-18, 8, 6), "arm_l": (-30, 0, 35), "arm_r": (-30, 0, -35),
                 "forearm_l": (35, 0, 0), "forearm_r": (35, 0, 0), "root_loc": (0, 0.0, -0.06)})),
        (6, add({"spine": (-10, 0, -3), "chest": (-8, 0, -2), "head": (-10, 4, 3), "arm_l": (-18, 0, 25), "arm_r": (-18, 0, -25),
                 "root_loc": (0, 0.0, -0.04)})),
        (14, add({})),
    ]
    ko = [
        (0, add({})),
        (6, add({"spine": (-20, 0, 6), "chest": (-14, 0, 4), "head": (-20, 0, 10), "arm_l": (-35, 0, 40), "arm_r": (-35, 0, -40),
                 "root_loc": (0, 0.0, -0.06)})),
        (16, add({"spine": (32, 0, 8), "chest": (22, 0, 6), "head": (28, 0, 14), "arm_l": (10, 0, -10), "arm_r": (10, 0, 10),
                  "forearm_l": (20, 0, 0), "forearm_r": (20, 0, 0), "thigh_l": (60, 0, 0), "shin_l": (-95, 0, 0),
                  "thigh_r": (55, 0, 0), "shin_r": (-90, 0, 0), "root_loc": (0, -0.2, -0.04)})),
        (20, add({"spine": (36, 0, 9), "chest": (25, 0, 7), "head": (32, 0, 16), "arm_l": (14, 0, -12), "arm_r": (14, 0, 12),
                  "forearm_l": (25, 0, 0), "forearm_r": (25, 0, 0), "thigh_l": (64, 0, 0), "shin_l": (-100, 0, 0),
                  "thigh_r": (58, 0, 0), "shin_r": (-95, 0, 0), "root_loc": (0, -0.23, -0.04)})),
        (27, add({"spine": (34, 0, 9), "chest": (24, 0, 7), "head": (30, 0, 16), "arm_l": (12, 0, -12), "arm_r": (12, 0, 12),
                  "forearm_l": (24, 0, 0), "forearm_r": (24, 0, 0), "thigh_l": (62, 0, 0), "shin_l": (-98, 0, 0),
                  "thigh_r": (57, 0, 0), "shin_r": (-93, 0, 0), "root_loc": (0, -0.225, -0.04)})),
    ]
    victory = [
        (0, add({})),
        (8, add({"spine": (16, 0, 0), "chest": (8, 0, 0), "head": (10, 0, 0), "arm_l": (10, 0, -10), "arm_r": (10, 0, 10),
                 "thigh_l": (30, 0, 0), "shin_l": (-50, 0, 0), "thigh_r": (30, 0, 0), "shin_r": (-50, 0, 0), "root_loc": (0, -0.09, 0)})),
        (15, add({"spine": (-8, 0, 0), "chest": (-8, 0, 0), "head": (-12, 0, 0), "arm_l": (10, 0, 150), "arm_r": (10, 0, -150),
                  "thigh_l": (10, 0, 0), "shin_l": (-30, 0, 0), "thigh_r": (-10, 0, 0), "shin_r": (-20, 0, 0), "root_loc": (0, 0.16, 0)})),
        (23, add({"spine": (10, 0, 0), "chest": (6, 0, 0), "head": (6, 0, 0), "arm_l": (10, 0, 120), "arm_r": (10, 0, -120),
                  "thigh_l": (25, 0, 0), "shin_l": (-40, 0, 0), "thigh_r": (25, 0, 0), "shin_r": (-40, 0, 0), "root_loc": (0, -0.05, 0)})),
        (30, add({"spine": (-3, -8, -4), "chest": (-4, -10, -3), "head": (-6, 14, 12), "arm_r": (30, 0, -150), "forearm_r": (25, 0, 0),
                  "arm_l": (10, 0, 22), "forearm_l": (95, 0, 0), "thigh_l": (6, 0, -4), "root_loc": (0, 0.0, 0)})),
        (48, add({"spine": (-3, -8, -4), "chest": (-4, -10, -3), "head": (-6, 14, 12), "arm_r": (30, 0, -150), "forearm_r": (25, 0, 0),
                  "arm_l": (10, 0, 22), "forearm_l": (95, 0, 0), "thigh_l": (6, 0, -4)})),
    ]
    ult_charge = [
        (0, add({})),
        (8, add({"spine": (14, 0, 0), "chest": (10, 0, 0), "head": (16, 0, 0), "arm_l": (60, 0, -25), "forearm_l": (80, 0, 0),
                 "arm_r": (60, 0, 25), "forearm_r": (80, 0, 0), "thigh_l": (20, 0, 0), "shin_l": (-30, 0, 0),
                 "thigh_r": (20, 0, 0), "shin_r": (-30, 0, 0), "root_loc": (0, -0.05, 0)})),
        (20, add({"spine": (-14, 0, 0), "chest": (-14, 0, 0), "head": (-22, 0, 0), "arm_l": (-5, 0, 85), "forearm_l": (-5, 0, 0),
                  "arm_r": (-5, 0, -85), "forearm_r": (-5, 0, 0), "thigh_l": (12, 0, 0), "shin_l": (-24, 0, 0),
                  "thigh_r": (6, 0, 0), "shin_r": (-30, 0, 0), "root_loc": (0, 0.16, 0)})),
        (34, add({"spine": (-16, 0, 0), "chest": (-16, 0, 0), "head": (-24, 0, 0), "arm_l": (-8, 0, 92), "forearm_l": (-8, 0, 0),
                  "arm_r": (-8, 0, -92), "forearm_r": (-8, 0, 0), "thigh_l": (14, 0, 0), "shin_l": (-26, 0, 0),
                  "thigh_r": (8, 0, 0), "shin_r": (-32, 0, 0), "root_loc": (0, 0.2, 0)})),
        (48, add({"spine": (-15, 0, 0), "chest": (-15, 0, 0), "head": (-22, 0, 0), "arm_l": (-6, 0, 90), "forearm_l": (-6, 0, 0),
                  "arm_r": (-6, 0, -90), "forearm_r": (-6, 0, 0), "thigh_l": (13, 0, 0), "shin_l": (-25, 0, 0),
                  "thigh_r": (7, 0, 0), "shin_r": (-31, 0, 0), "root_loc": (0, 0.19, 0)})),
    ]
    ult_release = [
        (0, add({"spine": (-15, 0, 0), "chest": (-15, 0, 0), "head": (-22, 0, 0), "arm_l": (-6, 0, 90), "arm_r": (-6, 0, -90),
                 "root_loc": (0, 0.19, 0)})),
        (8, add({"spine": (-22, -12, 0), "chest": (-16, -10, 0), "head": (-8, 10, 0), "arm_l": (-40, 0, 110), "forearm_l": (30, 0, 0),
                 "arm_r": (-40, 0, -110), "forearm_r": (30, 0, 0), "root_loc": (0, 0.2, -0.05)})),
        (13, add({"spine": (18, 8, 0), "chest": (14, 6, 0), "head": (-10, -6, 0), "arm_l": (100, 0, 25), "forearm_l": (-5, 0, 0),
                  "arm_r": (100, 0, -25), "forearm_r": (-5, 0, 0), "thigh_l": (25, 0, 0), "shin_l": (-15, 0, 0),
                  "thigh_r": (-15, 0, 0), "shin_r": (-10, 0, 0), "root_loc": (0, 0.12, 0.12)})),
        (18, add({"spine": (14, 6, 0), "chest": (11, 4, 0), "head": (-8, -4, 0), "arm_l": (95, 0, 22), "arm_r": (95, 0, -22),
                  "thigh_l": (22, 0, 0), "shin_l": (-14, 0, 0), "thigh_r": (-12, 0, 0), "shin_r": (-9, 0, 0), "root_loc": (0, 0.1, 0.1)})),
        (36, add({"spine": (12, 5, 0), "chest": (10, 4, 0), "head": (-7, -4, 0), "arm_l": (92, 0, 22), "arm_r": (92, 0, -22),
                  "thigh_l": (20, 0, 0), "shin_l": (-14, 0, 0), "thigh_r": (-10, 0, 0), "shin_r": (-9, 0, 0), "root_loc": (0, 0.08, 0.08)})),
    ]
    dash = [
        (0, add({"spine": (22, 0, 0), "chest": (10, 0, 0), "head": (-14, 0, 0), "arm_l": (-55, 0, 25), "forearm_l": (20, 0, 0),
                 "arm_r": (-55, 0, -25), "forearm_r": (20, 0, 0), "thigh_l": (45, 0, 0), "shin_l": (-60, 0, 0),
                 "thigh_r": (-30, 0, 0), "shin_r": (-40, 0, 0), "root_loc": (0, -0.03, 0.05)})),
        (5, add({"spine": (26, 0, 0), "chest": (12, 0, 0), "head": (-16, 0, 0), "arm_l": (-62, 0, 28), "arm_r": (-62, 0, -28),
                 "thigh_l": (-25, 0, 0), "shin_l": (-35, 0, 0), "thigh_r": (40, 0, 0), "shin_r": (-55, 0, 0), "root_loc": (0, -0.02, 0.08)})),
        (9, add({"spine": (22, 0, 0), "chest": (10, 0, 0), "head": (-14, 0, 0), "arm_l": (-55, 0, 25), "arm_r": (-55, 0, -25),
                 "thigh_l": (45, 0, 0), "shin_l": (-60, 0, 0), "thigh_r": (-30, 0, 0), "shin_r": (-40, 0, 0), "root_loc": (0, -0.03, 0.05)})),
    ]
    return {
        "idle": idle, "intro": intro, "attack": attack, "cast": cast, "hit": hit, "ko": ko, "victory": victory,
        "ult_charge": ult_charge, "ult_release": ult_release, "dash": dash,
    }


_AUTHORED = {}  # rig name -> clips as authored (set_pose / render_previews pose from these)


def author_clips(rig, P, overrides=None, extra_keyed=None):
    """Creates one action per clip (stashed on NLA tracks so the glTF exporter writes them all).
    overrides: {clip: callable(P, default_keys) -> keys}. extra_keyed: more bones to key (e.g. wings)."""
    clips = default_clips(P)
    if overrides:
        for name, fn in overrides.items():
            clips[name] = fn(P, clips.get(name))
    _AUTHORED[rig.name] = clips
    keyed = set(BODY_BONES) | set(extra_keyed or [])
    ad = rig.animation_data_create()
    scene = bpy.context.scene
    for name, keys in clips.items():
        act = bpy.data.actions.new(name)
        act["legend_clip"] = True
        act.use_fake_user = True
        ad.action = act
        for frame, pose in keys:
            _key_pose(rig, frame, pose, keyed)
        ad.action = None
        track = ad.nla_tracks.new()
        track.name = name
        track.strips.new(name, 1, act)
        track.mute = True
    for pb in rig.pose.bones:
        pb.rotation_euler = (0.0, 0.0, 0.0)
        pb.location = (0.0, 0.0, 0.0)
    scene.frame_start = 0
    scene.frame_end = CLIP_FRAMES["idle"]
    return clips


def set_pose(rig, P, clip, frame):
    """Applies a clip's pose at a frame (previews): the clips given to author_clips (overrides included),
    or the defaults before author_clips ran; clip may also be a key list."""
    keys = (_AUTHORED.get(rig.name) or default_clips(P))[clip] if isinstance(clip, str) else clip
    prev = keys[0]
    nxt = keys[-1]
    for k in keys:
        if k[0] <= frame:
            prev = k
        if k[0] >= frame:
            nxt = k
            break
    span = max(1, nxt[0] - prev[0])
    t = 0.0 if nxt is prev else (frame - prev[0]) / span
    t = t * t * (3.0 - 2.0 * t)
    for pb in rig.pose.bones:
        a = prev[1].get(pb.name, (0.0, 0.0, 0.0))
        b = nxt[1].get(pb.name, (0.0, 0.0, 0.0))
        pb.rotation_euler = Euler(tuple(math.radians(a[i] + (b[i] - a[i]) * t) for i in range(3)), "XYZ")
    root = rig.pose.bones.get("root")
    a = prev[1].get("root_loc", (0.0, 0.0, 0.0))
    b = nxt[1].get("root_loc", (0.0, 0.0, 0.0))
    v = [a[i] + (b[i] - a[i]) * t for i in range(3)]
    root.location = (v[0], v[1], -v[2])
    bpy.context.view_layer.update()


# ---------------------------------------------------------------------------------------------
# Export / previews
# ---------------------------------------------------------------------------------------------
def tri_count(col):
    n = 0
    for obj in col.objects:
        if obj.type == "MESH":
            for poly in obj.data.polygons:
                n += len(poly.vertices) - 2
    return n


def export_glb(path, col):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    for obj in bpy.context.view_layer.objects:
        obj.select_set(obj.name in col.objects)
    want = {
        "filepath": path, "export_format": "GLB", "use_selection": True, "export_apply": True,
        "export_yup": True, "export_normals": True, "export_texcoords": True, "export_materials": "EXPORT",
        "export_skins": True, "export_def_bones": False, "export_influence_nb": 4,
        "export_animations": True, "export_animation_mode": "ACTIONS", "export_anim_single_armature": True,
        "export_reset_pose_bones": True, "export_force_sampling": True, "export_frame_range": False,
        "export_vertex_color": "ACTIVE", "export_all_vertex_colors": False,
        "export_loose_edges": False, "export_loose_points": False,
        "export_cameras": False, "export_lights": False, "export_extras": False,
    }
    props = bpy.ops.export_scene.gltf.get_rna_type().properties.keys()
    bpy.ops.export_scene.gltf(**{k: v for k, v in want.items() if k in props})


def _look(cam, pos, target):
    cam.location = Vector(pos)
    cam.rotation_euler = (Vector(target) - cam.location).to_track_quat("-Z", "Y").to_euler()


def _bounds(col):
    lo = Vector((1e9, 1e9, 1e9))
    hi = Vector((-1e9, -1e9, -1e9))
    for obj in col.objects:
        if obj.type != "MESH":
            continue
        for c in obj.bound_box:
            w = obj.matrix_world @ Vector(c)
            lo = Vector((min(lo.x, w.x), min(lo.y, w.y), min(lo.z, w.z)))
            hi = Vector((max(hi.x, w.x), max(hi.y, w.y), max(hi.z, w.z)))
    return lo, hi


def render_previews(prefix, out_dir, col, rig, P, poses=None, size=900, art=None):
    """_front.png, _3q.png, _poses.png (contact sheet of clip key poses) and, with art, _vs_art.png."""
    os.makedirs(out_dir, exist_ok=True)
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.film_transparent = False
    scene.render.image_settings.file_format = "PNG"
    scene.view_settings.view_transform = "Standard"
    world = bpy.data.worlds.new("LegendPreview")
    scene.world = world
    if world.node_tree is None:
        world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs["Color"].default_value = hex_rgba("#1d1538")
    bg.inputs["Strength"].default_value = 0.9

    def light(name, kind, loc, rot, energy, size_=1.5, colr=(1, 1, 1)):
        data = bpy.data.lights.new(name, kind)
        data.energy = energy
        data.color = colr
        if kind == "AREA":
            data.size = size_
        obj = bpy.data.objects.new(name, data)
        col.objects.link(obj)
        obj.location = loc
        obj.rotation_euler = tuple(math.radians(a) for a in rot)
        return obj

    lights = [
        light("LegKey", "AREA", (-2.2, -2.8, 2.6), (55, 0, -38), 320.0, 2.0, (1.0, 0.96, 0.92)),
        light("LegFill", "AREA", (2.4, -2.0, 1.6), (70, 0, 50), 140.0, 2.4, (0.78, 0.86, 1.0)),
        light("LegRim", "AREA", (0.3, 2.6, 2.2), (118, 0, 180), 260.0, 1.8, (0.9, 0.82, 1.0)),
    ]
    cam_data = bpy.data.cameras.new("LegCam")
    cam_data.lens = 70.0
    cam = bpy.data.objects.new("LegCam", cam_data)
    col.objects.link(cam)
    scene.camera = cam
    set_pose(rig, P, "idle", 0)
    lo, hi = _bounds(col)
    tgt = (lo + hi) * 0.5
    half = max(hi.x - lo.x, hi.z - lo.z) * 0.5 * 1.1
    dist = half / math.tan(math.atan(18.0 / 70.0)) + (hi.y - lo.y) * 0.5
    scene.render.resolution_x = size
    scene.render.resolution_y = size
    a3 = math.radians(35.0)
    shots = [("front", tgt + Vector((0.0, -dist, 0.1))),
             ("3q", tgt + Vector((-math.sin(a3) * dist, -math.cos(a3) * dist, 0.15)))]
    for name, pos in shots:
        _look(cam, pos, tgt)
        scene.render.filepath = os.path.join(out_dir, "%s_%s.png" % (prefix, name))
        bpy.ops.render.render(write_still=True)
    if art and os.path.exists(art):
        scene.render.resolution_x = 768
        scene.render.resolution_y = 768
        _look(cam, shots[0][1], tgt)
        tmp = os.path.join(out_dir, "_%s_front768.png" % prefix)  # prefixed: legends build in parallel
        scene.render.filepath = tmp
        bpy.ops.render.render(write_still=True)
        _contact_sheet([tmp, art], os.path.join(out_dir, "%s_vs_art.png" % prefix), 768, cols=2)
        os.remove(tmp)
    poses = poses or [("intro", 20), ("attack", 7), ("attack", 13), ("cast", 16), ("cast", 20), ("hit", 3),
                      ("ko", 27), ("victory", 30), ("ult_charge", 34), ("ult_release", 13), ("dash", 5), ("idle", 18)]
    cell = 360
    scene.render.resolution_x = cell
    scene.render.resolution_y = cell
    _look(cam, shots[1][1], tgt)
    tiles = []
    for clip, frame in poses:
        set_pose(rig, P, clip, frame)
        fp = os.path.join(out_dir, "_%s_tile_%s_%d.png" % (prefix, clip, frame))
        scene.render.filepath = fp
        bpy.ops.render.render(write_still=True)
        tiles.append(fp)
    _contact_sheet(tiles, os.path.join(out_dir, "%s_poses.png" % prefix), cell, cols=4)
    for fp in tiles:
        os.remove(fp)
    set_pose(rig, P, "idle", 0)
    for obj in lights + [cam]:
        bpy.data.objects.remove(obj, do_unlink=True)


def _contact_sheet(files, out_path, cell, cols=4):
    rows = (len(files) + cols - 1) // cols
    sheet = bpy.data.images.new("sheet", cols * cell, rows * cell, alpha=False)
    px = [0.08, 0.06, 0.14, 1.0] * (cols * cell * rows * cell)
    for idx, fp in enumerate(files):
        img = bpy.data.images.load(fp)
        src = list(img.pixels)
        c, r = idx % cols, rows - 1 - idx // cols
        w = img.size[0]
        for y in range(min(cell, img.size[1])):
            so = y * w * 4
            do = ((r * cell + y) * cols * cell + c * cell) * 4
            px[do:do + cell * 4] = src[so:so + cell * 4]
        bpy.data.images.remove(img)
    sheet.pixels = px
    sheet.filepath_raw = out_path
    sheet.file_format = "PNG"
    sheet.save()
    bpy.data.images.remove(sheet)
