# 동안경굴 2층 '물에 잠긴 옛 신당' 꾸미기 (굴 모양은 그대로, 바닥 종류와 소품만)
#   python3 tools/dress_cave2.py → data/tex/cave2_*.png, data/map_cave2.json   (몇 번 돌려도 같은 결과)
#   바닥: 18 얕은 물 · 19 신당 돌바닥 · 20 젖은 바위 바닥 · 21 붉게 물든 돌바닥(우두귀의 터)
import json, os, random
from collections import deque
import cv2, numpy as np
R = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), 'godot/data')
def load(n): return cv2.imread(f'{R}/tex/{n}.png').astype(np.float32)
def tone(im, bgr, gain, con=1.15):   # 밝기만 남기고 색을 다시 입힘
    g = im @ np.array([.114, .587, .299], np.float32); m = g.mean(); g = (g - m) * con + m
    return np.clip((g[..., None] / m) * np.array(bgr, np.float32) * gain * .62 + im * .38, 0, 255).astype(np.uint8)
cv2.imwrite(f'{R}/tex/cave2_floor.png', tone(load('cavefloor'), (76, 72, 46), 1.0))
cv2.imwrite(f'{R}/tex/cave2_flag.png', tone(load('stone'), (104, 104, 76), 1.0))
cv2.imwrite(f'{R}/tex/cave2_blood.png', tone(load('stone'), (44, 48, 104), .95, 1.35))
cv2.imwrite(f'{R}/tex/cave2_wall.png', tone(load('cavewall'), (92, 86, 52), 1.0, 1.2))

p = f'{R}/map_cave2.json'; m = json.load(open(p)); W, H = m['w'], m['h']; T, B = m['tiles'], m['block']
rnd = random.Random(12); np.random.seed(12)
KEEP = ('wall', 'cave_stairs_up', 'imugi_altar', 'cave_wreck')
for d in m['deco']:
    if d[0] not in KEEP:
        k = 1 if d[0] == 'c2_shrine' else 0
        for a in range(-k, k + 1):
            for b in range(-k, k + 1): B[(int(d[2]) + b) * W + int(d[1]) + a] = 0
m['deco'] = [d for d in m['deco'] if d[0] in KEEP]
floor = np.array([t != 11 for t in T]).reshape(H, W); sx, sy = 18, 18
def noise(k):
    n = cv2.resize(np.random.rand(H // k + 2, W // k + 2).astype(np.float32), (W, H), interpolation=cv2.INTER_CUBIC); return n
n1 = noise(9); n2 = noise(13); q = np.quantile(n1[floor], .74); q2 = np.quantile(n2[floor], .72)
OX = (41.5, 65.5); IM = (99.5, 37.5)
for y in range(H):
    for x in range(W):
        if not floor[y, x]: continue
        t = 20
        if n2[y, x] > q2: t = 19
        if n1[y, x] > q and np.hypot(x - sx, y - sy) > 7: t = 18
        dx, dy = x + .5 - OX[0], y + .5 - OX[1]; r = np.hypot(dx, dy)
        if r < 8.5 + (n1[y, x] - .5) * 3: t = 21
        r = np.hypot(x + .5 - IM[0], y + .5 - IM[1])
        if 90 <= x <= 108 and 28 <= y <= 48: t = 18 if 3.2 < r < 6.4 + (n2[y, x] - .5) * 2 else (19 if r <= 3.2 or r < 9 else t)
        T[y * W + x] = t
free = lambda x, y: 0 <= x < W and 0 <= y < H and not B[y * W + x]
used = [(d[1], d[2]) for d in m['deco'] if d[0] != 'wall']
def room(x, y, r=1): return all(free(x + a, y + b) for a in range(-r, r + 1) for b in range(-r, r + 1))
def nearwall(x, y): return any(not floor[min(H - 1, max(0, y + b)), min(W - 1, max(0, x + a))] for a in (-2, 0, 2) for b in (-2, 0, 2))
def put(k, x, y, solid=True):
    m['deco'].append([k, x + .5, y + .5]); used.append((x + .5, y + .5))
    if solid: B[y * W + x] = 1
    if k == 'c2_shrine':   # 신당은 3×3칸을 막음
        for a in (-1, 0, 1):
            for b in (-1, 0, 1): B[(y + b) * W + x + a] = 1
def spread(k, n, gap, cond=lambda x, y: True, solid=True, r=1):
    c = [(x, y) for y in range(3, H - 3) for x in range(3, W - 3) if room(x, y, r) and cond(x, y) and np.hypot(x - sx, y - sy) > 4]
    rnd.shuffle(c); k0 = n
    for x, y in c:
        if n == 0: break
        if min(max(abs(x + .5 - u), abs(y + .5 - v)) for u, v in used) < gap or not room(x, y, r): continue
        put(k, x, y, solid); n -= 1
    print(k, k0 - n)
tt = lambda x, y: T[y * W + x]
far = lambda x, y: np.hypot(x + .5 - OX[0], y + .5 - OX[1]) > 10 and np.hypot(x + .5 - IM[0], y + .5 - IM[1]) > 11
def at(k, x, y, solid=True):
    for r in range(0, 4):
        for a in range(-r, r + 1):
            for b in range(-r, r + 1):
                if max(abs(a), abs(b)) == r and room(x + a, y + b): return put(k, x + a, y + b, solid)
    print('자리 없음', k, x, y)
# 우두귀의 터: 토템 넷과 붉은 화로
for a, b in ((-5, -5), (5, -5), (-5, 5), (5, 5)): at('c2_oxtotem', int(OX[0]) + a, int(OX[1]) + b)
for a, b in ((0, -6), (0, 6), (-6, 0), (6, 0)): at('c2_brazier_red', int(OX[0]) + a, int(OX[1]) + b)
for a, b in ((-3, 2), (3, -2), (2, 4), (-2, -4)): at('cave_bones', int(OX[0]) + a, int(OX[1]) + b, False)
# 이무기의 방: 용 석상, 푸른 화로, 알과 허물
for a, b in ((-5, 6), (5, 6)): at('c2_dragon', int(IM[0]) + a, int(IM[1]) + b)
for a, b in ((-7, -3), (6, -4), (-7, 4), (6, 2)): at('c2_brazier_blue', int(IM[0]) + a, int(IM[1]) + b)
for a, b in ((-4, -5), (4, -5), (1, 8)): at('c2_eggs', int(IM[0]) + a, int(IM[1]) + b)
at('c2_shed', int(IM[0]) - 5, int(IM[1]) + 1, False); at('c2_shed', int(IM[0]) + 6, int(IM[1]) - 1, False)
spread('c2_shrine', 5, 14, lambda x, y: tt(x, y) == 19 and far(x, y), r=2)
spread('c2_dragon', 5, 9, lambda x, y: tt(x, y) == 19 and far(x, y), r=2)
spread('c2_brazier_blue', 14, 9, lambda x, y: tt(x, y) in (19, 20) and far(x, y))
spread('c2_crystal_a', 22, 6, lambda x, y: nearwall(x, y) and far(x, y))
spread('cave_pillar', 12, 5, far); spread('cave_stalagmite', 16, 4, far)
spread('c2_eggs', 5, 7, lambda x, y: x > 60 and y < 75 and far(x, y))
spread('c2_shed', 6, 8, lambda x, y: x > 55 and far(x, y), False)
spread('cave_bones', 16, 4, lambda x, y: tt(x, y) != 18 and far(x, y), False)
spread('c2_crystal_b', 34, 3, lambda x, y: nearwall(x, y) and far(x, y), False, 0)
spread('c2_mushroom', 20, 5, lambda x, y: nearwall(x, y) and far(x, y))
# 막힌 곳 없는지
s = next((sx + a, sy + b) for r in range(6) for a in range(-r, r + 1) for b in range(-r, r + 1) if free(sx + a, sy + b)); v = {s}; Q = deque([s])
while Q:
    x, y = Q.popleft()
    for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        if free(x + a, y + b) and (x + a, y + b) not in v: v.add((x + a, y + b)); Q.append((x + a, y + b))
tot = sum(1 for i in range(W * H) if not B[i]); print('열린 칸', tot, '못 가는 칸', tot - len(v))
from collections import Counter; print(Counter(T))
m['look'] = 'cave2'; json.dump(m, open(p, 'w'), ensure_ascii=False, separators=(',', ':'))
