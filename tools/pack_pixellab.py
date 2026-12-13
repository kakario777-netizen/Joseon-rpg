# 픽셀랩 결과(pixellab/out/<작업>/) → 게임 시트(godot/assets/sprites/<이름>.png) + data/sprites.json
#   줄: 0 = 서 있기(방향 그림), 그 아래 걷기 n장, 공격 m장 / 칸: 8방향(남, 남서, 서, 북서, 북, 북동, 동, 남동)
import json, os, sys, glob
import numpy as np
from PIL import Image

OUT = sys.argv[1] if len(sys.argv) > 1 else 'pixellab/out'
ROOT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), 'godot')
DIRS = ['south', 'south-west', 'west', 'north-west', 'north', 'north-east', 'east', 'south-east']
TARGET = {}   # 이름별 키(칸). 없으면 2.0
if os.path.exists(f'{OUT}/targets.json'): TARGET = json.load(open(f'{OUT}/targets.json'))

infos = {}
for f in glob.glob(f'{OUT}/*/info.json'):
    i = json.load(open(f)); d = os.path.dirname(f)
    infos.setdefault(i['id'], []).append((d, i))
meta_all = json.load(open(f'{ROOT}/data/sprites.json'))
packed = set()
for cid, lst in sorted(infos.items(), key=lambda kv: -max(len(x[1].get('animations', [])) for x in kv[1])):
    base = min(lst, key=lambda x: len(x[0]))[0]
    name = os.path.basename(base)
    for suf in ('_walk', '_attack'):
        if name.endswith(suf): name = name[:-len(suf)]   # 다시 만든 캐릭터는 동작 폴더에 들어 있음
    if name in packed: continue
    packed.add(name)
    d, info = max(lst, key=lambda x: len(x[1].get('animations', [])))
    if os.path.exists(f'{d}/submitted.json'):   # 새로 뽑는 중: 맡긴 동작이 다 와야 바꿈 (덜 된 채로 바꾸면 걷기가 사라짐)
        want = set(json.load(open(f'{d}/submitted.json')))
        got = {(a.get('display_name') or '').lower() for a in info.get('animations', []) if len(a.get('directions', [])) >= 5}
        if not want <= got: print(name, '아직 덜 됨', sorted(want - got)); packed.discard(name); continue
    rows = []   # [(동작, [8방향 그림])]
    rot = [Image.open(f'{d}/c_rotation_urls_{k}.png').convert('RGBA') if os.path.exists(f'{d}/c_rotation_urls_{k}.png') else None for k in DIRS]
    if any(r is None for r in rot): print(name, '방향 그림 모자람'); continue
    rows.append(('idle', [rot]))
    KIND = {'walk': 'walk', 'attack': 'attack', 'hurt': 'hit', 'death': 'death', 'idle': 'idle'}
    anl = sorted(enumerate(info.get('animations', [])), key=lambda x: (x[1].get('display_name') or '').lower().count('_v'))   # 다시 뽑은 것(_v2)이 나중에 덮음
    for ai, a in anl:
        nm = (a.get('display_name') or '').lower().split('_v')[0]
        if nm in KIND: kind = KIND[nm]
        else: kind = 'walk' if 'walk' in (a.get('animation_type') or '') else ('attack' if 'attack' in json.dumps(a).lower() or ai > 0 else 'walk')
        by = {}
        for di, dd in enumerate(a['directions']):
            fr = sorted(glob.glob(f'{d}/c_animations_{ai}_directions_{di}_frames_*.png'), key=lambda p: int(p.rsplit('_', 1)[1][:-4]))
            by[dd['direction']] = [Image.open(p).convert('RGBA') for p in fr]
        MIR = {'west': 'east', 'east': 'west', 'south-west': 'south-east', 'south-east': 'south-west', 'north-west': 'north-east', 'north-east': 'north-west'}
        for k in DIRS:   # 빠진 방향은 반대쪽을 좌우로 뒤집어 채움
            if k not in by and MIR.get(k) in by: by[k] = [im.transpose(Image.FLIP_LEFT_RIGHT) for im in by[MIR[k]]]
        if not all(k in by for k in DIRS): print(name, kind, '방향 모자람', list(by)); continue
        n = min(len(by[k]) for k in DIRS)
        fr = [[by[k][f] for k in DIRS] for f in range(n)]
        if kind == 'idle': rows[0] = ('idle', fr); continue   # 숨쉬기 동작이 있으면 서기 줄을 그것으로
        rows = [r for r in rows if r[0] != kind] + [(kind, fr)]
    C = max(im.width for _, fr in rows for row in fr for im in row)
    R = sum(len(fr) for _, fr in rows)
    sheet = Image.new('RGBA', (C * 8, C * R)); anims = {}; r = 0
    for kind, fr in rows:
        anims[kind] = [r, len(fr)]
        for row in fr:
            for k, im in enumerate(row):
                sheet.paste(im, (k * C + (C - im.width) // 2, r * C + (C - im.height) // 2), im)
            r += 1
    a = np.asarray(sheet)[..., 3] > 128
    cell = a[0:C]; ys = np.where(cell.any(1))[0]
    foot = int(ys.max()); solid = int(ys.max() - ys.min() + 1)
    cx = []
    for k in range(8):
        c = a[0:C, k * C:(k + 1) * C]; low = c[int(foot - solid * 0.3):foot + 1]; xs = np.where(low.any(0))[0]
        cx.append(float((xs.min() + xs.max()) / 2) if len(xs) else C / 2)
    sheet.save(f'{ROOT}/assets/sprites/{name}.png')
    meta_all[name] = {'w': C, 'h': C, 'cx': cx, 'foot': foot, 'solid_h': solid, 'target': TARGET.get(name, 2.0), 'anims': anims, 'rows': R}
    print(name, sheet.size, anims)
json.dump(meta_all, open(f'{ROOT}/data/sprites.json', 'w'))
