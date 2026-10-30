# render_0ad.py 결과 낱장 → 게임용 시트(godot/assets/sprites/이름.png) + data/sprites.json 갱신
import json, os, sys, glob
import numpy as np
from PIL import Image

OUT = sys.argv[1]
ROOT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), 'godot')
meta_all = json.load(open(f'{ROOT}/data/sprites.json'))
for d in sorted(glob.glob(f'{OUT}/*/meta.json')):
    name = os.path.basename(os.path.dirname(d)); m = json.load(open(d))
    C = m['w']; rows = m['rows']
    sheet = Image.new('RGBA', (C * 8, C * rows))
    for r in range(rows):
        for k in range(8):
            p = f'{OUT}/{name}/{r:02d}_{k}.png'
            if os.path.exists(p): sheet.paste(Image.open(p).convert('RGBA'), (k * C, r * C))
    # 방향마다 발 위치(서 있는 첫 프레임의 아래쪽 가운데)
    a = np.asarray(sheet)[..., 3] > 128
    cx = []
    for k in range(8):
        cell = a[0:C, k * C:(k + 1) * C]
        ys = np.where(cell.any(1))[0]
        if len(ys) == 0: cx.append(C / 2); continue
        low = cell[int(ys.max() - (ys.max() - ys.min()) * 0.35):ys.max() + 1]
        xs = np.where(low.any(0))[0]; cx.append(float((xs.min() + xs.max()) / 2))
        if k == 0: foot = int(ys.max())
    sheet.save(f'{ROOT}/assets/sprites/{name}.png')
    m['cx'] = cx; m['foot'] = foot
    meta_all[name] = m
    print(name, sheet.size)
json.dump(meta_all, open(f'{ROOT}/data/sprites.json', 'w'))
