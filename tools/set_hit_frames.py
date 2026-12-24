# 몬스터·방향마다 "때리는 장면"(앞 장면에서 가장 크게 움직인 장면) 번호를 찾아 sprites.json의 hit_f에 적음
import json, os, sys
import numpy as np
from PIL import Image, ImageDraw
R = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), 'godot')
FIX = {}   # 눈으로 보고 고친 것: (이름, 방향) → 번호
if os.path.exists(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'hit_fix.json')):
    FIX = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'hit_fix.json')))
p = f'{R}/data/sprites.json'; M = json.load(open(p)); view = []
for n, m in M.items():
    f = f'{R}/assets/sprites/{n}.png'
    if not n.startswith('px_') or n == 'px_hero' or 'attack' not in m.get('anims', {}) or not os.path.exists(f): continue
    im = Image.open(f).convert('RGBA'); w = m['w']; s, k = m['anims']['attack']; a = np.asarray(im).astype(int); hit = []
    for d in range(8):
        fr = [a[(s + i) * w:(s + i + 1) * w, d * w:(d + 1) * w] for i in range(k)]
        far = [np.abs(x[..., 3] - fr[0][..., 3]).sum() for x in fr]
        jump = [0] + [np.abs(fr[i][..., 3] - fr[i - 1][..., 3]).sum() for i in range(1, k)]
        sc = [jump[i] / (max(jump) + 1) + 0.6 * far[i] / (max(far) + 1) if i >= 2 else 0 for i in range(k)]
        hit.append(int(FIX.get(f'{n}:{d}', np.argmax(sc))))
    m['hit_f'] = hit; view.append((n, im, w, s, hit)); print(n, hit)
json.dump(M, open(p, 'w'))
if len(sys.argv) > 1:
    c = 120; o = Image.new('RGB', (c * 16, c * len(view)), (105, 110, 90)); dr = ImageDraw.Draw(o)
    for y, (n, im, w, s, hit) in enumerate(view):
        for d in range(8):
            for j, i in enumerate((hit[d] - 1, hit[d])):
                t = im.crop((d * w, (s + i) * w, (d + 1) * w, (s + i + 1) * w)); t.thumbnail((150, 150)); q = (t.width - c) // 2; t = t.crop((q, q, q + c, q + c)); o.paste(t, ((d * 2 + j) * c, y * c), t)
            dr.rectangle(((d * 2 + 1) * c, y * c, (d * 2 + 2) * c - 1, y * c + c - 1), outline=(220, 70, 60))
            dr.text((d * 2 * c + 2, y * c + 2), f'{n[3:]} {hit[d]}', fill='white')
    h = o.height // 2; o.crop((0, 0, o.width, h)).save(sys.argv[1] + '1.png'); o.crop((0, h, o.width, o.height)).save(sys.argv[1] + '2.png')
