"""Солар-По Сверхновая (0_3_4) - premium Supreme Legend (stage 3D-3).

    blender --background --factory-startup --python tools/blender/legends/build_solar_po.py -- <out.glb> [--renders <dir>]

Canon: assets/art/solar_po.jpg. Built on legend_base like the reference build_astral_winky.py:
  1. Body: warm golden-apricot fur fading smoothly to rosy-pink arms/legs/ears (Col.R) with star
     sparkles (Col.G) & soft rose crevice (Col.B); gold STAR-LOOP antenna with orbital swirl + star.
  2. Hair: hood + layered forehead bangs + collarbone curls + broad overlapping wavy pink-gold side
     waves + back mane + wavy tail; flattened front-facing ribbons with gentle S-waves & soft tips.
  3. Wings: warm rounded angelic feather cards (gold arch & tips <-> rosy-pink lower fan).
  4. Cape: crimson sheet with folds, starry berry lining, gold trim + filigree curls, shoulder mantle,
     soft V-neck fur tufts, and 3D gold STAR clasp.
  5. Heart belly screen (3-ring conformed glass UV 0..1, pale rim + inner lip).
  6. Separate bone-attached objects: "crown" (head), "drops" (chest), "rune_ring" (root, spun by Godot).
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
import bmesh  # noqa: E402
import bpy  # noqa: E402
import legend_base as lb  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

SLUG = "solar_po"
# Preview colours = scripts/legend_look.gd PALETTES["solar_po"] (Godot recolours by slot).
COLORS = {
    "fur": "#ffd24c", "fur2": "#eb4f82", "hair": "#ffd966", "hair2": "#ff6e98", "skin": "#fff0e6",
    "pad": "#ffe08a", "face": "#fff0e6", "screen": "#ffb8d8", "dark": "#52243b", "gold": "#ffd94d",
    "accent": "#ff7ab0", "glow": "#ffe87a", "cape": "#c42759", "cape2": "#87173f", "wing": "#fff099",
    "wing2": "#ff7ea8", "membrane": "#ff9ec2", "bandage": "#fff6eb", "metal": "#ffe38f",
    "crystal": "#ff8ec0", "halo": "#ffd8f0",
}
P = lb.params(
    stance="float", head_z=1.06, head_r=(0.288, 0.258, 0.268),
    torso_z=0.505, torso_r=(0.2, 0.178, 0.268), belly=0.16,
    hip_z=0.355, leg_x=0.095, leg_r=0.074, foot_r=(0.074, 0.104, 0.06),
    shoulder=(0.17, 0.0, 0.705), elbow=(0.308, -0.015, 0.59), wrist=(0.405, -0.035, 0.495),
    arm_r=0.058, hand_r=0.068,
    ear_base=(0.165, 0.01, 1.235), ear_tip=(0.242, 0.028, 1.465), ear_w=0.092,
    tail=[(0.05, 0.145, 0.355), (0.18, 0.185, 0.275), (0.28, 0.195, 0.16), (0.35, 0.155, 0.075)],
    tail_r=0.024, face_rx=0.218, face_rz=0.182, face_dz=-0.036,
    screen_w=0.23, screen_h=0.21, screen_z=0.495,
)
HZ = P["head_z"]
RX, RY, RZ = P["head_r"]
CROWN = HZ + RZ
HC = Vector((0.0, 0.0, HZ))
HOOD_C = Vector((0.0, 0.018, HZ + 0.02))
HOOD_R = (RX * 1.07, RY * 1.07, RZ * 1.05)
WING = [(0.075, 0.155, 0.78), (0.28, 0.255, 1.04), (0.55, 0.305, 1.29), (0.85, 0.325, 1.52)]
# Side hair chains follow the wide billowing princess volume (exact contract names).
SIDE_HAIR = [(0.25, 0.03, HZ + 0.02), (0.38, 0.07, HZ - 0.22), (0.45, 0.1, HZ - 0.44), (0.48, 0.12, 0.4)]
ANT_LOOP = (0.0, -0.01, CROWN + 0.168)
rng = random.Random(340)


def mirror(p):
    return (-p[0], p[1], p[2])


def catmull(points, n):
    pts = [Vector(p) for p in points]
    out = []
    segs = len(pts) - 1
    for i in range(n):
        u = i / (n - 1) * segs
        k = min(int(u), segs - 1)
        t = u - k
        p0 = pts[max(0, k - 1)]
        p1 = pts[k]
        p2 = pts[k + 1]
        p3 = pts[min(segs, k + 2)]
        t2, t3 = t * t, t * t * t
        out.append(0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2 + (-p0 + 3 * p1 - 3 * p2 + p3) * t3))
    return out


def custom_bones():
    extra = {}
    for side, f in (("l", lambda p: p), ("r", mirror)):
        for k in range(3):
            parent = "chest" if k == 0 else "wing_%s_%d" % (side, k)
            extra["wing_%s_%d" % (side, k + 1)] = (f(WING[k]), f(WING[k + 1]), parent, True)
            parent = "head" if k == 0 else "hair_%s_%d" % (side, k)
            extra["hair_%s_%d" % (side, k + 1)] = (f(SIDE_HAIR[k]), f(SIDE_HAIR[k + 1]), parent, True)
    extra["ant_1"] = ((0.0, 0.0, CROWN - 0.02), (0.0, -0.004, CROWN + 0.09), "head", True)
    extra["ant_2"] = ((0.0, -0.004, CROWN + 0.09), (0.0, -0.01, CROWN + 0.255), "ant_1", True)
    return extra


def attach_to_bone(obj, rig, bone_name):
    """Godot animates these as nodes (spin/bob around AABB center): no skinning, parented to a bone."""
    obj.modifiers.clear()
    for g in list(obj.vertex_groups):
        obj.vertex_groups.remove(g)
    mw = obj.matrix_world.copy()
    obj.parent = rig
    obj.parent_type = "BONE"
    obj.parent_bone = bone_name
    bpy.context.view_layer.update()
    obj.matrix_world = mw
    return obj


def hash01(i, salt=0):
    return ((i * 2654435761 + salt * 40503) & 0xFFFFFFFF) / 4294967295.0


def star_3d(mb, center, normal, r_outer, r_inner, depth, slot, tilt=0.0, up=(0.0, 0.0, 1.0)):
    """Plump closed 5-pointed star with bevelled apexes on both sides."""
    nrm = Vector(normal).normalized()
    upv = Vector(up)
    if abs(nrm.dot(upv)) > 0.95:
        upv = Vector((0.0, 1.0, 0.0))
    side = upv.cross(nrm).normalized()
    upv = nrm.cross(side).normalized()
    c = Vector(center)
    bm = mb.bm
    mi = mb.slot(slot)
    rim_f, rim_b = [], []
    for k in range(10):
        ang = math.pi * 0.5 + tilt + 2.0 * math.pi * k / 10
        r = r_outer if k % 2 == 0 else r_inner
        p = c + side * (math.cos(ang) * r) + upv * (math.sin(ang) * r)
        rim_f.append(bm.verts.new(p + nrm * depth * 0.35))
        rim_b.append(bm.verts.new(p - nrm * depth * 0.35))
    apex_f = bm.verts.new(c + nrm * depth)
    apex_b = bm.verts.new(c - nrm * depth)
    for k in range(10):
        kn = (k + 1) % 10
        bm.faces.new((apex_f, rim_f[k], rim_f[kn])).material_index = mi
        bm.faces.new((apex_b, rim_b[kn], rim_b[k])).material_index = mi
        bm.faces.new((rim_f[k], rim_b[k], rim_b[kn], rim_f[kn])).material_index = mi


# ---------------------------------------------------------------------------------------------
# 1. Body
# ---------------------------------------------------------------------------------------------
def build_body(mats, col, rig):
    mb = lb.MeshBuilder("body", mats)

    def fur_mask(co, i, n):
        # Art: warm honey-apricot torso (subtle pink warmth so it is never flat lemon yellow),
        # smooth rosy-pink fade down arms from shoulders, down legs from upper thighs, and up ears.
        warm = 0.07 + 0.07 * lb.smoothstep(0.08, 0.21, abs(co.x)) * lb.smoothstep(0.85, 0.35, co.z)
        leg = lb.smoothstep(0.46, 0.16, co.z) * lb.smoothstep(0.26, 0.14, abs(co.x))
        arm = lb.smoothstep(0.18, 0.37, abs(co.x)) * lb.smoothstep(0.32, 0.44, co.z) * lb.smoothstep(0.82, 0.64, co.z)
        ear = lb.smoothstep(1.27, 1.44, co.z) * lb.smoothstep(0.12, 0.18, abs(co.x)) * 0.92
        cheek = 0.08 * lb.smoothstep(1.12, 0.92, co.z) * lb.smoothstep(0.86, 0.96, co.z)
        r = max(warm, leg, arm * (0.48 + 0.52 * lb.smoothstep(0.28, 0.44, abs(co.x))), ear, cheek)
        g = 0.95 if hash01(i, int(co.z * 997)) < (0.075 if r > 0.38 else 0.035) else 0.0
        # Soft plum-rose crevice under chin, inner thighs, and armpits.
        chin = 0.35 * lb.smoothstep(0.86, 0.77, co.z) * lb.smoothstep(0.18, 0.05, abs(co.x))
        thigh_in = 0.30 * lb.smoothstep(0.38, 0.24, co.z) * lb.smoothstep(0.08, 0.01, abs(co.x))
        return (r, g, max(chin, thigh_in))

    lb.build_base_body(mb, P, fur_mask=fur_mask)
    # Outer ear fur tufts (fox-ear fluff from the art; ear tips themselves now get fur_mask directly).
    for sign, s in ((1.0, "l"), (-1.0, "r")):
        base = Vector((P["ear_base"][0] * sign, P["ear_base"][1], P["ear_base"][2]))
        tip = Vector((P["ear_tip"][0] * sign, P["ear_tip"][1], P["ear_tip"][2]))
        for k, (frac, ox, oz) in enumerate(((0.22, 0.058, -0.018), (0.42, 0.064, 0.004))):
            r_pt = base.lerp(tip, frac) + Vector((0.03 * sign, -0.01, 0.0))
            pts = [r_pt, r_pt + Vector((ox * 0.55 * sign, -0.008, oz * 0.4)), r_pt + Vector((ox * sign, 0.0, oz))]
            v0 = mb.begin()
            lb.sweep(mb, pts, [0.025 - 0.004 * k, 0.016, 0.005], "fur", segs=6, flat=0.55, caps=(True, True))
            mb.end(v0, ["head", "ear_" + s], mask=lambda co, i, n: (0.28 + 0.35 * lb.smoothstep(1.3, 1.42, co.z), 0.0, 0.0), power=4.0)
    # Star-loop antenna: stem -> tilted golden loop -> delicate orbital swirl + 3D star at upper-left (10 o'clock).
    c = Vector(ANT_LOOP)
    r0 = 0.082
    path = [Vector((0.0, 0.0, CROWN - 0.03)), Vector((0.0, -0.003, CROWN + 0.038))]
    n_loop = 24
    for k in range(n_loop):
        t = k / (n_loop - 1)
        a = -math.pi * 0.5 + t * 2.0 * math.pi * 1.12
        r = r0 * (1.0 - 0.24 * t)
        lx, lz = math.cos(a) * r, math.sin(a) * r
        rx = lx * 0.96 - lz * 0.26
        rz = lx * 0.26 + lz * 0.96
        path.append(c + Vector((rx, -0.014 * math.sin(t * math.pi), rz)))
    radii = [0.013, 0.012] + [0.0115 - 0.0035 * (k / (n_loop - 1)) ** 2 for k in range(n_loop)]
    v0 = mb.begin()
    lb.sweep(mb, path, radii, "gold", segs=6, caps=(True, True), up=(0.0, -1.0, 0.0))
    # Subtle intersecting orbital swirl ribbon around the loop (signature detail from solar_po.jpg).
    n_orb = 18
    orb = []
    for k in range(n_orb + 1):
        a = 2.0 * math.pi * k / n_orb
        ox = math.cos(a) * 0.095
        oy = math.sin(a) * 0.038
        oz = math.cos(a) * 0.044 + math.sin(a) * 0.022
        orb.append(c + Vector((ox + 0.008, oy - 0.004, oz - 0.006)))
    lb.sweep(mb, orb, 0.006, "gold", segs=5, caps=(False, False), up=(0.0, 0.0, 1.0))
    mb.end(v0, ["ant_1", "ant_2"], mask=lambda co, i, n: (0.0, 0.3, 0.0), power=4.0)
    v0 = mb.begin()
    star_3d(mb, c + Vector((-0.078, -0.022, 0.032)), (-0.12, -1.0, 0.12), 0.056, 0.025, 0.019, "gold", tilt=0.24)
    mb.end(v0, "ant_2", mask=lambda co, i, n: (0.0, 0.65, 0.0))
    return mb.finish(col, rig)


# ---------------------------------------------------------------------------------------------
# 2. Hair
# ---------------------------------------------------------------------------------------------
def on_hood(az, z, out=0.0):
    """Point on the hair hood at azimuth az (0 = front, + = legend's left) and height z, + out metres."""
    ax, ay, azr = HOOD_R
    u = (z - HOOD_C.z) / (azr + out)
    k = math.sqrt(max(0.0, 1.0 - u * u))
    return Vector((math.sin(az) * (ax + out) * k, HOOD_C.y - math.cos(az) * (ay + out) * k, z))


def lock(mb, ctrl, r0, bones, n=12, flat=0.42, wave=0.0, phase=0.0, freq=2.0, wave_dir=None,
         curl=0.0, curl_turn=90.0, curl_axis=None, curl_steps=3, tip=0.16, grad=(0.1, 0.65),
         r_lo=0.0, r_hi=1.0, spark=0.35, crevice=0.32, up=None, segs=7, power=4.0):
    """Plump flattened wavy hair ribbon along a Catmull-Rom curve: soft S-wave, lush mid-body swell,
    and graceful curved ribbon tip (no tight tentacle hooks). Col.R = gold -> pink along arc length."""
    pts = catmull(ctrl, n)
    axis = (pts[-1] - pts[0]).normalized()
    if wave:
        side = Vector(wave_dir) if wave_dir is not None else axis.cross(Vector((0.0, 1.0, 0.0)))
        if side.length < 0.1:
            side = Vector((1.0, 0.0, 0.0))
        side.normalize()
        for i in range(1, n):
            t = i / (n - 1)
            pts[i] = pts[i] + side * (wave * math.sin(phase + t * math.pi * freq) * lb.smoothstep(0.0, 0.3, t))
    if curl:
        d = (pts[-1] - pts[-2]).normalized()
        ca = Vector(curl_axis) if curl_axis is not None else d.cross(Vector((0.0, -1.0, 0.0)))
        if ca.length < 0.1:
            ca = Vector((1.0, 0.0, 0.0))
        ca.normalize()
        p = pts[-1].copy()
        for k in range(curl_steps):
            rot = Matrix.Rotation(math.radians(curl_turn * (k + 1) / curl_steps), 3, ca)
            p = p + (rot @ d) * curl * (1.0 - 0.16 * k)
            pts.append(p.copy())
    m = len(pts)
    cum = [0.0]
    for i in range(1, m):
        cum.append(cum[-1] + (pts[i] - pts[i - 1]).length)
    total = max(cum[-1], 1e-6)
    radii = []
    for i in range(m):
        t = cum[i] / total
        root_blend = 0.42 + 0.58 * lb.smoothstep(0.0, 0.28, t)
        swell = root_blend * (0.94 + 0.16 * math.sin(math.pi * min(1.0, t * 1.25)))
        radii.append(r0 * swell * (1.0 - (1.0 - tip) * t ** 1.65))
    upv = Vector(up) if up is not None else (pts[0] - HC).normalized()
    seed = rng.randint(0, 10000)

    def mask(co, i, nv):
        best, bi = 1e9, 0
        for k in range(m):
            dd = (co - pts[k]).length_squared
            if dd < best:
                best, bi = dd, k
        t = cum[bi] / total
        r = r_lo + (r_hi - r_lo) * lb.smoothstep(grad[0], grad[1], t)
        g = 0.9 if t > 0.25 and hash01(i, seed) < 0.045 * spark else 0.0
        b = crevice * (1.0 - lb.smoothstep(0.0, 0.22, t))
        return (r, g, b)

    v0 = mb.begin()
    lb.sweep(mb, pts, radii, "hair", segs=segs, flat=flat, caps=(True, True), up=upv)
    mb.end(v0, bones, mask=mask, power=power)


def build_hair(mats, col, rig):
    """Voluminous wavy pink-gold princess hair to the hips: sculpted forehead bangs + broad soft waves."""
    mb = lb.MeshBuilder("hair", mats)
    bm = mb.bm
    v0 = mb.begin()
    before = set(bm.faces)
    lb.ellipsoid(mb, tuple(HOOD_C), HOOD_R, "hair", segs=20, rings=12)
    kill = []
    for f in bm.faces:
        if f in before:
            continue
        c = f.calc_center_median()
        if c.y < -RY * 0.24 and c.z < HZ + RZ * 0.62 and abs(c.x) < RX * 0.96:
            kill.append(f)
        elif c.z < HZ - RZ * 0.5 and c.y < RY * 0.3:
            kill.append(f)
    bmesh.ops.delete(bm, geom=kill, context="FACES")
    mb.end(v0, "head", mask=lambda co, i, n: (lb.smoothstep(HZ + 0.1, HZ - 0.14, co.z) * 0.58, 0.0, 0.08))

    front = ["head", "hair_f_1", "hair_f_2"]
    hs = lb.head_surface
    # Layered sculpted forehead bangs anchored cleanly on head_surface (dip onto forehead, clear the eyes).
    bang_specs = [
        # Main viewer-left sweep across forehead from part (+0.045) to left temple (-0.26)
        ([(0.05, HZ + 0.235, 0.018), (-0.055, HZ + 0.145, 0.030), (-0.165, HZ + 0.068, 0.034),
          (-0.235, HZ - 0.01, 0.032), (-0.275, HZ - 0.11, 0.026)], 0.068, 0.0, 0.78),
        # Upper-left layered wave framing the ear
        ([(0.02, HZ + 0.245, 0.024), (-0.115, HZ + 0.175, 0.034), (-0.22, HZ + 0.085, 0.038),
          (-0.285, HZ - 0.05, 0.034)], 0.062, 0.08, 0.88),
        # Signature center S-curl wisp dipping visibly onto the forehead between the eyes!
        ([(0.048, HZ + 0.225, 0.022), (0.024, HZ + 0.14, 0.032), (-0.016, HZ + 0.076, 0.032),
          (-0.055, HZ + 0.032, 0.024)], 0.045, 0.0, 0.62),
        # Small companion center-right curl beside the part
        ([(0.055, HZ + 0.22, 0.022), (0.095, HZ + 0.135, 0.032), (0.085, HZ + 0.058, 0.026)], 0.038, 0.0, 0.62),
        # Main viewer-right sweep from part (+0.05) across right brow to temple (+0.27)
        ([(0.05, HZ + 0.235, 0.018), (0.145, HZ + 0.145, 0.030), (0.215, HZ + 0.055, 0.034),
          (0.265, HZ - 0.08, 0.030)], 0.066, 0.0, 0.80),
        # Upper-right layered wave
        ([(0.07, HZ + 0.245, 0.024), (0.18, HZ + 0.165, 0.034), (0.26, HZ + 0.065, 0.038),
          (0.295, HZ - 0.065, 0.034)], 0.060, 0.08, 0.90),
    ]
    for pts_spec, r0, r_lo, r_hi in bang_specs:
        pts = [hs(P, x, z, out=o) for x, z, o in pts_spec]
        lock(mb, pts, r0, front, n=8, flat=0.38, tip=0.15, grad=(0.25, 0.90), r_lo=r_lo, r_hi=r_hi,
             spark=0.18, crevice=0.42, up=(0.0, -1.0, 0.35), segs=6)

    # Broad, soft billowing wavy princess side hair (tucked neatly at temples, flaring gracefully below cheek level).
    for sign, s in ((1.0, "l"), (-1.0, "r")):
        chain = ["head", "hair_%s_1" % s, "hair_%s_2" % s, "hair_%s_3" % s]

        # 1) Delicate front collarbone lock curling sweetly over the crimson capelet edge (matches art!)
        ctrl = [on_hood(sign * 0.98, HZ + 0.02, 0.005),
                Vector((sign * 0.255, -0.15, HZ - 0.14)),
                Vector((sign * 0.205, -0.195, 0.80)),
                Vector((sign * 0.165, -0.205, 0.69)),
                Vector((sign * 0.215, -0.192, 0.61))]
        lock(mb, ctrl, 0.044, chain, n=9, flat=0.42, wave=0.015 * sign, phase=0.2, freq=1.6,
             wave_dir=(1.0, 0.0, 0.0), curl=0.024, curl_turn=80.0 * sign, curl_axis=(0.0, 1.0, 0.0),
             curl_steps=3, tip=0.14, grad=(0.05, 0.52), r_lo=0.22, r_hi=0.98, up=(0.0, -1.0, 0.0), segs=6)

        # 2) Lush cheek-to-shoulder wave framing the face and flaring softly below cheek level
        ctrl = [on_hood(sign * 1.12, HZ + 0.04, 0.004),
                Vector((sign * 0.315, -0.06, HZ - 0.10)),
                Vector((sign * 0.375, -0.04, 0.80)),
                Vector((sign * 0.34, -0.05, 0.66)),
                Vector((sign * 0.42, -0.04, 0.52))]
        lock(mb, ctrl, 0.108, chain, n=11, flat=0.42, wave=0.032 * sign, phase=0.4, freq=2.0,
             wave_dir=(1.0, 0.0, 0.0), curl=0.036, curl_turn=-85.0 * sign, curl_axis=(0.0, 1.0, 0.0),
             curl_steps=3, tip=0.16, grad=(0.04, 0.48), r_lo=0.22, r_hi=1.0, up=(0.0, -1.0, 0.0), segs=7)

        # 3) Three wide overlapping princess wave ribbons flaring below the ears & cascading behind the arms
        wave_specs = [
            # (az_f, y_base, x_up, x_mid, x_low, z_end, r0, r_lo, grad_hi, phase, turn)
            (1.36, 0.05, 0.335, 0.43, 0.49, 0.54, 0.125, 0.24, 0.52, 0.5, 85.0),
            (1.66, 0.12, 0.355, 0.48, 0.54, 0.43, 0.130, 0.14, 0.64, 1.8, -90.0),
            (1.94, 0.19, 0.340, 0.45, 0.49, 0.36, 0.120, 0.28, 0.48, 3.0, 80.0),
        ]
        for k, (az_f, yb, xu, xm, xl, ze, r0, rlo, ghi, ph, trn) in enumerate(wave_specs):
            root = on_hood(sign * az_f, HZ + 0.05 - 0.025 * k, -0.015)
            ctrl = [root,
                    Vector((sign * xu, yb - 0.04, HZ - 0.12)),
                    Vector((sign * xm, yb - 0.01, 0.80)),
                    Vector((sign * (xm - 0.03), yb + 0.01, (0.80 + ze) * 0.5)),
                    Vector((sign * xl, yb + 0.02, ze))]
            lock(mb, ctrl, r0, chain + (["hair_b_2"] if k == 2 else []), n=11, flat=0.44,
                 wave=0.042 * sign, phase=ph, freq=2.0, wave_dir=(1.0, 0.0, 0.0),
                 curl=0.040, curl_turn=trn * sign, curl_axis=(0.0, 1.0, 0.0), curl_steps=3,
                 tip=0.16, grad=(0.04, ghi), r_lo=rlo, r_hi=1.0, up=(0.0, -1.0, 0.0), segs=7)

    # Wide flowing back mane down to the hips, fanning out softly.
    back = ["head", "hair_b_1", "hair_b_2", "hair_b_3", "hair_b_4"]
    n_back = 5
    for k in range(n_back):
        u = -1.0 + 2.0 * k / (n_back - 1)
        root = on_hood(math.pi + u * 1.02, HZ + 0.09 - 0.03 * abs(u), -0.014)
        spread = u * 0.34
        ctrl = [root, root + Vector((spread * 0.3, 0.07, -0.24)),
                Vector((spread * 0.75 + root.x * 0.3, 0.29, 0.64)), Vector((spread, 0.30, 0.44)),
                Vector((spread * 1.08, 0.27, 0.31 + rng.uniform(-0.025, 0.025)))]
        lock(mb, ctrl, 0.132 - 0.01 * abs(u), back, n=10, flat=0.42, wave=0.04, phase=k * 0.9, freq=2.0,
             curl=0.036, curl_turn=75.0 * (1.0 if u >= 0 else -1.0), curl_axis=(0.0, 1.0, 0.0), curl_steps=3,
             tip=0.18, grad=(0.06, 0.58), r_lo=0.14, up=(0.0, -1.0, 0.0), segs=6)

    # Lush wavy pink-gold hair tail sweeping out to viewer's right (+X, matching solar_po.jpg).
    tail_bones = ["hips", "tail_1", "tail_2", "tail_3"]
    base = Vector((0.05, 0.15, 0.36))
    for k, (dx, dy, r0, ph, rlo) in enumerate((
        (0.00, 0.00, 0.090, 0.0, 0.16),
        (0.03, 0.04, 0.080, 1.1, 0.28),
        (-0.02, -0.03, 0.074, 2.2, 0.35),
    )):
        ctrl = [base + Vector((dx * 0.3, dy * 0.3, 0.0)),
                Vector((0.20 + dx, 0.20 + dy, 0.29)),
                Vector((0.33 + dx, 0.19 + dy, 0.17)),
                Vector((0.38 + dx, 0.14 + dy, 0.09))]
        lock(mb, ctrl, r0, tail_bones, n=9, flat=0.46, wave=0.026, phase=ph, curl=0.042, curl_turn=-125.0,
             curl_axis=(0.0, 1.0, 0.0), curl_steps=3, tip=0.16, grad=(0.04, 0.56), r_lo=rlo,
             up=(0.0, -1.0, 0.2), segs=6)
    return mb.finish(col, rig)


# ---------------------------------------------------------------------------------------------
# 3. Wings
# ---------------------------------------------------------------------------------------------
def plush_feather(mb, root, direction, length, width, side_dir, r_root, r_tip, bones, curl=0.045):
    """Soft rounded feather card: Col.R gold <-> pink along the feather, Col.G star specks."""
    d = direction.normalized()
    sd = side_dir.normalized()
    nrm = d.cross(sd).normalized()
    fr = [0.0, 0.32, 0.66, 0.9, 1.0]
    pts = [root + d * length * f + nrm * curl * math.sin(f * math.pi * 0.9) for f in fr]
    widths = [width * 0.54, width * 1.04, width * 1.06, width * 0.80, width * 0.38]
    spark = [rng.random() < 0.3 for _ in fr]

    def mask(co, i, n):
        row = min(len(fr) - 1, i // 6)
        t = fr[row]
        r = r_root + (r_tip - r_root) * lb.smoothstep(0.08, 0.94, t)
        g = 0.85 if spark[row] and (i % 6) in (1, 4) else 0.0
        return (r, g, 0.16 * (1.0 - t))

    v0 = mb.begin()
    lb.card(mb, pts, widths, "wing", thick=0.011, side=sd, across=3, bend=0.2)
    mb.end(v0, bones, mask=mask, power=3.0)


def build_wings(mats, col, rig):
    """Radiant angel wings arching above the head: lush golden outer fan & coverts, rosy-pink heart."""
    mb = lb.MeshBuilder("wings", mats)
    for sign, s in ((1.0, "l"), (-1.0, "r")):
        arm = catmull([(p[0] * sign, p[1], p[2]) for p in WING], 16)
        bones = ["chest", "wing_%s_1" % s, "wing_%s_2" % s, "wing_%s_3" % s]
        along = (arm[-1] - arm[0]).normalized()

        def at(t):
            return arm[min(len(arm) - 1, int(round(t * (len(arm) - 1))))]

        n_p = 7
        for k in range(n_p):
            f = k / (n_p - 1)
            a = math.radians(42.0 - 94.0 * f)
            d = Vector((math.cos(a) * sign, 0.08 + 0.04 * f, math.sin(a)))
            rr, rt = (0.58 - 0.18 * f, 0.04 + 0.2 * f) if f < 0.48 else (0.42 + 0.2 * f, 0.76 + 0.24 * f)
            plush_feather(mb, at(1.0 - 0.52 * f) + Vector((0.0, 0.02, 0.0)), d, 0.65 - 0.14 * f, 0.225 - 0.015 * f,
                          along, rr, rt, bones, curl=0.045)
        n_s = 5
        for k in range(n_s):
            f = k / (n_s - 1)
            a = math.radians(-58.0 - 30.0 * f)
            d = Vector((math.cos(a) * sign * 0.92, 0.08, math.sin(a)))
            plush_feather(mb, at(0.46 - 0.4 * f) + Vector((0.0, 0.012, 0.0)), d, 0.42 - 0.08 * f, 0.18, along,
                          0.55, 0.96, bones, curl=0.038)
        n_m = 6
        for k in range(n_m):
            f = k / (n_m - 1)
            a = math.radians(24.0 - 92.0 * f)
            d = Vector((math.cos(a) * sign * 0.96, -0.012, math.sin(a)))
            plush_feather(mb, at(0.95 - 0.86 * f) + Vector((0.0, -0.014, 0.01)), d, 0.31 - 0.04 * f, 0.17, along,
                          0.32, 0.88, bones, curl=0.025)
        n_u = 5
        for k in range(n_u):
            f = k / (n_u - 1)
            a = math.radians(28.0 - 82.0 * f)
            d = Vector((math.cos(a) * sign * 0.94, -0.026, math.sin(a)))
            plush_feather(mb, at(0.86 - 0.82 * f) + Vector((0.0, -0.028, 0.018)), d, 0.21 - 0.03 * f, 0.15, along,
                          0.0, 0.26, bones, curl=0.018)
        v0 = mb.begin()
        lb.sweep(mb, arm, [0.036 - 0.018 * i / (len(arm) - 1) for i in range(len(arm))], "wing", segs=6, caps=(True, True))
        mb.end(v0, bones, mask=lambda co, i, n: (0.08, 0.25, 0.0), power=4.0)
    return mb.finish(col, rig)


# ---------------------------------------------------------------------------------------------
# 4. Cape
# ---------------------------------------------------------------------------------------------
def build_cape(mats, col, rig):
    mb = lb.MeshBuilder("cape", mats)
    bm = mb.bm
    mi_out = mb.slot("cape")
    mi_in = mb.slot("cape2")
    nu, nv = 19, 10
    th0, th1 = math.radians(-78.0), math.radians(78.0)
    z_top, z_bot = 0.79, 0.04

    def pos(i, j, off):
        u = i / (nu - 1)
        v = j / (nv - 1)
        # Wide A-flare framing floating legs while staying cleanly behind the open arms & paws.
        wrap = 1.0 + 0.16 * v ** 1.3
        th = (th0 + (th1 - th0) * u) * wrap
        corner_dip = -0.055 * v ** 2.0 * abs(u * 2.0 - 1.0) ** 2.6
        wave_hem = 0.024 * v ** 1.8 * math.cos((u * 2.0 - 1.0) * math.pi * 2.5)
        z = z_top + (z_bot - z_top) * v + corner_dip + wave_hem
        r = 0.155 + 0.49 * v ** 0.88 + 0.036 * math.sin(th * 7.0 + 0.35) * v ** 1.15
        r += 0.025 * (1.0 - v) * math.cos(th) ** 2
        cy = 0.07 + 0.14 * v
        return Vector((math.sin(th) * (r + off), cy + math.cos(th) * (r + off), z))

    outer, inner = [], []
    v0 = mb.begin()
    for j in range(nv):
        outer.append([bm.verts.new(pos(i, j, 0.006)) for i in range(nu)])
        inner.append([bm.verts.new(pos(i, j, -0.006)) for i in range(nu)])
    for j in range(nv - 1):
        for i in range(nu - 1):
            bm.faces.new((outer[j][i], outer[j + 1][i], outer[j + 1][i + 1], outer[j][i + 1])).material_index = mi_out
            bm.faces.new((inner[j][i], inner[j][i + 1], inner[j + 1][i + 1], inner[j + 1][i])).material_index = mi_in
    for j in range(nv - 1):
        for i in (0, nu - 1):
            q = (outer[j][i], inner[j][i], inner[j + 1][i], outer[j + 1][i])
            bm.faces.new(q if i == 0 else tuple(reversed(q))).material_index = mi_out
    for i in range(nu - 1):
        bm.faces.new((outer[-1][i], outer[-1][i + 1], inner[-1][i + 1], inner[-1][i])).material_index = mi_out
        bm.faces.new((outer[0][i], inner[0][i], inner[0][i + 1], outer[0][i + 1])).material_index = mi_out
    cape_bones = ["chest", "cape_l_1", "cape_l_2", "cape_l_3", "cape_c_1", "cape_c_2", "cape_c_3",
                  "cape_r_1", "cape_r_2", "cape_r_3"]

    def cape_mask(co, i, n):
        g = 0.95 if hash01(i, 7) < 0.038 and co.z < 0.66 else 0.0
        return (0.0, g, 0.24 * lb.smoothstep(0.68, 0.78, co.z))

    mb.end(v0, cape_bones, mask=cape_mask, power=3.8)
    # Gold trim along hem & front edges + filigree curls at the lower outer corners.
    v0 = mb.begin()
    hem = [pos(i, nv - 1, 0.0) + Vector((0.0, 0.0, 0.008)) for i in range(nu)]
    lb.sweep(mb, hem, 0.013, "gold", segs=6, flat=0.55, caps=(True, True), up=(0.0, 0.0, 1.0))
    for i in (0, nu - 1):
        edge = [pos(i, j, 0.0) for j in range(1, nv)]
        lb.sweep(mb, edge, 0.01, "gold", segs=6, flat=0.55, caps=(True, True))
        i_in = 2 if i == 0 else nu - 3
        p_tip = pos(i, nv - 1, -0.014) + Vector((0.0, 0.0, 0.035))
        p_up = pos(i, nv - 3, -0.014)
        p_in = pos(i_in, nv - 2, -0.014)
        p_curl = p_tip.lerp(p_in, 0.55) + Vector((0.0, -0.008, 0.045))
        fil = catmull([p_tip, p_up.lerp(p_curl, 0.45), p_curl, p_in], 8)
        lb.sweep(mb, fil, [0.006, 0.008, 0.0085, 0.008, 0.0075, 0.007, 0.006, 0.0045], "gold", segs=5, caps=(True, True))
    mb.end(v0, cape_bones, power=3.8)
    # Shoulder mantle wrapping cleanly into a soft V at the gold STAR clasp (no beaded spheres).
    v0 = mb.begin()
    mu, mv = 19, 4
    m_out, m_in = [], []

    def mpos(i, j, off):
        u = i / (mu - 1)
        v = j / (mv - 1)
        th = math.radians(-170.0 + 340.0 * u)
        rxx = 0.132 + 0.084 * v
        ryy = 0.122 + 0.066 * v
        dip = -0.042 * max(0.0, -math.cos(th))
        z = 0.812 - 0.070 * v + dip * (0.45 + 0.55 * v)
        return Vector((math.sin(th) * (rxx + off), 0.01 + math.cos(th) * (ryy + off), z))

    for j in range(mv):
        m_out.append([bm.verts.new(mpos(i, j, 0.007)) for i in range(mu)])
        m_in.append([bm.verts.new(mpos(i, j, -0.005)) for i in range(mu)])
    for j in range(mv - 1):
        for i in range(mu - 1):
            bm.faces.new((m_out[j][i], m_out[j + 1][i], m_out[j + 1][i + 1], m_out[j][i + 1])).material_index = mi_out
            bm.faces.new((m_in[j][i], m_in[j][i + 1], m_in[j + 1][i + 1], m_in[j + 1][i])).material_index = mi_in
    for i in range(mu - 1):
        bm.faces.new((m_out[-1][i], m_out[-1][i + 1], m_in[-1][i + 1], m_in[-1][i])).material_index = mi_out
        bm.faces.new((m_out[0][i], m_in[0][i], m_in[0][i + 1], m_out[0][i + 1])).material_index = mi_out
    for j in range(mv - 1):
        for i in (0, mu - 1):
            q = (m_out[j][i], m_in[j][i], m_in[j + 1][i], m_out[j + 1][i])
            bm.faces.new(q if i == 0 else tuple(reversed(q))).material_index = mi_out
    lb.sweep(mb, [mpos(i, mv - 1, 0.009) for i in range(mu)], 0.0085, "gold", segs=5, caps=(True, True))
    star_3d(mb, Vector((0.0, -0.180, 0.742)), (0.0, -1.0, 0.16), 0.056, 0.026, 0.018, "gold")
    for sign in (1.0, -1.0):
        lb.ellipsoid(mb, (sign * 0.060, -0.166, 0.768), (0.012, 0.012, 0.012), "gold", segs=6, rings=5)
    mb.end(v0, ["chest", "neck"], power=4.0)
    return mb.finish(col, rig)


# ---------------------------------------------------------------------------------------------
# 5. Heart belly screen (3 concentric rings conformed to torso so belly never pokes through)
# ---------------------------------------------------------------------------------------------
def heart_xy(t, rx, rz):
    s, c = math.sin(t), math.cos(t)
    x = 16.0 * s ** 3
    y = 13.0 * c - 5.0 * math.cos(2.0 * t) - 2.0 * math.cos(3.0 * t) - math.cos(4.0 * t)
    return (x / 16.0 * rx, (y + 2.1) / 14.8 * rz)


def build_heart_screen(mats, col, rig):
    """Heart screen conformed to the torso: pale rim + metallic lip, 3-ring glass (UV 0..1)."""
    rx = P["screen_w"] * 0.54
    rz = P["screen_h"] * 0.52
    zc = P["screen_z"]
    frame = lb.MeshBuilder("screen_frame", mats)
    face = lb.MeshBuilder("screen_face", mats)
    n = 28
    outer, inner, glass = [], [], []
    for k in range(n):
        hx, hy = heart_xy(2.0 * math.pi * k / n, rx, rz)
        outer.append((hx * 1.18, hy * 1.18))
        inner.append((hx * 0.96, hy * 0.96))
        glass.append((hx * 0.99, hy * 0.99))
    bm = frame.bm
    mi_rim = frame.slot("bandage")
    mi_lip = frame.slot("metal")
    mi_dark = frame.slot("dark")
    v0 = frame.begin()
    surf = lb.torso_surface
    o_f = [bm.verts.new(surf(P, x, zc + y, out=0.015)) for x, y in outer]
    m_f = [bm.verts.new(surf(P, (ox + ix) * 0.5, zc + (oy + iy) * 0.5, out=0.022)) for (ox, oy), (ix, iy) in zip(outer, inner)]
    i_f = [bm.verts.new(surf(P, x, zc + y, out=0.012)) for x, y in inner]
    o_b = [bm.verts.new(surf(P, x, zc + y, out=-0.01)) for x, y in outer]
    i_b = [bm.verts.new(surf(P, x, zc + y, out=0.0)) for x, y in inner]
    for k in range(n):
        kn = (k + 1) % n
        bm.faces.new((o_f[k], o_f[kn], m_f[kn], m_f[k])).material_index = mi_rim
        bm.faces.new((m_f[k], m_f[kn], i_f[kn], i_f[k])).material_index = mi_lip
        bm.faces.new((o_b[k], o_b[kn], o_f[kn], o_f[k])).material_index = mi_dark
        bm.faces.new((i_f[k], i_f[kn], i_b[kn], i_b[k])).material_index = mi_dark
    frame.end(v0, ["hips", "spine", "chest"], power=3.0)
    bm2 = face.bm
    mi_s = face.slot("screen")
    v1 = face.begin()
    # 3 concentric conformed rings: prevents the curved plush belly from ever poking through the glass!
    ctr = bm2.verts.new(surf(P, 0.0, zc + 0.008, out=0.009))
    rings = [
        [bm2.verts.new(surf(P, x * f, zc + 0.008 * (1.0 - f) + y * f, out=0.009 - 0.003 * f)) for x, y in glass]
        for f in (1.0 / 3.0, 2.0 / 3.0, 1.0)
    ]
    for k in range(n):
        kn = (k + 1) % n
        bm2.faces.new((ctr, rings[0][k], rings[0][kn])).material_index = mi_s
    for ri in range(len(rings) - 1):
        a, b = rings[ri], rings[ri + 1]
        for k in range(n):
            kn = (k + 1) % n
            bm2.faces.new((a[k], b[k], b[kn], a[kn])).material_index = mi_s
    uv_w, uv_h = rx * 2.15, rz * 2.15
    for f in bm2.faces:
        for loop in f.loops:
            co = loop.vert.co
            loop[face.uv].uv = (0.5 + co.x / uv_w, 0.5 + (co.z - zc) / uv_h)
    face.end(v1, ["hips", "spine", "chest"], power=3.0)
    return frame.finish(col, rig), face.finish(col, rig, facing=(0.0, -1.0, 0.0))


# ---------------------------------------------------------------------------------------------
# 6. Floating crown, custard drops, rune ring (separate bone-attached objects)
# ---------------------------------------------------------------------------------------------
def build_crown(mats, col, rig):
    """Small floating gold coronet: flared 5-peak silhouette with floating pearls & pink crystal gems."""
    mb = lb.MeshBuilder("crown", mats)
    bm = mb.bm
    mi = mb.slot("gold")
    z0 = CROWN + 0.305
    r_bot, r_top, thick = 0.056, 0.076, 0.008
    n_seg, n_peaks = 25, 5
    v0 = mb.begin()
    bo, bi, to, ti = [], [], [], []
    for k in range(n_seg):
        a = -math.pi * 0.5 + 2.0 * math.pi * k / n_seg
        wave = 0.5 + 0.5 * math.cos(n_peaks * (a + math.pi * 0.5))
        h = 0.042 + (0.040 + 0.014 * max(0.0, -math.sin(a)) ** 2) * wave ** 1.7
        ca, sa = math.cos(a), math.sin(a)
        bo.append(bm.verts.new((ca * (r_bot + thick * 0.5), sa * (r_bot + thick * 0.5), z0)))
        bi.append(bm.verts.new((ca * (r_bot - thick * 0.5), sa * (r_bot - thick * 0.5), z0)))
        to.append(bm.verts.new((ca * (r_top + thick * 0.5), sa * (r_top + thick * 0.5), z0 + h)))
        ti.append(bm.verts.new((ca * (r_top - thick * 0.5), sa * (r_top - thick * 0.5), z0 + h)))
    for k in range(n_seg):
        kn = (k + 1) % n_seg
        bm.faces.new((bo[k], bo[kn], to[kn], to[k])).material_index = mi
        bm.faces.new((bi[kn], bi[k], ti[k], ti[kn])).material_index = mi
        bm.faces.new((to[k], to[kn], ti[kn], ti[k])).material_index = mi
        bm.faces.new((bi[k], bi[kn], bo[kn], bo[k])).material_index = mi
    rim = [(math.cos(2.0 * math.pi * k / 20) * (r_bot + 0.003), math.sin(2.0 * math.pi * k / 20) * (r_bot + 0.003), z0 + 0.004)
           for k in range(21)]
    lb.sweep(mb, rim, 0.007, "gold", segs=5, caps=(False, False), up=(0.0, 0.0, 1.0))
    for p in range(n_peaks):
        a = -math.pi * 0.5 + 2.0 * math.pi * p / n_peaks
        h = 0.042 + 0.040 + 0.014 * max(0.0, -math.sin(a)) ** 2 + 0.017
        pr = 0.0105 if p == 0 else 0.0085
        lb.ellipsoid(mb, (math.cos(a) * (r_top + 0.004), math.sin(a) * (r_top + 0.004), z0 + h), (pr, pr, pr * 1.15),
                     "gold", segs=7, rings=5)
    for p in range(3):
        a = -math.pi * 0.5 + (p - 1) * 0.66
        nrm = Vector((math.cos(a), math.sin(a), 0.12)).normalized()
        c = Vector((math.cos(a) * (r_bot + 0.012), math.sin(a) * (r_bot + 0.012), z0 + 0.026))
        gr = 0.013 if p == 1 else 0.010
        lb.disc(mb, c, nrm, gr, gr * 1.25, "crystal", segs=8, depth=0.006)
    mb.end(v0, "head", mask=lambda co, i, n: (0.0, 0.4, 0.0))
    return attach_to_bone(mb.finish(col, rig), rig, "head")


def teardrop(mb, pos, scale, tilt_x, tilt_y):
    """Glossy custard teardrop: round belly tapering into a slightly bent tip."""
    rot = Matrix.Rotation(math.radians(tilt_x), 3, "X") @ Matrix.Rotation(math.radians(tilt_y), 3, "Y")
    p0 = Vector(pos)
    local = [(0.0, 0.0, -0.05), (0.0, 0.0, -0.025), (0.003, 0.0, 0.008), (0.01, 0.0, 0.04), (0.022, 0.0, 0.068)]
    pts = [p0 + rot @ (Vector(lp) * scale) for lp in local]
    radii = [r * scale for r in (0.02, 0.033, 0.026, 0.014, 0.0035)]
    lb.sweep(mb, pts, radii, "crystal", segs=8, flat=0.92, caps=(True, True), up=(0.0, -1.0, 0.0))


def build_drops(mats, col, rig):
    """6 floating pink custard drops + 4 tiny beads framing the silhouette cleanly outside hair/cape."""
    mb = lb.MeshBuilder("drops", mats)
    specs = [
        ((-0.66, -0.05, 0.68), 1.06, 6.0, -18.0),
        ((-0.58, -0.10, 0.48), 0.80, -5.0, -12.0),
        ((-0.44, -0.12, 0.14), 0.92, 8.0, 14.0),
        ((0.68, -0.04, 0.66), 1.02, 5.0, 20.0),
        ((0.63, -0.09, 0.42), 0.92, -6.0, 16.0),
        ((0.48, -0.12, 0.11), 0.90, 10.0, -22.0),
    ]
    beads = [
        ((-0.57, -0.06, 0.75), 0.012),
        ((-0.51, -0.12, 0.21), 0.011),
        ((0.74, -0.06, 0.55), 0.011),
        ((0.55, -0.11, 0.18), 0.012),
    ]
    v0 = mb.begin()
    for p, sc, tx, ty in specs:
        teardrop(mb, p, sc, tx, ty)
    for p, r in beads:
        lb.ellipsoid(mb, p, (r, r, r * 1.1), "crystal", segs=6, rings=5)
    mb.end(v0, "chest", mask=lambda co, i, n: (0.0, 0.45, 0.0))
    return attach_to_bone(mb.finish(col, rig), rig, "chest")


def build_rune_ring(mats, col, rig):
    """Airy glowing double ring around the hips (below paws) with tilted rune glyph cards; Godot spins about Y."""
    mb = lb.MeshBuilder("rune_ring", mats)
    zc, r_in, r_out, n_seg = 0.35, 0.52, 0.60, 36
    v0 = mb.begin()
    for rad, th, dz in ((r_in, 0.0038, -0.008), (r_out, 0.0046, 0.008)):
        ring = [(math.cos(2.0 * math.pi * k / n_seg) * rad, math.sin(2.0 * math.pi * k / n_seg) * rad, zc + dz)
                for k in range(n_seg + 1)]
        lb.sweep(mb, ring, th, "halo", segs=4, caps=(False, False), up=(0.0, 0.0, 1.0))
    r_mid = (r_in + r_out) * 0.5
    n_glyphs = 16
    for k in range(n_glyphs):
        a = 2.0 * math.pi * k / n_glyphs
        rad = Vector((math.cos(a), math.sin(a), 0.0))
        tan = Vector((-math.sin(a), math.cos(a), 0.0))
        up_t = (rad * 0.45 + Vector((0.0, 0.0, 1.0))).normalized()
        c = Vector((math.cos(a) * r_mid, math.sin(a) * r_mid, zc))
        kind = k % 3
        if kind == 0:
            lb.card(mb, [c - tan * 0.028 - rad * 0.015, c + tan * 0.028 + rad * 0.015], 0.008, "halo",
                    thick=0.003, side=up_t, across=2)
        elif kind == 1:
            lb.card(mb, [c - tan * 0.024, c, c + tan * 0.024], [0.004, 0.022, 0.004], "halo",
                    thick=0.003, side=rad, across=2)
        else:
            lb.card(mb, [c - tan * 0.026 + rad * 0.014, c - rad * 0.014, c + tan * 0.026 + rad * 0.014], 0.008,
                    "halo", thick=0.003, side=up_t, across=2)
    mb.end(v0, "root", mask=lambda co, i, n: (0.0, 0.6, 0.0))
    return attach_to_bone(mb.finish(col, rig), rig, "root")


# ---------------------------------------------------------------------------------------------
# 7. Graceful happy floating idle (art: one knee gently tucked, paws open)
# ---------------------------------------------------------------------------------------------
def solar_idle(_p, _default_keys):
    base = lb.merge(
        lb.arm_pose(2, 12, 10, twist=-14, side="l"),
        lb.arm_pose(2, 12, 10, twist=-14, side="r"),
        {
            "thigh_l": (22.0, 6.0, -7.0), "shin_l": (-40.0, 0.0, 4.0), "foot_l": (22.0, 0.0, 0.0),
            "thigh_r": (4.0, -5.0, 5.0), "shin_r": (-12.0, 0.0, -3.0), "foot_r": (14.0, 0.0, 0.0),
            "head": (-2.0, 0.0, 2.5), "root_loc": (0.0, 0.11, 0.0),
        },
    )

    def add(d):
        out = dict(base)
        for k, v in d.items():
            b = base.get(k, (0.0, 0.0, 0.0))
            out[k] = (b[0] + v[0], b[1] + v[1], b[2] + v[2])
        return out

    return [
        (0, add({})),
        (18, add({"chest": (2.5, 0.0, 2.0), "spine": (1.5, 0.0, 1.0), "head": (-3.0, 4.0, -3.5),
                  "ear_l": (0.0, 0.0, 4.0), "ear_r": (0.0, 0.0, -4.0), "arm_l": (3.0, 0.0, 6.0), "arm_r": (3.0, 0.0, -6.0),
                  "thigh_l": (4.0, 0.0, 0.0), "shin_l": (-5.0, 0.0, 0.0), "root_loc": (0.0, 0.018, 0.0)})),
        (36, add({"chest": (-2.0, 0.0, 0.0), "head": (2.0, 0.0, 1.0), "arm_l": (-2.0, 0.0, 2.0), "arm_r": (-2.0, 0.0, -2.0),
                  "root_loc": (0.0, -0.008, 0.0)})),
        (54, add({"chest": (2.5, 0.0, -2.0), "spine": (1.5, 0.0, -1.0), "head": (-3.0, -4.0, 3.5),
                  "ear_l": (0.0, 0.0, -3.0), "ear_r": (0.0, 0.0, 3.0), "arm_l": (3.0, 0.0, 6.0), "arm_r": (3.0, 0.0, -6.0),
                  "thigh_r": (4.0, 0.0, 0.0), "shin_r": (-4.0, 0.0, 0.0), "root_loc": (0.0, 0.018, 0.0)})),
        (72, add({})),
    ]


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    here = os.path.dirname(os.path.abspath(__file__))
    out = argv[0] if argv else os.path.join(here, "..", "..", "..", "assets", "models", "legends", SLUG + ".glb")
    renders = argv[argv.index("--renders") + 1] if "--renders" in argv else None
    col = lb.new_scene()
    rig = lb.build_rig(P, col, extra_bones=custom_bones())
    mats = lb.make_materials(COLORS)
    build_body(mats, col, rig)
    build_hair(mats, col, rig)
    build_wings(mats, col, rig)
    build_cape(mats, col, rig)
    build_crown(mats, col, rig)
    build_drops(mats, col, rig)
    build_rune_ring(mats, col, rig)
    lb.build_face(P, mats, col, rig)
    build_heart_screen(mats, col, rig)
    lb.author_clips(rig, P, overrides={"idle": solar_idle})
    parts = ", ".join("%s %d" % (o.name, sum(len(p.vertices) - 2 for p in o.data.polygons))
                      for o in col.objects if o.type == "MESH")
    print("LEGEND %s tris: %d bones: %d (%s)" % (SLUG, lb.tri_count(col), len(rig.data.bones), parts))
    if renders:
        lb.render_previews("legend_" + SLUG, renders, col, rig, P,
                           art=os.path.join(here, "..", "..", "..", "assets", "art", SLUG + ".jpg"))
    lb.export_glb(os.path.abspath(out), col)
    print("LEGEND exported:", os.path.abspath(out))


main()
