# 이음매 없는 고해상도 바닥 텍스처 생성 (512×512, 4×4칸마다 반복)
#   python3 tools/make_textures.py art/textures
import sys, os, math
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy import ndimage

OUT = sys.argv[1] if len(sys.argv) > 1 else 'art/textures'
os.makedirs(OUT, exist_ok=True)
N = 512
rng = np.random.default_rng(7)

def pnoise(cells, seed, octaves=4, persist=0.5):
    """반복되는(타일링) 값 노이즈 0..1"""
    r = np.random.default_rng(seed); out = np.zeros((N, N)); amp = 1; tot = 0
    for o in range(octaves):
        c = cells * 2 ** o
        g = r.random((c, c))
        up = ndimage.zoom(g, N / c, order=3, mode='grid-wrap', grid_mode=True)[:N, :N]
        out += up * amp; tot += amp; amp *= persist
    out /= tot
    return (out - out.min()) / (out.max() - out.min() + 1e-9)

def colorize(stops, t):
    """t(0..1) → 색 그라데이션"""
    t = np.clip(t, 0, 1); xs = np.array([s[0] for s in stops]); cols = np.array([s[1] for s in stops], float)
    res = np.zeros(t.shape + (3,))
    for c in range(3): res[..., c] = np.interp(t, xs, cols[:, c])
    return res

def shade(img, height, strength=1.0):
    """높이맵으로 왼쪽 위 빛 음영"""
    gy, gx = np.gradient(height)
    light = 1 + (-gx * 0.7 - gy * 0.7) * strength * 40
    return img * np.clip(light, 0.6, 1.4)[..., None]

def wrap_draw(draw_fn):
    """경계 넘어가는 그림을 위해 3배 크기로 그린 뒤 가운데 잘라 겹침"""
    big = Image.new('RGBA', (N * 3, N * 3), (0, 0, 0, 0)); d = ImageDraw.Draw(big)
    draw_fn(d, big)
    out = Image.new('RGBA', (N, N), (0, 0, 0, 0))
    for oy in range(3):
        for ox in range(3):
            out.alpha_composite(big.crop((ox * N, oy * N, ox * N + N, oy * N + N)))
    return out

def save(name, arr, overlay=None, blur=0):
    im = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), 'RGB').convert('RGBA')
    if overlay is not None: im.alpha_composite(overlay)
    if blur: im = im.filter(ImageFilter.GaussianBlur(blur))
    im.convert('RGB').save(f'{OUT}/{name}.png', optimize=True)
    print('saved', name)

def blades(colors, count, seed, lmin=6, lmax=16, width=2):
    r = np.random.default_rng(seed)
    def f(d, big):
        for _ in range(count):
            x, y = r.random() * N + N, r.random() * N + N
            L = r.uniform(lmin, lmax); a = r.uniform(-0.5, 0.5) - math.pi / 2
            col = colors[r.integers(len(colors))]
            d.line([(x, y), (x + math.cos(a) * L, y + math.sin(a) * L)], fill=col, width=width)
    return wrap_draw(f)

def pebbles(count, seed, rmin, rmax, base, var=25):
    r = np.random.default_rng(seed)
    def f(d, big):
        for _ in range(count):
            x, y = r.random() * N + N, r.random() * N + N; rr = r.uniform(rmin, rmax)
            c = np.clip(np.array(base) + r.integers(-var, var), 0, 255)
            d.ellipse([x - rr + 1, y - rr * .8 + 2, x + rr + 1, y + rr * .8 + 2], fill=(0, 0, 0, 90))          # 그림자
            d.ellipse([x - rr, y - rr * .8, x + rr, y + rr * .8], fill=tuple(int(v) for v in c) + (255,))
            d.ellipse([x - rr * .6, y - rr * .7, x + rr * .1, y - rr * .1], fill=tuple(int(min(255, v + 35)) for v in c) + (200,))  # 빛
    return wrap_draw(f)

# ---------- 풀 ----------
def grass(name, dark, light, seed, blade_cols, flowers=False, litter=False):
    n1 = pnoise(4, seed, 5); n2 = pnoise(16, seed + 1, 3); n3 = pnoise(64, seed + 2, 2)
    t = n1 * 0.55 + n2 * 0.3 + n3 * 0.15
    base = colorize([(0, dark), (0.5, tuple((np.array(dark) + np.array(light)) / 2)), (1, light)], t)
    dirt = np.clip((pnoise(3, seed + 9, 4) - 0.68) * 4, 0, 1)[..., None]       # 흙 드러난 곳
    base = base * (1 - dirt * 0.7) + np.array([96, 80, 54]) * dirt * 0.7
    base = shade(base, n2 * 0.5 + n3 * 0.5, 0.3)
    base *= (0.92 + rng.random((N, N, 1)) * 0.16)
    ov = blades(blade_cols, 9000, seed + 3)
    if litter:
        ov.alpha_composite(pebbles(300, seed + 4, 2, 4, (96, 74, 46), 20))
        ov.alpha_composite(blades([(110, 80, 40, 255), (70, 52, 30, 255)], 1500, seed + 5, 4, 9, 2))
    if flowers:
        r = np.random.default_rng(seed + 6)
        def fl(d, big):
            for _ in range(38):
                x, y = r.random() * N + N, r.random() * N + N; c = [(240, 220, 90), (240, 240, 235), (230, 140, 170), (170, 150, 230)][r.integers(4)]
                for k in range(5):
                    a = k * 1.256; d.ellipse([x + math.cos(a) * 3 - 2, y + math.sin(a) * 2 - 2, x + math.cos(a) * 3 + 2, y + math.sin(a) * 2 + 2], fill=c + (255,))
                d.ellipse([x - 1.5, y - 1.5, x + 1.5, y + 1.5], fill=(250, 200, 60, 255))
        ov.alpha_composite(wrap_draw(fl))
    save(name, base, ov)

grass('grass', (52, 78, 30), (104, 132, 58), 11, [(40, 66, 22, 255), (88, 120, 46, 255), (120, 150, 70, 220), (64, 96, 34, 255)], flowers=True)
grass('grass2', (70, 98, 40), (128, 152, 72), 21, [(56, 86, 30, 255), (110, 140, 60, 255), (150, 172, 90, 220)], flowers=True)
grass('dark', (30, 46, 22), (66, 88, 44), 31, [(22, 36, 16, 255), (50, 72, 34, 255), (70, 94, 46, 200)], litter=True)
grass('web', (70, 74, 56), (118, 118, 92), 41, [(60, 62, 46, 255), (120, 116, 86, 230), (96, 96, 72, 255)], litter=True)

# ---------- 흙길 ----------
def dirt(name, c0, c1, seed, peb_base, peb=900, cracks=True):
    n1 = pnoise(4, seed, 5); n2 = pnoise(24, seed + 1, 3)
    base = colorize([(0, c0), (1, c1)], n1 * 0.65 + n2 * 0.35)
    base = shade(base, n2, 0.25)
    base *= (0.9 + rng.random((N, N, 1)) * 0.2)
    ov = pebbles(peb, seed + 2, 1.5, 5, peb_base)
    ov.alpha_composite(pebbles(peb // 6, seed + 3, 5, 9, peb_base))
    if cracks:
        r = np.random.default_rng(seed + 4)
        def cr(d, big):
            for _ in range(26):
                x, y = r.random() * N + N, r.random() * N + N; pts = [(x, y)]
                for _ in range(6): x += r.uniform(-14, 14); y += r.uniform(-14, 14); pts.append((x, y))
                d.line(pts, fill=(40, 30, 20, 110), width=1)
        ov.alpha_composite(wrap_draw(cr))
    save(name, base, ov)

dirt('path', (92, 72, 48), (148, 122, 86), 51, (150, 136, 112))
dirt('rock', (84, 80, 70), (134, 128, 112), 61, (150, 146, 134), 1400)
dirt('mount', (88, 66, 48), (140, 108, 80), 71, (140, 120, 100), 1300)
dirt('cave', (40, 34, 30), (78, 68, 58), 81, (90, 82, 72), 700)

# ---------- 모래 ----------
n1 = pnoise(4, 91, 4); rip = pnoise(32, 92, 2)
x = np.arange(N)[None, :] / N; y = np.arange(N)[:, None] / N
ripple = (np.sin((x * 6 + y * 2 + n1 * 1.2) * 2 * math.pi * 3) + 1) / 2
sand = colorize([(0, (172, 152, 110)), (1, (214, 196, 152))], n1 * 0.6 + ripple * 0.12 + rip * 0.28)
sand = shade(sand, ripple * 0.08 + rip * 0.12, 0.5) * (0.93 + rng.random((N, N, 1)) * 0.14)
save('sand', sand, pebbles(160, 93, 1, 3, (200, 190, 170), 30))

# ---------- 돌바닥 (판석) ----------
def flagstone(name, seed, size, base, mortar):
    r = np.random.default_rng(seed); pts = r.random((size, 2)) * N
    yy, xx = np.mgrid[0:N, 0:N]
    d1 = np.full((N, N), 1e9); d2 = np.full((N, N), 1e9); idx = np.zeros((N, N), int)
    for i, (px, py) in enumerate(pts):
        for ox in (-N, 0, N):
            for oy in (-N, 0, N):
                d = np.hypot(xx - px - ox, (yy - py - oy) * 1.0)
                m = d < d1; d2 = np.where(m, d1, np.minimum(d2, d)); idx = np.where(m, i, idx); d1 = np.where(m, d, d1)
    edge = d2 - d1
    tone = r.random(size)[idx]
    n = pnoise(16, seed + 1, 3)
    col = colorize([(0, tuple(np.array(base) * 0.78)), (1, tuple(np.minimum(255, np.array(base) * 1.15)))], tone * 0.6 + n * 0.4)
    h = np.sqrt(np.clip(edge / 14, 0, 1))                   # 가장자리 둥글게
    col = shade(ndimage.gaussian_filter(col, (1, 1, 0)), ndimage.gaussian_filter(h, 2) * 0.35 + n * 0.05, 0.9)
    m = (edge < 3.2)[..., None]
    col = np.where(m, np.array(mortar), col)
    col *= (0.92 + rng.random((N, N, 1)) * 0.14)
    save(name, col)
flagstone('stone', 101, 60, (150, 142, 124), (78, 70, 56))

# ---------- 물 ----------
n1 = pnoise(4, 111, 5); n2 = pnoise(12, 112, 3)
caus = np.abs(np.sin((pnoise(8, 113, 3) * 2 + n2) * math.pi * 3))
water = colorize([(0, (18, 44, 72)), (0.6, (34, 76, 112)), (1, (70, 118, 150))], n1 * 0.6 + n2 * 0.25 + (1 - caus) * 0.15)
save('water', water)
print('done')
