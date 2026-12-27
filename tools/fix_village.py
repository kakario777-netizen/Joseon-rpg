# 집 다시 놓기: 집 그림(10칸 너비)에 맞춰 서로 10칸 넘게 띄우고, 벽이 있는 8×8칸을 막고, 그림을 키우기 전의 담 조각을 치운다
import json, os
from collections import deque
p = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), 'godot/data/map_tamra.json')
m = json.load(open(p)); W, H, B, T = m['w'], m['h'], m['block'], m['tiles']
MOVE = {(76.5, 188.5): (73.5, 186.5), (98.5, 186.5): (95.5, 186.5), (106.5, 190.5): (106.5, 184.5), (74.5, 206.5): (72.5, 204.5), (82.5, 210.5): (82.5, 210.5),
        (100.5, 208.5): (99.5, 208.5), (106.5, 202.5): None}
old = [d for d in m['deco'] if d[0] == 'house']; new = []
for d in old:
    q = MOVE.get((d[1], d[2]), (d[1], d[2]))
    if q: new.append(['house', *q])
near = lambda x, y, c, r: abs(x - c[1] + .5) <= r and abs(y - c[2] + .5) <= r
gone = [d for d in m['deco'] if d[0] == 'wall_s' and ((66 <= d[1] < 111.9 and 180 <= d[2] < 216) or any(near(int(d[1]), int(d[2]), c, 7) for c in old[-3:]))]
for d in gone: B[int(d[2]) * W + int(d[1])] = 0
keep = {(int(d[1]), int(d[2])) for d in m['deco'] if d[0] in ('harubang', 'well', 'firepit', 'lantern', 'barrels', 'crate', 'basket', 'tree', 'pine', 'rock', 'bangsatap')}
for c in old:
    for y in range(int(c[2]) - 5, int(c[2]) + 5):
        for x in range(int(c[1]) - 5, int(c[1]) + 5):
            if T[y * W + x] != 0 and (x, y) not in keep: B[y * W + x] = 0
g = {id(d) for d in gone}
def inside(d, r=5): return any(-r <= d[1] - (c[1] - .5) < r and -r <= d[2] - (c[2] - .5) < r for c in new)
drop = [d for d in m['deco'] if id(d) not in g and d[0] not in ('house', 'wall_s') and inside(d)]
print('집에 묻혀 치운 것', [(d[0], d[1], d[2]) for d in drop]); g |= {id(d) for d in drop}
for d in drop: B[int(d[2]) * W + int(d[1])] = 0
m['deco'] = [d for d in m['deco'] if id(d) not in g and d[0] != 'house'] + new
npc = {(int(n['x']), int(n['y'])) for n in m['npcs']}
for c in new:
    cx, cy = int(c[1]), int(c[2]); wet = road = 0
    for y in range(cy - 4, cy + 4):
        for x in range(cx - 4, cx + 4):
            assert (x, y) not in npc; wet += T[y * W + x] == 0; road += T[y * W + x] in (3, 4); B[y * W + x] = 1
    print(c, '물', wet, '길', road)
s = m['spawn']; q = deque([(int(s['x']), int(s['y']))]); seen = set(q)
while q:
    x, y = q.popleft()
    for a, b in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
        if 0 <= a < W and 0 <= b < H and (a, b) not in seen and not B[b * W + a]: seen.add((a, b)); q.append((a, b))
lost = [(i % W, i // W) for i in range(W * H) if not B[i] and (i % W, i // W) not in seen]
for x, y in lost: B[y * W + x] = 1
print('담 치움', len(gone), '막힌 주머니', len(lost), lost[:8])
json.dump(m, open(p, 'w'), ensure_ascii=False, separators=(',', ':'))
S = {(int(d[1]), int(d[2])) for d in m['deco'] if d[0] == 'wall_s'}; D = {(int(d[1]), int(d[2])): d[0] for d in m['deco'] if d[0] != 'wall_s'}
for y in range(178, 217): print(y, ''.join('#' if (x, y) in S else 'N' if (x, y) in npc else D[(x, y)][0].upper() if (x, y) in D else '~' if T[y * W + x] == 0 else 'x' if B[y * W + x] else ':' if T[y * W + x] in (3, 4) else '.' for x in range(62, 116)))
