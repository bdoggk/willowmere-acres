"""Generate the tileable textures used by Willowmere Acres.

Run from the project folder:  python3 tools/gen_textures.py
Writes textures/<name>_a.png (albedo) and textures/<name>_n.png (normal map).
"""
import os
import numpy as np
from PIL import Image

OUT = os.path.join(os.path.dirname(__file__), "..", "textures")
os.makedirs(OUT, exist_ok=True)
rng = np.random.default_rng(7)


def fbm(size, beta=2.2, sx=1.0, sy=1.0, seed=None):
    """Tileable fractal noise in 0..1 via a power-law spectrum. sx/sy stretch features."""
    r = np.random.default_rng(seed) if seed is not None else rng
    fx = np.fft.fftfreq(size)[None, :] * sx
    fy = np.fft.fftfreq(size)[:, None] * sy
    k = np.sqrt(fx * fx + fy * fy)
    k[0, 0] = 1.0
    amp = k ** (-beta / 2.0)
    amp[0, 0] = 0.0
    phase = r.uniform(0, 2 * np.pi, (size, size))
    spec = amp * np.exp(1j * phase)
    n = np.real(np.fft.ifft2(spec))
    n -= n.min()
    n /= n.max()
    return n


def normal_from_height(h, strength):
    dx = (np.roll(h, -1, axis=1) - np.roll(h, 1, axis=1)) * 0.5
    dy = (np.roll(h, -1, axis=0) - np.roll(h, 1, axis=0)) * 0.5
    nx = -dx * strength
    ny = dy * strength
    nz = np.ones_like(h)
    l = np.sqrt(nx * nx + ny * ny + nz * nz)
    n = np.stack([nx / l, ny / l, nz / l], axis=-1)
    return ((n * 0.5 + 0.5) * 255).astype(np.uint8)


def save(name, albedo, height, strength):
    a = np.clip(albedo, 0, 1)
    if a.ndim == 2:
        a = np.stack([a, a, a], axis=-1)
    Image.fromarray((a * 255).astype(np.uint8), "RGB").save(os.path.join(OUT, name + "_a.png"))
    Image.fromarray(normal_from_height(height, strength), "RGB").save(os.path.join(OUT, name + "_n.png"))
    print("wrote", name)


def coords(size):
    v, u = np.mgrid[0:size, 0:size] / size
    return u, v


def boards(size, count, axis, grain_stretch, gap=0.035, ends=True, seed=1):
    """Generic board pattern. axis=0: seams vary along v (boards run along u)."""
    u, v = coords(size)
    along, across = (u, v) if axis == 0 else (v, u)
    idx = np.floor(across * count).astype(int)
    t = across * count - idx
    r = np.random.default_rng(seed)
    shade = r.uniform(0.82, 1.0, count + 1)[idx]
    if ends:
        offs = r.uniform(0, 1, count + 1)[idx]
        seg = (along + offs) % 1.0
    g = fbm(size, 2.0, *( (1.0, grain_stretch) if axis == 0 else (grain_stretch, 1.0) ), seed=seed + 10)
    edge = np.minimum(t, 1 - t)
    # pillowy boards: rounded shoulders, a soft shadow in the joint and a faint, broad grain
    if ends:
        cap = np.minimum(seg, 1 - seg) * 2.5
        edge = np.minimum(edge, cap)
    round_ = 1 - (1 - np.clip(edge / 0.2, 0, 1)) ** 2
    height = 0.92 * np.sqrt(np.clip(round_, 0, 1)) + 0.08 * g
    alb = (0.9 + 0.1 * (shade - 0.82) / 0.18) * (0.93 + 0.07 * g)
    alb = alb * (0.66 + 0.34 * np.clip(edge / (gap * 2.2), 0, 1) ** 0.7)
    return alb, height, g


# ---- lap siding (horizontal boards, rows vary along v) ----
S = 512
u, v = coords(S)
rows = 5
t = (v * rows) % 1.0
g = fbm(S, 2.0, 1.0, 10.0, seed=3)
lip = np.clip(t / 0.10, 0, 1) * np.clip((1 - t) / 0.16, 0, 1) ** 0.5
height = (0.35 + 0.65 * t) * lip + 0.05 * g
alb = 0.95 + 0.04 * t + 0.03 * (g - 0.5)
alb = alb * (0.74 + 0.26 * np.clip(t / 0.09, 0, 1) ** 0.7)
save("siding", alb, height, 6.0)

# ---- deck / fence planks (boards run along u) ----
alb, h, g = boards(S, 4, 0, 12.0, seed=5)
wood = np.stack([alb * 1.0, alb * 0.93, alb * 0.86], axis=-1)
save("planks", wood, h, 5.0)

# ---- vertical barn boards ----
alb, h, g = boards(S, 5, 1, 14.0, gap=0.03, ends=False, seed=9)
w = fbm(S, 1.6, seed=11)
alb = alb * (0.95 + 0.05 * w)
save("boards", alb, h, 5.0)

# ---- corrugated metal ----
S2 = 256
u, v = coords(S2)
height = 0.5 + 0.5 * np.sin(u * 2 * np.pi * 12)
g = fbm(S2, 1.8, 1.0, 6.0, seed=17)
alb = 0.9 + 0.08 * height + 0.03 * (g - 0.5)
save("metal", alb, height, 4.0)

# ---- stone (tileable voronoi) ----
pts = np.random.default_rng(19).uniform(0, 1, (22, 2))
u, v = coords(S2)
d1 = np.full(u.shape, 9.0)
d2 = np.full(u.shape, 9.0)
cid = np.zeros(u.shape, dtype=int)
for i, (px, py) in enumerate(pts):
    dx = np.abs(u - px)
    dx = np.minimum(dx, 1 - dx)
    dy = np.abs(v - py)
    dy = np.minimum(dy, 1 - dy)
    d = np.sqrt(dx * dx + dy * dy)
    closer = d < d1
    d2 = np.where(closer, d1, np.minimum(d2, d))
    cid = np.where(closer, i, cid)
    d1 = np.where(closer, d, d1)
edge = d2 - d1
g = fbm(S2, 2.2, seed=21)
shade = np.random.default_rng(23).uniform(0.86, 1.0, 22)[cid]
height = np.sqrt(1 - (1 - np.clip(edge * 9, 0, 1)) ** 2) * 0.92 + g * 0.08
alb = shade * (0.94 + 0.06 * g) * (0.72 + 0.28 * np.clip(edge / 0.03, 0, 1))
save("stone", alb, height, 5.0)

# ---- bark ----
g = fbm(S2, 2.0, 8.0, 1.0, seed=25)
g2 = fbm(S2, 2.4, seed=26)
height = g * 0.8 + g2 * 0.2
alb = 0.6 + 0.4 * height
save("bark", alb, height, 8.0)

# ---- soil ----
g = fbm(S2, 2.1, seed=27)
g2 = fbm(S2, 2.6, seed=28)
height = g * 0.5 + g2 * 0.5
alb = np.stack([0.42 + 0.2 * g2, 0.3 + 0.15 * g2, 0.19 + 0.1 * g2], axis=-1)
save("soil", alb, height, 6.0)

# ---- plain painted surface ----
g = fbm(S2, 2.6, seed=31)
save("plain", 0.94 + 0.06 * g, g, 1.2)

# ---- fabric (clothes) ----
u, v = coords(S2)
weave = 0.5 + 0.25 * np.sin(u * 2 * np.pi * 64) + 0.25 * np.sin(v * 2 * np.pi * 64)
g = fbm(S2, 2.2, seed=33)
save("fabric", 0.88 + 0.08 * weave + 0.06 * (g - 0.5), weave * 0.6 + g * 0.4, 2.0)

# ---- ground detail normal (fine grass/soil bumps) ----
g = fbm(512, 1.7, seed=35)
save("ground", 0.5 + 0.5 * g, g, 3.0)

# ---- field cell tiles (64x64): soil states, rows of furrows along v ----
T = 64
u, v = coords(T)
for name, base, wet, furrow, seed in [
    ("plowed", (0.52, 0.34, 0.22), 1.0, True, 41),
    ("planted", (0.54, 0.36, 0.23), 1.0, True, 42),
    ("wet", (0.36, 0.23, 0.155), 1.0, True, 43),
    ("stubble", (0.64, 0.55, 0.35), 1.0, False, 44),
    ("meadow", (1.0, 1.0, 1.0), 1.0, False, 45),
]:
    g = fbm(T, 2.0, seed=seed)
    g2 = fbm(T, 2.8, seed=seed + 100)
    if furrow:
        ridge = 0.5 + 0.5 * np.cos(u * 2 * np.pi * 4)
        height = ridge * 0.92 + g2 * 0.08
        shade = 0.74 + 0.32 * ridge + 0.05 * (g2 - 0.5)
    elif name == "stubble":
        stalk = (np.sin(u * 2 * np.pi * 8) > 0.6) & (g2 > 0.4)
        height = g2 * 0.5 + stalk * 0.5
        shade = 0.85 + 0.25 * g2 + stalk * 0.2
    else:
        height = g2
        shade = 0.82 + 0.3 * g2 + 0.1 * (g - 0.5)
    alb = np.stack([shade * base[0], shade * base[1], shade * base[2]], axis=-1)
    Image.fromarray((np.clip(alb, 0, 1) * 255).astype(np.uint8), "RGB").save(os.path.join(OUT, "cell_" + name + "_a.png"))
    Image.fromarray(normal_from_height(height, 4.0), "RGB").save(os.path.join(OUT, "cell_" + name + "_n.png"))
    print("wrote cell", name)


# ---- Godot import settings: mipmaps + VRAM compression; field tiles stay lossless for blitting ----
TEMPLATE = """[remap]

importer="texture"
type="CompressedTexture2D"

[deps]

source_file="res://textures/{name}"

[params]

compress/mode={mode}
compress/high_quality=false
compress/lossy_quality=0.7
compress/hdr_compression=1
compress/normal_map={normal}
compress/channel_pack=0
mipmaps/generate={mips}
mipmaps/limit=-1
roughness/mode=0
roughness/src_normal=""
process/fix_alpha_border=true
process/premult_alpha=false
process/normal_map_invert_y=false
process/hdr_as_srgb=false
process/hdr_clamp_exposure=false
process/size_limit=0
detect_3d/compress_to=0
"""
for f in sorted(os.listdir(OUT)):
    if not f.endswith(".png"):
        continue
    cell = f.startswith("cell_")
    with open(os.path.join(OUT, f + ".import"), "w") as fh:
        fh.write(TEMPLATE.format(name=f, mode=0 if cell else 2, normal=1 if (f.endswith("_n.png") and not cell) else 2,
                                 mips="false" if cell else "true"))
print("wrote import files")


# =====================================================================
# Foliage cards (RGBA, greyscale so the game can tint them per season)
# =====================================================================
from PIL import ImageDraw, ImageFilter

FR = np.random.default_rng(101)


def leaf_poly(cx, cy, length, width, ang):
    pts = []
    for t in np.linspace(0, 1, 14):
        w = width * np.sin(np.pi * t) ** 0.8
        pts.append((t * length, w))
    for t in np.linspace(1, 0, 14):
        w = width * np.sin(np.pi * t) ** 0.8
        pts.append((t * length, -w))
    ca, sa = np.cos(ang), np.sin(ang)
    return [(cx + x * ca - y * sa, cy + x * sa + y * ca) for x, y in pts]


def save_rgba(name, img):
    img.save(os.path.join(OUT, name + ".png"))
    print("wrote", name)


# ---- broadleaf cluster: a round bunch of leaves on twigs ----
S4 = 1024
img = Image.new("RGBA", (S4, S4), (0, 0, 0, 0))
d = ImageDraw.Draw(img)
cx = cy = S4 / 2
for i in range(9):
    a = FR.uniform(0, 2 * np.pi)
    d.line([(cx, cy), (cx + np.cos(a) * 380, cy + np.sin(a) * 380)], fill=(120, 100, 80, 255), width=7)
leaves = []
for i in range(150):
    r = (FR.uniform(0, 1) ** 0.6) * 410
    a = FR.uniform(0, 2 * np.pi)
    x, y = cx + np.cos(a) * r, cy + np.sin(a) * r
    ang = a + FR.uniform(-0.9, 0.9)
    leaves.append((r, x, y, ang))
leaves.sort(key=lambda l: -l[0])
for r, x, y, ang in leaves:
    ln = FR.uniform(70, 110)
    shade = FR.uniform(0.62, 1.0) * (1.0 - 0.18 * (1 - r / 410))
    base = np.array([0.86, 0.95, 0.80]) * shade
    col = tuple(int(c * 255) for c in base) + (255,)
    d.polygon(leaf_poly(x - np.cos(ang) * ln * 0.5, y - np.sin(ang) * ln * 0.5, ln, ln * 0.3, ang), fill=col)
    dark = tuple(int(c * 0.78 * 255) for c in base) + (255,)
    d.line([(x - np.cos(ang) * ln * 0.5, y - np.sin(ang) * ln * 0.5), (x + np.cos(ang) * ln * 0.45, y + np.sin(ang) * ln * 0.45)], fill=dark, width=3)
img = img.resize((512, 512), Image.LANCZOS)
# (drawn but no longer saved: puffleaf_a below replaced it; kept so later random numbers stay the same)

# ---- pine branch: twig along u with needles, tapering to the tip ----
W, H = 1024, 512
img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
d = ImageDraw.Draw(img)
d.line([(0, H / 2), (W * 0.97, H / 2)], fill=(110, 90, 70, 255), width=10)
for i in range(40):
    sx = FR.uniform(0.05, 0.85) * W
    sl = (1 - sx / W) * 0.55 + 0.1
    side = FR.choice([-1, 1])
    ex, ey = sx + 0.3 * sl * W, H / 2 + side * sl * H * 0.6
    d.line([(sx, H / 2), (ex, ey)], fill=(110, 95, 75, 255), width=5)
for i in range(1400):
    t = FR.uniform(0, 1)
    x = t * W * 0.97
    half = (1 - t) ** 0.7 * H * 0.46 + 12
    y0 = H / 2 + FR.uniform(-0.15, 0.15) * half
    ang = FR.choice([-1, 1]) * FR.uniform(0.7, 1.25)
    ln = FR.uniform(0.35, 1.0) * half
    ex, ey = x + np.cos(ang) * ln * 0.55, y0 + np.sin(ang) * ln
    g = FR.uniform(0.6, 1.0)
    d.line([(x, y0), (ex, ey)], fill=(int(205 * g), int(235 * g), int(215 * g), 255), width=4)
img = img.resize((512, 256), Image.LANCZOS)
# (no longer saved: puffneedle_a below replaced it)

# ---- grass tuft: a few plump, softly curved blades, dark at the root and sunny at the tip ----
def grass_tuft_texture():
    import random
    from PIL import Image as _I, ImageDraw as _D
    rnd = random.Random(8)
    n = 1024
    alpha = _I.new("L", (n, n), 0)
    tone = _I.new("L", (n, n), 128)
    da, dt = _D.Draw(alpha), _D.Draw(tone)
    blades = []
    for k in range(15):
        u = (k + 0.5) / 15
        blades.append((rnd.random(), u))
    for _, u in sorted(blades):
        x0 = 512 + (u - 0.5) * 620 + rnd.uniform(-22, 22)
        lean = (u - 0.5) * 420 + rnd.uniform(-90, 90)
        h = rnd.uniform(520, 960) * (1.0 - 0.5 * abs(u - 0.5))
        w = rnd.uniform(34, 48)
        left, right = [], []
        for s_ in range(25):
            t = s_ / 24
            x = x0 + lean * t * t
            y = n - h * t
            ww = w * (0.72 + 0.5 * t - 1.22 * t ** 3.2)
            left.append((x - ww, y)); right.append((x + ww, y))
        poly = left + right[::-1]
        da.polygon(poly, fill=255)
        dt.polygon(poly, fill=int(rnd.uniform(108, 150)))
        dt.polygon(left + [(a[0] * .55 + b[0] * .45, a[1]) for a, b in zip(left, right)][::-1], fill=int(rnd.uniform(135, 165)))
    size = (512, 512)
    a = np.asarray(alpha.resize(size, _I.LANCZOS)) / 255.0
    t = np.asarray(tone.resize(size, _I.LANCZOS)) / 128.0
    y = np.linspace(1, 0, 512)[:, None]
    g = 0.62 + 0.38 * np.clip(y / 0.7, 0, 1) ** 0.8
    rgb = np.stack([np.clip(g * t * c, 0, 1) for c in (0.88, 0.88, 0.84)], -1)
    return np.dstack([rgb, a])
_t = grass_tuft_texture()
from PIL import Image as _PI
_PI.fromarray((_t * 255).astype("uint8"), "RGBA").save(os.path.join(OUT, "grasstuft_a.png"))

# ---- storybook leaf clusters: overlapping plump leaves (trees, bushes) and soft needles (pines) ----
def leaf_cluster(name, count, length, width, spread, seed):
    import random, math
    from PIL import Image as _I, ImageDraw as _D
    rnd = random.Random(seed)
    n = 1024
    alpha = _I.new("L", (n, n), 0)
    tone = _I.new("L", (n, n), 150)
    da, dt = _D.Draw(alpha), _D.Draw(tone)
    leaves = []
    for k in range(count):
        a = k * 2.39996 + rnd.uniform(-.3, .3)
        r = spread * math.sqrt((k + .5) / count)
        leaves.append((r, a))
    # outer leaves first, inner ones overlap them
    for r, a in sorted(leaves, reverse=True):
        cx, cy = 512 + r * math.cos(a), 512 + r * math.sin(a)
        d = a + rnd.uniform(-.5, .5)
        ln, w = length * rnd.uniform(.85, 1.15), width * rnd.uniform(.85, 1.15)
        def blade(k0, k1, sc=1.0):
            pts = []
            for side in (1, -1):
                rng = range(21) if side == 1 else range(20, -1, -1)
                for i in rng:
                    t = i / 20
                    ww = w * sc * math.sin(math.pi * t ** .8) ** .75 if 0 < t < 1 else 0
                    ww *= k0 if side == 1 else k1
                    x, y = (t - .4) * ln * sc, side * ww
                    pts.append((cx + x * math.cos(d) - y * math.sin(d), cy + x * math.sin(d) + y * math.cos(d)))
            return pts
        base = rnd.randint(176, 212) - int(26 * r / spread)
        da.polygon(blade(1, 1), fill=255)
        dt.polygon(blade(1, 1), fill=base - 34)            # soft darker rim
        dt.polygon(blade(1, 1, .88), fill=base)
        dt.polygon(blade(.88, 0, .88), fill=base + 20)     # lighter half
    size = (512, 512)
    a = np.asarray(alpha.resize(size, _I.LANCZOS)) / 255.0
    t = np.asarray(tone.resize(size, _I.LANCZOS)) / 255.0
    rgba = np.dstack([np.clip(t * c, 0, 1) for c in (1.0, 1.0, .94)] + [a])
    _I.fromarray((rgba * 255).astype("uint8"), "RGBA").save(os.path.join(OUT, name + ".png"))

leaf_cluster("puffleaf_a", 26, 250, 74, 370, 3)
def pine_bough(name, seed):
    """A drooping fringe: rows of plump needles pointing down, solid at the top."""
    import random, math
    from PIL import Image as _I, ImageDraw as _D
    rnd = random.Random(seed)
    n = 1024
    alpha = _I.new("L", (n, n), 0)
    tone = _I.new("L", (n, n), 150)
    da, dt = _D.Draw(alpha), _D.Draw(tone)
    rows = 6
    for r in range(rows):                        # bottom row first, upper rows overlap it
        k = rows - 1 - r
        y0 = 20 + k * 118
        half = 330 + 26 * k
        cnt = 13 + k
        for i in rnd.sample(range(cnt), cnt):
            u = (i + .5) / cnt * 2 - 1
            x0 = 512 + u * half + rnd.uniform(-14, 14)
            ln = (330 + rnd.uniform(-40, 40)) * (1 - .3 * abs(u) ** 2)
            ang = u * .5 + rnd.uniform(-.12, .12)
            w = rnd.uniform(34, 44)
            for sc, col in ((1.0, 128), (.86, 172 + rnd.randint(-10, 14))):
                pts = []
                for side in (1, -1):
                    for j in (range(17) if side == 1 else range(16, -1, -1)):
                        t = j / 16
                        ww = side * w * sc * (math.sin(math.pi * min(1, .25 + t * .75)) ** .8 if t < 1 else 0)
                        px, py = ww, t * ln * (.5 + sc * .5)
                        pts.append((x0 + px * math.cos(ang) + py * math.sin(ang), y0 - px * math.sin(ang) + py * math.cos(ang)))
                if sc == 1.0:
                    da.polygon(pts, fill=255)
                dt.polygon(pts, fill=col - 4 * k)
    size = (512, 512)
    a = np.asarray(alpha.resize(size, _I.LANCZOS)) / 255.0
    t = np.asarray(tone.resize(size, _I.LANCZOS)) / 255.0
    _I.fromarray((np.dstack([t, t, t * .96, a]) * 255).astype("uint8"), "RGBA").save(os.path.join(OUT, name + ".png"))

pine_bough("puffneedle_a", 4)

# ---- ground grass detail (tileable streaky blades) ----
g1 = fbm(512, 1.4, 1.0, 1.0, seed=201)
g2 = fbm(512, 1.2, 3.0, 1.0, seed=202)
g3 = fbm(512, 1.2, 1.0, 3.0, seed=203)
blades = np.maximum(g2, g3)
alb = np.stack([0.80 + 0.25 * blades - 0.1 * g1, 0.86 + 0.22 * blades, 0.70 + 0.2 * blades], axis=-1) * (0.82 + 0.3 * g1)[..., None]
save("grassground", alb, blades * 0.7 + g1 * 0.3, 4.0)

FOL = """[remap]

importer="texture"
type="CompressedTexture2D"

[deps]

source_file="res://textures/{name}"

[params]

compress/mode=2
compress/high_quality=false
compress/lossy_quality=0.7
compress/hdr_compression=1
compress/normal_map={normal}
compress/channel_pack=0
mipmaps/generate=true
mipmaps/limit=-1
roughness/mode=0
roughness/src_normal=""
process/fix_alpha_border=true
process/premult_alpha=false
process/normal_map_invert_y=false
process/hdr_as_srgb=false
process/hdr_clamp_exposure=false
process/size_limit=0
detect_3d/compress_to=0
"""
for f in ["puffleaf_a.png", "puffneedle_a.png", "grasstuft_a.png", "grassground_a.png", "grassground_n.png"]:
    with open(os.path.join(OUT, f + ".import"), "w") as fh:
        fh.write(FOL.format(name=f, normal=1 if f.endswith("_n.png") else 2))
print("wrote foliage import files")

# ---- tree bark: vertical ridged plates split by dark fissures (for standing trunks) ----
S3 = 512
u3, v3 = coords(S3)
warp = fbm(S3, 3.0, 1.0, 3.0, seed=41)
g2 = fbm(S3, 2.6, 1.0, 2.0, seed=42)
g3 = fbm(S3, 1.6, 1.0, 3.0, seed=43)
br = fbm(S3, 2.8, 4.0, 1.0, seed=44)
ph = np.abs(np.sin(np.pi * (u3 * 9 + (warp - 0.5) * 2.4)))
fiss = np.clip((0.42 - ph) / 0.42, 0, 1) ** 0.9
# plates break across now and then
cross = np.clip((br - 0.78) * 6.0, 0, 1) * (1.0 - fiss)
height = (1.0 - fiss) * 0.7 + ph * 0.15 + g2 * 0.15 - cross * 0.4
alb = (0.62 + 0.36 * (1.0 - fiss)) * (0.93 + 0.07 * g2) * (0.97 + 0.03 * g3) * (1.0 - cross * 0.12)
lichen = np.clip((g3 - 0.62) * 4.0, 0, 1) * (1.0 - fiss) * 0.5
rgb = np.stack([alb * (1 - lichen * 0.15), alb * (1 + lichen * 0.12), alb * (1 - lichen * 0.25)], axis=-1)
save("barkv", rgb, height, 5.0)

# ---- straw: drawn stalks, mostly lying one way, packed in flakes ----
from PIL import ImageDraw, ImageFilter
S4 = 256
srng = np.random.default_rng(55)
img = Image.new("L", (S4, S4), 115)
dr = ImageDraw.Draw(img)
for i in range(2600):
    x, y = srng.uniform(0, S4, 2)
    ang = srng.normal(0.0, 0.35) + (np.pi / 2 if srng.uniform() < 0.12 else 0.0)
    ln = srng.uniform(14, 46)
    dx, dy = np.cos(ang) * ln, np.sin(ang) * ln
    shade = int(srng.uniform(140, 250))
    w = 2 if srng.uniform() < 0.55 else 1
    for ox in (-S4, 0, S4):
        for oy in (-S4, 0, S4):
            dr.line([(x + ox, y + oy), (x + dx + ox, y + dy + oy)], fill=shade, width=w)
st = np.asarray(img).astype(np.float64) / 255.0
a3 = fbm(S4, 2.0, seed=53)
alb = st * (0.85 + 0.15 * a3)
height = np.asarray(img.filter(ImageFilter.GaussianBlur(0.8))).astype(np.float64) / 255.0
save("straw", alb, height, 5.0)
