"""РРЅС„РµСЂРЅРѕ-РџРѕ РљРѕС€РјР°СЂ (0_8_4) - premium Supreme Legend.

    blender --background --factory-startup --python tools/blender/legends/build_inferno_po.py -- <out.glb> [--renders <dir>]

Canon: assets/art/inferno_po.jpg.
  - Crimson plush fur with asymmetric black patches (boot on right leg, glove on left hand, hip patch,
    fluffy black chest ruff) via Col.R mask on fur -> fur2.
  - Long wild fiery hair (red -> orange tips via Col.R), spiky crown tufts, pointed bangs, massive
    flared flame-wave mane.
  - Glowing red ring antenna (glow) framed by curved ridged dark demon horns (rigid on head) and
    wide outward-swept fox-like ears.
  - Huge sweeping bat wings with dark bony arm + thumb-claw + 3 finger struts (extra wing_* chains)
    and thick scalloped flame-pattern membranes (Col.R flame tongues + Col.G ember shimmer).
  - Black high-collar ragged/tattered cape (cape outside, dark crimson cape2 inside, gold clasp & chain).
  - Crisp off-white mummy bandages wrapped diagonally around torso, arms, legs + loose fluttering
    bandage tails on extra band_* ribbon chains.
  - Floating jack-o'-lantern companion ("pumpkin" object parented to companion bone "pumpkin_1")
    with ribbed body, curved stem, glowing cut-out grin, and orbiting ember wisps.
  - Flame-tipped kitsune/demon tail curling into view beside the left leg.
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
import bmesh  # noqa: E402
import bpy  # noqa: E402
import legend_base as lb  # noqa: E402
from mathutils import Euler, Matrix, Vector  # noqa: E402

SLUG = "inferno_po"
COLORS = {
    "fur": "#b8162e", "fur2": "#1c1218", "hair": "#eb261e", "hair2": "#ff9124",
    "skin": "#f0dfe8", "pad": "#3d1621", "eye": "#ff263c", "face": "#f0dfe8",
    "dark": "#26161b", "gold": "#f0b93c", "accent": "#ff5b24", "glow": "#ff4a24",
    "cape": "#1e1219", "cape2": "#61101d", "wing": "#4d0e17", "wing2": "#e83b18",
    "membrane": "#6e111b", "bandage": "#f2ece4", "metal": "#6e5c64",
    "crystal": "#ff6a2b", "pumpkin": "#ff8424", "claw": "#ff3824", "halo": "#ff4024",
}

P = lb.params(
    stance="stand",
    head_z=1.055,
    head_r=(0.285, 0.258, 0.264),
    torso_z=0.505,
    torso_r=(0.212, 0.186, 0.278),
    belly=0.17,
    hip_z=0.355,
    leg_x=0.108,
    leg_r=0.084,
    foot_r=(0.086, 0.118, 0.064),
    shoulder=(0.178, 0.0, 0.705),
    elbow=(0.318, -0.015, 0.572),
    wrist=(0.405, -0.032, 0.458),
    arm_r=0.066,
    hand_r=0.076,
    ear_base=(0.2, 0.012, 1.17),
    ear_tip=(0.37, 0.035, 1.37),
    ear_w=0.108,
    tail=[(0.0, 0.16, 0.34), (0.14, 0.21, 0.27), (0.27, 0.16, 0.22), (0.36, 0.11, 0.26)],
    tail_r=0.036,
    face_rx=0.214,
    face_rz=0.176,
    face_dz=-0.032,
    screen_w=0.220,
    screen_h=0.168,
    screen_z=0.455,
)
HC = Vector((0.0, 0.0, P["head_z"]))
rng = random.Random(840)

# Bat wing skeleton curves (left side +X; mirrored for right side -X).
WING_ARM = [
    (0.08, 0.17, 0.78),   # shoulder root on upper back
    (0.24, 0.27, 1.18),   # upper elbow
    (0.43, 0.28, 1.54),   # high wrist apex above the ears (with thumb claw)
    (0.77, 0.25, 1.24),   # outer leading arch
]
WING_OUTER_TIP = (0.90, 0.20, 0.56)
WING_FINGERS = [
    # (name_suffix, control points from wrist apex down to trailing edge tip)
    ("f1", [(0.43, 0.28, 1.54), (0.68, 0.26, 1.02), (0.76, 0.22, 0.44)]),
    ("f2", [(0.43, 0.28, 1.54), (0.56, 0.26, 1.00), (0.59, 0.24, 0.44)]),
    ("f3", [(0.43, 0.28, 1.54), (0.42, 0.25, 1.02), (0.40, 0.23, 0.50)]),
]
WING_BODY_ANCHOR = [(0.08, 0.17, 0.78), (0.16, 0.19, 0.64), (0.22, 0.20, 0.52)]

# Loose torn bandage tails hanging from the hip wrap (left +X short, right -X long, like the art).
BAND_TAIL_L = [(0.18, -0.09, 0.27), (0.22, -0.11, 0.2), (0.24, -0.1, 0.14)]
BAND_TAIL_R = [(-0.19, -0.08, 0.3), (-0.235, -0.1, 0.2), (-0.26, -0.09, 0.09)]

# Floating pumpkin companion position (viewer's right = +X, beside the shoulder / gloved paw).
PUMPKIN_POS = Vector((0.72, -0.10, 0.76))
PUMPKIN_BONE = ((0.50, -0.05, 0.74), (0.72, -0.10, 0.76))


def mirror(p):
    return (-p[0], p[1], p[2])


def catmull(points, n):
    pts = [Vector(p) for p in points]
    out = []
    segs = len(pts) - 1
    for i in range(n):
        u = i / max(1, n - 1) * segs
        k = min(int(u), segs - 1)
        t = u - k
        p0 = pts[max(0, k - 1)]
        p1 = pts[k]
        p2 = pts[k + 1]
        p3 = pts[min(segs, k + 2)]
        t2, t3 = t * t, t * t * t
        out.append(0.5 * (
            (2 * p1)
            + (-p0 + p2) * t
            + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2
            + (-p0 + 3 * p1 - 3 * p2 + p3) * t3
        ))
    return out


def extra_bones():
    extra = {}
    for side, f in (("l", lambda p: p), ("r", mirror)):
        # Override base wing_l/r_1..3 to match arching bat wing arm.
        for k in range(3):
            extra["wing_%s_%d" % (side, k + 1)] = (
                f(WING_ARM[k]),
                f(WING_ARM[k + 1]),
                "chest" if k == 0 else "wing_%s_%d" % (side, k),
                True,
            )
        # 3 bat wing finger chains radiating from wrist apex (wing_*_2).
        for fname, pts in WING_FINGERS:
            cpts = [f(p) for p in pts]
            extra["wing_%s_%s_1" % (side, fname)] = (cpts[0], cpts[1], "wing_%s_2" % side, True)
            extra["wing_%s_%s_2" % (side, fname)] = (cpts[1], cpts[2], "wing_%s_%s_1" % (side, fname), True)
    # Loose bandage tails (RIBBON spring kind in LegendSprings).
    extra["band_l_1"] = (BAND_TAIL_L[0], BAND_TAIL_L[1], "hips", True)
    extra["band_l_2"] = (BAND_TAIL_L[1], BAND_TAIL_L[2], "band_l_1", True)
    extra["band_r_1"] = (BAND_TAIL_R[0], BAND_TAIL_R[1], "hips", True)
    extra["band_r_2"] = (BAND_TAIL_R[1], BAND_TAIL_R[2], "band_r_1", True)
    # Companion pumpkin bone (COMPANION spring kind in LegendSprings).
    extra["pumpkin_1"] = (PUMPKIN_BONE[0], PUMPKIN_BONE[1], "chest", False)
    return extra


def setup_pumpkin_preview(mats):
    """Align Blender EEVEE preview with Godot's legend_3d.gd where pumpkin mixes to warm yellow on Col.R."""
    pmat = mats.get("pumpkin")
    if pmat and pmat.node_tree:
        nt = pmat.node_tree
        bsdf = nt.nodes.get("Principled BSDF")
        if bsdf:
            try:
                attr = nt.nodes.new("ShaderNodeAttribute")
                attr.attribute_name = "Col"
                sep = nt.nodes.new("ShaderNodeSeparateColor")
                mix = nt.nodes.new("ShaderNodeMix")
                mix.data_type = "RGBA"
                nt.links.new(attr.outputs["Color"], sep.inputs[0])
                nt.links.new(sep.outputs[0], mix.inputs["Factor"])
                mix.inputs[6].default_value = lb.hex_rgba(COLORS["pumpkin"])
                mix.inputs[7].default_value = lb.hex_rgba("#ffe86b")
                nt.links.new(mix.outputs[2], bsdf.inputs["Base Color"])
            except (KeyError, IndexError, RuntimeError):
                pass


# ---------------------------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------------------------
def tip_mask(n_rings, segs, r_start=0.30, g_tip=0.22, b_root=0.25):
    """Col.R grows towards the strand tip (red -> orange); subtle ember glow at tip + crevice at root."""
    def fn(co, i, n):
        ring = min(n_rings - 1, i // max(1, segs))
        t = ring / max(1, n_rings - 1)
        r = 0.0 if r_start >= 0.96 else lb.smoothstep(r_start, 0.96, t)
        g = g_tip * lb.smoothstep(0.65, 1.0, t)
        b = b_root * (1.0 - lb.smoothstep(0.0, 0.35, t))
        return (r, g, b)
    return fn


def strand(mb, ctrl, r0, slot, bones, n=9, flat=0.44, tip=0.006, power=4.0, segs=7,
           wave=0.0, phase=0.0, wave_freq=2.1, r_start=0.30, g_tip=0.20, up_hint=None, profile="taper"):
    pts = catmull(ctrl, n)
    if wave:
        a = pts[0]
        b = pts[-1]
        axis = (b - a).normalized()
        side = axis.cross(Vector((0.0, 1.0, 0.0)))
        if side.length < 0.1:
            side = Vector((1.0, 0.0, 0.0))
        side.normalize()
        for i in range(1, n):
            t = i / (n - 1)
            pts[i] = pts[i] + side * (wave * math.sin(phase + t * math.pi * wave_freq) * t)
    radii = []
    for i in range(n):
        t = i / (n - 1)
        if profile == "flame":
            # Graceful, lush anime flame-wave: full through the mid-body, tapering fluidly into a curved point.
            val = r0 * (0.88 + 0.36 * math.sin(t * math.pi * 0.9)) * ((1.0 - t) ** 0.68)
        elif profile == "plume":
            # Bushy kitsune/flame tail plume: wraps base tail, swells lushly mid-plume, sweeps to a flame point.
            val = r0 * (0.78 + 0.52 * math.sin(t * math.pi * 0.9)) * ((1.0 - t) ** 0.72)
        else:
            val = r0 * (1.0 - t ** 1.32)
        radii.append(max(tip, val))
    up = Vector(up_hint).normalized() if up_hint is not None else (pts[0] - HC).normalized()
    v0 = mb.begin()
    lb.sweep(mb, pts, radii, slot, segs=segs, flat=flat, caps=(True, True), up=up)
    mb.end(v0, bones, mask=tip_mask(n, segs, r_start=r_start, g_tip=g_tip), power=power)


def torso_pt(th, z, out=0.0):
    """Point on full 360-deg torso surface at azimuth th (0 = -Y front, +pi/2 = +X left)."""
    tz, (rx, ry, rz) = P["torso_z"], P["torso_r"]
    uz = max(-0.96, min(0.96, (z - tz) / rz))
    widen = 1.0 + P["belly"] * max(0.0, -uz)
    rad_scale = math.sqrt(max(0.04, 1.0 - uz * uz))
    x = math.sin(th) * (rx * widen * rad_scale + out)
    y = -math.cos(th) * (ry * widen * rad_scale + out)
    return Vector((x, y, z))


def limb_ring(p0, p1, t0, t1, r_base, turns, n_pts, out=0.011, start_ang=0.0):
    """Spiral ribbon path wrapping around a limb segment p0 -> p1."""
    a = Vector(p0)
    b = Vector(p1)
    axis = (b - a).normalized()
    ref = Vector((0.0, -1.0, 0.0))
    if abs(axis.dot(ref)) > 0.9:
        ref = Vector((1.0, 0.0, 0.0))
    u_vec = (ref - axis * ref.dot(axis)).normalized()
    v_vec = axis.cross(u_vec).normalized()
    pts = []
    for i in range(n_pts):
        f = i / max(1, n_pts - 1)
        t = t0 + (t1 - t0) * f
        c = a.lerp(b, t)
        ang = start_ang + f * turns * 2.0 * math.pi
        rad = r_base + out
        pts.append(c + (u_vec * math.cos(ang) + v_vec * math.sin(ang)) * rad)
    return pts, axis


# ---------------------------------------------------------------------------------------------
# Body + Antenna + Ridged Demon Horns + Fluffy Chest Ruff + Flame-Tipped Tail
# ---------------------------------------------------------------------------------------------
def build_body(mats, col, rig):
    mb = lb.MeshBuilder("body", mats)

    def fur_mask(co, i, n):
        # Jagged organic edge noise for plush markings
        jag = 0.022 * math.sin(co.x * 38.0 + co.y * 29.0) + 0.012 * math.cos(co.z * 44.0)
        r = 0.0
        # 1) Viewer's left leg (-X, right leg of character): BLACK BOOT up to mid-thigh/knee
        if co.x < -0.015 and co.z < 0.295 + jag:
            r = max(r, lb.smoothstep(0.295 + jag, 0.245 + jag, co.z))
        # 2) Viewer's right hand/wrist (+X, left paw of character): BLACK GLOVE
        if co.x > 0.30 and co.z < 0.56 + jag:
            glove_d = (co.x - 0.345) * 1.15 - (co.z - 0.50) * 0.65
            r = max(r, lb.smoothstep(-0.02 + jag * 0.6, 0.045 + jag * 0.6, glove_d))
        # 3) Black hip/side patch on viewer's right waist (+X)
        hip_p = Vector((0.185, -0.04, 0.39))
        d_hip = (co - hip_p).length
        r = max(r, lb.smoothstep(0.115 + jag * 0.5, 0.070 + jag * 0.5, d_hip))
        # 4) Black throat / upper chest fur patch under the chin
        if co.z > 0.65 and co.z < 0.85 and co.y < 0.06 and abs(co.x) < 0.15:
            chest_d = ((co.x / 0.125) ** 2 + ((co.z - 0.745) / 0.088) ** 2) ** 0.5
            r = max(r, lb.smoothstep(1.08 + jag * 2.0, 0.72 + jag * 2.0, chest_d))
        # 5) Subtle dark inner-ear shadow / tiny dark paw tips on viewer's left hand
        if co.x < -0.39 and co.z < 0.425:
            r = max(r, lb.smoothstep(0.425, 0.375, co.z) * 0.55)
        # Subtle ember specks on crimson fur
        g = 0.55 if (r < 0.3 and (i * 2654435761) % 131 < 2) else 0.0
        return (r, g, 0.0)

    lb.build_base_body(mb, P, fur_mask=fur_mask)

    # Fluffy black chest ruff tufts right under the chin (matches art's spiky dark neck fur!)
    for k in range(5):
        u = -1.0 + 2.0 * k / 4.0
        root = Vector((u * 0.065, -0.145 + abs(u) * 0.025, 0.755 - abs(u) * 0.015))
        tip = root + Vector((u * 0.032, -0.028, -0.088 + abs(u) * 0.025))
        mid = root.lerp(tip, 0.52) + Vector((u * 0.01, -0.018, 0.0))
        v0 = mb.begin()
        lb.sweep(mb, [root, mid, tip], [0.030, 0.020, 0.004], "fur2", segs=6, flat=0.55, caps=(True, True))
        mb.end(v0, ["chest", "neck"], power=4.0)

    # Glowing red RING antenna (Po's signature circle on a short stem)
    crown = P["head_z"] + P["head_r"][2]
    v0 = mb.begin()
    lb.sweep(
        mb,
        [(0.0, 0.0, crown - 0.025), (0.0, 0.0, crown + 0.045), (0.0, 0.0, crown + 0.105)],
        [0.018, 0.015, 0.014],
        "glow",
        segs=8,
        caps=(True, True),
    )
    mb.end(v0, ["ant_1"], power=4.0)

    ring_r = 0.078
    ring_cz = crown + 0.105 + ring_r - 0.008
    ring_pts = []
    n_ring = 22
    for k in range(n_ring + 1):
        a = 2.0 * math.pi * k / n_ring
        ring_pts.append((math.sin(a) * ring_r, 0.0, ring_cz - math.cos(a) * ring_r))
    v0 = mb.begin()
    lb.sweep(mb, ring_pts, 0.0165, "glow", segs=6, caps=(False, False), up=(0.0, -1.0, 0.0))
    mb.end(v0, ["ant_2"], power=4.0)

    # Curved ridged dark demon horns (rigid on head, framing the red ring antenna)
    for sign in (1.0, -1.0):
        horn_ctrl = [
            (sign * 0.105, -0.015, crown - 0.045),
            (sign * 0.168, -0.012, crown + 0.035),
            (sign * 0.195, -0.004, crown + 0.125),
            (sign * 0.170, -0.008, crown + 0.210),
            (sign * 0.135, -0.018, crown + 0.275),
        ]
        n_h = 14
        pts = catmull(horn_ctrl, n_h)
        radii = []
        for i in range(n_h):
            t = i / (n_h - 1)
            base_r = max(0.004, 0.046 * (1.0 - t ** 1.15))
            # Ridged demon horn rings (stronger in lower 75%)
            ridge = 1.0 + 0.13 * math.sin(t * 7.5 * 2.0 * math.pi) * (1.0 - 0.7 * t)
            radii.append(base_r * ridge)

        def horn_mask(co, i, n, n_h=n_h):
            ring = min(n_h - 1, i // 8)
            t = ring / max(1, n_h - 1)
            # Crevice darkening in ridge troughs + subtle warm base shading
            crev = max(0.0, -math.sin(t * 7.5 * 2.0 * math.pi)) * 0.75 * (1.0 - 0.6 * t)
            return (t * 0.35, 0.0, crev)

        v0 = mb.begin()
        lb.sweep(mb, pts, radii, "dark", segs=8, flat=0.92, caps=(True, True), up=(0.0, -1.0, 0.0))
        mb.end(v0, "head", mask=horn_mask)

    # Lush fiery flame-tipped tail seamlessly enveloping P["tail"] and sweeping beside right leg (+X)
    tail_bones = ["hips", "tail_1", "tail_2", "tail_3"]
    t_pts = P["tail"]
    flame_main = [
        t_pts[0],
        t_pts[1],
        t_pts[2],
        (0.40, 0.09, 0.28),
        (0.49, 0.05, 0.46),
    ]
    strand(mb, flame_main, 0.098, "hair", tail_bones, n=9, flat=0.88, tip=0.009, segs=7,
           wave=0.0, phase=0.0, r_start=0.34, g_tip=0.0, up_hint=(0.0, -1.0, 0.0), profile="plume")
    # Two broad overlapping flame-wave tongues curling up off the lush tail body
    tail_plumes = [
        ([(0.22, 0.17, 0.24), (0.35, 0.13, 0.16), (0.48, 0.08, 0.21), (0.56, 0.05, 0.36)], 0.072, 0.26),
        ([(0.27, 0.16, 0.24), (0.39, 0.11, 0.27), (0.46, 0.07, 0.39), (0.44, 0.06, 0.53)], 0.062, 0.34),
    ]
    for idx, (ctrl, rad, r_st) in enumerate(tail_plumes):
        strand(mb, ctrl, rad, "hair", tail_bones, n=7, flat=0.55, tip=0.008, segs=6,
               wave=0.012, phase=idx * 1.5, r_start=r_st, g_tip=0.0, up_hint=(0.0, -1.0, 0.0), profile="flame")

    return mb.finish(col, rig)


# ---------------------------------------------------------------------------------------------
# Wild Fiery Hair (red -> glowing orange tips, spiky crown + pointed bangs + huge flame mane)
# ---------------------------------------------------------------------------------------------
def build_hair(mats, col, rig):
    """Wild fiery mane (art: red roots -> orange tips, wider than the shoulders, billowing behind arms).
    Lush flame-tapered clumps (no thin spikes); short cheek curls leave the high collar & clasps clear."""
    mb = lb.MeshBuilder("hair", mats)
    hz, (rx, ry, rz) = P["head_z"], P["head_r"]
    bm = mb.bm

    # 1) Hood shell with a face window (the clumps below hide its edges).
    v0 = mb.begin()
    before = set(bm.faces)
    lb.ellipsoid(mb, (0.0, 0.02, hz + 0.02), (rx * 1.1, ry * 1.1, rz * 1.09), "hair", segs=22, rings=13)
    kill = []
    for f in bm.faces:
        if f in before:
            continue
        c = f.calc_center_median()
        if c.y < -ry * 0.28 and c.z < hz + rz * 0.54 and abs(c.x) < rx * 0.88:
            kill.append(f)
        elif c.z < hz - rz * 0.5 and c.y < ry * 0.35:
            kill.append(f)
    bmesh.ops.delete(bm, geom=kill, context="FACES")
    mb.end(v0, "head", mask=lambda co, i, n: (0.0, 0.0, 0.15))

    def hs(x, z, out):
        return lb.head_surface(P, x, z, out=out)

    # 2) Wild crimson crown tufts between the horns around the antenna stick (pure crimson, no yellow bulb).
    for ang, lean, ln in ((0.2, 0.25, 0.11), (-0.45, -0.35, 0.105), (1.05, 0.55, 0.10),
                          (-1.05, -0.55, 0.10), (2.3, 0.75, 0.09), (-2.3, -0.75, 0.09)):
        root = HC + Vector((math.sin(ang) * 0.068, -math.cos(ang) * 0.068 + 0.015, rz * 1.01))
        d = Vector((math.sin(ang) * 0.60 + lean * 0.35, -math.cos(ang) * 0.55, 0.76)).normalized()
        ctrl = [root, root + d * ln * 0.55 + Vector((0.0, 0.0, 0.01)), root + d * ln + Vector((lean * 0.035, 0.0, -0.015))]
        strand(mb, ctrl, 0.052, "hair", "head", n=5, flat=0.38, tip=0.007, segs=6, r_start=1.05, g_tip=0.0,
               profile="flame")

    # 3) Fuller layered crimson bangs over the forehead (central V-lock between eyes, soft side sweeps).
    front = ["head", "hair_f_1", "hair_f_2"]
    bangs = [
        # (root x, tip x, tip z offset from hz, radius)
        (0.0, 0.014, 0.02, 0.068),
        (0.075, 0.115, 0.075, 0.074),
        (-0.075, -0.11, 0.08, 0.074),
        (0.15, 0.215, 0.025, 0.078),
        (-0.15, -0.22, 0.02, 0.078),
        (-0.03, 0.055, 0.11, 0.058),
    ]
    for x0, x1, tz, rad in bangs:
        root = hs(x0 * 0.72, hz + rz * 0.87, 0.032)
        mid = hs((x0 + x1) * 0.52, hz + 0.165 + tz * 0.25, 0.052)
        tip = hs(x1, hz + tz, 0.03)
        strand(mb, [root, mid, tip], rad, "hair", front, n=6, flat=0.32, tip=0.008, segs=6, r_start=0.80, g_tip=0.0,
               profile="flame")

    for sign, s in ((1.0, "l"), (-1.0, "r")):
        chain = ["head", "hair_%s_1" % s, "hair_%s_2" % s, "hair_%s_3" % s]
        sx = sign

        # 4) Sleek wavy cheek curl hugging the jaw -> collarbone clasp (leaves the high vampire collar open!).
        cheek_ctrl = [
            (rx * 0.84, -ry * 0.50, hz + 0.08),
            (rx * 0.90, -ry * 0.58, hz - 0.06),
            (rx * 0.70, -ry * 0.66, hz - 0.20),
            (rx * 0.62, -ry * 0.64, hz - 0.30),
            (rx * 0.78, -ry * 0.58, hz - 0.36),
        ]
        strand(mb, [Vector((p[0] * sx, p[1], p[2])) for p in cheek_ctrl], 0.066, "hair", chain[:3], n=8,
               flat=0.38, tip=0.008, wave=0.010, phase=0.5, segs=6, r_start=0.52, g_tip=0.0,
               up_hint=(0.35 * sx, -1.0, 0.0), profile="flame")

        # 5) Big billowing fiery side mane BEHIND the vampire collar (y >= 0.08), flowing flame-wave S-curves.
        mane = [
            # Upper flare right under the ear
            ([(rx * 0.92, 0.08, hz + 0.13), (0.37, 0.09, hz + 0.07), (0.49, 0.10, hz + 0.01),
              (0.58, 0.09, hz + 0.05)], 0.078),
            # Upper-mid sweeping wave
            ([(rx * 0.94, 0.10, hz + 0.06), (0.41, 0.12, hz - 0.05), (0.55, 0.12, hz - 0.16),
              (0.67, 0.11, hz - 0.18), (0.75, 0.09, hz - 0.09)], 0.108),
            # Main wide shoulder-level fiery wave
            ([(rx * 0.90, 0.13, hz + 0.01), (0.41, 0.14, hz - 0.16), (0.56, 0.14, hz - 0.31),
              (0.66, 0.12, hz - 0.38), (0.74, 0.10, hz - 0.32)], 0.116),
            # Lower curling wave behind forearm/elbow
            ([(rx * 0.84, 0.16, hz - 0.04), (0.37, 0.16, hz - 0.25), (0.49, 0.15, hz - 0.44),
              (0.58, 0.13, hz - 0.56), (0.67, 0.11, hz - 0.52)], 0.112),
            # Inner cascading flame wave bridging toward back mane & waist
            ([(rx * 0.72, 0.19, hz - 0.06), (0.31, 0.18, hz - 0.30), (0.40, 0.17, hz - 0.50),
              (0.47, 0.14, hz - 0.64), (0.56, 0.12, hz - 0.62)], 0.102),
        ]
        for k, (ctrl, rad) in enumerate(mane):
            pts = [Vector((p[0] * sx, p[1], p[2])) for p in ctrl]
            strand(mb, pts, rad, "hair", chain + ["hair_b_2", "hair_b_3"], n=8, flat=0.33, tip=0.008, wave=0.022,
                   phase=k * 1.2 + (0.6 if sign < 0 else 0.0), segs=6, r_start=0.45, g_tip=0.0,
                   up_hint=(0.20 * sx, -1.0, 0.08), profile="flame")

    # 6) Voluminous back mane fanning behind neck/back over the cape.
    back = ["head", "hair_b_1", "hair_b_2", "hair_b_3", "hair_b_4"]
    n_back = 6
    for k in range(n_back):
        u = -1.0 + 2.0 * k / (n_back - 1)
        ang = math.pi + u * 0.96
        root = Vector((math.sin(ang) * rx * 0.95, -math.cos(ang) * ry * 0.95, hz + 0.1 + 0.04 * math.cos(u * 1.5)))
        spread = u * 0.40
        length = 0.70 - abs(u) * 0.10 + rng.uniform(-0.025, 0.025)
        ctrl = [
            root,
            root + Vector((spread * 0.3, 0.14, -length * 0.24)),
            root + Vector((spread * 0.7, 0.21, -length * 0.56)),
            root + Vector((spread * 1.0, 0.21, -length * 0.86)),
            root + Vector((spread * 1.22 + u * 0.05, 0.17, -length + 0.05 * abs(u))),
        ]
        strand(mb, ctrl, 0.125 - abs(u) * 0.018, "hair", back, n=8, flat=0.40, tip=0.014,
               wave=0.032, phase=k * 0.95, segs=6, r_start=0.48, g_tip=0.0, profile="flame")

    return mb.finish(col, rig)


# ---------------------------------------------------------------------------------------------
# Huge Sweeping Bat Wings with Dark Finger Struts & Scalloped Flame-Pattern Membranes
# ---------------------------------------------------------------------------------------------
def _sample_sub(points, n, t0=0.0, t1=1.0):
    dense = catmull(points, 33)
    out = []
    for i in range(n):
        f = t0 + (t1 - t0) * i / max(1, n - 1)
        idx = f * (len(dense) - 1)
        k = min(len(dense) - 2, int(idx))
        out.append(dense[k].lerp(dense[k + 1], idx - k))
    return out


def _add_membrane_panel(mb, curve_a, curve_b, bones, scallop_depth, phase, thick=0.0085, nu=7, nv=8):
    """Closed double-sided curved bat-wing membrane bay between two finger curves with flame Col.R.
    Starts slightly past shared apexes (hidden inside the wrist tube) so no zero-area quads occur."""
    bm = mb.bm
    mi = mb.slot("membrane")
    t0 = 0.055 if (Vector(curve_a[0]) - Vector(curve_b[0])).length < 0.012 else 0.0
    t1 = 0.945 if (Vector(curve_a[-1]) - Vector(curve_b[-1])).length < 0.012 else 1.0
    ca = _sample_sub(curve_a, nv, t0, t1)
    cb = _sample_sub(curve_b, nv, t0, t1)

    # Precompute surface positions and front/back normals
    pos_grid = []
    for j in range(nv):
        v = j / (nv - 1)
        row = []
        pa = ca[j]
        pb = cb[j]
        for i in range(nu):
            u = i / (nu - 1)
            # Base bilinear interpolation between the two finger curves
            p = pa.lerp(pb, u)
            # Deep bat-wing scallop pulling the trailing edge UP (along +Z / inward toward wrist)
            arch = math.sin(u * math.pi)
            scallop = scallop_depth * arch * (v ** 1.65)
            # Slight aerodynamic billow backward (+Y) in the middle of the bay
            billow = 0.028 * arch * math.sin(v * math.pi)
            p = p + Vector((0.0, billow, scallop))
            row.append(p)
        pos_grid.append(row)

    v0 = mb.begin()
    front = []
    back = []
    uv_coords = []
    for j in range(nv):
        rf, rb = [], []
        for i in range(nu):
            p = pos_grid[j][i]
            # Approximate local normal from grid neighbors
            i0, i1 = max(0, i - 1), min(nu - 1, i + 1)
            j0, j1 = max(0, j - 1), min(nv - 1, j + 1)
            du = pos_grid[j][i1] - pos_grid[j][i0]
            dv = pos_grid[j1][i] - pos_grid[j0][i]
            nrm = du.cross(dv)
            if nrm.length < 1e-6:
                nrm = Vector((0.0, -1.0, 0.0))
            else:
                nrm.normalize()
                if nrm.y > 0.0:
                    nrm = -nrm  # keep front pointing toward -Y
            rf.append(bm.verts.new(p + nrm * (thick * 0.5)))
            rb.append(bm.verts.new(p - nrm * (thick * 0.5)))
            uv_coords.append((i / (nu - 1), j / (nv - 1)))
            uv_coords.append((i / (nu - 1), j / (nv - 1)))
        front.append(rf)
        back.append(rb)

    # Front & back faces
    for j in range(nv - 1):
        for i in range(nu - 1):
            bm.faces.new((front[j][i], front[j + 1][i], front[j + 1][i + 1], front[j][i + 1])).material_index = mi
            bm.faces.new((back[j][i], back[j][i + 1], back[j + 1][i + 1], back[j + 1][i])).material_index = mi
    # Seal all 4 perimeter edges for watertight outward normals in Godot
    for j in range(nv - 1):
        bm.faces.new((front[j][0], back[j][0], back[j + 1][0], front[j + 1][0])).material_index = mi
        bm.faces.new((front[j][-1], front[j + 1][-1], back[j + 1][-1], back[j][-1])).material_index = mi
    for i in range(nu - 1):
        bm.faces.new((front[0][i], front[0][i + 1], back[0][i + 1], back[0][i])).material_index = mi
        bm.faces.new((front[-1][i], back[-1][i], back[-1][i + 1], front[-1][i + 1])).material_index = mi

    # Crisp procedural flame tongues rising up from the scalloped bottom edge via Col.R + Col.G!
    def flame_mask(co, idx, n_tot, uvs=uv_coords, ph=phase):
        u, v = uvs[min(idx, len(uvs) - 1)]
        # Multi-harmonic flame tongue height profile along the bay width
        tongue = (
            0.42
            + 0.26 * math.sin(u * math.pi * 2.5 + ph)
            + 0.14 * math.sin(u * math.pi * 5.4 + ph * 1.7)
            + 0.07 * math.cos(u * math.pi * 8.0 - ph)
        )
        # v=1 is bottom edge, v=0 is top arm; flames lick upward from v=1 toward v=0.22
        edge_dist = v - (1.0 - tongue)
        r = lb.smoothstep(-0.04, 0.09, edge_dist)
        # Sparse ember specks inside the flames only (Col.G = sparkle; a broad G washes the membrane pink)
        g = 0.7 if (edge_dist > 0.12 and (idx * 2654435761) % 41 == 0) else 0.0
        # Dark crevice shadow near top wing arm root
        b = (1.0 - lb.smoothstep(0.0, 0.38, v)) * 0.65
        return (r, g, b)

    mb.end(v0, bones, mask=flame_mask, power=3.2)


def build_wings(mats, col, rig):
    mb = lb.MeshBuilder("wings", mats)
    for sign, s in ((1.0, "l"), (-1.0, "r")):
        def m(p):
            return (p[0] * sign, p[1], p[2])

        arm_bones = ["chest", "wing_%s_1" % s, "wing_%s_2" % s, "wing_%s_3" % s]
        all_wing_bones = list(arm_bones)
        for fname, _ in WING_FINGERS:
            all_wing_bones.extend(["wing_%s_%s_1" % (s, fname), "wing_%s_%s_2" % (s, fname)])

        # Full leading-edge bat wing arm from back shoulder -> elbow -> high wrist apex -> outer tip
        lead_ctrl = [m(p) for p in WING_ARM] + [m(WING_OUTER_TIP)]
        lead_pts = catmull(lead_ctrl, 16)
        lead_radii = [
            max(0.008, 0.036 * (1.0 - 0.72 * (i / 15.0) ** 1.25))
            for i in range(16)
        ]
        v0 = mb.begin()
        lb.sweep(mb, lead_pts, lead_radii, "dark", segs=6, caps=(True, True), up=(0.0, -1.0, 0.0))
        mb.end(v0, arm_bones, power=3.8)

        # Sharp curved thumb-claw spike rising at the high wrist apex (iconic demon bat wing!)
        apex = Vector(m(WING_ARM[2]))
        claw_ctrl = [
            apex + Vector((-0.015 * sign, -0.005, -0.01)),
            apex + Vector((-0.042 * sign, -0.020, 0.068)),
            apex + Vector((-0.072 * sign, -0.032, 0.132)),
        ]
        v0 = mb.begin()
        lb.sweep(mb, catmull(claw_ctrl, 8), [0.028, 0.024, 0.020, 0.016, 0.013, 0.010, 0.006, 0.003],
                 "dark", segs=7, caps=(True, True))
        mb.end(v0, ["wing_%s_2" % s], power=4.0)

        # 3 dark bony finger struts radiating downward from the wrist apex
        finger_curves = []
        for fname, pts in WING_FINGERS:
            f_ctrl = [m(p) for p in pts]
            finger_curves.append(f_ctrl)
            f_pts = catmull(f_ctrl, 9)
            f_rad = [max(0.006, 0.024 * (1.0 - 0.75 * (i / 8.0))) for i in range(9)]
            fbones = ["wing_%s_2" % s, "wing_%s_%s_1" % (s, fname), "wing_%s_%s_2" % (s, fname)]
            v0 = mb.begin()
            lb.sweep(mb, f_pts, f_rad, "dark", segs=6, caps=(True, True), up=(0.0, -1.0, 0.0))
            mb.end(v0, fbones, power=3.8)

        # Outer leading-edge membrane curve (wrist apex -> outer arch -> outer tip)
        outer_curve = [m(WING_ARM[2]), m(WING_ARM[3]), m(WING_OUTER_TIP)]
        # Inner body anchor curve (from upper arm down along shoulder/back)
        inner_top = [m(WING_ARM[2]), m(WING_ARM[1]), m(WING_ARM[0])]
        body_anchor = [m(p) for p in WING_BODY_ANCHOR]

        # 4 scalloped flame-pattern membrane bays per wing:
        # Bay 0: outer leading edge <-> finger 1 (widest outer bay)
        _add_membrane_panel(
            mb, outer_curve, finger_curves[0],
            ["wing_%s_2" % s, "wing_%s_3" % s, "wing_%s_f1_1" % s, "wing_%s_f1_2" % s],
            scallop_depth=0.15, phase=0.5,
        )
        # Bay 1: finger 1 <-> finger 2
        _add_membrane_panel(
            mb, finger_curves[0], finger_curves[1],
            ["wing_%s_2" % s, "wing_%s_f1_1" % s, "wing_%s_f1_2" % s, "wing_%s_f2_1" % s, "wing_%s_f2_2" % s],
            scallop_depth=0.13, phase=1.8,
        )
        # Bay 2: finger 2 <-> finger 3
        _add_membrane_panel(
            mb, finger_curves[1], finger_curves[2],
            ["wing_%s_2" % s, "wing_%s_f2_1" % s, "wing_%s_f2_2" % s, "wing_%s_f3_1" % s, "wing_%s_f3_2" % s],
            scallop_depth=0.12, phase=3.1,
        )
        # Bay 3: finger 3 <-> upper-arm / back attachment
        _add_membrane_panel(
            mb, finger_curves[2], body_anchor,
            ["chest", "wing_%s_1" % s, "wing_%s_2" % s, "wing_%s_f3_1" % s, "wing_%s_f3_2" % s],
            scallop_depth=0.1, phase=4.3,
        )
        # Small upper patagium membrane filling between arm shoulder-elbow-wrist and finger 3
        _add_membrane_panel(
            mb, inner_top, [m(WING_ARM[2]), m((0.34, 0.26, 1.16)), m(WING_BODY_ANCHOR[0])],
            ["chest", "wing_%s_1" % s, "wing_%s_2" % s],
            scallop_depth=0.04, phase=2.2, nu=5, nv=5,
        )

    return mb.finish(col, rig)


# ---------------------------------------------------------------------------------------------
# Black High-Collar Ragged Cape (cape black outside, cape2 dark red inside, torn hem + gold clasp)
# ---------------------------------------------------------------------------------------------
def build_cape(mats, col, rig):
    mb = lb.MeshBuilder("cape", mats)
    bm = mb.bm
    mi_out = mb.slot("cape")
    mi_in = mb.slot("cape2")

    # 1) Main wide ragged/tattered cape opening wide behind hips so dark-red cape2 lining shows boldly
    nu, nv = 19, 9
    th0, th1 = math.radians(-82.0), math.radians(82.0)
    z_top = 0.775

    def tatter_z(u):
        # Asymmetric torn bat-like jagged tatters along the hem (deep notches + sharp outer points)
        w1 = 0.105 * abs(math.sin(u * math.pi * 5.0))
        w2 = 0.050 * math.sin(u * math.pi * 10.0 + 0.5)
        side_flare = -0.085 * ((2.0 * u - 1.0) ** 2)
        return 0.095 + w1 + w2 + side_flare

    def pos(i, j, off):
        u = i / (nu - 1)
        v = j / (nv - 1)
        # Wide open bat-cloak arch so the dark-red cape2 inner lining faces forward & catches light!
        wrap = 1.0 + 0.07 * (v ** 1.15)
        th = (th0 + (th1 - th0) * u) * wrap
        zb = tatter_z(u)
        z = z_top + (zb - z_top) * v
        fold = 0.038 * math.sin(th * 6.5 + 0.3) * (v ** 1.05)
        rx_c = 0.19 + 0.65 * (v ** 0.82) + fold
        ry_c = 0.13 + 0.15 * (v ** 0.90) + fold * 0.45
        cy = 0.05 + 0.11 * v
        return Vector((math.sin(th) * (rx_c + off), cy + math.cos(th) * (ry_c + off), z))

    outer, inner = [], []
    v0 = mb.begin()
    for j in range(nv):
        outer.append([bm.verts.new(pos(i, j, 0.007)) for i in range(nu)])
        inner.append([bm.verts.new(pos(i, j, -0.007)) for i in range(nu)])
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

    def cape_mask(co, idx, n_tot):
        # Darkened tattered tips & fold shadows (on cape2, Col.R mixes toward near-black cape)
        r = lb.smoothstep(0.26, 0.05, co.z) * 0.32 + lb.smoothstep(0.55, 0.80, abs(co.x)) * 0.25
        b = lb.smoothstep(0.74, 0.50, co.z) * 0.28
        return (r, 0.0, b)

    cape_bones = [
        "chest", "cape_l_1", "cape_l_2", "cape_l_3",
        "cape_c_1", "cape_c_2", "cape_c_3",
        "cape_r_1", "cape_r_2", "cape_r_3",
    ]
    mb.end(v0, cape_bones, mask=cape_mask, power=3.8)

    # 2) Dramatic HIGH RAGGED VAMPIRE COLLAR (black cape outside, dark-red cape2 inside, framing jaw!)
    nc_u, nc_v = 15, 5
    c_out, c_in = [], []

    def col_pos(i, j, off):
        u = i / (nc_u - 1)
        v = j / (nc_v - 1)  # 0 = neck/shoulder base, 1 = high flared jagged rim
        # Open Dracula collar (±86°) flat enough in Y so the dark-red cape2 lining faces forward cleanly!
        th = math.radians(-86.0 + 172.0 * u)
        # Bold pointed bat-collar peaks flanking the cheeks between cheek curl & mane
        side_peak = 0.095 * math.exp(-((abs(2.0 * u - 1.0) - 0.84) / 0.26) ** 2)
        ragged = 0.016 * math.sin(u * math.pi * 7.0) * (v ** 1.4)
        h = (0.145 + side_peak + ragged) * v
        z = 0.755 + h
        rx_c = 0.175 + 0.215 * (v ** 1.0)
        ry_c = 0.115 + 0.015 * v
        cy_c = 0.055 - 0.01 * v
        return Vector((math.sin(th) * (rx_c + off), cy_c + math.cos(th) * (ry_c + off), z))

    v0 = mb.begin()
    for j in range(nc_v):
        c_out.append([bm.verts.new(col_pos(i, j, 0.007)) for i in range(nc_u)])
        c_in.append([bm.verts.new(col_pos(i, j, -0.007)) for i in range(nc_u)])
    for j in range(nc_v - 1):
        for i in range(nc_u - 1):
            bm.faces.new((c_out[j][i], c_out[j][i + 1], c_out[j + 1][i + 1], c_out[j + 1][i])).material_index = mi_out
            bm.faces.new((c_in[j][i], c_in[j + 1][i], c_in[j + 1][i + 1], c_in[j][i + 1])).material_index = mi_in
    for j in range(nc_v - 1):
        bm.faces.new((c_out[j][0], c_out[j + 1][0], c_in[j + 1][0], c_in[j][0])).material_index = mi_out
        bm.faces.new((c_out[j][-1], c_in[j][-1], c_in[j + 1][-1], c_out[j + 1][-1])).material_index = mi_out
    for i in range(nc_u - 1):
        bm.faces.new((c_out[-1][i], c_out[-1][i + 1], c_in[-1][i + 1], c_in[-1][i])).material_index = mi_out
        bm.faces.new((c_out[0][i], c_in[0][i], c_in[0][i + 1], c_out[0][i + 1])).material_index = mi_out
    mb.end(v0, ["chest", "neck"], power=4.5)

    # 2b) Black shoulder mantle caps draping over the tops of both shoulders (above the white arm wraps)
    for sign, s in ((1.0, "l"), (-1.0, "r")):
        sh = Vector((P["shoulder"][0] * sign, P["shoulder"][1], P["shoulder"][2]))
        m_pts = [
            Vector((0.10 * sign, -0.11, 0.775)),
            sh + Vector((0.02 * sign, -0.04, 0.068)),
            sh + Vector((0.08 * sign, 0.03, 0.035)),
            Vector((0.17 * sign, 0.14, 0.76)),
        ]
        v0 = mb.begin()
        lb.card(mb, m_pts, [0.055, 0.088, 0.082, 0.06], "cape", thick=0.011,
                side=(0.0, 0.0, 1.0), across=2, bend=-0.18)
        mb.end(v0, ["chest", "shoulder_" + s, "arm_" + s], power=4.0)

    # 3) Gold clasp button (viewer's left chest) + gold chain across dark chest ruff (from art!)
    v0 = mb.begin()
    clasp_l = Vector((-0.115, -0.145, 0.725))
    clasp_r = Vector((0.115, -0.145, 0.725))
    lb.disc(mb, clasp_l, (-0.35, -1.0, 0.15), 0.022, 0.022, "gold", segs=12, depth=0.008)
    lb.disc(mb, clasp_r, (0.35, -1.0, 0.15), 0.017, 0.017, "gold", segs=10, depth=0.007)
    chain_pts = []
    for k in range(11):
        u = k / 10.0
        th = math.radians(-38.0 + 76.0 * u)
        sag = -0.038 * math.sin(u * math.pi)
        p = torso_pt(th, 0.725 + sag, out=0.016)
        chain_pts.append(p)
    lb.sweep(mb, chain_pts, 0.0075, "gold", segs=6, caps=(True, True))
    mb.end(v0, ["chest", "neck"], power=4.0)

    return mb.finish(col, rig)


# ---------------------------------------------------------------------------------------------
# White Mummy Bandages (diagonal torso X-wrap, arms, legs + loose fluttering tails on band_* chains)
# ---------------------------------------------------------------------------------------------
def _wrap_ribbon(mb, pts, width, bones, side_vec=None, thick=0.0075, power=4.5):
    """Closed-thickness bandage strip with subtle edge crevice shading."""
    n = len(pts)

    def bmask(co, idx, n_tot):
        # Slight crevice shadow along the very edges of each ribbon so wraps pop cleanly
        across = 3
        col_i = (idx // 2) % across
        b = 0.35 if col_i in (0, across - 1) else 0.0
        return (0.0, 0.0, b)

    v0 = mb.begin()
    lb.card(mb, pts, width, "bandage", thick=thick, side=side_vec, across=3, bend=0.05)
    mb.end(v0, bones, mask=bmask, power=power)


def _plane_torso(zc, k, th0, th1, n, out):
    """Band wrapped around the torso along the tilted plane z = zc + k * x (a real wrap is planar):
    azimuth th0 -> th1 (degrees, 0 = front). Two bands with opposite k cross in an X on the front."""
    pts = []
    for i in range(n):
        th = math.radians(th0 + (th1 - th0) * i / (n - 1))
        z = zc
        for _it in range(3):
            z = zc + k * torso_pt(th, z, out=out).x
        pts.append(torso_pt(th, z, out=out + 0.004 * abs(math.sin(th))))
    return pts


def _torn_tail(mb, ctrl, width, bones, sway):
    """Loose ragged bandage end: wide ribbon, slight twist, notched tip (two uneven points)."""
    pts = catmull(ctrl, 9)
    widths = [width * (1.0 - 0.25 * (i / 8.0)) for i in range(9)]
    side = []
    for i in range(9):
        f = i / 8.0
        a = sway * f
        side.append(Vector((math.cos(a), -math.sin(a) * 0.4, 0.15 * f)).normalized())
    v0 = mb.begin()
    lb.card(mb, pts, widths, "bandage", thick=0.006, side=side, across=3, bend=0.18)
    mb.end(v0, bones, mask=lambda co, i, n: (0.0, 0.0, 0.2), power=4.0)
    end = pts[-1]
    d = (pts[-1] - pts[-2]).normalized()
    for k, (off, ln) in enumerate(((-0.3, 0.05), (0.32, 0.03))):
        sd = side[-1] * (off * width)
        tip = [end + sd - d * 0.006, end + sd + d * ln * 0.6, end + sd * 1.25 + d * ln]
        v0 = mb.begin()
        lb.card(mb, tip, [width * 0.38, width * 0.26, width * 0.04], "bandage", thick=0.005, side=side[-1], across=2)
        mb.end(v0, bones[-1], mask=lambda co, i, n: (0.0, 0.0, 0.2))


def build_bandages(mats, col, rig):
    """White mummy bandages (art): X across the chest above the screen, a band under the screen,
    diagonal hip/thigh wraps, wraps on the upper arms and the right shin, torn loose ends at the hips."""
    mb = lb.MeshBuilder("bandages", mats)
    torso_bones = ["hips", "spine", "chest"]
    up = (0.0, 0.0, 1.0)

    # 1) Chest X: two long diagonal wraps crossing on the sternum above the belly screen.
    _wrap_ribbon(mb, _plane_torso(0.655, 0.5, -180, 180, 19, 0.014), 0.056, torso_bones, side_vec=up, power=3.0)
    _wrap_ribbon(mb, _plane_torso(0.655, -0.5, -180, 180, 19, 0.021), 0.054, torso_bones, side_vec=up, power=3.0)
    # 2) Band right under the screen, slightly tilted.
    _wrap_ribbon(mb, _plane_torso(0.322, 0.06, -180, 180, 19, 0.016), 0.048, torso_bones, side_vec=up, power=3.0)
    # 3) Diagonal hip wraps (viewer's left hip high -> viewer's right thigh low, and a shorter crossing one).
    _wrap_ribbon(mb, _plane_torso(0.262, -0.32, -105, 95, 13, 0.042), 0.046, ["hips", "thigh_l", "thigh_r"], side_vec=up)
    _wrap_ribbon(mb, _plane_torso(0.258, 0.2, -40, 100, 10, 0.05), 0.04, ["hips", "thigh_l", "thigh_r"], side_vec=up)

    # 4) Loose torn ends hanging from the hip wrap (springs: band_l_*, band_r_*).
    _torn_tail(mb, [BAND_TAIL_R[0], BAND_TAIL_R[1], BAND_TAIL_R[2]], 0.05, ["hips", "band_r_1", "band_r_2"], 0.5)
    _torn_tail(mb, [BAND_TAIL_L[0], BAND_TAIL_L[1], BAND_TAIL_L[2]], 0.044, ["hips", "band_l_1", "band_l_2"], -0.4)

    ar = P["arm_r"]
    for sign, s in ((1.0, "l"), (-1.0, "r")):
        sh = Vector((P["shoulder"][0] * sign, P["shoulder"][1], P["shoulder"][2]))
        el = Vector((P["elbow"][0] * sign, P["elbow"][1], P["elbow"][2]))
        wr = Vector((P["wrist"][0] * sign, P["wrist"][1], P["wrist"][2]))
        bones = ["shoulder_" + s, "arm_" + s, "forearm_" + s]
        # 5) Upper arm: two broad diagonal wraps (the +X forearm is the black glove, left bare).
        pts, ax = limb_ring(sh, el, 0.05, 0.85, ar * 1.03, 1.5, 17, out=0.011, start_ang=0.6 * sign)
        _wrap_ribbon(mb, pts, 0.046, bones, side_vec=ax)
        if sign < 0:
            # Viewer's left forearm: one wrap below the elbow.
            pts, ax = limb_ring(el, wr, 0.15, 0.55, ar * 0.97, 1.0, 12, out=0.011, start_ang=2.0)
            _wrap_ribbon(mb, pts, 0.042, ["arm_r", "forearm_r", "hand_r"], side_vec=ax)

    # 6) Legs: crossing shin wraps + knee band on the red (+X) leg, a thigh band above the black boot.
    lx, lr, hip = P["leg_x"], P["leg_r"], P["hip_z"]
    l_knee = Vector((lx * 1.04, -0.004, hip * 0.55))
    l_ank = Vector((lx * 1.06, 0.0, 0.085))
    pts, ax = limb_ring(l_knee, l_ank, 0.12, 0.88, lr * 0.93, 1.3, 16, out=0.012, start_ang=0.3)
    _wrap_ribbon(mb, pts, 0.044, ["thigh_l", "shin_l", "foot_l"], side_vec=ax)
    pts, ax = limb_ring(l_knee, l_ank, 0.9, 0.3, lr * 0.93, 0.9, 12, out=0.016, start_ang=2.6)
    _wrap_ribbon(mb, pts, 0.04, ["thigh_l", "shin_l", "foot_l"], side_vec=ax)
    r_hip = Vector((-lx, 0.0, hip))
    r_knee = Vector((-lx * 1.04, -0.004, hip * 0.55))
    pts, ax = limb_ring(r_hip, r_knee, 0.62, 0.98, lr * 1.0, 1.0, 12, out=0.012, start_ang=-0.5)
    _wrap_ribbon(mb, pts, 0.042, ["hips", "thigh_r", "shin_r"], side_vec=ax)

    return mb.finish(col, rig)


# ---------------------------------------------------------------------------------------------
# Floating Jack-o'-Lantern Companion ("pumpkin" object parented to bone "pumpkin_1")
# ---------------------------------------------------------------------------------------------
def build_pumpkin(mats, col, rig):
    """Ribbed orange jack-o'-lantern with curved stem, glowing cut-out face & orbiting flame wisps."""
    mb = lb.MeshBuilder("pumpkin", mats)
    c = PUMPKIN_POS
    rx, ry, rz = 0.148, 0.132, 0.118
    tilt = Euler((math.radians(6.0), math.radians(-12.0), math.radians(-14.0)), "XYZ").to_matrix()

    def to_world(local_v):
        return c + (tilt @ Vector(local_v))

    # 1) Ribbed plump pumpkin body (10 vertical lobes + subtle dimple at top/bottom poles)
    n_lobes = 10

    def pump_deform(x, y, z, ux, uy, uz):
        ang = math.atan2(y, x)
        rib = 1.0 + 0.075 * abs(math.cos(ang * n_lobes * 0.5)) * (1.0 - uz * uz * 0.75)
        pole_dimple = 1.0 - 0.14 * (uz ** 4)
        lv = Vector((x * rib, y * rib, z * pole_dimple))
        wv = tilt @ lv
        return (wv.x, wv.y, wv.z)

    def pump_mask(co, i, n):
        lv = tilt.inverted() @ (co - c)
        ang = math.atan2(lv.y, lv.x)
        # Crevice shadow inside pumpkin rib grooves
        groove = 1.0 - abs(math.cos(ang * n_lobes * 0.5))
        # Subtle warm yellow highlight on front face around the glowing carvings
        front_glow = lb.smoothstep(0.02, -0.11, lv.y) * lb.smoothstep(0.11, 0.02, abs(lv.x)) * 0.35
        return (front_glow, front_glow * 0.3, groove * 0.72)

    v0 = mb.begin()
    lb.ellipsoid(mb, c, (rx, ry, rz), "pumpkin", segs=24, rings=12, deform=pump_deform)
    mb.end(v0, "chest", mask=pump_mask)

    # 2) Curved dark pumpkin stem on top
    stem_local = [
        (0.0, 0.0, rz * 0.78),
        (0.012, 0.008, rz * 1.15),
        (0.042, 0.016, rz * 1.44),
        (0.072, 0.018, rz * 1.50),
    ]
    stem_pts = [to_world(p) for p in catmull(stem_local, 8)]
    v0 = mb.begin()
    lb.sweep(mb, stem_pts, [0.026, 0.021, 0.017, 0.015, 0.013, 0.012, 0.011, 0.010],
             "dark", segs=7, caps=(True, True))
    mb.end(v0, "chest")

    # 3) Glowing carved Jack-o'-Lantern face on the front (-Y in local pumpkin space)
    def pump_front(lx, lz, out=0.009):
        a = lx / rx
        b = lz / rz
        ang = math.atan2(-1.0, lx / max(0.001, ry))
        rib = 1.0 + 0.065 * abs(math.cos(ang * n_lobes * 0.5))
        yy = -ry * rib * math.sqrt(max(0.04, 1.0 - a * a - b * b)) - out
        return to_world((lx, yy, lz))

    v0 = mb.begin()
    # Happy-wicked arched crescent eyes (left & right)
    for esign in (1.0, -1.0):
        eye_pts = [
            pump_front(esign * 0.025, 0.012),
            pump_front(esign * 0.052, 0.040),
            pump_front(esign * 0.084, 0.016),
        ]
        lb.sweep(mb, catmull(eye_pts, 6), [0.007, 0.012, 0.014, 0.014, 0.011, 0.006],
                 "glow", segs=6, flat=0.55, caps=(True, True))
    # Triangle nose
    nose_c = pump_front(0.0, -0.004, out=0.007)
    nose_n = (tilt @ Vector((0.0, -1.0, 0.0))).normalized()
    lb.disc(mb, nose_c, nose_n, 0.013, 0.012, "glow", segs=3, depth=0.006, up=tilt @ Vector((0.0, 0.0, 1.0)))

    # Wide jagged jack-o'-lantern grinning mouth (zigzag smile!)
    mouth_local = [
        (-0.082, -0.016),
        (-0.056, -0.048),
        (-0.028, -0.042),
        (0.0, -0.056),
        (0.028, -0.042),
        (0.056, -0.048),
        (0.082, -0.016),
    ]
    mouth_pts = [pump_front(mx, mz, out=0.008) for mx, mz in mouth_local]
    mouth_rad = [0.006, 0.013, 0.014, 0.015, 0.014, 0.013, 0.006]
    lb.sweep(mb, mouth_pts, mouth_rad, "glow", segs=6, flat=0.45, caps=(True, True))
    mb.end(v0, "chest", mask=lambda co, i, n: (0.55, 0.3, 0.0))

    # 4) Orbiting tiny glowing flame wisps around the pumpkin (matches art's floating sparks!)
    wisps = [
        ((-0.15, -0.02, 0.14), 0.020, 0.055),
        ((0.17, -0.01, 0.08), 0.018, 0.050),
        ((0.14, -0.03, -0.10), 0.014, 0.036),
        ((-0.11, -0.04, -0.12), 0.013, 0.032),
    ]
    v0 = mb.begin()
    for off, wr, wh in wisps:
        p0 = to_world(off)
        p1 = p0 + Vector((0.005, 0.0, wh * 0.5))
        p2 = p0 + Vector((-0.004, 0.0, wh))
        lb.sweep(mb, [p0, p1, p2], [wr, wr * 0.72, 0.002], "glow", segs=5, caps=(True, True))
    mb.end(v0, "chest")

    obj = mb.finish(col, rig)
    # Parent as a bone-attached node to "pumpkin_1" (companion spring bone, no skinning).
    obj.modifiers.clear()
    for g in list(obj.vertex_groups):
        obj.vertex_groups.remove(g)
    mw = obj.matrix_world.copy()
    obj.parent = rig
    obj.parent_type = "BONE"
    obj.parent_bone = "pumpkin_1"
    bpy.context.view_layer.update()
    obj.matrix_world = mw
    return obj


# ---------------------------------------------------------------------------------------------
# Bespoke Menacing Confident Idle Pose (stand stance)
# ---------------------------------------------------------------------------------------------
def inferno_idle(P_, default_keys):
    """Confident wide menacing standing idle: subtle chest breathe, cocked head, poised paws."""
    base = lb.merge(
        lb.arm_pose(4, 10, 20, side="l"),
        lb.arm_pose(2, 6, 16, side="r"),
        {
            "spine": (4, -4, 0),
            "chest": (2, -3, 0),
            "head": (-4, 5, -3),
            "thigh_l": (6, 0, 9),
            "shin_l": (-8, 0, 0),
            "foot_l": (3, 0, -4),
            "thigh_r": (-4, 0, -10),
            "shin_r": (-6, 0, 0),
            "foot_r": (3, 0, 4),
        },
    )

    def add(d):
        return lb._rel(base, d)

    return [
        (0, add({})),
        (18, add({"chest": (3, 0, 1.5), "spine": (1.5, 0, 0.8), "head": (-2.5, 3, -1.5),
                  "arm_l": (3, 0, 4), "arm_r": (3, 0, -4), "root_loc": (0.0, 0.007, 0.0)})),
        (36, add({"chest": (-1.5, 0, 0), "head": (1.5, -2, 1), "arm_l": (-2, 0, 1), "arm_r": (-2, 0, -1)})),
        (54, add({"chest": (3, 0, -1.5), "spine": (1.5, 0, -0.8), "head": (-2.5, -3, 1.5),
                  "arm_l": (3, 0, 4), "arm_r": (3, 0, -4), "root_loc": (0.0, 0.007, 0.0)})),
        (72, add({})),
    ]


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    here = os.path.dirname(os.path.abspath(__file__))
    out = argv[0] if argv else os.path.join(here, "..", "..", "..", "assets", "models", "legends", SLUG + ".glb")
    renders = argv[argv.index("--renders") + 1] if "--renders" in argv else None

    col = lb.new_scene()
    rig = lb.build_rig(P, col, extra_bones=extra_bones())
    mats = lb.make_materials(COLORS)
    setup_pumpkin_preview(mats)

    build_body(mats, col, rig)
    build_hair(mats, col, rig)
    build_wings(mats, col, rig)
    build_cape(mats, col, rig)
    build_bandages(mats, col, rig)
    build_pumpkin(mats, col, rig)
    lb.build_face(P, mats, col, rig)
    lb.build_screen(P, mats, col, rig)

    lb.author_clips(rig, P, overrides={"idle": inferno_idle})
    print("LEGEND %s tris: %d bones: %d" % (SLUG, lb.tri_count(col), len(rig.data.bones)))
    bad = 0
    for obj in col.objects:
        if obj.type == "MESH":
            n_bad = sum(1 for p in obj.data.polygons if p.area < 1e-7 or p.normal.length < 0.5)
            bad += n_bad
            print("  part %-14s %6d tris%s" % (
                obj.name,
                sum(len(p.vertices) - 2 for p in obj.data.polygons),
                ("  [DEGEN: %d]" % n_bad) if n_bad else "",
            ))
    print("LEGEND %s degenerate_faces: %d" % (SLUG, bad))

    if renders:
        lb.render_previews(
            "legend_" + SLUG,
            renders,
            col,
            rig,
            P,
            art=os.path.join(here, "..", "..", "..", "assets", "art", SLUG + ".jpg"),
        )

    lb.export_glb(os.path.abspath(out), col)
    print("LEGEND exported:", os.path.abspath(out))


main()
