"""AFK-3 art from the user's Gemini pictures (Downloads/telepuztopia_gacha/originals).

  python -P -E .tools/afk3_assets.py scan <originals> <sheet.png>   R16 pieces numbered on a contact sheet
  python -P -E .tools/afk3_assets.py build <originals> <project>    assets/afk/{valley,ui} and assets/app_icon
  python -P -E .tools/afk3_assets.py variants <project>             only the recoloured pieces (bake_variants)
(-P -E, not -I: numpy and PIL live in the user site that -I hides.)

The R16 kit, the chest and the ribbon are painted on flat green: the green is keyed out (alpha from how much green
outweighs red/blue, colour unmixed from the green), the kit is cut into pieces by empty rows/columns.
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

# R16 pieces in cutting order (top band to bottom, left to right inside a band).
KIT_NAMES = [
    "frame_common", "frame_rare", "frame_epic", "frame_legendary", "frame_supreme",
    "ribbon", "panel_parchment", "plate_winged", "bar_empty", "bar_fill",
    "btn_gold_big", "btn_bronze", "btn_gold", "medal_shield", "medal_helmet", "medal_bag", "medal_star",
    "icon_custard", "icon_exp", "icon_scroll", "icon_star_scroll", "icon_crystal", "star_full", "star_empty",
    "dot_red", "corner_bl", "gem_red", "gem_purple", "gem_blue", "gem_white", "gem_gold", "corner_br",
]
# Longest side of each saved piece (the kit is drawn at 2720 px; UI uses it at 1/2..1/8).
KIT_MAX = {"frame": 360, "ribbon": 640, "panel": 420, "plate": 560, "bar": 560, "btn": 480, "medal": 192,
           "icon": 128, "star": 96, "dot": 64, "corner": 96, "gem": 64}
VALLEY_SIZE = (2400, 1350)


def key_green(img: Image.Image) -> Image.Image:
    a = np.asarray(img.convert("RGB")).astype(np.float32)
    excess = a[..., 1] - np.maximum(a[..., 0], a[..., 2])
    bg_mask = excess > 200.0
    bg = np.median(a[bg_mask], axis=0) if bg_mask.any() else np.array([0.0, 255.0, 0.0], np.float32)
    hi = float(bg[1] - max(bg[0], bg[2])) - 22.0
    lo = 28.0
    alpha = np.clip((hi - excess) / (hi - lo), 0.0, 1.0)
    alpha[alpha < 0.04] = 0.0
    fg = (a - (1.0 - alpha)[..., None] * bg) / np.maximum(alpha, 1e-3)[..., None]
    fg = np.clip(fg, 0.0, 255.0)
    top = np.maximum(fg[..., 0], fg[..., 2])
    fg[..., 1] = np.minimum(fg[..., 1], top + np.where(alpha < 0.98, 0.0, 10.0))
    fg[alpha <= 0.0] = 0.0
    return Image.fromarray(np.dstack([fg, alpha * 255.0]).round().astype(np.uint8), "RGBA")


def _runs(line: np.ndarray, gap: int) -> list:
    idx = np.flatnonzero(line)
    if idx.size == 0:
        return []
    out = []
    start = prev = int(idx[0])
    for i in idx[1:]:
        i = int(i)
        if i - prev > gap:
            out.append((start, prev + 1))
            start = i
        prev = i
    out.append((start, prev + 1))
    return out


def xy_cut(mask: np.ndarray, x0: int, y0: int, x1: int, y1: int, gap: int, horizontal_first: bool = True) -> list:
    sub = mask[y0:y1, x0:x1]
    for axis_rows in ((True, False) if horizontal_first else (False, True)):
        runs = _runs(sub.any(axis=1) if axis_rows else sub.any(axis=0), gap)
        if len(runs) > 1:
            out = []
            for s, e in runs:
                if axis_rows:
                    out += xy_cut(mask, x0, y0 + s, x1, y0 + e, gap, False)
                else:
                    out += xy_cut(mask, x0 + s, y0, x0 + e, y1, gap, True)
            return out
    rows = np.flatnonzero(sub.any(axis=1))
    cols = np.flatnonzero(sub.any(axis=0))
    if rows.size == 0:
        return []
    return [(x0 + int(cols[0]), y0 + int(rows[0]), x0 + int(cols[-1]) + 1, y0 + int(rows[-1]) + 1)]


def kit_pieces(orig: Path) -> tuple:
    keyed = key_green(Image.open(orig / "R16_nabor.jpg"))
    alpha = np.asarray(keyed)[..., 3]
    boxes = xy_cut(alpha > 90, 0, 0, alpha.shape[1], alpha.shape[0], 5)
    boxes = [b for b in boxes if (b[2] - b[0]) * (b[3] - b[1]) >= 900]
    if len(boxes) == len(KIT_NAMES) - 1:
        # The gold gem's glow touches the bottom-right corner ornament under it: split at the faintest row.
        x0, y0, x1, y1 = boxes.pop()
        rows = (alpha[y0:y1, x0:x1] > 90).sum(axis=1)
        mid = (y1 - y0) // 5
        cut = y0 + mid + int(np.argmin(rows[mid:(y1 - y0) * 3 // 5]))
        boxes += [xy_cut(alpha > 90, x0, y0, x1, cut, 5)[0], xy_cut(alpha > 90, x0, cut, x1, y1, 5)[0]]
    return keyed, boxes


def empty_medal(medal: Image.Image) -> Image.Image:
    """The kit medallion with its painted icon replaced by the bare purple face (for our own icons)."""
    a = np.asarray(medal).astype(np.float32)
    h, w = a.shape[:2]
    cx, cy = w * 0.5, h * 0.5
    # Inner face radius: walk right from the centre past the icon until the gold ring starts.
    row = a[int(cy)]
    gold = (row[:, 0] > 150) & (row[:, 1] > 105) & (row[:, 2] < 110) & (row[:, 3] > 200)
    purple = (row[:, 2] > row[:, 1]) & (row[:, 0] < 170) & (row[:, 3] > 200)
    x = int(cx)
    while x < w - 1 and not purple[x]:
        x += 1
    while x < w - 1 and not gold[x]:
        x += 1
    r = (x - cx) - 1.5
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    d = np.sqrt((xx - cx) ** 2 + (yy - cy) ** 2) / r
    inner = np.array([118.0, 86.0, 146.0])
    outer = np.array([58.0, 38.0, 82.0])
    t = np.clip(d, 0.0, 1.0)[..., None] ** 1.6
    face = inner * (1.0 - t) + outer * t
    k = np.clip((1.0 - d) * r / 1.5, 0.0, 1.0)[..., None]
    a[..., :3] = a[..., :3] * (1.0 - k) + face * k
    return Image.fromarray(a.round().astype(np.uint8), "RGBA")


def round_crop(img: Image.Image, box: tuple, size: int) -> Image.Image:
    sq = img.crop(box).convert("RGBA").resize((size, size), Image.LANCZOS)
    mask = Image.new("L", (size * 4, size * 4), 0)
    ImageDraw.Draw(mask).ellipse((0, 0, size * 4 - 1, size * 4 - 1), fill=255)
    sq.putalpha(mask.resize((size, size), Image.LANCZOS))
    return sq


def trim(img: Image.Image, pad: int = 2) -> Image.Image:
    bbox = img.getchannel("A").point(lambda v: 255 if v > 8 else 0).getbbox()
    if bbox is None:
        return img
    x0, y0, x1, y1 = bbox
    return img.crop((max(0, x0 - pad), max(0, y0 - pad), min(img.width, x1 + pad), min(img.height, y1 + pad)))


def fit(img: Image.Image, longest: int) -> Image.Image:
    k = longest / max(img.size)
    if k >= 1.0:
        return img
    return img.resize((max(1, round(img.width * k)), max(1, round(img.height * k))), Image.LANCZOS)


def scan(orig: Path, sheet: Path) -> None:
    keyed, boxes = kit_pieces(orig)
    cell = 200
    cols = 8
    rows = (len(boxes) + cols - 1) // cols
    out = Image.new("RGBA", (cols * cell, rows * cell), (60, 60, 70, 255))
    checker = Image.new("RGBA", (cell, cell), (90, 90, 100, 255))
    d = ImageDraw.Draw(checker)
    for y in range(0, cell, 20):
        for x in range(0, cell, 20):
            if (x + y) // 20 % 2 == 0:
                d.rectangle((x, y, x + 19, y + 19), fill=(120, 120, 130, 255))
    draw = ImageDraw.Draw(out)
    for i, b in enumerate(boxes):
        piece = fit(keyed.crop(b), cell - 30)
        cx, cy = (i % cols) * cell, (i // cols) * cell
        out.paste(checker, (cx, cy))
        out.alpha_composite(piece, (cx + (cell - piece.width) // 2, cy + 24 + (cell - 24 - piece.height) // 2))
        draw.text((cx + 4, cy + 4), "%d %dx%d" % (i, b[2] - b[0], b[3] - b[1]), fill=(255, 255, 0, 255))
        print(i, b)
    out.convert("RGB").save(sheet)


def build(orig: Path, project: Path) -> None:
    valley = project / "assets/afk/valley"
    ui = project / "assets/afk/ui"
    icons = project / "assets/app_icon"
    for d in (valley, ui, icons):
        d.mkdir(parents=True, exist_ok=True)
    for variant in ("day", "night", "winter"):
        img = Image.open(orig / ("plate_valley_%s.jpg" % variant)).convert("RGB")
        img.resize(VALLEY_SIZE, Image.LANCZOS).save(valley / ("%s.jpg" % variant), quality=88, optimize=True)
    keyed, boxes = kit_pieces(orig)
    if len(boxes) != len(KIT_NAMES):
        raise SystemExit("R16: %d pieces, expected %d" % (len(boxes), len(KIT_NAMES)))
    for name, b in zip(KIT_NAMES, boxes):
        piece = trim(keyed.crop((b[0] - 4, b[1] - 4, b[2] + 4, b[3] + 4)))
        fit(piece, KIT_MAX[name.split("_")[0]]).save(ui / ("%s.png" % name), optimize=True)
        if name == "medal_shield":
            fit(empty_medal(piece), KIT_MAX["medal"]).save(ui / "medal_empty.png", optimize=True)
    day = Image.open(orig / "plate_valley_day.jpg")
    k = day.width / 1280.0
    # Супердом hill with its round door (the valley's home), for the «Долина» nav button.
    home = (440 * k, 330 * k, 740 * k, 630 * k)
    round_crop(day, tuple(round(v) for v in home), 128).save(ui / "nav_valley.png", optimize=True)
    bake_variants(ui)
    fit(trim(key_green(Image.open(orig / "plate_chest.jpg"))), 512).save(valley / "chest.png", optimize=True)
    fit(trim(key_green(Image.open(orig / "plate_ribbon.jpg"))), 900).save(ui / "ribbon_wide.png", optimize=True)
    app_icons(Image.open(orig / "R17_znachok.jpg").convert("RGB"), icons)


def _soft(x: np.ndarray, lo: float, hi: float) -> np.ndarray:
    return np.clip((x - lo) / (hi - lo), 0.0, 1.0)


def bake_variants(ui: Path) -> None:
    """Recoloured kit pieces the theme needs (no per-pixel work in the game):
    panel_night = the parchment panel with a dark velvet-purple inside, the gold trim and gems kept;
    btn_red = the bronze button with a crimson plate inside its bronze rim (danger actions)."""
    panel = Image.open(ui / "panel_parchment.png").convert("RGBA")
    alpha = panel.getchannel("A")
    hsv = np.asarray(panel.convert("RGB").convert("HSV")).astype(np.float32)
    s, v = hsv[..., 1] / 255.0, hsv[..., 2] / 255.0
    paper = _soft(0.40 - s, 0.0, 0.14) * _soft(v, 0.52, 0.70)
    out = hsv.copy()
    out[..., 0] = 192.0  # violet
    out[..., 1] = 118.0 + 40.0 * (1.0 - v)
    out[..., 2] = 34.0 + 46.0 * _soft(v, 0.55, 1.0)
    night = Image.fromarray(_mix_rgb(hsv, out, paper), "RGB").convert("RGBA")
    night.putalpha(alpha)
    night.save(ui / "panel_night.png", optimize=True)

    btn = Image.open(ui / "btn_bronze.png").convert("RGBA")
    a = btn.getchannel("A")
    inner = np.asarray(a.filter(ImageFilter.MinFilter(15)).filter(ImageFilter.GaussianBlur(2.5))) / 255.0
    hsv = np.asarray(btn.convert("RGB").convert("HSV")).astype(np.float32)
    red = hsv.copy()
    red[..., 0] = 250.0  # crimson
    red[..., 1] = np.clip(hsv[..., 1] * 1.25 + 30.0, 0.0, 235.0)
    red[..., 2] = np.clip(hsv[..., 2] * 0.92, 0.0, 255.0)
    rgb = Image.fromarray(_mix_rgb(hsv, red, inner), "RGB").convert("RGBA")
    rgb.putalpha(a)
    rgb.save(ui / "btn_red.png", optimize=True)


def _mix_rgb(hsv_a: np.ndarray, hsv_b: np.ndarray, k: np.ndarray) -> np.ndarray:
    """Blend two HSV pictures by weight k in RGB (mixing hues directly would pass through green)."""
    def rgb(h: np.ndarray) -> np.ndarray:
        img = Image.fromarray(np.clip(h, 0.0, 255.0).round().astype(np.uint8), "HSV")
        return np.asarray(img.convert("RGB")).astype(np.float32)
    mixed = rgb(hsv_a) * (1.0 - k[..., None]) + rgb(hsv_b) * k[..., None]
    return mixed.round().astype(np.uint8)


def app_icons(src: Image.Image, out: Path) -> None:
    """Rounded gold-framed square on white -> transparent corners; adaptive = framed icon inside the safe circle
    on a blurred copy of its own night sky."""
    a = np.asarray(src).astype(np.int16)
    h, w = a.shape[:2]
    # Outside = near-white pixels connected to the image border.
    # .copy(): an image made by fromarray shares the read-only numpy buffer and floodfill would not write to it.
    flood = Image.fromarray(np.where(a.min(axis=2) > 226, 255, 0).astype(np.uint8), "L").copy()
    for t in range(0, max(w, h), 8):
        for seed in ((min(t, w - 1), 0), (min(t, w - 1), h - 1), (0, min(t, h - 1)), (w - 1, min(t, h - 1))):
            if flood.getpixel(seed) == 255:
                ImageDraw.floodfill(flood, seed, 128)
    outside = np.asarray(flood) == 128
    alpha = Image.fromarray(np.where(outside, 0, 255).astype(np.uint8)).filter(ImageFilter.MinFilter(5))
    alpha = alpha.filter(ImageFilter.GaussianBlur(1.5))
    icon = src.convert("RGBA")
    icon.putalpha(alpha)
    icon = trim(icon, 0)
    icon.resize((192, 192), Image.LANCZOS).save(out / "icon_192.png", optimize=True)
    icon.resize((256, 256), Image.LANCZOS).save(out / "icon_256.png", optimize=True)
    fg = Image.new("RGBA", (432, 432), (0, 0, 0, 0))
    small = icon.resize((214, 214), Image.LANCZOS)
    fg.alpha_composite(small, ((432 - 214) // 2, (432 - 214) // 2))
    fg.save(out / "icon_foreground_432.png", optimize=True)
    sky = src.crop((int(w * 0.07), int(h * 0.07), int(w * 0.27), int(h * 0.27)))
    bg = sky.resize((432, 432), Image.LANCZOS).filter(ImageFilter.GaussianBlur(10))
    bg.save(out / "icon_background_432.png", optimize=True)


if __name__ == "__main__":
    if len(sys.argv) == 3 and sys.argv[1] == "variants":
        bake_variants(Path(sys.argv[2]) / "assets/afk/ui")
    elif len(sys.argv) == 4 and sys.argv[1] == "scan":
        scan(Path(sys.argv[2]), Path(sys.argv[3]))
    elif len(sys.argv) == 4 and sys.argv[1] == "build":
        build(Path(sys.argv[2]), Path(sys.argv[3]))
    else:
        raise SystemExit(__doc__)
