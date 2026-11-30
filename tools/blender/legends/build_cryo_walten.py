"""Крио-Уолтен Аврора (4_7_4) - premium Supreme Legend.

    blender --background --factory-startup --python tools/blender/legends/build_cryo_walten.py -- <out.glb> [--renders <dir>]

Canon: assets/art/cryo_walten.jpg. Tall, noble, serene floating legend built on legend_base:
  - icy white plush fur, cyan arms and legs (Col.R gradient), frost sparkles (Col.G);
  - wide rounded plush fox-tubby ears with icy pale-cyan inner hollows and cheek fluff;
  - very long centre-parted wavy white hair (hair -> hair2 cyan tips), slender chest S-waves,
    voluminous layered outer cascades to the knees, and back mane cleanly clearing the cape;
  - twin heart-curl glowing antenna, floating faceted ice crown ("crown" object on head bone);
  - third-eye crystal jewel on the forehead (aligns with Godot face shader third_eye);
  - bold faceted ice crystal spike clusters on both shoulders (completely unobstructed);
  - aurora feathered wings: lush broad pointed feathers, vibrant lilac core -> glowing cyan tips;
  - royal white cape with pale-blue lining, continuous gold border, gold collar & high stand-up collar;
  - big fluffy wavy tail curling out on the left (viewer's right); serene idle & intro clips.
"""
import math
import os
import random
import shutil
import sys
import tempfile

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
import bmesh  # noqa: E402
import bpy  # noqa: E402
import legend_base as lb  # noqa: E402
from mathutils import Vector  # noqa: E402
from mathutils.bvhtree import BVHTree  # noqa: E402

SLUG = "cryo_walten"
# Preview palette = scripts/legend_look.gd PALETTES["cryo_walten"].
COLORS = {
    "fur": "#ebf5ff", "fur2": "#5ce2ff", "hair": "#dff2ff", "hair2": "#74dfff", "skin": "#ffefe8",
    "pad": "#75dcf5", "eye": "#22dcff", "face": "#ffefe8", "screen": "#9ae8ff", "dark": "#263b5e",
    "gold": "#f2cc59", "accent": "#8cf2ff", "glow": "#78f5ff", "cape": "#eaf4ff", "cape2": "#b4e0f8",
    "wing": "#56e8ff", "wing2": "#c48aff", "membrane": "#8ceeff", "bandage": "#f0f8ff", "metal": "#b8dff5",
    "crystal": "#72efff", "halo": "#7ef6ff",
}
# Taller, noble, plush proportions; small base ear nested inside sculpted rounded plush ears.
P = lb.params(
    stance="float", motion=0.84,
    head_z=1.095, head_r=(0.268, 0.244, 0.254),
    torso_z=0.555, torso_r=(0.202, 0.178, 0.28), belly=0.145,
    hip_z=0.405, leg_x=0.1, leg_r=0.08, foot_r=(0.082, 0.112, 0.062),
    shoulder=(0.168, 0.0, 0.752), elbow=(0.29, -0.012, 0.612), wrist=(0.378, -0.025, 0.482),
    arm_r=0.061, hand_r=0.071,
    ear_base=(0.215, 0.015, 1.185), ear_tip=(0.335, 0.022, 1.30), ear_w=0.044,
    tail=[(0.0, 0.155, 0.375), (0.12, 0.215, 0.32), (0.245, 0.18, 0.215), (0.33, 0.105, 0.095)],
    tail_r=0.036,
    face_rx=0.198, face_rz=0.174, face_dz=-0.026,
    screen_w=0.208, screen_h=0.156, screen_z=0.525,
)
HC = Vector((0.0, 0.0, P["head_z"]))
CROWN_Z = P["head_z"] + P["head_r"][2]
rng = random.Random(474)

# Balanced angelic wing arch (left; mirrored for right) — wingtips reach ~crown height like art.
WING = [(0.065, 0.165, 0.82), (0.265, 0.255, 1.03), (0.495, 0.305, 1.22), (0.72, 0.325, 1.36)]
# Cape sheet geometry shared by the cape and the back mane laid behind it.
CAPE_TH = math.radians(64.0)
CAPE_TOP, CAPE_BOT = 0.815, 0.035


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


def cape_wrap(v):
    """Stays behind the outer hair cascades and flares smoothly into wide royal panels at the hem."""
    return 1.0 + 0.32 * (v ** 1.6)


def cape_point(th, v, off=0.0):
    """Cape surface: th = angle around back (0 = back centre), v = 0 top .. 1 hem."""
    max_th = CAPE_TH * cape_wrap(v)
    u = min(1.0, abs(th) / max(max_th, 1e-4))
    # Smooth curved bell flare; center hem arches gently higher behind ankles while side panels dip gracefully.
    flare = (u ** 1.65) * (v ** 1.25)
    r = 0.17 + 0.43 * (v ** 0.92) + 0.022 * math.sin(th * 8.0 + 0.35) * (v ** 1.1) + 0.055 * flare
    r += 0.022 * (1.0 - v) * (math.cos(th) ** 2)
    cy = 0.085 + 0.125 * v
    hem_arch = 0.055 * (1.0 - u ** 1.8) * (v ** 2.0)
    z = CAPE_TOP + (CAPE_BOT - CAPE_TOP) * v + hem_arch
    return Vector((math.sin(th) * (r + off), cy + math.cos(th) * (r + off), z))


def over_cape(th, z, gap):
    """Point `gap` outside the cape (or the stand-up collar above it) at height z."""
    if z >= CAPE_TOP:
        # Stand-up collar flares to r~0.228 at cy=0.04 -> clear it generously!
        r = 0.265 + gap
        return Vector((math.sin(th) * r, 0.045 + math.cos(th) * r, z))
    v = (CAPE_TOP - z) / (CAPE_TOP - CAPE_BOT)
    p = cape_point(th, v, gap)
    p.z = z
    return p


# ---------------------------------------------------------------------------------------------
# Rig: tailored chains (hair cascades, wings, flared cape, heart antenna)
# ---------------------------------------------------------------------------------------------
def chain(extra, base, pts, parent):
    for k in range(len(pts) - 1):
        extra["%s_%d" % (base, k + 1)] = (tuple(pts[k]), tuple(pts[k + 1]), parent if k == 0 else "%s_%d" % (base, k), True)


def extra_chains():
    extra = {}
    hz = P["head_z"]
    extra["ant_1"] = ((0.0, 0.0, CROWN_Z - 0.015), (0.0, 0.0, CROWN_Z + 0.13), "head", True)
    extra["ant_2"] = ((0.0, 0.0, CROWN_Z + 0.13), (0.0, 0.0, CROWN_Z + 0.275), "ant_1", True)
    for side, f in (("l", lambda p: p), ("r", mirror)):
        chain(extra, "wing_" + side, [f(p) for p in WING], "chest")
        # Front chest waves (hugging inner side of the shoulder crystals).
        chain(extra, "hair_" + side, [f(p) for p in [(0.19, -0.15, hz + 0.0), (0.20, -0.20, 0.90),
                                                      (0.18, -0.20, 0.74), (0.19, -0.19, 0.60)]], "head")
        # Outer voluminous cascades behind the crystals & arms, down to the knees.
        chain(extra, "hair_o" + side, [f(p) for p in [(0.26, 0.05, hz - 0.02), (0.41, 0.07, 0.82),
                                                       (0.49, 0.08, 0.56), (0.47, 0.05, 0.30)]], "head")
        chain(extra, "cape_" + side, [f(p) for p in [(0.14, 0.15, 0.81), (0.28, 0.24, 0.55),
                                                      (0.44, 0.26, 0.29), (0.58, 0.25, 0.04)]], "chest")
    chain(extra, "cape_c", [(0.0, 0.22, 0.81), (0.0, 0.39, 0.55), (0.0, 0.54, 0.29), (0.0, 0.67, 0.06)], "chest")
    back = [(0.0, 0.22, hz + 0.08), tuple(over_cape(0.0, hz - 0.17, 0.065)), tuple(over_cape(0.0, 0.76, 0.075)),
            tuple(over_cape(0.0, 0.60, 0.075)), tuple(over_cape(0.0, 0.44, 0.075))]
    chain(extra, "hair_b", back, "head")
    return extra


# ---------------------------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------------------------
def tip_mask(n_rings, segs, start=0.22, strength=1.0, sparkle=0.0):
    """Col.R ombre ring by ring (root -> tip), optional frost sparkles in Col.G."""
    def fn(co, i, n):
        ring = min(n_rings - 1, i // max(1, segs))
        t = ring / max(1, n_rings - 1)
        g = 0.7 if sparkle > 0.0 and (i * 2654435761) % 101 < int(sparkle * 101) else 0.0
        return (lb.smoothstep(start, 1.0, t) * strength, g, 0.0)
    return fn


def lock(mb, ctrl, r0, bones, n=10, wave=0.0, phase=0.0, freq=2.2, curl=0.0, curl_deg=115.0, curl_out=None,
         flat=0.42, segs=7, power=4.0, start=0.22, strength=1.0, slot="hair", sparkle=0.025, tip=0.005, up=None):
    """Sculpted wavy ribbon lock along a Catmull-Rom curve with a smooth, tapered C-curl tip."""
    pts = catmull(ctrl, n)
    if wave:
        axis = (pts[-1] - pts[0]).normalized()
        side = axis.cross(Vector((0.0, 1.0, 0.0)))
        if side.length < 0.1:
            side = Vector((1.0, 0.0, 0.0))
        side.normalize()
        for i in range(1, n):
            t = i / (n - 1)
            pts[i] = pts[i] + side * (wave * math.sin(phase + t * math.pi * freq) * (t ** 0.75))
    if curl:
        last = pts[-1]
        tan = (pts[-1] - pts[-2]).normalized()
        out = Vector(curl_out) if curl_out is not None else Vector((last.x, last.y * 0.25, 0.0))
        out = (out - tan * out.dot(tan)).normalized()
        centre = last + out * curl
        steps = 5
        arc = []
        for k in range(1, steps + 1):
            a = math.radians(curl_deg * k / steps)
            rr = curl * (1.0 - 0.04 * k)
            arc.append(centre + (-out * math.cos(a) + tan * math.sin(a)) * rr)
        # Smooth the join between the last wave point and the curl arc so there is never a sharp kink.
        pts = pts[:-1] + catmull([pts[-2], last] + arc, steps + 2)[1:]
    m = len(pts)
    radii = []
    for i in range(m):
        t = i / (m - 1)
        grow = 0.72 + 0.28 * min(1.0, t * 4.5)
        taper = 1.0 - (t ** (1.9 if curl else 1.65))
        radii.append(max(tip, r0 * grow * taper))
    if up is None:
        up = (pts[0] - HC)
        up = up.normalized() if up.length > 1e-4 else Vector((0.0, -1.0, 0.0))
    v0 = mb.begin()
    lb.sweep(mb, pts, radii, slot, segs=segs, flat=flat, caps=(True, True), up=up)
    mb.end(v0, bones, mask=tip_mask(m, segs, start=start, strength=strength, sparkle=sparkle), power=power)


def crystal_prism(mb, base, direction, length, r_base, slot="crystal", sides=6, tip_frac=0.68, taper=0.72, twist=0.0):
    """Crisp faceted ice prism with a sharp pyramidal tip."""
    bm = mb.bm
    mi = mb.slot(slot)
    b = Vector(base)
    d = Vector(direction).normalized()
    ref = Vector((0.0, -1.0, 0.0)) if abs(d.y) < 0.9 else Vector((1.0, 0.0, 0.0))
    u = d.cross(ref).normalized()
    v = d.cross(u).normalized()

    def ring(t, r):
        c = b + d * (length * t)
        return [bm.verts.new(c + (u * math.cos(2.0 * math.pi * s / sides + twist) + v * math.sin(2.0 * math.pi * s / sides + twist)) * r)
                for s in range(sides)]

    r0 = ring(0.0, r_base * 0.84)
    r1 = ring(0.18, r_base)
    r2 = ring(tip_frac, r_base * taper)
    apex = bm.verts.new(b + d * length)
    bm.faces.new(list(reversed(r0))).material_index = mi
    for ra, rb in ((r0, r1), (r1, r2)):
        for s in range(sides):
            sn = (s + 1) % sides
            bm.faces.new((ra[s], ra[sn], rb[sn], rb[s])).material_index = mi
    for s in range(sides):
        bm.faces.new((r2[s], r2[(s + 1) % sides], apex)).material_index = mi


def crystal_mask(base, direction, length):
    """Col.G (glow/sparkle) grows towards the crystal apex."""
    b = Vector(base)
    d = Vector(direction).normalized()

    def fn(co, i, n):
        t = max(0.0, min(1.0, (co - b).dot(d) / max(length, 1e-4)))
        return (lb.smoothstep(0.25, 1.0, t) * 0.8, 0.25 + 0.58 * lb.smoothstep(0.45, 1.0, t), 0.0)
    return fn


def bone_attach(obj, rig, bone):
    """Separate object animated as a node by Godot: no skinning, parented to a bone."""
    obj.modifiers.clear()
    for g in list(obj.vertex_groups):
        obj.vertex_groups.remove(g)
    mw = obj.matrix_world.copy()
    obj.parent = rig
    obj.parent_type = "BONE"
    obj.parent_bone = bone
    bpy.context.view_layer.update()
    obj.matrix_world = mw
    return obj


def sculpted_ear(mb, base, tip, sign, bones):
    """Wide, soft rounded plush fox-tubby ear with visible icy pale-cyan inner ear and cheek fluff."""
    axis = (tip - base)
    length = axis.length
    d = axis.normalized()
    front = Vector((0.0, -1.0, 0.0))
    width_dir = front.cross(d).normalized()
    front_n = d.cross(width_dir).normalized()
    if front_n.y > 0.0:
        front_n = -front_n
        width_dir = -width_dir
    center = base.lerp(tip, 0.50)

    def make_leaf(radii, offset, segs, rings, cup=0.014):
        bm = mb.bm
        mi = mb.slot("fur")
        rx, ry, rz = radii
        c = center + offset
        rows = []

        def pt(ux, uy, uz):
            full = 0.88 + 0.24 * math.sin((uz * 0.5 + 0.5) * math.pi * 0.88)
            tip_round = 1.0 - 0.20 * max(0.0, uz) ** 2.4
            w = ux * rx * full * tip_round
            th = uy * ry * (1.0 - 0.14 * max(0.0, uz))
            cup_off = cup * (1.0 - ux * ux) * max(0.0, 1.0 - abs(uz) * 0.7)
            return c + width_dir * w + front_n * (th + cup_off) + d * (uz * rz)

        top = bm.verts.new(pt(0.0, 0.0, 1.0))
        for r in range(1, rings):
            phi = math.pi * r / rings
            uz = math.cos(phi)
            rr = math.sin(phi)
            row = []
            for s in range(segs):
                a = 2.0 * math.pi * s / segs
                row.append(bm.verts.new(pt(math.cos(a) * rr, math.sin(a) * rr, uz)))
            rows.append(row)
        bot = bm.verts.new(pt(0.0, 0.0, -1.0))
        for s in range(segs):
            sn = (s + 1) % segs
            bm.faces.new((top, rows[0][sn], rows[0][s])).material_index = mi
            bm.faces.new((bot, rows[-1][s], rows[-1][sn])).material_index = mi
        for r in range(len(rows) - 1):
            ra, rb = rows[r], rows[r + 1]
            for s in range(segs):
                sn = (s + 1) % segs
                bm.faces.new((ra[s], ra[sn], rb[sn], rb[s])).material_index = mi

    # Outer white plush ear leaf enclosing the smaller base ear cleanly.
    v0 = mb.begin()
    make_leaf((0.095, 0.036, length * 0.62), Vector((0.0, 0.0, 0.0)), segs=12, rings=8, cup=0.010)
    mb.end(v0, bones, mask=lambda co, i, n: (0.0, 0.45 if (i * 2654435761) % 79 < 2 else 0.0, 0.0), power=4.0)

    # Distinct icy pale-cyan inner ear bowl (clearly readable from front like canon art).
    v0 = mb.begin()
    make_leaf((0.060, 0.018, length * 0.46), front_n * 0.031 + d * 0.010, segs=10, rings=6, cup=0.004)
    mb.end(v0, bones, mask=lambda co, i, n: (0.64, 0.10, 0.0), power=4.0)

    # Fluffy white lower-edge ear tuft (matching the fuzzy notches on the ears in the art).
    tuft0 = base + front_n * 0.038 - width_dir * (0.038 * sign) + d * 0.018
    tuft1 = tuft0 + d * 0.052 + width_dir * (0.024 * sign)
    tuft2 = tuft1 + d * 0.040 + width_dir * (0.014 * sign)
    v0 = mb.begin()
    lb.sweep(mb, [tuft0, tuft1, tuft2], [0.029, 0.023, 0.006], "fur", segs=6, flat=0.55, caps=(True, True))
    mb.end(v0, bones, power=4.0)


# ---------------------------------------------------------------------------------------------
# Body: base plush body with cyan limbs, rounded ears, heart-curl antenna, fluffy tail
# ---------------------------------------------------------------------------------------------
def build_body(mats, col, rig):
    mb = lb.MeshBuilder("body", mats)
    tz, (trx, try_, trz) = P["torso_z"], P["torso_r"]

    def fur_mask(co, i, n):
        if co.z > 0.8:
            r = 0.0
        else:
            uz = (co.z - tz) / trz
            widen = 1.0 + P["belly"] * max(0.0, -uz)
            e = (co.x / (trx * widen)) ** 2 + (co.y / (try_ * widen)) ** 2 + uz * uz
            limb = lb.smoothstep(1.0, 1.45, e) * (0.72 + 0.28 * lb.smoothstep(0.68, 0.50, co.z))
            r = max(limb, lb.smoothstep(0.36, 0.18, co.z))
        h = (i * 2654435761) % 89
        g = (0.85 if r > 0.4 else 0.55) if h < 3 else 0.0
        return (r, g, 0.0)

    lb.build_base_body(mb, P, fur_mask=fur_mask)

    # Sculpted wide rounded plush fox-tubby ears (white rim, icy-cyan inner bowl, fluffy base tuft).
    for sign, s in ((1.0, "l"), (-1.0, "r")):
        eb = Vector((P["ear_base"][0] * sign, P["ear_base"][1], P["ear_base"][2]))
        et = Vector((0.390 * sign, 0.022, 1.355))
        sculpted_ear(mb, eb, et, sign, ["head", "ear_" + s])

    # Twin heart-curl glowing antenna rising from the crown and spiraling inward into a heart.
    heart_l = [(0.052, -0.005, CROWN_Z - 0.015), (0.12, -0.005, CROWN_Z + 0.048), (0.18, -0.005, CROWN_Z + 0.132),
               (0.182, -0.005, CROWN_Z + 0.226), (0.11, -0.005, CROWN_Z + 0.274), (0.034, -0.005, CROWN_Z + 0.236),
               (0.020, -0.005, CROWN_Z + 0.172), (0.060, -0.005, CROWN_Z + 0.148), (0.094, -0.005, CROWN_Z + 0.180),
               (0.072, -0.005, CROWN_Z + 0.204)]
    for sign in (1.0, -1.0):
        pts = catmull([(p[0] * sign, p[1], p[2]) for p in heart_l], 18)
        radii = [0.026 - 0.010 * (i / 17.0) ** 1.15 for i in range(18)]

        def ant_mask(co, i, n):
            t = min(17, i // 8) / 17.0
            return (0.18 + 0.45 * lb.smoothstep(0.25, 0.95, t), 0.35 + 0.35 * t, 0.0)

        v0 = mb.begin()
        lb.sweep(mb, pts, radii, "crystal", segs=8, flat=0.92, caps=(True, True), up=(0.0, -1.0, 0.0))
        mb.end(v0, ["head", "ant_1", "ant_2"], mask=ant_mask, power=4.0)

    # Big fluffy wavy tail curling out to the left (+X = viewer's right), cleanly in front of cape.
    t_pts = [Vector(p) for p in P["tail"]]
    tail_bones = ["hips", "tail_1", "tail_2", "tail_3"]
    specs = [
        (Vector((0.00, 0.02, 0.04)), Vector((0.03, -0.03, 0.01)), 0.082, 0.036, 0.2),
        (Vector((0.04, -0.01, -0.01)), Vector((0.08, -0.05, -0.02)), 0.074, 0.044, 1.4),
        (Vector((-0.03, 0.04, 0.03)), Vector((0.00, 0.01, 0.04)), 0.066, 0.032, 2.5),
        (Vector((0.06, -0.02, 0.02)), Vector((0.10, -0.05, 0.04)), 0.060, 0.042, 0.9),
        (Vector((-0.01, -0.01, -0.03)), Vector((0.02, -0.05, -0.04)), 0.058, 0.034, 3.6),
    ]
    for off_m, off_t, r0, wv, ph in specs:
        ctrl = [t_pts[0] + off_m * 0.2, t_pts[1] + off_m * 0.75, t_pts[2] + off_m + off_t * 0.3, t_pts[3] + off_t]
        lock(mb, ctrl, r0, tail_bones, n=9, wave=wv, phase=ph, freq=2.0, curl=0.046, curl_deg=115.0,
             curl_out=(1.0, -0.2, 0.18), flat=0.58, segs=7, power=3.8, start=0.22, slot="fur", sparkle=0.03)
    return mb.finish(col, rig)


# ---------------------------------------------------------------------------------------------
# Hair: centre-parted flowing white -> cyan waves, big volume, unobstructed shoulder crystals
# ---------------------------------------------------------------------------------------------
def build_hair(mats, col, rig):
    mb = lb.MeshBuilder("hair", mats)
    hz, (rx, ry, rz) = P["head_z"], P["head_r"]
    bm = mb.bm

    # Smooth rounded scalp hood shell with curved face window (no straight cut seam, eyes & third eye open).
    v0 = mb.begin()
    before = set(bm.faces)
    lb.ellipsoid(mb, (0.0, 0.020, hz + 0.026), (rx * 1.13, ry * 1.12, rz * 1.12), "hair", segs=24, rings=14)
    kill = []
    for f in bm.faces:
        if f in before:
            continue
        c = f.calc_center_median()
        brow_z = hz + rz * (0.74 - 0.14 * min(1.0, (c.x / rx) ** 2))
        if c.y < -ry * 0.24 and c.z < brow_z and abs(c.x) < rx * 0.92:
            kill.append(f)
        elif c.z < hz - rz * 0.45 and c.y < ry * 0.38:
            kill.append(f)
    bmesh.ops.delete(bm, geom=kill, context="FACES")
    mb.end(v0, "head")

    for sign, s in ((1.0, "l"), (-1.0, "r")):
        front = ["head", "hair_f_1", "hair_%s_1" % s]
        side = ["head", "hair_%s_1" % s, "hair_%s_2" % s, "hair_%s_3" % s]
        outer = ["head", "hair_o%s_1" % s, "hair_o%s_2" % s, "hair_o%s_3" % s]

        # 1. Centre-parted curtain bangs arching gracefully around the third eye down to the cheekbones.
        lock(mb, [(sign * 0.018, -ry * 0.78, hz + rz * 0.99),
                  (sign * 0.112, -ry * 1.03, hz + rz * 0.76),
                  (sign * 0.194, -ry * 0.98, hz + rz * 0.32),
                  (sign * 0.218, -ry * 0.84, hz - 0.05),
                  (sign * 0.190, -ry * 0.80, hz - 0.13)],
             0.055, front, n=9, flat=0.35, segs=7, start=0.40, curl=0.024, curl_deg=100.0,
             curl_out=(-sign, -0.2, 0.0))

        # 2. Inner graceful S-wave chest lock (hugs in front of collar/chest, INBOARD of shoulder crystals!).
        lock(mb, [(sign * 0.068, -ry * 0.72, hz + rz * 0.99),
                  (sign * 0.175, -ry * 0.92, hz + rz * 0.68),
                  (sign * 0.218, -ry * 0.82, hz + rz * 0.14),
                  (sign * 0.178, -0.218, 0.93),
                  (sign * 0.214, -0.218, 0.79),
                  (sign * 0.160, -0.205, 0.66)],
             0.055, side, n=11, flat=0.38, segs=7, start=0.25, curl=0.034, curl_deg=105.0,
             curl_out=(sign, -0.25, 0.0), up=(0.0, -1.0, 0.0))

        # 3. Secondary slender cheek-to-chest wave tucked neatly beside the inner lock (clears gold collar!).
        lock(mb, [(sign * 0.148, -ry * 0.62, hz + rz * 0.80),
                  (sign * 0.228, -ry * 0.68, hz + rz * 0.22),
                  (sign * 0.220, -0.192, 0.92),
                  (sign * 0.184, -0.198, 0.76),
                  (sign * 0.214, -0.188, 0.61)],
             0.047, side, n=10, flat=0.38, segs=7, start=0.25, curl=0.030, curl_deg=105.0,
             curl_out=(-sign, -0.2, 0.0), up=(0.0, -1.0, 0.0))

        # 4. Big voluminous wavy outer cascades billowing BEHIND the shoulder crystals & arms down to the knees.
        #    Positioned cleanly in front of the cape sheet (y <= 0.10 vs cape front edge y >= 0.19).
        outer_specs = [
            # (root_ang_deg, z_off, mid_x, bot_x, bot_z, y_base, r0, curl_dir, curl_r, n_pts)
            (86.0, 0.02, 0.46, 0.50, 0.30, 0.048, 0.092, 1.0, 0.048, 14),
            (102.0, -0.01, 0.52, 0.46, 0.27, 0.068, 0.088, -1.0, 0.046, 14),
            (118.0, -0.03, 0.48, 0.52, 0.36, 0.082, 0.084, 1.0, 0.044, 12),
            (132.0, -0.05, 0.43, 0.45, 0.45, 0.090, 0.080, -1.0, 0.042, 12),
        ]
        for k, (ang_d, z_off, mid_x, bot_x, bot_z, yb, r0, cdir, cr, n_pts) in enumerate(outer_specs):
            ang = math.radians(ang_d)
            root = Vector((sign * math.sin(ang) * rx * 0.96, -math.cos(ang) * ry * 0.96, hz + 0.05 + z_off))
            w1 = 0.044 * (1.0 if k % 2 == 0 else -1.0)
            ctrl = [
                root,
                Vector((sign * (0.32 + 0.02 * k), yb + 0.005, hz - 0.14)),
                Vector((sign * (mid_x + w1), yb + 0.008, 0.80 - 0.02 * k)),
                Vector((sign * (mid_x - w1 * 0.80), yb + 0.004, 0.58 - 0.02 * k)),
                Vector((sign * (bot_x + w1 * 0.60), yb - 0.015, (0.58 + bot_z) * 0.5)),
                Vector((sign * bot_x, yb - 0.030, bot_z)),
            ]
            lock(mb, ctrl, r0, outer + ["hair_b_2"], n=n_pts, flat=0.44, segs=7, wave=0.024,
                 phase=k * 1.55 + 0.6, freq=2.4, curl=cr, curl_deg=100.0,
                 curl_out=(sign * cdir, -0.1, 0.0), start=0.20, sparkle=0.03, up=(0.0, -1.0, 0.0))

    # 5. Back mane laid cleanly OVER the high collar and cape back (generous clearance -> zero overlap!).
    back = ["head", "hair_b_1", "hair_b_2", "hair_b_3", "hair_b_4"]
    n_back = 6
    for k in range(n_back):
        u = -1.0 + 2.0 * k / (n_back - 1)
        th = u * 0.85
        root = Vector((math.sin(th) * rx * 0.96, math.cos(th) * ry * 0.96, hz + 0.08 + 0.04 * math.cos(u * 1.4)))
        end_z = 0.40 + 0.06 * abs(u) + rng.uniform(-0.02, 0.02)
        ctrl = [root, over_cape(th * 1.04, hz - 0.16, 0.065), over_cape(th * 1.08, 0.76, 0.085),
                over_cape(th * 1.12, 0.60, 0.085), over_cape(th * 1.16, end_z, 0.085)]
        lock(mb, ctrl, 0.105 - abs(u) * 0.012, back, n=10, flat=0.42, wave=0.045, phase=k * 0.85, freq=2.4,
             start=0.22, sparkle=0.03, segs=6)
    return mb.finish(col, rig)


# ---------------------------------------------------------------------------------------------
# Aurora feathered wings (broad crystal plumes at EVERY angle — per-feather perpendicular width!)
# ---------------------------------------------------------------------------------------------
def feather(mb, root, direction, length, width, wing_nrm, bones, lilac=0.95, curl=0.04):
    """Broad pointed crystal-plume feather: vibrant lilac aurora core fading to glowing cyan tips."""
    d = direction.normalized()
    # Perpendicular width axis in the wing plane so even steeply upswept wingtips keep full width!
    sd = d.cross(wing_nrm)
    if sd.length < 1e-4:
        sd = Vector((0.0, 0.0, 1.0))
    sd.normalize()
    nrm = d.cross(sd).normalized()
    fr = [0.0, 0.25, 0.55, 0.80, 1.0]
    pts = [root + d * length * f + nrm * curl * math.sin(f * math.pi * 0.9) for f in fr]
    widths = [width * 0.48, width * 0.98, width * 1.02, width * 0.64, width * 0.05]
    spark = [rng.random() < 0.35 for _ in fr]

    def mask(co, i, n):
        row = min(len(fr) - 1, i // 6)
        t = fr[row]
        r = lilac * (1.0 - lb.smoothstep(0.46, 0.92, t))
        if i % 3 != 1:
            r *= 0.72
        g = 0.85 if spark[row] and i % 3 == 1 else 0.48 * lb.smoothstep(0.68, 1.0, t)
        return (r, g, 0.0)

    v0 = mb.begin()
    lb.card(mb, pts, widths, "wing", thick=0.009, side=sd, across=3, bend=0.20)
    mb.end(v0, bones, mask=mask, power=3.0)


def build_wings(mats, col, rig):
    mb = lb.MeshBuilder("wings", mats)
    for sign, s in ((1.0, "l"), (-1.0, "r")):
        arm = catmull([(p[0] * sign, p[1], p[2]) for p in WING], 15)
        bones = ["chest", "wing_%s_1" % s, "wing_%s_2" % s, "wing_%s_3" % s]
        # Slightly forward-cupped wing plane normal (per side) so feathers fan out majestically!
        wing_nrm = Vector((0.18 * sign, -1.0, 0.05)).normalized()

        def at(t):
            return arm[min(len(arm) - 1, int(round(t * (len(arm) - 1))))]

        # 9 lush broad angelic primaries — crisp fanned crystal wingtips reaching ~crown height.
        n_p = 9
        for k in range(n_p):
            f = k / (n_p - 1)
            a = math.radians(48.0 - 82.0 * f)
            d = Vector((math.cos(a) * sign, 0.08 + 0.04 * f, math.sin(a)))
            feather(mb, at(1.0 - 0.50 * f) + Vector((0.0, 0.02, 0.0)), d,
                    0.57 - 0.15 * f + (0.045 if k == 0 else 0.0),
                    0.146 - 0.012 * f, wing_nrm, bones, lilac=0.86 + 0.14 * f)

        # 7 lower aurora secondaries fanning gracefully behind the hair.
        n_s = 7
        for k in range(n_s):
            f = k / (n_s - 1)
            a = math.radians(-42.0 - 44.0 * f)
            d = Vector((math.cos(a) * sign * 0.92, 0.09, math.sin(a)))
            feather(mb, at(0.50 - 0.44 * f) + Vector((0.0, 0.01, 0.0)), d,
                    0.41 - 0.11 * f, 0.140, wing_nrm, bones, lilac=0.98, curl=0.032)

        # 2 layered covert rows along the wing arch (deep lilac aurora core -> glowing cyan tips).
        for row, n_c in ((0, 7), (1, 5)):
            for k in range(n_c):
                f = k / (n_c - 1)
                a = math.radians(26.0 - 94.0 * f - row * 8.0)
                d = Vector((math.cos(a) * sign * 0.96, -0.02, math.sin(a)))
                feather(mb, at(0.95 - 0.85 * f) + Vector((0.0, -0.014 - 0.012 * row, 0.01)), d,
                        0.24 - 0.07 * row, 0.125, wing_nrm, bones, lilac=0.92 - 0.34 * row, curl=0.02)

        v0 = mb.begin()
        lb.sweep(mb, arm, [0.028 - 0.015 * i / (len(arm) - 1) for i in range(len(arm))], "wing", segs=7, caps=(True, True))
        mb.end(v0, bones, power=4.0)
    return mb.finish(col, rig)


# ---------------------------------------------------------------------------------------------
# Cape: white, pale-blue lining, wide flared hem, continuous gold border, high stand-up collar
# ---------------------------------------------------------------------------------------------
def build_cape(mats, col, rig):
    mb = lb.MeshBuilder("cape", mats)
    bm = mb.bm
    mi_out = mb.slot("cape")
    mi_in = mb.slot("cape2")
    nu, nv = 21, 11

    def pos(i, j, off):
        v = j / (nv - 1)
        th = (-CAPE_TH + 2.0 * CAPE_TH * i / (nu - 1)) * cape_wrap(v)
        return cape_point(th, v, off)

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
    cape_bones = ["chest", "cape_l_1", "cape_l_2", "cape_l_3", "cape_c_1", "cape_c_2", "cape_c_3", "cape_r_1", "cape_r_2", "cape_r_3"]
    mb.end(v0, cape_bones, power=4.0)

    # One seamless continuous gold border: right front edge -> bottom hem -> left front edge!
    v0 = mb.begin()
    border = (
        [pos(0, j, 0.0) for j in range(1, nv - 1)]
        + [pos(i, nv - 1, 0.0) + Vector((0.0, 0.0, 0.008)) for i in range(nu)]
        + [pos(nu - 1, j, 0.0) for j in range(nv - 2, 0, -1)]
    )
    lb.sweep(mb, border, 0.017, "gold", segs=6, flat=0.65, caps=(True, True))
    mb.end(v0, cape_bones, power=4.0)

    # High stand-up royal collar behind the neck (white outside, pale-blue inside, gold top rim).
    v0 = mb.begin()
    n_c = 15
    c_bot, c_top, ci_bot, ci_top = [], [], [], []
    for i in range(n_c):
        th = math.radians(-86.0 + 172.0 * i / (n_c - 1))
        flare = 0.036 + 0.026 * (math.cos(th) ** 2)
        h = 0.084 + 0.056 * (math.cos(th) ** 2)
        nrm = Vector((math.sin(th), math.cos(th), 0.0))
        pb = Vector((math.sin(th) * 0.146, 0.040 + math.cos(th) * 0.146, 0.805))
        pt = Vector((math.sin(th) * (0.146 + flare), 0.040 + math.cos(th) * (0.146 + flare), 0.805 + h))
        c_bot.append(bm.verts.new(pb + nrm * 0.006))
        c_top.append(bm.verts.new(pt + nrm * 0.006))
        ci_bot.append(bm.verts.new(pb - nrm * 0.006))
        ci_top.append(bm.verts.new(pt - nrm * 0.006))
    for i in range(n_c - 1):
        bm.faces.new((c_bot[i], c_bot[i + 1], c_top[i + 1], c_top[i])).material_index = mi_out
        bm.faces.new((ci_bot[i], ci_top[i], ci_top[i + 1], ci_bot[i + 1])).material_index = mi_in
        bm.faces.new((c_top[i], c_top[i + 1], ci_top[i + 1], ci_top[i])).material_index = mi_out
        bm.faces.new((c_bot[i], ci_bot[i], ci_bot[i + 1], c_bot[i + 1])).material_index = mi_out
    bm.faces.new((c_bot[0], c_top[0], ci_top[0], ci_bot[0])).material_index = mi_out
    bm.faces.new((c_bot[-1], ci_bot[-1], ci_top[-1], c_top[-1])).material_index = mi_out
    lb.sweep(mb, [v.co.copy() + Vector((0.0, 0.0, 0.004)) for v in c_top], 0.0095, "gold", segs=6, caps=(True, True))

    # Sculpted white plush turtleneck + curved gold collar ring right under the chin (as in art).
    ring = []
    for i in range(17):
        a = 2.0 * math.pi * i / 16
        ring.append(Vector((math.sin(a) * 0.142, -math.cos(a) * 0.136, 0.802 - 0.028 * max(0.0, math.cos(a)))))
    lb.sweep(mb, ring, 0.017, "gold", segs=7, flat=0.58, caps=(False, False), up=(0.0, 0.0, 1.0))
    neck = []
    for i in range(15):
        a = 2.0 * math.pi * i / 14
        neck.append(Vector((math.sin(a) * 0.114, -math.cos(a) * 0.110, 0.835)))
    lb.sweep(mb, neck, 0.028, "cape", segs=7, flat=0.82, caps=(False, False), up=(0.0, 0.0, 1.0))

    # White shoulder mantle epaulettes with bold gold trim right under the shoulder ice crystals.
    for sign in (1.0, -1.0):
        mantle = [Vector((sign * 0.115, -0.105, 0.805)), Vector((sign * 0.185, -0.070, 0.792)),
                  Vector((sign * 0.258, -0.025, 0.760)), Vector((sign * 0.285, 0.045, 0.735))]
        lb.card(mb, mantle, [0.055, 0.072, 0.068, 0.052], "cape", thick=0.011, side=(0.0, 0.0, 1.0), across=3, bend=-0.12)
        lb.sweep(mb, [p + Vector((0.0, -0.016, -0.022)) for p in mantle], 0.014, "gold", segs=6, flat=0.60,
                 caps=(True, True), up=(0.0, 0.0, 1.0))
    mb.end(v0, ["chest", "neck"], power=4.0)
    return mb.finish(col, rig)


# ---------------------------------------------------------------------------------------------
# Shoulder crystal clusters (prominent, unobstructed), third-eye jewel, floating ice crown
# ---------------------------------------------------------------------------------------------
def build_crystals(mats, col, rig):
    mb = lb.MeshBuilder("crystals", mats)
    cluster = [
        # (base_l, direction_l, length, base_radius, sides) — bold sparkling ice spikes on shoulders!
        ((0.236, -0.020, 0.785), (0.50, -0.08, 0.86), 0.300, 0.045, 6),  # hero tall spire
        ((0.202, 0.002, 0.796), (0.26, -0.04, 0.96), 0.235, 0.035, 6),   # inner upright spire
        ((0.272, -0.024, 0.760), (0.78, -0.10, 0.62), 0.220, 0.033, 5),  # outer flared crystal
        ((0.224, -0.050, 0.774), (0.44, -0.34, 0.83), 0.162, 0.026, 5),  # front accent shard
        ((0.256, 0.028, 0.772), (0.64, 0.22, 0.74), 0.175, 0.027, 5),    # rear accent shard
    ]
    for sign, s in ((1.0, "l"), (-1.0, "r")):
        for off, dr, length, rb, sides in cluster:
            base = (off[0] * sign, off[1], off[2])
            direction = (dr[0] * sign, dr[1], dr[2])
            v0 = mb.begin()
            crystal_prism(mb, base, direction, length, rb, sides=sides, tip_frac=0.66)
            mb.end(v0, "shoulder_" + s, mask=crystal_mask(base, direction, length))

    # Faceted forehead third-eye crystal jewel aligned with tubby_face.gdshader third_eye.
    eye3_z = P["head_z"] + P["face_dz"] + 0.57 * P["face_rz"]
    v0 = mb.begin()
    lb.disc(mb, lb.head_surface(P, 0.0, eye3_z, out=0.0088), (0.0, -1.0, 0.18), 0.017, 0.013, "crystal", segs=8, depth=0.0052)
    mb.end(v0, "head", mask=lambda co, i, n: (0.45, 0.95, 0.0))
    return mb.finish(col, rig, smooth=False)


def build_crown(mats, col, rig):
    """Floating faceted ice crown above the heart antenna (Godot bobs it as the 'crown' node)."""
    mb = lb.MeshBuilder("crown", mats)
    bm = mb.bm
    mi = mb.slot("crystal")
    base_z = CROWN_Z + 0.318
    rx, ry, band_h, segs = 0.116, 0.104, 0.032, 12
    v0 = mb.begin()
    bo, to, bi, ti = [], [], [], []
    for k in range(segs):
        a = 2.0 * math.pi * k / segs
        ca, sa = math.cos(a), math.sin(a)
        bo.append(bm.verts.new((ca * rx * 0.96, sa * ry * 0.96, base_z)))
        to.append(bm.verts.new((ca * rx * 1.09, sa * ry * 1.09, base_z + band_h)))
        bi.append(bm.verts.new((ca * rx * 0.84, sa * ry * 0.84, base_z)))
        ti.append(bm.verts.new((ca * rx * 0.95, sa * ry * 0.95, base_z + band_h)))
    for k in range(segs):
        kn = (k + 1) % segs
        bm.faces.new((bo[k], bo[kn], to[kn], to[k])).material_index = mi
        bm.faces.new((bi[k], ti[k], ti[kn], bi[kn])).material_index = mi
        bm.faces.new((to[k], to[kn], ti[kn], ti[k])).material_index = mi
        bm.faces.new((bo[k], bi[k], bi[kn], bo[kn])).material_index = mi
    mb.end(v0, "head", mask=lambda co, i, n: (0.28 + 0.35 * lb.smoothstep(base_z, base_z + band_h, co.z), 0.38, 0.0))
    for deg, height, rad, flare in [(0.0, 0.152, 0.029, 0.15), (36.0, 0.112, 0.023, 0.22), (-36.0, 0.112, 0.023, 0.22),
                                    (74.0, 0.090, 0.020, 0.28), (-74.0, 0.090, 0.020, 0.28), (124.0, 0.072, 0.017, 0.22),
                                    (-124.0, 0.072, 0.017, 0.22), (180.0, 0.076, 0.018, 0.18)]:
        a = math.radians(deg)
        sx, sy = math.sin(a), -math.cos(a)
        base = Vector((sx * rx * 1.00, sy * ry * 1.00, base_z + band_h * 0.72))
        direction = Vector((sx * flare, sy * flare, 1.0)).normalized()
        v0 = mb.begin()
        crystal_prism(mb, base, direction, height, rad, sides=4, tip_frac=0.50, taper=0.68, twist=math.pi * 0.25)
        mb.end(v0, "head", mask=crystal_mask(base, direction, height))
    return bone_attach(mb.finish(col, rig, smooth=False), rig, "head")


# ---------------------------------------------------------------------------------------------
# Clips: serene idle, ethereal descending intro
# ---------------------------------------------------------------------------------------------
def clip_overrides():
    def serene_idle(P_, _default):
        R = lb.rest_pose(P_)

        def add(d):
            return lb._rel(R, d)

        return [
            (0, add({"arm_l": (2, 0, 6), "arm_r": (2, 0, -6), "forearm_l": (6, 0, 0), "forearm_r": (6, 0, 0)})),
            (18, add({"chest": (-2.0, 0, 1.0), "spine": (-1.0, 0, 0.5), "head": (1.5, 2.5, -1.2),
                      "arm_l": (5, 0, 10), "arm_r": (5, 0, -10), "forearm_l": (10, 0, 0), "forearm_r": (10, 0, 0),
                      "thigh_l": (3, 0, 0), "thigh_r": (-2, 0, 0), "root_loc": (0.0, 0.02, 0.0)})),
            (36, add({"chest": (1.2, 0, 0.0), "spine": (0.6, 0, 0.0), "head": (-1.0, 0.0, 0.0),
                      "arm_l": (0, 0, 4), "arm_r": (0, 0, -4), "forearm_l": (5, 0, 0), "forearm_r": (5, 0, 0),
                      "root_loc": (0.0, 0.004, 0.0)})),
            (54, add({"chest": (-2.0, 0, -1.0), "spine": (-1.0, 0, -0.5), "head": (1.5, -2.5, 1.2),
                      "arm_l": (5, 0, 10), "arm_r": (5, 0, -10), "forearm_l": (10, 0, 0), "forearm_r": (10, 0, 0),
                      "thigh_l": (-2, 0, 0), "thigh_r": (3, 0, 0), "root_loc": (0.0, 0.018, 0.0)})),
            (72, add({"arm_l": (2, 0, 6), "arm_r": (2, 0, -6), "forearm_l": (6, 0, 0), "forearm_r": (6, 0, 0)})),
        ]

    def noble_intro(P_, _default):
        R = lb.rest_pose(P_)

        def add(d):
            return lb._rel(R, d)

        return [
            (0, add({"spine": (-6, 0, 0), "chest": (-6, 0, 0), "head": (12, 0, 0), "arm_l": (28, 0, -12), "forearm_l": (48, 0, 0),
                     "arm_r": (28, 0, 12), "forearm_r": (48, 0, 0), "thigh_l": (10, 0, 0), "shin_l": (-18, 0, 0),
                     "thigh_r": (-4, 0, 0), "shin_r": (-12, 0, 0), "root_loc": (0.0, 0.24, -0.02)})),
            (12, add({"spine": (-3, 0, 0), "chest": (-4, 0, 0), "head": (4, 0, 0), "arm_l": (16, 0, 22), "forearm_l": (24, 0, 0),
                      "arm_r": (16, 0, -22), "forearm_r": (24, 0, 0), "root_loc": (0.0, 0.09, 0.0)})),
            (20, add({"spine": (-5, 4, 1), "chest": (-6, 5, 1), "head": (-5, -6, -3), "arm_l": (14, 0, 48), "forearm_l": (10, 0, 0),
                      "arm_r": (14, 0, -48), "forearm_r": (10, 0, 0), "root_loc": (0.0, 0.02, 0.01)})),
            (28, add({"spine": (-3, 3, 1), "chest": (-4, 4, 1), "head": (-3, -4, -2), "arm_l": (10, 0, 34), "forearm_l": (12, 0, 0),
                      "arm_r": (10, 0, -34), "forearm_r": (12, 0, 0), "root_loc": (0.0, 0.01, 0.0)})),
            (36, add({"spine": (-2, 2, 0), "chest": (-2, 2, 0), "head": (-1, -2, -1), "arm_l": (4, 0, 12), "forearm_l": (8, 0, 0),
                      "arm_r": (4, 0, -12), "forearm_r": (8, 0, 0)})),
        ]

    return {"idle": serene_idle, "intro": noble_intro}


def _overlap_report(obj_a, obj_b):
    """Number and z-range of overlapping polygon pairs between two mesh objects in rest pose."""
    bm_a, bm_b = bmesh.new(), bmesh.new()
    bm_a.from_mesh(obj_a.data)
    bm_b.from_mesh(obj_b.data)
    bm_a.faces.ensure_lookup_table()
    ta, tb = BVHTree.FromBMesh(bm_a), BVHTree.FromBMesh(bm_b)
    pairs = ta.overlap(tb)
    info = "0"
    if pairs:
        pts = [bm_a.faces[i].calc_center_median() for i, _j in pairs]
        zs = [p.z for p in pts]
        ys = [p.y for p in pts]
        info = "%d (y=%.2f..%.2f z=%.2f..%.2f)" % (len(pairs), min(ys), max(ys), min(zs), max(zs))
    bm_a.free()
    bm_b.free()
    return info


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    here = os.path.dirname(os.path.abspath(__file__))
    out = argv[0] if argv else os.path.join(here, "..", "..", "..", "assets", "models", "legends", SLUG + ".glb")
    renders = argv[argv.index("--renders") + 1] if "--renders" in argv else None
    col = lb.new_scene()
    rig = lb.build_rig(P, col, extra_bones=extra_chains())
    mats = lb.make_materials(COLORS)
    build_body(mats, col, rig)
    hair_obj = build_hair(mats, col, rig)
    build_wings(mats, col, rig)
    cape_obj = build_cape(mats, col, rig)
    build_crystals(mats, col, rig)
    build_crown(mats, col, rig)
    lb.build_face(P, mats, col, rig)
    lb.build_screen(P, mats, col, rig)
    lb.author_clips(rig, P, overrides=clip_overrides())
    parts = {o.name: sum(len(p.vertices) - 2 for p in o.data.polygons) for o in col.objects if o.type == "MESH"}
    print("LEGEND parts:", parts)
    print("LEGEND hair-cape overlaps:", _overlap_report(hair_obj, cape_obj))
    print("LEGEND %s tris: %d bones: %d" % (SLUG, lb.tri_count(col), len(rig.data.bones)))
    if renders:
        os.makedirs(renders, exist_ok=True)
        # Render in a private temp subdir so parallel legend builds never collide on _tile_*.png.
        tmp_dir = tempfile.mkdtemp(prefix="_tmp_%s_" % SLUG, dir=renders)
        try:
            lb.render_previews("legend_" + SLUG, tmp_dir, col, rig, P,
                               art=os.path.join(here, "..", "..", "..", "assets", "art", SLUG + ".jpg"))
            for fn in os.listdir(tmp_dir):
                if fn.startswith("legend_" + SLUG) and fn.endswith(".png"):
                    shutil.move(os.path.join(tmp_dir, fn), os.path.join(renders, fn))
        finally:
            shutil.rmtree(tmp_dir, ignore_errors=True)
    lb.export_glb(os.path.abspath(out), col)
    print("LEGEND exported:", os.path.abspath(out))


main()
