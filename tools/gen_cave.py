# 동안경굴(바다 동굴) 1·2층을 자연 동굴 모양으로 만들기
#   python3 tools/gen_cave.py → godot/data/map_cave1.json, map_cave2.json
import json, os, random
from collections import deque
import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FLOOR, VOID = 17, 11

def automata(W, H, seed, fill=0.47, steps=5):
    r = np.random.RandomState(seed)
    g = r.rand(H, W) < fill
    g[0, :] = g[-1, :] = g[:, 0] = g[:, -1] = True
    for _ in range(steps):
        n = sum(np.roll(np.roll(g, dy, 0), dx, 1) for dy in (-1, 0, 1) for dx in (-1, 0, 1)) - g
        g = (n >= 5) | ((n >= 4) & g)
        g[:2, :] = g[-2:, :] = g[:, :2] = g[:, -2:] = True
    return g   # True = 바위

def bfs(open_, start):
    H, W = open_.shape
    d = np.full((H, W), -1, int); q = deque([start]); d[start[1], start[0]] = 0
    while q:
        x, y = q.popleft()
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            nx, ny = x + dx, y + dy
            if 0 <= nx < W and 0 <= ny < H and open_[ny, nx] and d[ny, nx] < 0:
                d[ny, nx] = d[y, x] + 1; q.append((nx, ny))
    return d

def carve_circle(rock, cx, cy, r):
    H, W = rock.shape
    for y in range(max(2, cy - r), min(H - 2, cy + r + 1)):
        for x in range(max(2, cx - r), min(W - 2, cx + r + 1)):
            if (x - cx) ** 2 + (y - cy) ** 2 <= r * r: rock[y, x] = False

def carve_line(rock, a, b, w=2):
    n = max(abs(a[0] - b[0]), abs(a[1] - b[1])) + 1
    for i in range(n):
        x = round(a[0] + (b[0] - a[0]) * i / n); y = round(a[1] + (b[1] - a[1]) * i / n)
        carve_circle(rock, x, y, w)

def build(mid, name, W, H, seed, start, up, down=None, boss=False):
    R = random.Random(seed)
    rock = automata(W, H, seed)
    carve_circle(rock, start[0], start[1], 5)
    # 가장 큰 덩어리만 남기고, 시작점과 이어지게
    for _ in range(6):
        d = bfs(~rock, start)
        if (d >= 0).sum() > (~rock).sum() * 0.9: break
        # 끊긴 큰 덩어리를 굴로 이어 붙임
        lone = np.argwhere((~rock) & (d < 0))
        if len(lone) == 0: break
        y, x = lone[R.randrange(len(lone))]
        near = np.argwhere(d >= 0); j = ((near - [y, x]) ** 2).sum(1).argmin()
        carve_line(rock, (x, y), (near[j][1], near[j][0]), 1)
    d = bfs(~rock, start)
    rock[(d < 0)] = True
    d = bfs(~rock, start)
    far = np.unravel_index(np.argmax(d), d.shape); far = (int(far[1]), int(far[0]))
    deco = []; block = rock.copy()
    zones = []
    portals = [dict(x=start[0] + 0.5, y=start[1] - 1.5, to=up[0], tx=0, ty=0, name=up[1], kind='up', nomesh=True)]
    deco.append([up[2], start[0] + 0.5, start[1] - 2.2])
    for yy in range(start[1] - 3, start[1] - 1):
        for xx in range(start[0] - 1, start[0] + 2): block[yy, xx] = True
    block[start[1] - 2, start[0]] = False   # 입구 칸은 밟을 수 있게
    if boss:   # 이무기의 방: 가장 먼 곳에 둥근 방 + 제단
        bx, by = far
        bx = min(max(bx, 12), W - 12); by = min(max(by, 12), H - 12)
        carve_circle(rock, bx, by, 9)
        d2 = bfs(~rock, start)
        if d2[by, bx] < 0: carve_line(rock, far, (bx, by), 2)
        block = rock | block
        block[rock == False] = block[rock == False] & False
        for yy in range(start[1] - 3, start[1] - 1):
            for xx in range(start[0] - 1, start[0] + 2): block[yy, xx] = True
        block[start[1] - 2, start[0]] = False
        deco.append(['imugi_altar', bx + 0.5, by + 0.5])
        for yy in range(by - 2, by + 3):
            for xx in range(bx - 2, bx + 3):
                if abs(xx - bx) + abs(yy - by) <= 3: block[yy, xx] = True
        for a in range(0, 360, 60):
            import math
            tx = int(bx + math.cos(math.radians(a)) * 7); ty = int(by + math.sin(math.radians(a)) * 7)
            if not rock[ty, tx]: deco.append(['cave_torch', tx + 0.5, ty + 0.5]); block[ty, tx] = True
        zones.append(dict(name='이무기의 방', x=bx - 6, y=by - 6, w=13, h=13, mobs=[['imugi', 1]], all=False, avoid=dict(x=bx - 3, y=by - 3, w=7, h=7)))
        boss_area = (bx - 10, by - 10, bx + 10, by + 10)
    else:
        boss_area = None
    if down:
        dx_, dy_ = far
        portals.append(dict(x=dx_ + 0.5, y=dy_ + 0.5, to=down[0], tx=0, ty=0, name=down[1], kind='down', nomesh=True))
        deco.append([down[2], dx_ + 0.5, dy_ + 0.5])
        for a, b in ((1, 1), (2, 2), (1, 2), (2, 1)):   # 도착 칸(+1,+1) 비우기
            rock[dy_ + b, dx_ + a] = False; block[dy_ + b, dx_ + a] = False
    # 소품 흩기 — 사방이 트인 곳에만, 입구·출구 근처 제외
    fl = np.argwhere(~block)
    R.shuffle(fl := [tuple(p) for p in fl])
    used = set()
    def clear(x, y, r):
        for yy in range(y - r, y + r + 1):
            for xx in range(x - r, x + r + 1):
                if not (0 <= xx < W and 0 <= yy < H) or block[yy, xx] or (xx, yy) in used: return False
        return True
    def far_from_ports(x, y):
        if boss_area and boss_area[0] <= x <= boss_area[2] and boss_area[1] <= y <= boss_area[3]: return False
        return all(abs(x - p['x']) + abs(y - p['y']) > 8 for p in portals)
    want = {'cave_pillar': 26, 'cave_stalagmite': 34, 'cave_tidepool': 10, 'cave_wreck': 3 if not boss else 1, 'cave_bones': 30, 'cave_torch': 14}
    rad = {'cave_pillar': 2, 'cave_stalagmite': 1, 'cave_tidepool': 2, 'cave_wreck': 2, 'cave_bones': 1, 'cave_torch': 1}
    blk = {'cave_pillar': [(0, 0), (-1, 0), (0, -1), (-1, -1)], 'cave_stalagmite': [(0, 0)], 'cave_tidepool': [(0, 0), (-1, 0), (1, 0)],
           'cave_wreck': [(0, 0), (-1, 0), (1, 0), (0, -1)], 'cave_bones': [], 'cave_torch': [(0, 0)]}
    for k, n in want.items():
        c = 0
        for (y, x) in fl:
            if c >= n: break
            if not clear(x, y, rad[k]) or not far_from_ports(x, y): continue
            deco.append([k, x + 0.5, y + 0.5]); c += 1
            for yy in range(y - rad[k], y + rad[k] + 1):
                for xx in range(x - rad[k], x + rad[k] + 1): used.add((xx, yy))
            for ox, oy in blk[k]: block[y + oy, x + ox] = True
    # 막혀서 끊긴 곳은 바위로
    d = bfs(~block, (start[0], start[1]))
    lost = (~block) & (d < 0); block[lost] = True
    # 벽: 바닥과 맞닿은 바위 가장자리에만 상자(나머지는 어둠)
    tiles = np.where(rock, VOID, FLOOR).astype(int)
    edge = rock & (sum(np.roll(np.roll(~rock, dy, 0), dx, 1) for dy in (-1, 0, 1) for dx in (-1, 0, 1)) > 0)
    for y, x in np.argwhere(edge): deco.append(['wall', x + 0.5, y + 0.5])
    zones.insert(0, dict(name=name, x=1, y=1, w=W - 2, h=H - 2, mobs=[], all=True, avoid=dict(x=start[0] - 8, y=start[1] - 8, w=17, h=17)))
    m = dict(id=mid, name=name, w=W, h=H, type='cave', tiles=[int(v) for v in tiles.flatten()], block=[int(v) for v in block.flatten()],
             deco=deco, portals=portals, village=None, spawn=None, zones=zones, npcs=[])
    print(mid, '바닥', int((~block).sum()), '소품', len([d for d in deco if d[0] != 'wall']), '벽', int(edge.sum()), '먼 곳', far)
    return m

old1 = json.load(open(f'{ROOT}/godot/data/map_cave1.json')); old2 = json.load(open(f'{ROOT}/godot/data/map_cave2.json'))
c1 = build('cave1', '동안경굴 1층', 128, 128, 11, (20, 20), ('tamra', '동굴 밖으로', 'cave_exit'), ('cave2', '2층으로', 'cave_stairs_down'))
c1['zones'][0]['mobs'] = old1['zones'][0]['mobs']
c2 = build('cave2', '동안경굴 2층', 112, 112, 23, (18, 18), ('cave1', '1층으로', 'cave_stairs_up'), None, boss=True)
c2['zones'][0]['mobs'] = old2['zones'][0]['mobs']
for m in (c1, c2):
    json.dump(m, open(f"{ROOT}/godot/data/map_{m['id']}.json", 'w'), ensure_ascii=False, separators=(',', ':'))
