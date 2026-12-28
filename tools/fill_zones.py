# 휑한 구역 채우기 (돌칸이 벼랑·옛 진터·검멀레 해변·하우목동 포구·동굴) + 새 몬스터 배치 + 경비병·보물상자. 한 번만 실행됨
import json, os, random, math
import numpy as np
from collections import deque, Counter
from PIL import Image
R = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), 'godot'); random.seed(41)
def L(f): return json.load(open(f'{R}/data/{f}.json'))
def D(f, o): json.dump(o, open(f'{R}/data/{f}.json', 'w'), ensure_ascii=False, separators=(',', ':'))
m = L('map_tamra'); assert not m.get('filled'), '이미 채웠음'
W, H, B, T = m['w'], m['h'], m['block'], m['tiles']; key = lambda d: (int(d[1]), int(d[2])); C = Counter()
used = {key(d) for d in m['deco']} | {(int(n['x']) + a, int(n['y']) + b) for n in m['npcs'] + m['portals'] for a in (-1, 0, 1) for b in (-1, 0, 1)}
s = m['spawn']; S0 = (int(s['x']), int(s['y']))
def reach(blk, w, h, a):
    q = deque([a]); seen = {a}
    while q:
        x, y = q.popleft()
        for c in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
            if 0 <= c[0] < w and 0 <= c[1] < h and c not in seen and not blk[c[1] * w + c[0]]: seen.add(c); q.append(c)
    return seen
def road(x, y, r=1): return any(T[(y + b) * W + x + a] in (3, 4) for a in range(-r, r + 1) for b in range(-r, r + 1))
def free(x, y, r=0, land=True): return all(0 < x + a < W and 0 < y + b < H and not B[(y + b) * W + x + a] and (x + a, y + b) not in used and T[(y + b) * W + x + a] != 0 for a in range(-r, r + 1) for b in range(-r, r + 1))
def put(k, x, y, blk=True, *extra):
    m['deco'].append([k, x + .5, y + .5, *extra]); used.add((x, y)); C[k] += 1
    if blk: B[y * W + x] = 1
def scatter(k, box, n, gap, blk=True, ok=lambda x, y: True, r=1):
    pts = []; t = 0
    while len(pts) < n and t < n * 80:
        t += 1; x = random.randrange(box[0], box[0] + box[2]); y = random.randrange(box[1], box[1] + box[3])
        if free(x, y, r) and ok(x, y) and all(max(abs(x - a), abs(y - b)) >= gap for a, b in pts): put(random.choice(k) if isinstance(k, list) else k, x, y, blk); pts.append((x, y))
    return pts
near_sea = lambda x, y, r=3: any(T[(y + b) * W + x + a] == 0 for a in range(-r, r + 1) for b in range(-r, r + 1))
Z = {z['name']: z for z in m['zones']}
def box(n): z = Z[n]; return (z['x'], z['y'], z['w'], z['h'])
# 1) 돌칸이 벼랑: 거미줄 땅 얼룩, 바위 무리, 거미줄 감긴 바위·나무, 뼈
bx = (206, 108, 24, 64); nests = []
while len(nests) < 7:
    x, y = random.randrange(208, 224), random.randrange(110, 170)
    if free(x, y, 2) and not road(x, y, 3) and all(math.hypot(x - a, y - b) > 9 for a, b in nests): nests.append((x, y))
for x, y in nests:
    rr = random.uniform(3.2, 4.6)
    for b in range(-6, 7):
        for a in range(-6, 7):
            i = (y + b) * W + x + a
            if math.hypot(a, b) < rr + random.uniform(-.9, .6) and T[i] not in (0, 3, 4): T[i] = 8
    put('web_rock', x, y)
    for k, d in (('web_tree', 3), ('cave_bones', 2), ('rock_b', 4)):
        for _ in range(20):
            an = random.uniform(0, 6.28); a, b = x + round(math.cos(an) * d), y + round(math.sin(an) * d)
            if free(a, b): put(k, a, b, k != 'cave_bones'); break
scatter(['rock_a', 'rock_b', 'rock_a', 'rock_c'], bx, 46, 3, ok=lambda x, y: near_sea(x, y, 5) and not road(x, y))
scatter(['cave_stalagmite', 'rock_b'], bx, 10, 6, ok=lambda x, y: not road(x, y))
scatter('grass_tuft', bx, 26, 3, False, r=0, ok=lambda x, y: not road(x, y, 0))
# 2) 옛 진터: 돌담 대신 무너진 성벽(문·벽 조각), 깃발, 부서진 돌무더기, 뼈, 모닥불
fort = lambda x, y: 165 <= x <= 195 and 177 <= y <= 200
old = [d for d in m['deco'] if d[0] == 'wall_s' and fort(*key(d))]
for d in old: B[int(d[2]) * W + int(d[1])] = 0; used.discard(key(d))
ids = {id(d) for d in old}; m['deco'] = [d for d in m['deco'] if id(d) not in ids]
P = L('props'); r2 = .7071
def fort_piece(k, x, y, flip):   # 그림 밑의 실제 벽 줄을 따라 막는다 (성문은 아치 자리만 열어 둠)
    w = P[k]['n'] * 1.4142; sb, tl = P[k]['sb'], P[k]['tilt']; m['deco'].append([k, x + .5, y + .5, int(flip)]); C[k] += 1
    for i in range(int(w / .2) + 1):
        lx = -w / 2 + w * .03 + i * .2 * .94
        if lx > w / 2 * .97: break
        if k == 'fort_gate' and P[k]['open'][0] < lx < P[k]['open'][1]: continue
        for th in (-.35, .1):
            f = w / 2 - sb + tl * lx + th; sx = -lx if flip else lx
            gx, gy = int(math.floor(x + .5 + r2 * (sx + f))), int(math.floor(y + .5 + r2 * (-sx + f)))
            if T[gy * W + gx] != 0: B[gy * W + gx] = 1; used.add((gx, gy))
im = Image.open(f'{R}/assets/props/fort_gate.png')
for k, x, y, f in (('fort_gate', 175, 178, 0), ('fort_wall', 185, 178, 0), ('fort_wall', 191, 179, 0), ('fort_wall', 194, 184, 1), ('fort_gate', 194, 192, 1), ('fort_wall', 166, 184, 1), ('fort_wall', 166, 190, 1)): fort_piece(k, x, y, f)
ins = (169, 182, 23, 15)
scatter('banner', ins, 5, 6, ok=lambda x, y: True); scatter('ruin_wall', ins, 5, 6); scatter('cave_bones', ins, 7, 4, False); scatter(['rock_c', 'rock_a'], ins, 6, 5)
scatter('grass_tuft', (167, 180, 27, 20), 26, 2, False, r=0); scatter('firepit', (177, 186, 8, 6), 1, 9)
# 3) 검멀레 해변: 난파선, 뗏목, 갯바위, 뼈
bx = box('검멀레 해변'); cave = next(p for p in m['portals'] if p['kind'] == 'cave'); away = lambda x, y: math.hypot(x - cave['x'], y - cave['y']) > 5
scatter('cave_wreck', bx, 2, 12, ok=lambda x, y: near_sea(x, y, 4) and away(x, y), r=2)
scatter(['rock_a', 'rock_b', 'rock_a'], bx, 18, 3, ok=lambda x, y: away(x, y) and not road(x, y))
scatter('cave_bones', bx, 5, 5, False, ok=away); scatter('netrack', bx, 1, 9, ok=lambda x, y: near_sea(x, y, 5) and away(x, y)); scatter('logs', bx, 2, 6, ok=away)
scatter('grass_tuft', bx, 12, 3, False, r=0, ok=lambda x, y: not near_sea(x, y, 2))
# 4) 하우목동: 고사리 대신 갈대밭, 버려진 포구 살림
bx = box('하우목동 포구'); inb = lambda d: bx[0] <= d[1] < bx[0] + bx[2] and bx[1] <= d[2] < bx[1] + bx[3]
n0 = len(m['deco']); m['deco'] = [d for d in m['deco'] if not (d[0] == 'fern' and inb(d))]; C['고사리 치움'] = n0 - len(m['deco']); used = {u for u in used if not (bx[0] <= u[0] < bx[0] + bx[2] and bx[1] <= u[1] < bx[1] + bx[3])} | {key(d) for d in m['deco'] if inb(d)}
beds = [(random.randrange(60, 94), random.randrange(26, 50)) for _ in range(40)]; beds = [b for b in beds if free(*b) and not road(*b, 2)][:11]
for x, y in beds:   # 무리 지어 자라게
    for _ in range(random.randrange(9, 16)):
        a, b = x + round(random.gauss(0, 2.1)), y + round(random.gauss(0, 2.1))
        if free(a, b) and not road(a, b) and T[b * W + a] != 14: put('shrub_b', a, b, False)
scatter('cave_wreck', bx, 1, 9, ok=lambda x, y: near_sea(x, y, 4), r=2); scatter('netrack', bx, 2, 9, ok=lambda x, y: near_sea(x, y, 5)); scatter(['jars', 'logs', 'mulheobeok'], bx, 5, 5, ok=lambda x, y: near_sea(x, y, 7)); scatter('boat', bx, 1, 9, ok=lambda x, y: near_sea(x, y, 3), r=2)
# 5) 사람·상자
for i, (x, y) in enumerate(((107, 194), (71, 199))):
    x, y = min(((a, b) for a in range(x - 5, x + 6) for b in range(y - 5, y + 6) if free(a, b, 1) and not road(a, b, 0)), key=lambda c: math.hypot(c[0] - x, c[1] - y), default=(x, y))
    m['npcs'].append({'id': f'guard{i+1}', 'name': ['경비병 창석', '경비병 만복'][i], 'x': x + .5, 'y': y + .5, 'quest': False, 'sells': [], 'kind': 'guard', 'model': 'npc_guard'}); B[y * W + x] = 1; used.add((x, y)); print('경비병', x, y)
lh = next(d for d in m['deco'] if d[0] == 'lighthouse'); lx, ly = key(lh)
x, y = min(((a, b) for a in range(lx - 6, lx + 7) for b in range(ly - 6, ly + 7) if free(a, b, 1) and a + b > lx + ly), key=lambda c: math.hypot(c[0] - lx - 2, c[1] - ly - 2))
m['npcs'].append({'id': 'chest', 'name': '낡은 보물상자', 'x': x + .5, 'y': y + .5, 'quest': False, 'sells': [], 'kind': 'chest', 'model': 'chest'}); B[y * W + x] = 1; print('상자', x, y)
# 6) 몬스터
def mobs(n, d):
    z = Z[n]; have = {a[0]: a for a in z['mobs']}
    for k, c in d.items():
        if k in have: have[k][1] = c
        else: z['mobs'].append([k, c])
mobs('밭담 들판', {'kkoma': 16, 'rat': 34}); mobs('하우목동 포구', {'hound': 7, 'wolf': 10}); mobs('하고수동 해변', {'dokkaebi_ar': 5, 'dokkaebi': 6})
mobs('비양도', {'dokkaebi': 18, 'dokkaebi_ar': 8, 'dokkaebi_jang': 5}); mobs('산담 무덤', {'gangsi': 10, 'skeleton': 16, 'wonggwi': 10}); mobs('검멀레 해변', {'gangsi': 7})
# 막힌 주머니 확인
r = reach(B, W, H, S0); lost = [i for i in range(W * H) if not B[i] and (i % W, i // W) not in r]
for i in lost: B[i] = 1
print(dict(C), '막힌 주머니', len(lost)); m['filled'] = 1; D('map_tamra', m)
for f, add in (('map_cave1', {'gangsi': 14, 'dokkaebibul': 10, 'spider': 8, 'skeleton': 32, 'wonggwi': 20}), ('map_cave2', {'skel_knight': 26, 'wonggwi': 12, 'spider_k': 8, 'dokkaebibul': 6})):
    c = L(f); z = c['zones'][0]; have = {a[0]: a for a in z['mobs']}
    for k, n in add.items():
        if k in have: have[k][1] = n
        else: z['mobs'].append([k, n])
    if f == 'map_cave2':   # 우두귀 자리: 들어온 곳·이무기 방에서 먼 넓은 바닥
        w, h, b = c['w'], c['h'], c['block']; up = c['portals'][0]; rr = reach(b, w, h, min(((x, y) for y in range(h) for x in range(w) if not b[y * w + x]), key=lambda q: math.hypot(q[0] - up['x'], q[1] - up['y'])))
        best = max(((x, y) for y in range(8, h - 8) for x in range(8, w - 8) if (x, y) in rr and math.hypot(x - up['x'], y - up['y']) > 35 and math.hypot(x - 99, y - 37) > 30), key=lambda q: sum((q[0] + i, q[1] + j) in rr for i in range(-5, 6) for j in range(-5, 6)))
        c['zones'].append({'name': '우두귀의 터', 'x': best[0] - 5, 'y': best[1] - 5, 'w': 11, 'h': 11, 'mobs': [['udugwi', 1]], 'all': False, 'avoid': None}); print('우두귀', best)
    D(f, c)
