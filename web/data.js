// 게임 데이터 (리니지 시스템 구조 → 조선풍 명칭)
// 말하는 섬 → 탐라도 / 북섬 → 북녘섬 / 오크 부락 → 산적 산채 / 난쟁이 부락 → 도깨비 마을
// 셸로브 밭 → 거미 밭 / 말하는 섬 던전 → 탐라 동굴 / 바포메트 → 새끼 이무기
// 아데나 → 엽전 / 빨간물약 → 회복탕 / 귀환주문서 → 귀환부적 / 무기마법주문서 → 무기 강화부적

const DATA = {
  expTable: (() => {
    const t = [0];
    for (let lv = 1; lv <= 60; lv++) t.push(Math.floor(40 * Math.pow(lv, 2.35) + lv * 25));
    return t;
  })(),

  classes: {
    mugwan: { name: '무관', hp: 32, mp: 4, hpLv: [10, 14], mpLv: [1, 2], str: 16, dex: 12, con: 16 },
  },

  items: {
    yeopjeon:   { name: '엽전', type: 'gold', icon: '🪙' },
    potion_s:   { name: '회복탕', type: 'potion', heal: 18, price: 25, icon: '🧪' },
    potion_m:   { name: '진한 회복탕', type: 'potion', heal: 45, price: 80, icon: '🍶' },
    return_tal: { name: '귀환 부적', type: 'return', price: 40, icon: '📜' },
    ench_wpn:   { name: '무기 강화부적', type: 'enchant_w', price: 300, icon: '🔥' },
    ench_arm:   { name: '갑옷 강화부적', type: 'enchant_a', price: 200, icon: '🛡️' },
    wood_sword: { name: '목검', type: 'weapon', dmg: [1, 6], safe: 6, price: 0, icon: '🗡️' },
    hwando:     { name: '환도', type: 'weapon', dmg: [2, 9], safe: 6, price: 600, icon: '⚔️' },
    woldo:      { name: '월도', type: 'weapon', dmg: [3, 12], safe: 6, price: 2200, icon: '🔱' },
    silver_sword:{ name: '은장도검', type: 'weapon', dmg: [2, 10], safe: 6, price: 0, silver: true, icon: '🗡️' },
    cloth_armor:{ name: '무명 철릭', type: 'armor', ac: 1, safe: 4, price: 0, icon: '👘' },
    leather:    { name: '가죽 두정갑', type: 'armor', ac: 3, safe: 4, price: 500, icon: '🥋' },
    iron_armor: { name: '철 두정갑', type: 'armor', ac: 5, safe: 4, price: 1800, icon: '🦺' },
  },

  // shape: 그리기 형태 / aggr: 선공 / undead: 은 무기에 추가 피해
  monsters: {
    scarecrow: { name: '허수아비', lv: 1, hp: 20, ac: 10, dmg: [0, 0], exp: 4, speed: 0, color: '#c9a75a', size: .8, shape: 'scarecrow', passive: true, respawn: 5, drops: [] },
    rat:       { name: '들쥐', lv: 1, hp: 8, ac: 10, dmg: [1, 2], exp: 6, speed: 1.2, color: '#9b8a7a', size: .5, shape: 'blob',
                 drops: [['yeopjeon', 1, [2, 6]], ['potion_s', .06]] },
    boar:      { name: '멧돼지', lv: 3, hp: 22, ac: 9, dmg: [1, 4], exp: 18, speed: 1.4, color: '#6b4a36', size: .75, shape: 'beast',
                 drops: [['yeopjeon', 1, [5, 14]], ['potion_s', .1]] },
    dog:       { name: '들개', lv: 4, hp: 26, ac: 8, dmg: [1, 5], exp: 24, speed: 1.8, color: '#8a7a5a', size: .7, shape: 'beast',
                 drops: [['yeopjeon', 1, [6, 16]], ['potion_s', .1]] },
    wolf:      { name: '늑대', lv: 6, hp: 38, ac: 7, dmg: [2, 6], exp: 40, speed: 2, color: '#6a6a72', size: .85, shape: 'beast', aggr: true,
                 drops: [['yeopjeon', 1, [10, 24]], ['potion_s', .14], ['return_tal', .04]] },
    changgwi:  { name: '창귀', lv: 9, hp: 62, ac: 6, dmg: [3, 8], exp: 80, speed: 1.8, color: '#c47a2c', size: 1, shape: 'tiger', aggr: true,
                 drops: [['yeopjeon', 1, [20, 45]], ['potion_m', .08], ['ench_arm', .012]] },
    bandit:    { name: '산적', lv: 7, hp: 44, ac: 7, dmg: [2, 6], exp: 50, speed: 1.5, color: '#4a5a6a', size: .85, shape: 'mask', aggr: true,
                 drops: [['yeopjeon', 1, [12, 30]], ['potion_s', .15], ['return_tal', .05], ['ench_arm', .008]] },
    bandit_ar: { name: '산적 궁수', lv: 8, hp: 36, ac: 8, dmg: [2, 7], exp: 58, speed: 1.4, color: '#3d5a3a', size: .8, shape: 'mask', aggr: true, range: 4,
                 drops: [['yeopjeon', 1, [14, 32]], ['potion_s', .15], ['ench_wpn', .006]] },
    bandit_boss:{ name: '산적 두목 막쇠', lv: 14, hp: 320, ac: 4, dmg: [5, 13], exp: 600, speed: 1.4, color: '#2a3440', size: 1.4, shape: 'mask', aggr: true, boss: true, respawn: 150,
                 drops: [['yeopjeon', 1, [200, 400]], ['ench_wpn', .35], ['ench_arm', .35], ['hwando', .2]] },
    dokkaebi:  { name: '도깨비', lv: 10, hp: 85, ac: 5, dmg: [3, 9], exp: 110, speed: 1.6, color: '#3b7a5a', size: 1, shape: 'horn', aggr: true,
                 drops: [['yeopjeon', 1, [30, 70]], ['potion_m', .12], ['ench_wpn', .012], ['ench_arm', .02], ['hwando', .01]] },
    spider:    { name: '독거미', lv: 11, hp: 70, ac: 6, dmg: [3, 9], exp: 120, speed: 1.7, color: '#4a3a4a', size: .8, shape: 'spider', aggr: true,
                 drops: [['yeopjeon', 1, [25, 60]], ['potion_m', .1], ['ench_arm', .015]] },
    spider_k:  { name: '왕거미', lv: 14, hp: 140, ac: 4, dmg: [5, 12], exp: 230, speed: 1.6, color: '#2a1a2a', size: 1.3, shape: 'spider', aggr: true,
                 drops: [['yeopjeon', 1, [50, 110]], ['potion_m', .15], ['ench_wpn', .02], ['iron_armor', .006]] },
    skeleton:  { name: '해골 병사', lv: 12, hp: 90, ac: 5, dmg: [4, 10], exp: 150, speed: 1.4, color: '#e8e2d0', size: .9, shape: 'skull', aggr: true, undead: true,
                 drops: [['yeopjeon', 1, [30, 70]], ['potion_m', .12], ['ench_wpn', .015], ['silver_sword', .004]] },
    wonggwi:   { name: '원귀', lv: 13, hp: 100, ac: 6, dmg: [4, 11], exp: 170, speed: 1.1, color: '#b8c8d8', size: .95, shape: 'ghost', aggr: true, undead: true,
                 drops: [['yeopjeon', 1, [30, 80]], ['potion_m', .14], ['ench_arm', .02]] },
    skel_knight:{ name: '해골 무사', lv: 16, hp: 180, ac: 3, dmg: [6, 14], exp: 320, speed: 1.5, color: '#cfc6b0', size: 1.1, shape: 'skull', aggr: true, undead: true,
                 drops: [['yeopjeon', 1, [60, 130]], ['potion_m', .18], ['ench_wpn', .03], ['ench_arm', .03], ['woldo', .006]] },
    imugi:     { name: '새끼 이무기', lv: 20, hp: 900, ac: 1, dmg: [8, 20], exp: 2500, speed: 1.3, color: '#5a3a8a', size: 1.8, shape: 'horn', aggr: true, boss: true, respawn: 300,
                 drops: [['yeopjeon', 1, [600, 1200]], ['ench_wpn', .8], ['ench_arm', .8], ['woldo', .15], ['silver_sword', .1]] },
  },

  // ===== 맵 =====
  // land: 땅 타원 [cx, cy, rx, ry] / paint: 지역별 바닥 / portals: 이동 지점
  maps: {
    tamra: {
      name: '탐라도', w: 100, h: 100, type: 'island', seed: 7,
      land: [[50, 62, 34, 26], [80, 56, 14, 17], [48, 86, 24, 10], [44, 18, 22, 12], [24, 58, 14, 18]],
      bridges: [[44, 26, 5, 12]],                       // 본섬 ↔ 북녘섬 모래톱
      paint: [
        { x: 24, y: 6, w: 44, h: 22, t: 'grass2' },     // 북녘섬
        { x: 8, y: 44, w: 24, h: 30, t: 'rock' },       // 산적 산채
        { x: 66, y: 40, w: 30, h: 32, t: 'dark' },      // 도깨비 마을
        { x: 24, y: 78, w: 50, h: 18, t: 'web' },       // 거미 밭
        { x: 58, y: 36, w: 12, h: 10, t: 'mount' },     // 동굴 산
      ],
      roads: [[50, 60, 46, 22], [43, 66, 26, 60], [57, 66, 80, 56], [50, 72, 48, 86], [52, 60, 64, 42]],
      village: { x: 43, y: 60, w: 14, h: 12 },
      spawn: { x: 50, y: 66 },
      houses: [[45, 61], [54, 61], [45, 70], [54, 70]],
      fences: [[16, 50, 12, 18]],                        // 산채 목책
      zones: [
        { name: '허수아비 수련장', x: 33, y: 62, w: 8, h: 9,  mobs: [['scarecrow', 6]] },
        { name: '마을 앞 들판',     x: 34, y: 42, w: 26, h: 16, mobs: [['rat', 10], ['boar', 6]] },
        { name: '북녘섬',           x: 26, y: 8,  w: 38, h: 18, mobs: [['dog', 8], ['wolf', 8], ['changgwi', 4]] },
        { name: '산적 산채',        x: 17, y: 51, w: 11, h: 17, mobs: [['bandit', 8], ['bandit_ar', 5], ['bandit_boss', 1]] },
        { name: '도깨비 마을',      x: 68, y: 42, w: 26, h: 28, mobs: [['dokkaebi', 10]] },
        { name: '거미 밭',          x: 28, y: 80, w: 42, h: 12, mobs: [['spider', 9], ['spider_k', 3]] },
      ],
      portals: [
        { x: 63.5, y: 42.5, to: 'cave1', tx: 0, ty: 0, name: '탐라 동굴', kind: 'cave' },
        { x: 21.5, y: 73.5, name: '무너진 해저굴', kind: 'blocked', msg: '해저굴이 무너져 본토로 갈 수 없습니다.' },
      ],
      npcs: ['guide', 'shop', 'smith'],
    },
    cave1: {
      name: '탐라 동굴 1층', w: 128, h: 128, type: 'cave', seed: 31, rooms: 34,
      zones: [{ name: '탐라 동굴 1층', all: true, mobs: [['skeleton', 40], ['wonggwi', 30]] }],
      portals: [
        { room: 0, to: 'tamra', tx: 0, ty: 0, name: '동굴 밖으로', kind: 'up' },
        { room: -1, to: 'cave2', tx: 0, ty: 0, name: '2층으로', kind: 'down' },
      ],
    },
    cave2: {
      name: '탐라 동굴 2층', w: 112, h: 112, type: 'cave', seed: 77, rooms: 26,
      zones: [{ name: '탐라 동굴 2층', all: true, mobs: [['skel_knight', 34], ['wonggwi', 16]] },
              { name: '이무기의 방', lastRoom: true, mobs: [['imugi', 1]] }],
      portals: [{ room: 0, to: 'cave1', tx: -1, ty: -1, name: '1층으로', kind: 'up' }],
    },
  },

  npcs: {
    guide: { name: '길잡이 복실', x: 51.5, y: 62.5, quest: true },
    shop:  { name: '주막 상인 순덕', x: 47, y: 64, sells: ['potion_s', 'potion_m', 'return_tal', 'ench_arm', 'ench_wpn'] },
    smith: { name: '대장장이 돌쇠', x: 53, y: 64, sells: ['hwando', 'leather', 'woldo', 'iron_armor'] },
  },
};

// ===== 탐라도를 원작 말하는 섬 크기(256×256칸)로 확대 =====
(function scaleIsland(m, k) {
  const r = v => Math.round(v * k);
  m.w = r(m.w); m.h = r(m.h);
  m.land = m.land.map(a => a.map(r));
  m.bridges = m.bridges.map(a => a.map(r));
  m.roads = m.roads.map(a => a.map(r));
  m.paint.forEach(p => { p.x = r(p.x); p.y = r(p.y); p.w = r(p.w); p.h = r(p.h); });
  ['village'].forEach(key => { const v = m[key]; v.x = r(v.x); v.y = r(v.y); v.w = r(v.w); v.h = r(v.h); });
  m.spawn = { x: r(m.spawn.x) + .5, y: r(m.spawn.y) + .5 };
  m.fences = m.fences.map(a => a.map(r));
  m.zones.forEach(z => {
    z.x = r(z.x); z.y = r(z.y); z.w = r(z.w); z.h = r(z.h);
    z.mobs = z.mobs.map(([kind, n]) => [kind, DATA.monsters[kind].boss ? n : Math.round(n * (kind === 'scarecrow' ? 2 : 4))]);
  });
  m.portals.forEach(p => { p.x = Math.floor(p.x * k) + .5; p.y = Math.floor(p.y * k) + .5; });
  const sp = m.spawn;   // NPC는 마을 광장 둘레에
  const at = (dx, dy) => ({ x: Math.floor(sp.x) + dx + .5, y: Math.floor(sp.y) + dy + .5 });
  Object.assign(DATA.npcs.guide, at(2, -3));
  Object.assign(DATA.npcs.shop, at(-7, -6));
  Object.assign(DATA.npcs.smith, at(7, -6));
  delete m.houses;
})(DATA.maps.tamra, 2.56);
