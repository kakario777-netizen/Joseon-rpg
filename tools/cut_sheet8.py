# 8방향 시트(투명 배경) → 캐릭터별 가로 8칸 그림 + 발 위치 정보
#   python3 cut_sheet8.py 원본.png 출력폴더 왼쪽제외px 이름1,이름2,... (줄 순서, '-'는 건너뜀)
import sys, json, os
import numpy as np, cv2
from PIL import Image
src, out, xmin, names = sys.argv[1], sys.argv[2], int(sys.argv[3]), sys.argv[4].split(',')
os.makedirs(out, exist_ok=True)
a = np.asarray(Image.open(src).convert('RGBA')).copy()
m = (a[..., 3] > 90).astype(np.uint8); m[:, :xmin] = 0
k, L, st, _ = cv2.connectedComponentsWithStats(cv2.dilate(m, np.ones((5, 5), np.uint8)))
bl = [tuple(st[j]) for j in range(1, k) if st[j][3] >= 25 and st[j][4] >= 300]
bl.sort(key=lambda b: b[1] + b[3] / 2)
rows, cur = [], []
for b in bl:   # 세로 가운데가 가까우면 같은 줄
    if cur and abs((b[1] + b[3] / 2) - np.mean([c[1] + c[3] / 2 for c in cur])) > 40: rows.append(cur); cur = []
    cur.append(b)
rows.append(cur)
full = [r for r in rows if len(r) == 8]
cols = np.median(np.array([[b[0] + b[2] / 2 for b in sorted(r)] for r in full]), 0)
ed = [cols[0] - (cols[1] - cols[0]) / 2] + [(cols[i] + cols[i + 1]) / 2 for i in range(7)] + [cols[7] + (cols[7] - cols[6]) / 2]
print('rows', [len(r) for r in rows])
meta = {}
for r, name in zip(rows, names):
    if name == '-': continue
    y0 = max(0, min(b[1] for b in r) - 3); y1 = max(b[1] + b[3] for b in r) + 3
    fr = []
    for d in range(8):
        c = a[y0:y1, max(0, int(ed[d])):int(ed[d + 1])].copy()
        mm = (c[..., 3] > 90).astype(np.uint8)
        kk, LL, ss, _ = cv2.connectedComponentsWithStats(cv2.dilate(mm, np.ones((3, 3), np.uint8)))
        big = 1 + np.argmax(ss[1:, 4]); keep = np.zeros(mm.shape, bool)
        for j in range(1, kk):
            if j == big or ss[j, 4] >= 60: keep |= LL == j
        keep = cv2.dilate(keep.astype(np.uint8), np.ones((3, 3), np.uint8)).astype(bool)
        al = np.where(keep, c[..., 3], 0); al[al < 40] = 0; c[..., 3] = al
        ys, xs = np.where(al > 0); c = c[:ys.max() + 1, xs.min():xs.max() + 1]
        fr.append(c)
    H = max(f.shape[0] for f in fr); W = max(f.shape[1] for f in fr)
    sheet = np.zeros((H, W * 8, 4), np.uint8); cx = []
    for d, f in enumerate(fr):
        h, w = f.shape[:2]; ox = d * W + (W - w) // 2; sheet[H - h:, ox:ox + w] = f
        sol = f[..., 3] > 200; low = sol[int(h * 0.7):]; lx = np.where(low.any(0))[0]
        cx.append(float((W - w) // 2 + (lx.min() + lx.max()) / 2) if len(lx) else W / 2)
    Image.fromarray(sheet).save(f'{out}/{name}.png')
    sol = sheet[..., 3] > 200; ys = np.where(sol.any(1))[0]
    meta[name] = {'w': W, 'h': H, 'cx': cx, 'solid_h': int(ys.max() - ys.min() + 1)}
json.dump(meta, open(f'{out}/meta_{os.path.basename(src)}.json', 'w'))
print({k: (v['w'], v['h']) for k, v in meta.items()})
