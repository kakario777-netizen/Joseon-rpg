# 돌담 다듬기: 한 칸짜리 구멍은 막거나(길이 이어질 때) 두 칸 문으로 넓히고, 담·보리밭에 파묻힌 풀덤불은 치운다
import json, os
from collections import deque, Counter
p = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), 'godot/data/map_tamra.json')
m = json.load(open(p)); W, H, B, T = m['w'], m['h'], m['block'], m['tiles']
key = lambda d: (int(d[1]), int(d[2]))
S = {key(d) for d in m['deco'] if d[0] == 'wall_s'}
other = {key(d) for d in m['deco'] if d[0] != 'wall_s'} | {(int(n['x']), int(n['y'])) for n in m['npcs']} | {(int(q['x']), int(q['y'])) for q in m['portals']}
sp = m['spawn']; s0 = (int(sp[0]), int(sp[1])) if isinstance(sp, list) else (int(sp['x']), int(sp['y']))
def reach():
    q = deque([s0]); seen = {s0}
    while q:
        x, y = q.popleft()
        for a, b in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
            if 0 <= a < W and 0 <= b < H and (a, b) not in seen and not B[b * W + a]: seen.add((a, b)); q.append((a, b))
    return seen
n0 = len(reach()); C = Counter()
def path_dist(a, b, lim):   # a에서 b까지 얼마나 돌아가야 하나
    q = deque([(a, 0)]); seen = {a}
    while q:
        (x, y), d = q.popleft()
        if (x, y) == b: return d
        if d >= lim: continue
        for c in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
            if 0 <= c[0] < W and 0 <= c[1] < H and c not in seen and not B[c[1] * W + c[0]]: seen.add(c); q.append((c, d + 1))
    return 999
for y in range(1, H - 1):
    for x in range(1, W - 1):
        if (x, y) in S or B[y * W + x]: continue
        for ax, ay in ((1, 0), (0, 1)):
            if (x + ax, y + ay) in S and (x - ax, y - ay) in S and T[y * W + x] not in (3, 4):
                bx, by = ay, ax; a, b = (x + bx, y + by), (x - bx, y - by)
                B[y * W + x] = 1
                if (x, y) not in other and len(reach()) == n0 - 1 and path_dist(a, b, 40) < 40:
                    S.add((x, y)); m['deco'].append(['wall_s', x + 0.5, y + 0.5]); C['막음'] += 1; n0 -= 1
                else:   # 꼭 필요한 문: 두 칸으로
                    B[y * W + x] = 0
                    for s in (1, -1):
                        c = (x + ax * s, y + ay * s); far = (x + 2 * ax * s, y + 2 * ay * s)
                        side = [(c[0] + bx, c[1] + by), (c[0] - bx, c[1] - by)]
                        if far in S and not any(q in S for q in side):
                            S.discard(c); m['deco'] = [d for d in m['deco'] if not (d[0] == 'wall_s' and key(d) == c)]; B[c[1] * W + c[0]] = 0; n0 = len(reach()); C['넓힘'] += 1; break
                    else: C['그대로'] += 1; print('그대로', x, y)
                break
# 혼자 남은 담 한 칸
for x, y in list(S):
    if not any((x + a, y + b) in S for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1))):
        S.discard((x, y)); m['deco'] = [d for d in m['deco'] if not (d[0] == 'wall_s' and key(d) == (x, y))]; B[y * W + x] = 0; C['외톨이'] += 1
def bad(d):
    if d[0] not in ('shrub', 'fern'): return False
    x, y = key(d)
    return T[y * W + x] == 12 or any((x + a, y + b) in S for a in (-1, 0, 1) for b in (-1, 0, 1))
n = len(m['deco']); m['deco'] = [d for d in m['deco'] if not bad(d)]; C['덤불 치움'] = n - len(m['deco'])
r = reach(); print(dict(C), '걸을 수 있는데 못 가는 칸', sum(1 for i in range(W * H) if not B[i] and (i % W, i // W) not in r))
json.dump(m, open(p, 'w'), ensure_ascii=False, separators=(',', ':'))
