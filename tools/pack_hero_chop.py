# 주인공 내려베기: 픽셀랩 동작(pixellab/anim_out/hero_chop_pmm*) → px_hero 시트의 공격 줄을 갈아 끼움
import json, os
import numpy as np
from PIL import Image
from scipy import ndimage as N
R = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DIRS = ['south', 'south-west', 'west', 'north-west', 'north', 'north-east', 'east', 'south-east']
# 들기1, 들기2, 꼭대기, 내려치는 순간(잔상), 박힘, 버팀, 거두기, 서기
PICK = {'south': [1, 3, 4, 6, 8, 9, 11, 12], 'south-west': [1, 3, 5, 7, 9, 9, 11, 12], 'west': [1, 2, 4, 7, 9, 10, 11, 12], 'north-west': [1, 3, 4, 7, 9, 9, 10, 11],
        'north': [1, 2, 4, 6, 8, 9, 10, 11], 'north-east': [1, 2, 4, 5, 8, 8, 10, 12], 'east': [1, 2, 5, 6, 9, 9, 11, 12], 'south-east': [1, 2, 5, 6, 8, 9, 11, 12]}
TIMES = [0.07, 0.08, 0.14, 0.05, 0.16, 0.12, 0.08, 0.08]
C = 192
def fit(im, c=C):
    o = Image.new('RGBA', (c, c)); o.paste(im, ((c - im.width) // 2, (c - im.height) // 2)); return o
def load(d, i):
    for n in ('hero_chop_pmm', 'hero_chop_pmm2'):
        p = f'{R}/pixellab/anim_out/{n}/{d}_{i}.png'
        if os.path.exists(p): return np.asarray(fit(Image.open(p).convert('RGBA'))).copy()
def clean(a):   # 떨어져 나온 불똥 조각 지우기 (몸에서 떨어진 작은 덩어리)
    lb, n = N.label(a[..., 3] > 40, np.ones((3, 3)))
    if n:
        sz = N.sum(a[..., 3] > 40, lb, range(1, n + 1))
        for k in range(n):
            if sz[k] < 150: a[lb == k + 1] = 0
    a[a[..., 3] <= 40] = 0
    yel = (a[..., 0] > 200) & (a[..., 1] > 150) & (a[..., 2] < 110) & (N.uniform_filter((a[..., 0] > 200).astype(float) * (a[..., 2] < 110), 7) > 0.25)
    a[yel] = 0
    return a
def strike(d, i, low):   # 박힌 자세 + 내려온 칼의 옅은 잔상
    a = load(d, i); rgb = a[..., :3].astype(int); lum = rgb.mean(-1); sat = rgb.max(-1) - rgb.min(-1)
    m = (a[..., 3] > 40) & (lum > 120) & (sat < 48)
    m = N.binary_closing(m, iterations=1) & (a[..., 3] > 40); lb, n = N.label(m, np.ones((3, 3)))
    keep = np.zeros_like(m)
    if n:
        sz = N.sum(m, lb, range(1, n + 1)); keep = lb == int(np.argmax(sz)) + 1
    o = low.copy(); z = keep & (o[..., 3] < 40)
    ys = np.where(z.any(1))[0]
    o[z] = [236, 240, 246, 0]
    if len(ys):   # 위(지나간 곳)는 옅고 아래(칼끝)는 진하게
        k = (np.arange(C) - ys.min()) / max(1, ys.max() - ys.min()); al = (20 + 105 * k.clip(0, 1) ** 1.3)
        o[..., 3] = np.where(z, al[:, None].astype(np.uint8), o[..., 3])
    return o
def main():
    mp = f'{R}/godot/data/sprites.json'; meta = json.load(open(mp)); m = meta['px_hero']; p = f'{R}/godot/assets/sprites/px_hero.png'
    im = Image.open(p).convert('RGBA'); c0 = m['w']; order = sorted(m['anims'].items(), key=lambda kv: kv[1][0]); rows = []; an = {}
    for k, (s, n) in order:
        an[k] = [len(rows), len(TIMES) if k == 'attack' else n]
        if k == 'attack':
            fr = {}
            for d in DIRS:
                q = [clean(load(d, i)) for i in PICK[d]]; q[3] = strike(d, PICK[d][3], q[4]); fr[d] = q
            rows += [[Image.fromarray(fr[d][f]) for d in DIRS] for f in range(len(TIMES))]
        else: rows += [[fit(im.crop((x * c0, (s + f) * c0, (x + 1) * c0, (s + f + 1) * c0))) for x in range(8)] for f in range(n)]
    sh = Image.new('RGBA', (C * 8, C * len(rows)))
    for y, r in enumerate(rows):
        for x, t in enumerate(r): sh.paste(t, (x * C, y * C))
    sh.save(p); o = (C - c0) / 2
    m.update(w=C, h=C, cx=[v + o for v in m['cx']], foot=m['foot'] + int(o), anims=an, rows=len(rows), atk_t=TIMES); json.dump(meta, open(mp, 'w'))
    print(sh.size, an)
main()
