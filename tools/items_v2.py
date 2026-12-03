# 아이템 2차: 등급·투구·가락지·축복 부적·가속탕·순간이동 부적 + 드롭표/상점 갱신
import json, os
P = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), 'godot/data/game_data.json')
g = json.load(open(P))
I = g['items']
def W(id, name, d0, d1, grade, price=0, **k): I[id] = dict(name=name, type='weapon', slot='wpn', dmg=[d0, d1], safe=6, grade=grade, price=price, **k)
def A(id, name, ac, grade, price=0, slot='arm', safe=4, **k): I[id] = dict(name=name, type='armor', slot=slot, ac=ac, safe=safe, grade=grade, price=price, **k)
def R(id, name, grade, price=0, **k): I[id] = dict(name=name, type='acc', slot='ring', grade=grade, price=price, **k)
W('wood_sword', '목검', 1, 6, 0)
W('bisu', '비수', 1, 7, 0, 300)
W('hwando', '환도', 2, 9, 0, 600)
W('cheoltoe', '철퇴', 3, 9, 0, 900, undead=2)
W('woldo', '월도', 3, 12, 1, 2200)
W('silver_sword', '은장도검', 2, 10, 1, 1500, silver=True)
W('hyeopdo', '협도', 4, 13, 2, 3500)
W('ssangsudo', '쌍수도', 4, 15, 2, 5000)
W('sain_geom', '사인검', 5, 16, 3, 12000, silver=True, undead=4)
A('cloth_armor', '무명 철릭', 1, 0)
A('leather', '가죽 두정갑', 3, 0, 500)
A('swaeja', '쇄자갑', 4, 1, 1200)
A('iron_armor', '철 두정갑', 5, 1, 1800)
A('duseok', '두석린갑', 7, 2, 5000)
A('yongrin', '용린갑', 9, 3, 15000)
A('jeonrip', '전립', 1, 0, 150, slot='helm')
A('tugu', '철 투구', 2, 1, 700, slot='helm')
A('bonghwang', '봉황 투구', 3, 2, 4000, slot='helm')
R('str_ring', '힘의 가락지', 1, 2000, str=1)
R('hp_ring', '기운 가락지', 1, 2000, hp=20)
R('guard_ring', '수호 가락지', 2, 3000, ac=1)
R('dok_ring', '도깨비 가락지', 3, 8000, str=2, hp=10)
I['potion_l'] = dict(name='맑은 회복탕', type='potion', heal=80, price=200, grade=0)
I['haste'] = dict(name='가속탕', type='haste', dur=300, price=120, grade=0)
I['teleport'] = dict(name='순간이동 부적', type='teleport', price=60, grade=0)
I['bless_wpn'] = dict(name='축복받은 무기 강화부적', type='enchant_w', bless=True, price=3000, grade=1)
I['bless_arm'] = dict(name='축복받은 갑옷 강화부적', type='enchant_a', bless=True, price=2000, grade=1)
for k in ('potion_s', 'potion_m', 'return_tal', 'ench_wpn', 'ench_arm', 'yeopjeon'): I[k].setdefault('grade', 0)
for v in I.values(): v.pop('icon', None)
ADD = {
 'rat': [['haste', 0.01]],
 'boar': [['jeonrip', 0.01], ['teleport', 0.03]],
 'dog': [['bisu', 0.01], ['teleport', 0.03]],
 'wolf': [['str_ring', 0.003], ['leather', 0.01], ['haste', 0.03]],
 'changgwi': [['hp_ring', 0.004], ['tugu', 0.004], ['bless_arm', 0.003]],
 'bandit': [['hwando', 0.01], ['jeonrip', 0.02], ['teleport', 0.05]],
 'bandit_ar': [['bisu', 0.02], ['haste', 0.04]],
 'bandit_boss': [['ssangsudo', 0.15], ['tugu', 0.3], ['str_ring', 0.2], ['bless_wpn', 0.1], ['hyeopdo', 0.1]],
 'dokkaebi': [['cheoltoe', 0.02], ['dok_ring', 0.003], ['bless_wpn', 0.003]],
 'spider': [['guard_ring', 0.003], ['potion_l', 0.03]],
 'spider_k': [['duseok', 0.004], ['bless_arm', 0.01]],
 'skeleton': [['cheoltoe', 0.01], ['teleport', 0.05]],
 'wonggwi': [['hp_ring', 0.006], ['potion_l', 0.05]],
 'skel_knight': [['ssangsudo', 0.005], ['bonghwang', 0.004], ['bless_wpn', 0.01], ['hyeopdo', 0.005]],
 'imugi': [['sain_geom', 0.05], ['yongrin', 0.05], ['bonghwang', 0.2], ['bless_wpn', 0.3], ['bless_arm', 0.3]],
}
for m, add in ADD.items():
    have = {d[0] for d in g['monsters'][m]['drops']}
    g['monsters'][m]['drops'] += [d for d in add if d[0] not in have]
g['monsters']['bandit_boss']['respawn'] = 600
g['monsters']['imugi']['respawn'] = 900
N = g['npcs']
N['shop']['sells'] = ['potion_s', 'potion_m', 'potion_l', 'haste', 'teleport', 'return_tal', 'ench_wpn', 'ench_arm']
N['smith']['sells'] = ['bisu', 'hwando', 'cheoltoe', 'leather', 'jeonrip', 'swaeja', 'tugu', 'woldo', 'iron_armor']
json.dump(g, open(P, 'w'), ensure_ascii=False, indent=1)
print(len(I), 'items')
