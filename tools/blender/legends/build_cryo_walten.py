"""Крио-Уолтен Аврора (4_7_4) - premium Supreme Legend.

    blender --background --factory-startup --python tools/blender/legends/build_cryo_walten.py -- <out.glb> [--renders <dir>]

Canon: assets/art/cryo_walten.jpg. Tall, noble, serene floating legend built on legend_base:
  - icy white plush fur, cyan arms and legs (Col.R gradient), frost sparkles (Col.G);
  - very long centre-parted wavy white hair (hair -> hair2 cyan tips) with big face-framing volume,
    side cascades to the knees with curled tips, back mane laid over the cape;
  - twin heart-curl antenna, floating faceted ice crown ("crown" object on the head bone, like the halo);
  - third-eye gem on the forehead (the Godot face shader draws the eye, the disc is the jewel);
  - faceted ice crystal clusters on both shoulders;
  - aurora feathered wings: broad pointed feathers, lilac core (wing2) -> glowing cyan tips (wing);
  - white cape with pale-blue lining, gold trim, gold neck ring and a high stand-up collar;
  - big fluffy wavy tail on the tail chain; serene idle / descending intro clip overrides.
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
import bmesh  # noqa: E402
import bpy  # noqa: E402
import legend_base as lb  # noqa: E402
from mathutils import Vector  # noqa: E402

SLUG = "cryo_walten"
# Preview palette = scripts/legend_3d.gd PALETTES["cryo_walten"].
COLORS = {
    "fur": "#e8f4ff", "fur2": "#5ce2ff", "hair": "#d8efff", "hair2": "#74dfff", "skin": "#ffefe8",
    "pad": "#75dcf5", "eye": "#22dcff", "face": "#ffefe8", "screen": "#9ae8ff", "dark": "#263b5e",
    "gold": "#f2cc59", "accent": "#8cf2ff", "glow": "#78f5ff", "cape": "#eaf4ff", "cape2": "#b4e0f8",
    "wing": "#56e8ff", "wing2": "#c48aff", "membrane": "#8ceeff", "bandage": "#f0f8ff", "metal": "#b8dff5",
    "crystal": "#72efff", "halo": "#7ef6ff",
}
# Taller and slimmer than the founders, round plush ears, floating stance, calm motion.
P = lb.params(
    stance="float", motion=0.84,
    head_z=1.095, head_r=(0.268, 0.244, 0.254),
    torso_z=0.555, torso_r=(0.2, 0.176, 0.28), belly=0.14,
    hip_z=0.405, leg_x=0.1, leg_r=0.079, foot_r=(0.08, 0.112, 0.062),
    shoulder=(0.165, 0.0, 0.752), elbow=(0.288, -0.012, 0.612), wrist=(0.375, -0.025, 0.482),
    arm_r=0.06, hand_r=0.07,
    ear_base=(0.165, 0.03, 1.255), ear_tip=(0.25, 0.045, 1.425), ear_w=0.1,
    tail=[(0.0, 0.155, 0.385), (0.08, 0.235, 0.315), (0.175, 0.245, 0.21), (0.235, 0.17, 0.1)],
    tail_r=0.038,
    face_rx=0.198, face_rz=0.174, face_dz=-0.026,
    screen_w=0.206, screen_h=0.154, screen_z=0.525,
)
HC = Vector((0.0, 0.0, P["head_z"]))
CROWN_Z = P["head_z"] + P["head_r"][2]
rng = random.Random(474)

# Wing arm (left; mirrored for the right): rises behind the shoulders above the head.
WING = [(0.065, 0.155, 0.805), (0.285, 0.255, 1.06), (0.56, 0.3, 1.33), (0.86, 0.33, 1.52)]
# Cape sheet: angle span, top / hem heights (shared by the cape and the back mane laid over it).
CAPE_TH = math.radians(76.0)
CAPE_TOP, CAPE_BOT = 0.825, 0.035


def cape_wrap(v):
    """The cape hugs the back behind the hair and only wraps forward near the hem (art: front panels)."""
    return 1.0 + 0.48 * v ** 3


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


def cape_point(th, v, off=0.0):
    """Cape surface: th = angle around the back (0 = back centre), v = 0 top .. 1 hem."""
    u = abs(th) / (CAPE_TH * cape_wrap(v))
    edge = min(1.0, u) ** 2.6 * v ** 1.5
    r = 0.16 + 0.46 * v ** 0.92 + 0.03 * math.sin(th * 8.0 + 0.4) * v ** 1.15 + 0.07 * edge
    r += 0.028 * (1.0 - v) * math.cos(th) ** 2
    cy = 0.035 + 0.095 * v
    z = CAPE_TOP + (CAPE_BOT - CAPE_TOP) * v - 0.022 * edge
    return Vector((math.sin(th) * (r + off), cy + math.cos(th) * (r + off), z))


def over_cape(th, z, gap):
    """Point `gap` outside the cape (or the stand-up collar above it) at height z."""
    if z >= CAPE_TOP:
        r = 0.25 + gap
        return Vector((math.sin(th) * r, 0.02 + math.cos(th) * r, z))
    v = (CAPE_TOP - z) / (CAPE_TOP - CAPE_BOT)
    p = cape_point(th, v, gap)
    p.z = z
    return p


# ---------------------------------------------------------------------------------------------
# Rig: tailored chains (knee-length hair, outer cascades, tall wings, flared cape, heart antenna)
# ---------------------------------------------------------------------------------------------
def chain(extra, base, pts, parent):
    for k in range(len(pts) - 1):
        extra["%s_%d" % (base, k + 1)] = (tuple(pts[k]), tuple(pts[k + 1]), parent if k == 0 else "%s_%d" % (base, k), True)


def extra_chains():
    extra = {}
    hz = P["head_z"]
    extra["ant_1"] = ((0.0, 0.0, CROWN_Z - 0.015), (0.0, 0.0, CROWN_Z + 0.125), "head", True)
    extra["ant_2"] = ((0.0, 0.0, CROWN_Z + 0.125), (0.0, 0.0, CROWN_Z + 0.265), "ant_1", True)
    for side, f in (("l", lambda p: p), ("r", mirror)):
        chain(extra, "wing_" + side, [f(p) for p in WING], "chest")
        # Front locks over the shoulders.
        chain(extra, "hair_" + side, [f(p) for p in [(0.245, -0.11, hz + 0.0), (0.285, -0.15, 0.86),
                                                      (0.3, -0.13, 0.64), (0.32, -0.12, 0.47)]], "head")
        # Outer cascades to the knees (Godot classifies every hair* bone as a hair spring).
        chain(extra, "hair_o" + side, [f(p) for p in [(0.27, 0.02, hz - 0.02), (0.43, 0.06, 0.8),
                                                       (0.5, 0.11, 0.56), (0.47, 0.03, 0.3)]], "head")
        chain(extra, "cape_" + side, [f(p) for p in [(0.14, 0.1, 0.81), (0.23, 0.17, 0.56), (0.34, 0.21, 0.3), (0.44, 0.23, 0.05)]],
              "chest")
    chain(extra, "cape_c", [(0.0, 0.16, 0.82), (0.0, 0.3, 0.57), (0.0, 0.42, 0.31), (0.0, 0.52, 0.06)], "chest")
    back = [(0.0, 0.2, hz + 0.08), tuple(over_cape(0.0, hz - 0.17, 0.04)), tuple(over_cape(0.0, 0.76, 0.045)),
            tuple(over_cape(0.0, 0.6, 0.045)), tuple(over_cape(0.0, 0.44, 0.045))]
    chain(extra, "hair_b", back, "head")
    return extra


# ---------------------------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------------------------
def tip_mask(n_rings, segs, start=0.4, strength=1.0, sparkle=0.0):
    """Col.R ombre ring by ring (root -> tip), optional frost sparkles in Col.G."""
    def fn(co, i, n):
        ring = min(n_rings - 1, i // max(1, segs))
        t = ring / max(1, n_rings - 1)
        g = 0.7 if sparkle > 0.0 and (i * 2654435761) % 101 < int(sparkle * 101) else 0.0
        return (lb.smoothstep(start, 1.0, t) * strength, g, 0.0)
    return fn


def lock(mb, ctrl, r0, bones, n=10, wave=0.0, phase=0.0, freq=2.2, curl=0.0, curl_out=None, flat=0.5,
         segs=7, power=4.0, start=0.4, slot="hair", sparkle=0.02, tip=0.005, up=None):
    """Tapered flattened hair lock along a Catmull-Rom curve with soft waves and an optional curled tip.
    curl_out: horizontal direction the tip curls towards (default: away from the body axis).
    up: thin axis of the ribbon (default radial from the head; (0, -1, 0) = broad side facing the front)."""
    pts = catmull(ctrl, n)
    if wave:
        axis = (pts[-1] - pts[0]).normalized()
        side = axis.cross(Vector((0.0, 1.0, 0.0)))
        if side.length < 0.1:
            side = Vector((1.0, 0.0, 0.0))
        side.normalize()
        for i in range(1, n):
            t = i / (n - 1)
            pts[i] = pts[i] + side * (wave * math.sin(phase + t * math.pi * freq) * t ** 0.8)
    if curl:
        last = pts[-1]
        tan = (pts[-1] - pts[-2]).normalized()
        out = Vector(curl_out) if curl_out is not None else Vector((last.x, last.y * 0.3, 0.0))
        out = (out - tan * out.dot(tan)).normalized()
        centre = last + out * curl
        for k in range(1, 6):
            a = math.radians(42.0 * k)
            rr = curl * (1.0 - 0.07 * k)
            pts.append(centre + (-out * math.cos(a) + tan * math.sin(a)) * rr)
    m = len(pts)
    radii = []
    for i in range(m):
        t = i / (m - 1)
        radii.append(max(tip, r0 * (0.78 + 0.22 * min(1.0, t * 5.0)) * (1.0 - t ** (2.2 if curl else 1.5))))
    if up is None:
        up = (pts[0] - HC)
        up = up.normalized() if up.length > 1e-4 else Vector((0.0, -1.0, 0.0))
    v0 = mb.begin()
    lb.sweep(mb, pts, radii, slot, segs=segs, flat=flat, caps=(True, True), up=up)
    mb.end(v0, bones, mask=tip_mask(m, segs, start=start, sparkle=sparkle), power=power)


def crystal_prism(mb, base, direction, length, r_base, slot="crystal", sides=6, tip_frac=0.7, taper=0.72, twist=0.0):
    """Faceted ice prism with a sharp pyramidal tip."""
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

    r0 = ring(0.0, r_base * 0.82)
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
        return (lb.smoothstep(0.25, 1.0, t) * 0.8, 0.25 + 0.5 * lb.smoothstep(0.55, 1.0, t), 0.0)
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


# ---------------------------------------------------------------------------------------------
# Body: base plush body with cyan limbs, heart-curl antenna, fluffy tail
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
            limb = lb.smoothstep(1.0, 1.45, e) * (0.7 + 0.3 * lb.smoothstep(0.66, 0.5, co.z))
            r = max(limb, lb.smoothstep(0.37, 0.2, co.z))
        h = (i * 2654435761) % 89
        g = (0.9 if r > 0.4 else 0.6) if h < 3 else 0.0
        return (r, g, 0.0)

    lb.build_base_body(mb, P, fur_mask=fur_mask)
    # Ear fluff: soft white tufts in the ears (art: round fluffy ears).
    for sign, s in ((1.0, "l"), (-1.0, "r")):
        base = Vector(P["ear_base"]) * 1.0
        base.x *= sign
        tip = Vector(P["ear_tip"])
        tip.x *= sign
        mid = base.lerp(tip, 0.45) + Vector((0.0, -0.035, 0.0))
        v0 = mb.begin()
        lb.sweep(mb, [base + Vector((0.0, -0.03, 0.02)), mid, base.lerp(tip, 0.8) + Vector((0.0, -0.03, 0.0))],
                 [0.035, 0.03, 0.006], "fur", segs=7, flat=0.5, caps=(True, True))
        mb.end(v0, ["head", "ear_" + s], power=4.0)
    # Twin heart-curl antenna: two curls rising from the crown and meeting into a heart.
    heart_l = [(0.048, -0.005, CROWN_Z - 0.02), (0.11, -0.005, CROWN_Z + 0.045), (0.168, -0.005, CROWN_Z + 0.125),
               (0.172, -0.005, CROWN_Z + 0.215), (0.105, -0.005, CROWN_Z + 0.262), (0.032, -0.005, CROWN_Z + 0.228),
               (0.018, -0.005, CROWN_Z + 0.165), (0.056, -0.005, CROWN_Z + 0.142), (0.088, -0.005, CROWN_Z + 0.172),
               (0.068, -0.005, CROWN_Z + 0.194)]
    for sign in (1.0, -1.0):
        pts = catmull([(p[0] * sign, p[1], p[2]) for p in heart_l], 20)
        radii = [0.022 - 0.009 * (i / 19.0) ** 1.2 for i in range(20)]

        def ant_mask(co, i, n):
            t = min(19, i // 8) / 19.0
            return (0.18 + 0.45 * lb.smoothstep(0.25, 0.95, t), 0.35 + 0.35 * t, 0.0)

        v0 = mb.begin()
        lb.sweep(mb, pts, radii, "crystal", segs=8, flat=0.92, caps=(True, True), up=(0.0, -1.0, 0.0))
        mb.end(v0, ["head", "ant_1", "ant_2"], mask=ant_mask, power=4.0)
    # Big fluffy wavy tail (snow-fox / pony): thick locks along the tail chain, cyan tips, curled ends.
    t_pts = [Vector(p) for p in P["tail"]]
    tail_bones = ["hips", "tail_1", "tail_2", "tail_3"]
    specs = [
        (Vector((0.0, 0.03, 0.04)), Vector((0.03, -0.02, 0.0)), 0.07, 0.03, 0.2),
        (Vector((0.04, 0.0, -0.01)), Vector((0.08, -0.05, -0.02)), 0.062, 0.04, 1.4),
        (Vector((-0.03, 0.05, 0.03)), Vector((-0.01, 0.03, 0.04)), 0.06, 0.03, 2.5),
        (Vector((0.06, -0.02, 0.02)), Vector((0.1, -0.06, 0.04)), 0.05, 0.04, 0.9),
        (Vector((-0.02, 0.0, -0.03)), Vector((0.0, -0.06, -0.05)), 0.05, 0.03, 3.6),
    ]
    for off_m, off_t, r0, wv, ph in specs:
        ctrl = [t_pts[0] + off_m * 0.2, t_pts[1] + off_m * 0.75, t_pts[2] + off_m + off_t * 0.3, t_pts[3] + off_t]
        lock(mb, ctrl, r0, tail_bones, n=9, wave=wv, phase=ph, freq=2.0, curl=0.035, curl_out=(1.0, -0.3, 0.0),
             flat=0.6, segs=7, power=3.8, start=0.3, slot="fur", sparkle=0.03)
    return mb.finish(col, rig)


# ---------------------------------------------------------------------------------------------
# Hair: centre-parted, flowing white -> cyan, big volume, cascades to the knees
# ---------------------------------------------------------------------------------------------
def build_hair(mats, col, rig):
    mb = lb.MeshBuilder("hair", mats)
    hz, (rx, ry, rz) = P["head_z"], P["head_r"]
    bm = mb.bm
    # Scalp shell (fluffy hood) with a face window that keeps the eyes and the third eye clear.
    v0 = mb.begin()
    before = set(bm.faces)
    lb.ellipsoid(mb, (0.0, 0.02, hz + 0.024), (rx * 1.14, ry * 1.13, rz * 1.11), "hair", segs=24, rings=14)
    kill = []
    for f in bm.faces:
        if f in before:
            continue
        c = f.calc_center_median()
        if c.y < -ry * 0.25 and c.z < hz + rz * 0.72 and abs(c.x) < rx * 0.94:
            kill.append(f)
        elif c.z < hz - rz * 0.45 and c.y < ry * 0.38:
            kill.append(f)
    bmesh.ops.delete(bm, geom=kill, context="FACES")
    mb.end(v0, "head")
    for sign, s in ((1.0, "l"), (-1.0, "r")):
        front = ["head", "hair_f_1", "hair_%s_1" % s]
        side = ["head", "hair_%s_1" % s, "hair_%s_2" % s, "hair_%s_3" % s]
        outer = ["head", "hair_o%s_1" % s, "hair_o%s_2" % s, "hair_o%s_3" % s]
        # Centre-parted curtain bangs: arch from the part over the forehead corners to the cheeks.
        lock(mb, [(sign * 0.02, -ry * 0.8, hz + rz * 0.97), (sign * 0.1, -ry * 1.03, hz + rz * 0.78),
                  (sign * 0.185, -ry * 1.0, hz + rz * 0.36), (sign * 0.212, -ry * 0.88, hz - 0.03),
                  (sign * 0.19, -ry * 0.84, hz - 0.13)],
             0.062, front, n=9, flat=0.4, segs=7, start=0.55, curl=0.028, curl_out=(-sign, -0.2, 0.0))
        # Long face-framing lock: down the cheek and over the chest, soft S-wave, curled tip.
        lock(mb, [(sign * 0.07, -ry * 0.72, hz + rz * 1.0), (sign * 0.17, -ry * 0.94, hz + rz * 0.74),
                  (sign * 0.235, -ry * 0.84, hz + rz * 0.22), (sign * 0.245, -ry * 0.74, hz - 0.12),
                  (sign * 0.22, -0.2, hz - 0.32), (sign * 0.235, -0.19, hz - 0.5)],
             0.07, ["head", "hair_%s_1" % s, "hair_%s_2" % s, "hair_%s_3" % s], n=11, flat=0.42, wave=0.03, phase=0.6,
             freq=2.4, curl=0.04, curl_out=(-sign, -0.3, 0.0))
        # Front cascade over the shoulder (in front of the crystal cluster), wavy, down to the hands.
        root = Vector((sign * 0.245, -0.11, hz + 0.02))
        ctrl = [root, Vector((sign * 0.275, -0.15, hz - 0.15)), Vector((sign * 0.29, -0.15, 0.78)),
                Vector((sign * 0.3, -0.13, 0.62)), Vector((sign * 0.32, -0.12, 0.5))]
        lock(mb, ctrl, 0.08, side, n=11, flat=0.5, wave=0.045, phase=1.1, freq=2.6, curl=0.055,
             curl_out=(sign, -0.2, 0.0), up=(0.0, -1.0, 0.0))
        # Big outer cascades: billow out around the cheeks, pass behind the hands, fall in waves to the
        # knees in front of the cape edge and curl at the tips (broad side to the front = wide silhouette).
        for k in range(4):
            ang = math.radians(74.0 + 20.0 * k)
            root = Vector((sign * math.sin(ang) * rx * 0.97, -math.cos(ang) * ry * 0.97, hz + 0.08 - 0.03 * k))
            dy = 0.035 * k
            ctrl = [root,
                    Vector((sign * (0.34 + 0.012 * k), -0.03 + dy, hz - 0.13)),
                    Vector((sign * (0.43 + 0.01 * (k % 2)), 0.04 + dy, 0.78)),
                    Vector((sign * 0.5, 0.11 + dy * 0.5, 0.56)),
                    Vector((sign * (0.5 - 0.01 * k), 0.08 + dy * 0.3, 0.39)),
                    Vector((sign * (0.47 - 0.015 * k), -0.03 + dy * 0.3, 0.26 + 0.035 * k))]
            lock(mb, ctrl, 0.105 - 0.008 * k, outer + ["hair_b_2"], n=13, flat=0.55, wave=0.05, phase=k * 1.45 + 0.8,
                 freq=2.8, curl=0.065 + 0.01 * (k % 2), curl_out=(sign, 0.0, 0.0) if k % 2 == 0 else (-sign, 0.0, 0.0),
                 sparkle=0.03, up=(0.0, -1.0, 0.0))
    # Back mane laid over the cape and the stand-up collar.
    back = ["head", "hair_b_1", "hair_b_2", "hair_b_3", "hair_b_4"]
    n_back = 6
    for k in range(n_back):
        u = -1.0 + 2.0 * k / (n_back - 1)
        th = u * 0.95
        root = Vector((math.sin(th) * rx * 0.96, math.cos(th) * ry * 0.96, hz + 0.08 + 0.04 * math.cos(u * 1.4)))
        end_z = 0.4 + 0.06 * abs(u) + rng.uniform(-0.02, 0.02)
        ctrl = [root, over_cape(th * 1.05, hz - 0.17, 0.04), over_cape(th * 1.1, 0.76, 0.05),
                over_cape(th * 1.15, 0.6, 0.06), over_cape(th * 1.2, end_z, 0.06)]
        lock(mb, ctrl, 0.11 - abs(u) * 0.012, back, n=10, flat=0.45, wave=0.05, phase=k * 0.85, freq=2.4, sparkle=0.03,
             segs=6)
    return mb.finish(col, rig)


# ---------------------------------------------------------------------------------------------
# Aurora feathered wings
# ---------------------------------------------------------------------------------------------
def feather(mb, root, direction, length, width, side_dir, bones, lilac=0.9, curl=0.04):
    """Broad pointed crystal-like feather: lilac core (Col.R -> wing2) fading to a glowing cyan tip."""
    d = direction.normalized()
    sd = side_dir.normalized()
    nrm = d.cross(sd).normalized()
    fr = [0.0, 0.25, 0.55, 0.8, 1.0]
    pts = [root + d * length * f + nrm * curl * math.sin(f * math.pi * 0.9) for f in fr]
    widths = [width * 0.45, width * 0.95, width, width * 0.62, width * 0.04]
    spark = [rng.random() < 0.35 for _ in fr]

    def mask(co, i, n):
        row = min(len(fr) - 1, i // 6)
        t = fr[row]
        r = lilac * (1.0 - lb.smoothstep(0.3, 0.92, t))
        if i % 3 != 1:
            r *= 0.75
        g = 0.85 if spark[row] and i % 3 == 1 else 0.45 * lb.smoothstep(0.7, 1.0, t)
        return (r, g, 0.0)

    v0 = mb.begin()
    lb.card(mb, pts, widths, "wing", thick=0.009, side=sd, across=3, bend=0.2)
    mb.end(v0, bones, mask=mask, power=3.0)


def build_wings(mats, col, rig):
    mb = lb.MeshBuilder("wings", mats)
    for sign, s in ((1.0, "l"), (-1.0, "r")):
        arm = catmull([(p[0] * sign, p[1], p[2]) for p in WING], 16)
        bones = ["chest", "wing_%s_1" % s, "wing_%s_2" % s, "wing_%s_3" % s]
        along = (arm[-1] - arm[0]).normalized()

        def at(t):
            return arm[min(len(arm) - 1, int(round(t * (len(arm) - 1))))]

        n_p = 9
        for k in range(n_p):
            f = k / (n_p - 1)
            a = math.radians(48.0 - 80.0 * f)
            d = Vector((math.cos(a) * sign, 0.08 + 0.05 * f, math.sin(a)))
            feather(mb, at(1.0 - 0.5 * f) + Vector((0.0, 0.02, 0.0)), d, 0.7 - 0.16 * f + (0.04 if k == 0 else 0.0),
                    0.16 - 0.01 * f, along, bones, lilac=0.75 + 0.2 * f)
        n_s = 7
        for k in range(n_s):
            f = k / (n_s - 1)
            a = math.radians(-46.0 - 46.0 * f)
            d = Vector((math.cos(a) * sign * 0.92, 0.09, math.sin(a)))
            feather(mb, at(0.5 - 0.44 * f) + Vector((0.0, 0.01, 0.0)), d, 0.46 - 0.12 * f, 0.145, along, bones,
                    lilac=0.95, curl=0.035)
        for row in range(2):
            n_c = 7 - row
            for k in range(n_c):
                f = k / (n_c - 1)
                a = math.radians(30.0 - 96.0 * f - row * 8.0)
                d = Vector((math.cos(a) * sign * 0.96, -0.02, math.sin(a)))
                feather(mb, at(0.95 - 0.86 * f) + Vector((0.0, -0.014 - 0.012 * row, 0.01)), d, 0.26 - 0.08 * row,
                        0.13, along, bones, lilac=0.85 - 0.45 * row, curl=0.02)
        v0 = mb.begin()
        lb.sweep(mb, arm, [0.032 - 0.017 * i / (len(arm) - 1) for i in range(len(arm))], "wing", segs=7, caps=(True, True))
        mb.end(v0, bones, power=4.0)
    return mb.finish(col, rig)


# ---------------------------------------------------------------------------------------------
# Cape: white, pale-blue lining, gold trim, gold neck ring, high stand-up collar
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
    # Gold trim: broad band along the hem and both front edges (inside and out).
    v0 = mb.begin()
    hem = [pos(i, nv - 1, 0.0) + Vector((0.0, 0.0, 0.012)) for i in range(nu)]
    lb.sweep(mb, hem, 0.016, "gold", segs=6, flat=0.6, caps=(True, True), up=(0.0, 0.0, 1.0))
    for i in (0, nu - 1):
        edge = [pos(i, j, 0.0) for j in range(1, nv)]
        lb.sweep(mb, edge, 0.014, "gold", segs=6, flat=0.6, caps=(True, True))
    mb.end(v0, cape_bones, power=4.0)
    # High stand-up collar behind the neck (white outside, pale-blue inside, gold rim).
    v0 = mb.begin()
    n_c = 15
    c_bot, c_top, ci_bot, ci_top = [], [], [], []
    for i in range(n_c):
        th = math.radians(-118.0 + 236.0 * i / (n_c - 1))
        flare = 0.045 + 0.035 * math.cos(th) ** 2
        h = 0.095 + 0.065 * math.cos(th) ** 2
        nrm = Vector((math.sin(th), math.cos(th), 0.0))
        pb = Vector((math.sin(th) * 0.148, 0.015 + math.cos(th) * 0.148, 0.805))
        pt = Vector((math.sin(th) * (0.148 + flare), 0.015 + math.cos(th) * (0.148 + flare), 0.805 + h))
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
    # White fur turtleneck + gold neck ring (art: gold collar ring under the chin).
    ring = []
    for i in range(17):
        a = 2.0 * math.pi * i / 16
        ring.append(Vector((math.sin(a) * 0.142, -math.cos(a) * 0.136, 0.805 - 0.022 * max(0.0, math.cos(a)))))
    lb.sweep(mb, ring, 0.016, "gold", segs=7, flat=0.6, caps=(False, False), up=(0.0, 0.0, 1.0))
    neck = []
    for i in range(17):
        a = 2.0 * math.pi * i / 16
        neck.append(Vector((math.sin(a) * 0.118, -math.cos(a) * 0.115, 0.835)))
    lb.sweep(mb, neck, 0.04, "cape", segs=8, flat=0.85, caps=(False, False), up=(0.0, 0.0, 1.0))
    # Shoulder mantle strips with gold trim under the shoulder crystals.
    for sign in (1.0, -1.0):
        mantle = [Vector((sign * 0.11, -0.095, 0.805)), Vector((sign * 0.165, -0.055, 0.795)),
                  Vector((sign * 0.22, -0.01, 0.768)), Vector((sign * 0.245, 0.055, 0.745))]
        lb.card(mb, mantle, [0.055, 0.068, 0.062, 0.048], "cape", thick=0.011, side=(0.0, 0.0, 1.0), across=3, bend=-0.12)
        lb.sweep(mb, [p + Vector((0.0, -0.014, -0.022)) for p in mantle], 0.0115, "gold", segs=6, flat=0.62,
                 caps=(True, True), up=(0.0, 0.0, 1.0))
    mb.end(v0, ["chest", "neck"], power=4.0)
    return mb.finish(col, rig)


# ---------------------------------------------------------------------------------------------
# Shoulder crystal clusters, third-eye jewel, floating ice crown
# ---------------------------------------------------------------------------------------------
def build_crystals(mats, col, rig):
    mb = lb.MeshBuilder("crystals", mats)
    cluster = [
        # base (left), direction, length, base radius, sides
        ((0.19, 0.02, 0.79), (0.38, 0.05, 0.92), 0.27, 0.036, 6),
        ((0.16, 0.04, 0.8), (0.12, 0.12, 0.98), 0.2, 0.028, 6),
        ((0.225, 0.0, 0.77), (0.72, -0.05, 0.69), 0.19, 0.027, 5),
        ((0.2, -0.03, 0.78), (0.42, -0.32, 0.85), 0.13, 0.022, 5),
        ((0.215, 0.05, 0.775), (0.62, 0.3, 0.72), 0.14, 0.022, 5),
    ]
    for sign, s in ((1.0, "l"), (-1.0, "r")):
        for off, dr, length, rb, sides in cluster:
            base = (off[0] * sign, off[1], off[2])
            direction = (dr[0] * sign, dr[1], dr[2])
            v0 = mb.begin()
            crystal_prism(mb, base, direction, length, rb, sides=sides, tip_frac=0.68)
            mb.end(v0, "shoulder_" + s, mask=crystal_mask(base, direction, length))
    # Third-eye jewel where tubby_face.gdshader draws the third eye (face UV y ~ 0.785).
    eye3_z = P["head_z"] + P["face_dz"] + 0.57 * P["face_rz"]
    v0 = mb.begin()
    lb.disc(mb, lb.head_surface(P, 0.0, eye3_z, out=0.0082), (0.0, -1.0, 0.18), 0.013, 0.011, "crystal", segs=8, depth=0.0042)
    mb.end(v0, "head", mask=lambda co, i, n: (0.45, 0.9, 0.0))
    return mb.finish(col, rig, smooth=False)


def build_crown(mats, col, rig):
    """Floating faceted ice crown above the heart antenna (Godot may bob it as a node)."""
    mb = lb.MeshBuilder("crown", mats)
    bm = mb.bm
    mi = mb.slot("crystal")
    base_z = CROWN_Z + 0.31
    rx, ry, band_h, segs = 0.105, 0.095, 0.03, 12
    v0 = mb.begin()
    bo, to, bi, ti = [], [], [], []
    for k in range(segs):
        a = 2.0 * math.pi * k / segs
        ca, sa = math.cos(a), math.sin(a)
        bo.append(bm.verts.new((ca * rx * 0.96, sa * ry * 0.96, base_z)))
        to.append(bm.verts.new((ca * rx * 1.07, sa * ry * 1.07, base_z + band_h)))
        bi.append(bm.verts.new((ca * rx * 0.84, sa * ry * 0.84, base_z)))
        ti.append(bm.verts.new((ca * rx * 0.94, sa * ry * 0.94, base_z + band_h)))
    for k in range(segs):
        kn = (k + 1) % segs
        bm.faces.new((bo[k], bo[kn], to[kn], to[k])).material_index = mi
        bm.faces.new((bi[k], ti[k], ti[kn], bi[kn])).material_index = mi
        bm.faces.new((to[k], to[kn], ti[kn], ti[k])).material_index = mi
        bm.faces.new((bo[k], bi[k], bi[kn], bo[kn])).material_index = mi
    mb.end(v0, "head", mask=lambda co, i, n: (0.28 + 0.35 * lb.smoothstep(base_z, base_z + band_h, co.z), 0.35, 0.0))
    # Spikes: tall centre-front spire, flanking spires, sides, back (angle 0 = front).
    for deg, height, rad, flare in [(0.0, 0.13, 0.026, 0.16), (38.0, 0.095, 0.021, 0.22), (-38.0, 0.095, 0.021, 0.22),
                                    (78.0, 0.075, 0.018, 0.26), (-78.0, 0.075, 0.018, 0.26), (126.0, 0.065, 0.017, 0.22),
                                    (-126.0, 0.065, 0.017, 0.22), (180.0, 0.072, 0.018, 0.18)]:
        a = math.radians(deg)
        sx, sy = math.sin(a), -math.cos(a)
        base = Vector((sx * rx * 0.99, sy * ry * 0.99, base_z + band_h * 0.72))
        direction = Vector((sx * flare, sy * flare, 1.0)).normalized()
        v0 = mb.begin()
        crystal_prism(mb, base, direction, height, rad, sides=4, tip_frac=0.52, taper=0.68, twist=math.pi * 0.25)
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

        # Descends from above with open arms, then a calm royal nod and a graceful welcoming pose.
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


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    here = os.path.dirname(os.path.abspath(__file__))
    out = argv[0] if argv else os.path.join(here, "..", "..", "..", "assets", "models", "legends", SLUG + ".glb")
    renders = argv[argv.index("--renders") + 1] if "--renders" in argv else None
    col = lb.new_scene()
    rig = lb.build_rig(P, col, extra_bones=extra_chains())
    mats = lb.make_materials(COLORS)
    build_body(mats, col, rig)
    build_hair(mats, col, rig)
    build_wings(mats, col, rig)
    build_cape(mats, col, rig)
    build_crystals(mats, col, rig)
    build_crown(mats, col, rig)
    lb.build_face(P, mats, col, rig)
    lb.build_screen(P, mats, col, rig)
    lb.author_clips(rig, P, overrides=clip_overrides())
    parts = {o.name: sum(len(p.vertices) - 2 for p in o.data.polygons) for o in col.objects if o.type == "MESH"}
    print("LEGEND parts:", parts)
    print("LEGEND %s tris: %d bones: %d" % (SLUG, lb.tri_count(col), len(rig.data.bones)))
    if renders:
        lb.render_previews("legend_" + SLUG, renders, col, rig, P,
                           art=os.path.join(here, "..", "..", "..", "assets", "art", SLUG + ".jpg"))
    lb.export_glb(os.path.abspath(out), col)
    print("LEGEND exported:", os.path.abspath(out))


main()
