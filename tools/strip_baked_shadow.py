# 픽셀랩 그림에 박혀 나온 발밑 회색 그림자 판 지우기 (게임이 그림자를 따로 그린다)
import json, os, sys
import numpy as np
from PIL import Image
from scipy import ndimage as N
R = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), 'godot'); M = json.load(open(f'{R}/data/sprites.json'))
for n, m in M.items():
    f = f'{R}/assets/sprites/{n}.png'
    if not n.startswith('px_') or not os.path.exists(f): continue
    a = np.asarray(Image.open(f).convert('RGBA')).copy(); w, h, ft = m['w'], m['h'], int(m['foot']); tot = cells = 0
    for r in range(a.shape[0] // h):
        for d in range(8):
            c = a[r * h:(r + 1) * h, d * w:(d + 1) * w]; z = c[ft - 32:ft + 14].astype(int)
            g = (z[..., 3] > 0) & (z[..., :3].max(-1) - z[..., :3].min(-1) <= 6) & (abs(z[..., :3].mean(-1) - 91) <= 9)
            # 넓고 고른 한 색 덩어리만 (옷·장화의 명암은 색이 자잘하게 섞여 남는다)
            flat = np.zeros_like(g); q = z[..., 0] * 65536 + z[..., 1] * 256 + z[..., 2]
            for v, k in zip(*np.unique(q[g], return_counts=True)):
                if k >= 40: flat |= g & (q == v)
            if flat.sum() < 40: continue
            lb, k = N.label(flat, np.ones((3, 3))); sz = N.sum(flat, lb, range(1, k + 1))
            kill = np.isin(lb, [i + 1 for i in range(k) if sz[i] >= 6])
            c[ft - 32:ft + 14][kill] = 0; tot += int(kill.sum()); cells += 1
    if tot: print(n, '칸', cells, '픽셀', tot)
    if tot and (len(sys.argv) < 2 or n in sys.argv[1:]): Image.fromarray(a).save(f)
