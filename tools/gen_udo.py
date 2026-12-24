# 시작 섬 '우도' 지도 만들기 (claude/탐라도_지도기획.md 기준)
#   python3 tools/gen_udo.py  →  godot/data/map_tamra.json
import json, math, os, random
from collections import deque
import numpy as np
from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
W = H = 256
R = random.Random(7)
WATER, SAND, GRASS, PATH, STONE, DARK, ROCK, GRASS2, WEB, MOUNT, BLACK = range(11)
BARLEY, CANOLA, WSAND, BSAND, BASALT = 12, 13, 14, 15, 16

# ---------------- 부드러운 노이즈 ----------------
def vnoise(scale, seed):
    rr = np.random.RandomState(seed)
    g = rr.rand(H // scale + 3, W // scale + 3)
    im = Image.fromarray((g * 255).astype(np.uint8)).resize(((W // scale + 3) * scale, (H // scale + 3) * scale), Image.BICUBIC)
    return np.asarray(im, dtype=np.float32)[:H, :W] / 255.0
NZ = vnoise(16, 1) * 0.55 + vnoise(6, 2) * 0.3 + vnoise(3, 3) * 0.15

# ---------------- 섬 모양 (누운 소) ----------------
OUT = [(95, 22), (130, 17), (165, 23), (186, 36), (199, 55), (201, 72), (203, 92), (212, 110), (221, 136), (224, 166),
       (219, 190), (229, 204), (233, 222), (222, 239), (200, 243), (180, 237), (165, 224), (142, 223), (120, 227),
       (99, 225), (80, 220), (65, 208), (54, 190), (41, 170), (33, 145), (31, 118), (37, 90), (47, 64), (61, 41), (78, 28)]
BIYANG = [(209, 47), (222, 40), (236, 45), (241, 58), (236, 72), (222, 77), (210, 71), (206, 59)]

def wobble(poly, amp, seed):
    rr = random.Random(seed); out = []
    n = len(poly)
    for i in range(n):
        a, b = poly[i], poly[(i + 1) % n]
        seg = max(2, int(math.dist(a, b) / 3))
        for k in range(seg):
            t = k / seg
            x = a[0] + (b[0] - a[0]) * t; y = a[1] + (b[1] - a[1]) * t
            dx, dy = b[1] - a[1], -(b[0] - a[0]); L = math.hypot(dx, dy) or 1
            off = (math.sin(i * 1.7 + k * 0.9 + seed) * 0.6 + rr.uniform(-1, 1)) * amp
            out.append((x + dx / L * off, y + dy / L * off))
    return out

def raster(poly):
    S = 4
    im = Image.new('L', (W * S, H * S), 0)
    ImageDraw.Draw(im).polygon([(x * S, y * S) for x, y in poly], fill=255)
    return np.asarray(im.resize((W, H), Image.BOX)) > 127

land = raster(wobble(OUT, 3.6, 3)) | raster(wobble(BIYANG, 1.6, 5))
causeway = np.zeros((H, W), bool)
for x in range(188, 212):
    for y in range(57, 61): causeway[y, x] = True
land |= causeway

T = np.full((H, W), WATER, np.uint8)
T[land] = GRASS
BLK = np.zeros((H, W), np.uint8)
deco = []
def put(k, x, y, blk=True, fp=0):
    deco.append([k, round(x, 2), round(y, 2)])
    if blk:
        xi, yi = int(x), int(y)
        for j in range(yi - fp, yi + 1 + (fp > 0)):
            for i in range(xi - fp, xi + 1 + (fp > 0)):
                if 0 <= i < W and 0 <= j < H: BLK[j, i] = 1

def inr(x, y, r): return r[0] <= x < r[2] and r[1] <= y < r[3]
NZ2 = vnoise(10, 11) * 0.7 + vnoise(4, 12) * 0.3
def inz(x, y, r, m=9):
    # 상자 경계를 노이즈로 흐트러뜨림 (네모 티 안 나게)
    if isinstance(r, str): r = Z[r]
    dx = max(r[0] - x, x - r[2] + 1, 0); dy = max(r[1] - y, y - r[3] + 1, 0)
    inside = min(x - r[0], r[2] - 1 - x, y - r[1], r[3] - 1 - y)
    d = math.hypot(dx, dy) if (dx or dy) else -inside
    return d < (NZ2[min(y, H - 1), min(x, W - 1)] - 0.5) * m * 2
def dist_water():
    d = np.full((H, W), 99, np.int32); q = deque()
    for y in range(H):
        for x in range(W):
            if not land[y, x]: d[y, x] = 0; q.append((x, y))
    while q:
        x, y = q.popleft()
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            nx, ny = x + dx, y + dy
            if 0 <= nx < W and 0 <= ny < H and d[ny, nx] > d[y, x] + 1:
                d[ny, nx] = d[y, x] + 1; q.append((nx, ny))
    return d
DW = dist_water()

# 구역 상자 (x0,y0,x1,y1)
Z = dict(
    village=(68, 182, 110, 214), dock=(80, 214, 102, 226), train=(112, 188, 130, 206),
    fields=(100, 122, 172, 186), seobin=(32, 108, 62, 178), hill=(40, 50, 88, 106), haumok=(58, 22, 98, 52),
    gotjawal=(96, 28, 172, 112), hagosu=(172, 42, 202, 84), biyang=(196, 38, 244, 80), tombs=(172, 118, 208, 168),
    cliff=(204, 108, 228, 172), jinteo=(158, 172, 200, 206), udobong=(190, 198, 236, 242), geommeolle=(166, 218, 196, 244))

# ---------------- 바닥 ----------------
for y in range(H):
    for x in range(W):
        if not land[y, x]: continue
        n = NZ[y, x]; d = DW[y, x]
        east = x + (n - 0.5) * 30 > 150
        if d <= 2 + (n > 0.6):
            T[y, x] = BASALT if east else SAND
        elif n > 0.62: T[y, x] = GRASS2
        if inz(x, y, 'seobin') and d <= 7 + n * 4: T[y, x] = WSAND
        if inz(x, y, 'hagosu') and d <= 6 + n * 3: T[y, x] = WSAND
        if inz(x, y, 'hill'): T[y, x] = BASALT if n > 0.45 else GRASS2
        if inz(x, y, 'gotjawal') and d > 3: T[y, x] = DARK if n < 0.66 else ROCK
        if inz(x, y, 'tombs') and d > 2: T[y, x] = GRASS2
        if inz(x, y, 'cliff'): T[y, x] = BASALT if n > 0.5 or d <= 4 else GRASS2
        if inz(x, y, 'jinteo'): T[y, x] = GRASS2 if n > 0.5 else GRASS
        if inz(x, y, 'geommeolle') and d <= 6: T[y, x] = BSAND
        if causeway[y, x]: T[y, x] = STONE
# 돌칸이 벼랑 거미줄
for y in range(Z['cliff'][1], Z['cliff'][3]):
    for x in range(Z['cliff'][0], Z['cliff'][2]):
        if land[y, x] and NZ[y, x] < 0.3 and NZ2[y, x] < 0.45 and DW[y, x] > 3 and inz(x, y, 'cliff', 5): T[y, x] = WEB

# ---------------- 우도봉 (언덕 + 나선 오르막) ----------------
HC = (211, 220); HR = 15
for y in range(H):
    for x in range(W):
        r = math.hypot(x - HC[0], y - HC[1])
        if r < HR + 4 and land[y, x]:
            T[y, x] = GRASS2 if r < HR - 3 else MOUNT
ramp = []
for k in range(120):   # 북서쪽 입구에서 시계방향으로 한 바퀴 돌아 꼭대기로
    t = k / 119
    a = math.radians(215 + 300 * t); r = HR + 4.5 - (HR + 2.5) * t
    ramp.append((HC[0] + math.cos(a) * r, HC[1] + math.sin(a) * r))
for y in range(H):
    for x in range(W):
        r = math.hypot(x - HC[0], y - HC[1])
        if HR - 3 <= r < HR + 4 and land[y, x]:
            BLK[y, x] = 1
for (px, py) in ramp:
    for dy in (-1, 0, 1):
        for dx in (-1, 0, 1):
            xi, yi = int(px + dx), int(py + dy)
            if land[yi, xi]: BLK[yi, xi] = 0; T[yi, xi] = PATH
for y in range(H):   # 언덕 바깥 벼랑에 바위
    for x in range(W):
        r = math.hypot(x - HC[0], y - HC[1])
        if HR + 2.5 <= r < HR + 4 and land[y, x] and BLK[y, x] and R.random() < 0.22: put('rock', x + 0.5, y + 0.5)

# ---------------- 길 4갈래 ----------------
def road(pts, wid=1):
    out = []
    for i in range(len(pts) - 1):
        a, b = pts[i], pts[i + 1]; n = int(math.dist(a, b) * 2) + 1
        for k in range(n):
            t = k / n; x = a[0] + (b[0] - a[0]) * t; y = a[1] + (b[1] - a[1]) * t
            x += math.sin(y * 0.21 + i) * 1.2; y += math.sin(x * 0.17 + i) * 1.0
            out.append((x, y))
    cells = set()
    for x, y in out:
        for dy in range(-wid, wid + 1):
            for dx in range(-wid, wid + 1):
                if abs(dx) + abs(dy) <= wid + 0: cells.add((int(x + dx), int(y + dy)))
    for x, y in cells:
        if 0 <= x < W and 0 <= y < H and land[y, x]:
            if T[y, x] not in (MOUNT,): T[y, x] = PATH
            BLK[y, x] = 0
    return cells
ROADS = set()
ROADS |= road([(100, 192), (112, 180), (126, 160), (132, 136), (134, 116), (128, 96), (112, 72), (88, 44), (78, 36)])   # 북쪽: 들판→곶자왈→하우목동
ROADS |= road([(74, 196), (60, 184), (50, 160), (48, 132), (56, 108), (64, 86), (70, 66)])                           # 서쪽: 해안길→서빈백사→서북 언덕
ROADS |= road([(104, 198), (132, 196), (150, 170), (176, 146), (186, 120), (188, 96), (186, 74), (196, 59), (212, 59), (222, 60)])  # 동쪽: 산담→하고수동→둑길→비양도
ROADS |= road([(96, 210), (126, 214), (150, 208), (170, 196), (186, 202), (192, 222), (188, 232)])                    # 남동: 진터→우도봉 입구→검멀레
ROADS |= road([(150, 168), (178, 186)])      # 들판에서 진터로
ROADS |= road([(196, 205), (198, 206)])
road_m = np.zeros((H, W), bool)
for x, y in ROADS:
    if 0 <= x < W and 0 <= y < H: road_m[y, x] = True
near_road = np.zeros((H, W), bool)
for x, y in ROADS:
    for dy in range(-2, 3):
        for dx in range(-2, 3):
            if 0 <= x + dx < W and 0 <= y + dy < H: near_road[y + dy, x + dx] = True

def free(x, y, keep_road=True):
    return 0 <= x < W and 0 <= y < H and land[y, x] and not BLK[y, x] and not (keep_road and near_road[y, x])

# ---------------- 천진 마을 ----------------
vx0, vy0, vx1, vy1 = Z['village']
for y in range(vy0, vy1):
    for x in range(vx0, vx1):
        if land[y, x]: T[y, x] = PATH if NZ[y, x] < 0.55 else GRASS
for y in range(194, 202):          # 우물 광장
    for x in range(84, 96): T[y, x] = STONE
PLAZA = (90, 198)
houses = [(76, 188), (84, 186), (98, 186), (106, 190), (74, 206), (82, 210), (100, 208), (106, 202)]
for hx, hy in houses:
    put('house', hx + 0.5, hy + 0.5, fp=3)
    for i in range(-4, 4):          # 집 둘레 돌담(앞쪽은 정낭 자리로 비움)
        for (wx, wy) in ((hx + i, hy - 4), (hx - 4, hy + i), (hx + 3, hy + i)):
            if free(wx, wy) and not (wx == hx and wy == hy - 4) and inr(wx, wy, Z['village']): put('wall_s', wx + 0.5, wy + 0.5)
put('firepit', 90.5, 197.5); put('lantern', 86.5, 195.5); put('lantern', 94.5, 200.5)
put('harubang', 109.5, 195.5); put('harubang', 109.5, 199.5)          # 동쪽 입구
put('harubang', 69.5, 193.5); put('harubang', 69.5, 197.5)            # 서쪽 입구
put('barrels', 96.5, 194.5); put('crate', 83.5, 201.5); put('basket', 97.5, 201.5)
put('bangsatap', 112.5, 182.5); put('bangsatap', 64.5, 186.5)        # 마을 밖 길목 돌탑
NPCS = [
    dict(id='guide', name='길잡이 복실', x=91.5, y=195.5, quest=True, sells=[]),
    dict(id='shop', name='주막 상인 순덕', x=87.5, y=192.5, quest=False,
         sells=['potion_s', 'jumeokbap', 'tteok', 'potion_m', 'potion_l', 'haste', 'identify', 'uncurse', 'teleport', 'return_tal', 'ench_wpn', 'ench_arm']),
    dict(id='smith', name='대장장이 돌쇠', x=95.5, y=192.5, quest=False,
         sells=['bisu', 'hwando', 'cheoltoe', 'woldo', 'wood_shield', 'jeonrip', 'tugu', 'leather', 'swaeja', 'iron_armor', 'dopo', 'leather_glove', 'jipsin', 'leather_boots']),
]
NPCS.append(dict(id='store', name='창고지기 막동', x=83.5, y=196.5, quest=False, sells=[], kind='store', model='npc_store'))
NPCS.append(dict(id='ferry', name='사공 덕배', x=90.5, y=214.5, quest=False, sells=[], kind='ferry', model='npc_ferry'))
SPAWN = (90.5, 202.5)

# 천진 포구: 돌 선착장
for y in range(214, 232):
    for x in range(88, 92):
        T[y, x] = STONE; land[y, x] = True; BLK[y, x] = 0
put('boat', 93.5, 229.5, blk=False); put('harubang', 92.5, 214.5)

# ---------------- 수련 마당 ----------------
tx0, ty0, tx1, ty1 = Z['train']
for y in range(ty0, ty1):
    for x in range(tx0, tx1):
        T[y, x] = PATH
        edge = x in (tx0, tx1 - 1) or y in (ty0, ty1 - 1)
        if edge and not (y in (196, 197, 198) and x == tx0) and not road_m[y, x]: put('wall_s', x + 0.5, y + 0.5)

# ---------------- 밭담 들판 (돌담 미로) ----------------
fx0, fy0, fx1, fy1 = Z['fields']
xs = [fx0]; ys = [fy0]
while xs[-1] < fx1: xs.append(xs[-1] + R.randint(8, 12))
while ys[-1] < fy1: ys.append(ys[-1] + R.randint(7, 11))
for j in range(len(ys) - 1):
    for i in range(len(xs) - 1):
        x0, x1, y0, y1 = xs[i], min(xs[i + 1], fx1), ys[j], min(ys[j + 1], fy1)
        kind = R.choice([BARLEY, BARLEY, CANOLA, GRASS2])   # 보리밭 / 풀밭 / 유채(모래색 흙)
        for y in range(y0 + 1, y1):
            for x in range(x0 + 1, x1):
                if land[y, x] and DW[y, x] > 2 and not road_m[y, x] and inz(x, y, 'fields', 6): T[y, x] = kind
        gaps = R.sample(range(4), 2)         # 네 변 중 두 군데만 터 놓음
        sides = [[(x, y0) for x in range(x0, x1)], [(x, y1) for x in range(x0, x1)], [(x0, y) for y in range(y0, y1)], [(x1, y) for y in range(y0, y1)]]
        for si, cells in enumerate(sides):
            g0 = R.randint(1, max(1, len(cells) - 3)) if si in gaps else -9
            for k, (x, y) in enumerate(cells):
                if g0 <= k < g0 + 2: continue
                if free(x, y) and DW[y, x] > 2 and inz(x, y, 'fields', 6) and not inr(x, y, Z['train']):
                    put('wall_s', x + 0.5, y + 0.5)
for k in range(40):
    x, y = R.randint(fx0, fx1), R.randint(fy0, fy1)
    if free(x, y) and DW[y, x] > 2: put('shrub', x + 0.5, y + 0.5, blk=False)

# ---------------- 곶자왈 숲 ----------------
TREES = set()
gx0, gy0, gx1, gy1 = Z['gotjawal']
for y in range(gy0 - 10, gy1 + 10):
    for x in range(gx0 - 10, gx1 + 10):
        if not free(x, y) or DW[y, x] <= 2 or not inz(x, y, 'gotjawal'): continue
        n = NZ[y, x]; r = R.random()
        if r < 0.07 and not any((x + i, y + j) in TREES for i in range(-2, 3) for j in range(-2, 3)):   # 나무끼리 2칸 띄움(사람이 보이게)
            put(R.choice(['tree', 'tree', 'pine']), x + 0.5, y + 0.5); TREES.add((x, y))
        elif r < 0.115 and n > 0.5: put('rock', x + 0.5, y + 0.5)
        elif r < 0.2: put(R.choice(['fern', 'shrub']), x + 0.5, y + 0.5, blk=False)
# 가장자리 숲 띠 (들판 북쪽·서북 언덕 경계)
for y in range(20, 236):
    for x in range(30, 230):
        if free(x, y) and T[y, x] in (GRASS, GRASS2) and NZ[y, x] > 0.7 and not inr(x, y, Z['village']) and R.random() < 0.25 \
           and not inr(x, y, Z['fields']) and not inr(x, y, Z['tombs']) and not inr(x, y, Z['jinteo']):
            k = R.choice(['pine', 'tree', 'shrub'])
            if k != 'shrub' and any((x + i, y + j) in TREES for i in range(-2, 3) for j in range(-2, 3)): k = 'shrub'
            put(k, x + 0.5, y + 0.5, blk=True)
            if k != 'shrub': TREES.add((x, y))

# ---------------- 서북 현무암 언덕 (산적) ----------------
hx0, hy0, hx1, hy1 = Z['hill']
for y in range(hy0, hy1):
    for x in range(hx0, hx1):
        if free(x, y) and DW[y, x] > 2 and T[y, x] == ROCK and R.random() < 0.2: put('rock', x + 0.5, y + 0.5)
for hx, hy in ((60, 78), (70, 72), (56, 92)):
    for j in range(hy - 4, hy + 4):
        for i in range(hx - 4, hx + 4):
            if land[j, i]: BLK[j, i] = 0; T[j, i] = PATH
    put('house', hx + 0.5, hy + 0.5, fp=3)
put('firepit', 64.5, 82.5); put('barrels', 67.5, 79.5); put('crate', 58.5, 84.5)

# ---------------- 하우목동 포구 ----------------
for y in range(Z['haumok'][1], Z['haumok'][3]):
    for x in range(Z['haumok'][0], Z['haumok'][2]):
        if free(x, y) and DW[y, x] > 1 and R.random() < 0.12: put('fern', x + 0.5, y + 0.5, blk=False)   # 갈대
put('boat', 74.5, 27.5, blk=False); put('crate', 78.5, 33.5)

# ---------------- 서빈백사 / 하고수동: 불턱 ----------------
def bulteok(cx, cy):
    put('bulteok', cx + 0.5, cy + 0.5, blk=False)
    for a in range(0, 360, 15):
        if 60 < a < 120: continue      # 입구는 화면 왼쪽 아래(+y 쪽)
        x = cx + 0.5 + math.cos(math.radians(a)) * 2.4; y = cy + 0.5 + math.sin(math.radians(a)) * 2.4
        if 0 <= int(x) < W and land[int(y), int(x)]: BLK[int(y), int(x)] = 1
    BLK[cy, cx] = 1
bulteok(44, 140); bulteok(186, 62); bulteok(184, 228)

# ---------------- 비양도 ----------------
for y in range(Z['biyang'][1], Z['biyang'][3]):
    for x in range(Z['biyang'][0], Z['biyang'][2]):
        if free(x, y) and land[y, x] and not causeway[y, x]:
            if DW[y, x] > 2: T[y, x] = GRASS2 if NZ[y, x] > 0.45 else GRASS
            if DW[y, x] > 1 and R.random() < 0.06: put(R.choice(['rock', 'shrub']), x + 0.5, y + 0.5, blk=R.random() < 0.6)
put('bongsu', 225.5, 57.5, fp=1)
for i in range(-2, 3):
    for j in range(-2, 3): T[57 + j, 225 + i] = STONE if abs(i) + abs(j) < 4 else T[57 + j, 225 + i]

# ---------------- 산담 무덤 ----------------
for k in range(14):
    for _ in range(40):
        cx, cy = R.randint(176, 202), R.randint(122, 164)
        if all(free(cx + i, cy + j) for i in range(-3, 4) for j in range(-3, 4)) and DW[cy, cx] > 3: break
    else: continue
    open_side = R.randint(0, 3)
    for i in range(-2, 3):
        for (x, y, s) in ((cx + i, cy - 2, 0), (cx + i, cy + 2, 1), (cx - 2, cy + i, 2), (cx + 2, cy + i, 3)):
            if s == open_side and i == 0: continue
            put('wall_s', x + 0.5, y + 0.5)
    put('mound', cx + 0.5, cy + 0.5)

# ---------------- 옛 진터 (무너진 돌성) ----------------
jx0, jy0, jx1, jy1 = 166, 178, 194, 200
for y in range(jy0, jy1 + 1):
    for x in range(jx0, jx1 + 1):
        if land[y, x] and NZ[y, x] < 0.6 and inr(x, y, (jx0 + 1, jy0 + 1, jx1, jy1)): T[y, x] = STONE
        edge = x in (jx0, jx1) or y in (jy0, jy1)
        if edge and land[y, x] and not near_road[y, x] and NZ[y, x] < 0.68:   # 군데군데 무너짐
            put('wall_s', x + 0.5, y + 0.5)
for p in ((172, 184), (188, 184), (172, 195), (188, 195)): put('rock', p[0] + 0.5, p[1] + 0.5)
put('lantern', 180.5, 186.5)

# ---------------- 우도봉 꼭대기 / 검멀레 ----------------
put('lighthouse', HC[0] + 0.5, HC[1] + 0.5, fp=1)
for i in range(-1, 2):
    for j in range(-1, 2): BLK[HC[1] + j, HC[0] + i] = 1
put('bangsatap', 203.5, 207.5, blk=True)
CAVE = (196.5, 234.5)   # 우도봉 벼랑 아래 바다 동굴
for y in range(228, 238):
    for x in range(186, 200):
        if land[y, x]: BLK[y, x] = 0; T[y, x] = BSAND if T[y, x] != MOUNT else MOUNT
put('sea_cave', CAVE[0], CAVE[1] - 2.0, blk=False)
for y in range(229, 234):
    for x in range(193, 201): BLK[y, x] = 1

# ---------------- 물·벼랑 막기, 끊긴 곳 막기 ----------------
for y in range(H):
    for x in range(W):
        if not land[y, x]: BLK[y, x] = 1
def reach():
    q = deque([(int(SPAWN[0]), int(SPAWN[1]))]); seen = np.zeros((H, W), bool); seen[int(SPAWN[1]), int(SPAWN[0])] = True
    while q:
        x, y = q.popleft()
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            nx, ny = x + dx, y + dy
            if 0 <= nx < W and 0 <= ny < H and not seen[ny, nx] and not BLK[ny, nx]:
                seen[ny, nx] = True; q.append((nx, ny))
    return seen
# 갇힌 밭은 돌담 한 칸을 터서 이어 줌
for it in range(40):
    seen = reach(); opened = 0
    walls = {(int(d[1]), int(d[2])): i for i, d in enumerate(deco) if d and d[0] == 'wall_s'}
    for (x, y), i in list(walls.items()):
        nb = [(x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)]
        if any(seen[b, a] for a, b in nb) and any(land[b, a] and not BLK[b, a] and not seen[b, a] for a, b in nb):
            deco[i] = None; BLK[y, x] = 0; opened += 1
    if not opened: break
deco[:] = [d for d in deco if d]
seen = reach()
lost = int(((~seen) & (BLK == 0)).sum())
BLK[(~seen) & (BLK == 0)] = 1
for key, pt in (('cave', CAVE), ('biyang', (225, 63)), ('top', (HC[0] - 2, HC[1])), ('hill', (62, 86)), ('haumok', (80, 36))):
    print('reach', key, bool(seen[int(pt[1]), int(pt[0])]))
print('막힌 주머니 칸', lost)

# 몬스터 구역은 땅 모양(Z)과 따로: 초보 들판과 진터·무덤 사이를 띄운다
MOB_Z = dict(fields=(100, 122, 168, 186), tombs=(178, 118, 208, 168), jinteo=(168, 180, 194, 200))
def zone(name, key, mobs, avoid=None):
    x0, y0, x1, y1 = MOB_Z.get(key, Z[key])
    return dict(name=name, x=x0, y=y0, w=x1 - x0, h=y1 - y0, mobs=mobs, all=False, avoid=avoid)
zones = [
    zone('수련 마당', 'train', [['scarecrow', 12]]),
    zone('밭담 들판', 'fields', [['rat', 40], ['boar', 22]], [dict(x=112, y=188, w=18, h=18), dict(x=156, y=166, w=16, h=22)]),   # 진터 가까운 동남쪽 구석은 비움
    zone('서빈백사', 'seobin', [['dog', 22]]),
    zone('하우목동 포구', 'haumok', [['wolf', 14]]),
    zone('서북 현무암 언덕', 'hill', [['bandit', 26], ['bandit_ar', 14], ['bandit_boss', 1]]),
    zone('곶자왈 숲', 'gotjawal', [['wolf', 20], ['changgwi', 14]]),
    zone('하고수동 해변', 'hagosu', [['dokkaebi', 8]]),
    zone('비양도', 'biyang', [['dokkaebi', 30], ['dokkaebi_mudang', 1]]),
    zone('산담 무덤', 'tombs', [['skeleton', 20], ['wonggwi', 12], ['dokkaebibul', 8]]),
    zone('돌칸이 벼랑', 'cliff', [['spider', 20], ['spider_k', 6]]),
    zone('옛 진터', 'jinteo', [['skel_knight', 14], ['gwigeom', 1]]),
    zone('우도봉', 'udobong', [['seokjangseung', 10]]),
    zone('검멀레 해변', 'geommeolle', []),
]
# 구역 이름 표시용(겹치는 곳은 앞의 것이 이김) — 우도봉·검멀레는 몹 없음
m = dict(id='tamra', name='우도', w=W, h=H, type='field', tiles=[int(v) for v in T.flatten()], block=[int(v) for v in BLK.flatten()],
         deco=[d for d in deco if d],
         portals=[dict(x=CAVE[0], y=CAVE[1], to='cave1', tx=0, ty=0, name='동안경굴', kind='cave', nomesh=True),
                  dict(x=89.5, y=230.5, name='천진 나루', kind='blocked', msg='아직 탐라 본섬(성산포)으로 가는 배가 뜨지 않습니다.')],
         village=dict(x=vx0, y=vy0, w=vx1 - vx0, h=vy1 - vy0, name='천진 마을'), spawn=dict(x=SPAWN[0], y=SPAWN[1]),
         zones=zones, npcs=NPCS,
         labels=[['천진 마을', 90, 198], ['밭담 들판', 136, 150], ['곶자왈', 132, 70], ['비양도', 224, 58], ['산담 무덤', 190, 142],
                 ['옛 진터', 180, 189], ['우도봉', 211, 220], ['서빈백사', 46, 142], ['하우목동', 78, 38], ['돌칸이', 216, 116]])
for n in NPCS:
    BLK[int(n['y']), int(n['x'])] = 0
def thin_forest(deco, block, W, z):   # 곶자왈: 겹겹이 가려 주인공이 안 보이지 않게 나무 35%·풀 40% 솎기
    out = []; cut = []
    for e in deco:
        x, y = int(e[1]), int(e[2])
        if z['x'] <= x < z['x'] + z['w'] and z['y'] <= y < z['y'] + z['h']:
            h = (x * 73856093 ^ y * 19349663) // 7 % 100
            if (e[0] in ('tree', 'pine') and h < 35) or (e[0] in ('shrub', 'fern') and h < 40):
                cut.append((x, y)); continue
        out.append(e)
    left = {(int(e[1]), int(e[2])) for e in out}
    for x, y in cut:
        if (x, y) not in left: block[y * W + x] = 0
    return out
m['block'] = [int(v) for v in BLK.flatten()]
m['deco'] = thin_forest(m['deco'], m['block'], W, [z for z in zones if z['name'] == '곶자왈 숲'][0])
json.dump(m, open(f'{ROOT}/godot/data/map_tamra.json', 'w'), ensure_ascii=False, separators=(',', ':'))
print('deco', len(deco), 'land', int(land.sum()))
