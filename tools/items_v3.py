# 아이템 3차 (리니지식): 장비 10칸·무게·확인/해주 부적·두 손 무기 + balance.json
import json, os
R = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
P = R + '/godot/data/game_data.json'
g = json.load(open(P)); I = g['items']
def A(id, name, ac, slot, wt, price=0, safe=4, **k): I[id] = dict(name=name, type='armor', slot=slot, ac=ac, safe=safe, grade=k.pop('grade', 0), price=price, wt=wt, **k)
A('wood_shield', '나무 방패', 1, 'shield', 30, 200)
A('iron_shield', '철 방패', 2, 'shield', 60, 900, grade=1)
A('black_shield', '흑무사 방패', 3, 'shield', 70, 4000, grade=2)
A('dopo', '무명 도포', 1, 'cloak', 10, 250)
A('leather_cloak', '가죽 망토', 2, 'cloak', 20, 1200, grade=1)
A('leather_glove', '가죽 장갑', 1, 'glove', 8, 300)
A('iron_glove', '철 토시', 2, 'glove', 20, 1500, grade=1)
A('jipsin', '짚신', 1, 'boots', 5, 100)
A('leather_boots', '가죽신', 2, 'boots', 15, 900, grade=1)
I['jade_norigae'] = dict(name='옥 노리개', type='acc', slot='amulet', grade=1, price=2500, wt=3, hp=15)
I['tiger_norigae'] = dict(name='호랑이 발톱 노리개', type='acc', slot='amulet', grade=2, price=6000, wt=3, str=1, ac=1)
I['identify'] = dict(name='확인 부적', type='identify', price=50, grade=0, wt=1)
I['uncurse'] = dict(name='해주 부적', type='uncurse', price=150, grade=0, wt=1)
WT = {'wood_sword': 20, 'bisu': 10, 'hwando': 40, 'cheoltoe': 60, 'woldo': 90, 'silver_sword': 40, 'hyeopdo': 90, 'ssangsudo': 100, 'sain_geom': 50,
      'cloth_armor': 20, 'leather': 60, 'swaeja': 100, 'iron_armor': 150, 'duseok': 160, 'yongrin': 120, 'jeonrip': 10, 'tugu': 30, 'bonghwang': 30,
      'potion_s': 3, 'potion_m': 5, 'potion_l': 6, 'haste': 3, 'teleport': 1, 'return_tal': 1, 'ench_wpn': 1, 'ench_arm': 1, 'bless_wpn': 1, 'bless_arm': 1, 'yeopjeon': 0}
for k, v in I.items():
    if k in WT: v['wt'] = WT[k]
    v.setdefault('wt', 2)
    if v.get('slot') == 'ring': v['slot'] = 'ring'   # 가락지는 두 칸 중 빈 곳에
for k in ('woldo', 'hyeopdo', 'ssangsudo'): I[k]['two'] = True
ADD = {'rat': [['jipsin', 0.02], ['identify', 0.02]], 'boar': [['leather_glove', 0.01], ['identify', 0.03]], 'dog': [['dopo', 0.01], ['identify', 0.03]],
       'wolf': [['leather_boots', 0.008], ['leather_cloak', 0.005], ['identify', 0.04]], 'changgwi': [['tiger_norigae', 0.004], ['leather_cloak', 0.02]],
       'bandit': [['wood_shield', 0.02], ['identify', 0.05], ['uncurse', 0.02]], 'bandit_ar': [['leather_glove', 0.02], ['identify', 0.05]],
       'bandit_boss': [['iron_shield', 0.3], ['iron_glove', 0.2], ['identify', 1.0, [2, 4]]], 'dokkaebi': [['iron_shield', 0.008], ['uncurse', 0.03], ['identify', 0.06]],
       'spider': [['identify', 0.05]], 'spider_k': [['jade_norigae', 0.01], ['uncurse', 0.05]], 'skeleton': [['wood_shield', 0.02], ['uncurse', 0.04], ['identify', 0.06]],
       'wonggwi': [['jade_norigae', 0.006], ['uncurse', 0.06]], 'skel_knight': [['black_shield', 0.006], ['iron_glove', 0.01], ['identify', 0.1]],
       'imugi': [['tiger_norigae', 0.2], ['black_shield', 0.2]]}
for m, add in ADD.items():
    have = {d[0] for d in g['monsters'][m]['drops']}
    g['monsters'][m]['drops'] += [d for d in add if d[0] not in have]
N = g['npcs']
N['shop']['sells'] = ['potion_s', 'potion_m', 'potion_l', 'haste', 'identify', 'uncurse', 'teleport', 'return_tal', 'ench_wpn', 'ench_arm']
N['smith']['sells'] = ['bisu', 'hwando', 'cheoltoe', 'woldo', 'wood_shield', 'jeonrip', 'tugu', 'leather', 'swaeja', 'iron_armor', 'dopo', 'leather_glove', 'jipsin', 'leather_boots']
json.dump(g, open(P, 'w'), ensure_ascii=False, indent=1)
mp = R + '/godot/data/map_tamra.json'; m = json.load(open(mp))
for n in m['npcs']:
    if n['id'] in N and N[n['id']].get('sells'): n['sells'] = N[n['id']]['sells']
json.dump(m, open(mp, 'w'), ensure_ascii=False, separators=(',', ':'))
# 마지막에 플레이 시간 조정은 이 숫자만 바꾼다
json.dump({'drop': 1.0, 'exp': 1.0, 'gold': 1.0, 'bless': 0.10, 'curse': 0.05, 'drop_life': 180, 'day_len': 1200, 'night_part': 0.3},
          open(R + '/godot/data/balance.json', 'w'), indent=1)
print(len(I), 'items')
