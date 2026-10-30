// 게임 데이터 (리니지 시스템 구조 → 조선풍 명칭)
// 말하는 섬 → 탐라도 / 아데나 → 엽전 / 빨간물약 → 회복탕 / 귀환주문서 → 귀환부적 / 무기마법주문서 → 무기 강화부적

const DATA = {
  // 레벨별 필요 경험치 (리니지식 지수 증가 곡선)
  expTable: (() => {
    const t = [0];
    for (let lv = 1; lv <= 60; lv++) t.push(Math.floor(40 * Math.pow(lv, 2.35) + lv * 25));
    return t;
  })(),

  classes: {
    mugwan: { name: '무관', hp: 32, mp: 4, hpLv: [10, 14], mpLv: [1, 2], str: 16, dex: 12, con: 16 },
    // 임금(군주) / 선녀(요정) / 도사(마법사) — 구현 예정
  },

  items: {
    yeopjeon:   { name: '엽전', type: 'gold', icon: '🪙' },
    potion_s:   { name: '회복탕', type: 'potion', heal: 18, price: 25, icon: '🧪' },
    potion_m:   { name: '진한 회복탕', type: 'potion', heal: 45, price: 80, icon: '🍶' },
    return_tal: { name: '귀환 부적', type: 'return', price: 40, icon: '📜' },
    ench_wpn:   { name: '무기 강화부적', type: 'enchant_w', price: 300, icon: '🔥' },
    ench_arm:   { name: '갑옷 강화부적', type: 'enchant_a', price: 200, icon: '🛡️' },

    // 무기 (리니지 구조: 작은/큰 대상 데미지)
    wood_sword: { name: '목검', type: 'weapon', dmg: [1, 6], safe: 6, price: 0, icon: '🗡️' },
    hwando:     { name: '환도', type: 'weapon', dmg: [2, 9], safe: 6, price: 600, icon: '⚔️' },
    woldo:      { name: '월도', type: 'weapon', dmg: [3, 12], safe: 6, price: 2200, icon: '🔱' },

    // 방어구
    cloth_armor:{ name: '무명 철릭', type: 'armor', ac: 1, safe: 4, price: 0, icon: '👘' },
    leather:    { name: '가죽 두정갑', type: 'armor', ac: 3, safe: 4, price: 500, icon: '🥋' },
    iron_armor: { name: '철 두정갑', type: 'armor', ac: 5, safe: 4, price: 1800, icon: '🦺' },
  },

  monsters: {
    rat:     { name: '들쥐', lv: 1, hp: 8, ac: 10, dmg: [1, 2], exp: 6, speed: 1.2, color: '#9b8a7a', size: 0.5,
               drops: [['yeopjeon', 1, [2, 6]], ['potion_s', 0.06]] },
    boar:    { name: '멧돼지', lv: 3, hp: 22, ac: 9, dmg: [1, 4], exp: 18, speed: 1.4, color: '#6b4a36', size: 0.75,
               drops: [['yeopjeon', 1, [5, 14]], ['potion_s', 0.1]] },
    bandit:  { name: '산적', lv: 6, hp: 40, ac: 7, dmg: [2, 6], exp: 42, speed: 1.5, color: '#4a5a6a', size: 0.85,
               drops: [['yeopjeon', 1, [12, 30]], ['potion_s', 0.15], ['return_tal', 0.05], ['ench_arm', 0.008]] },
    dokkaebi:{ name: '도깨비', lv: 10, hp: 85, ac: 5, dmg: [3, 9], exp: 110, speed: 1.6, color: '#3b7a5a', size: 1.0,
               drops: [['yeopjeon', 1, [30, 70]], ['potion_m', 0.12], ['ench_wpn', 0.012], ['ench_arm', 0.02], ['hwando', 0.01]] },
    imugi:   { name: '새끼 이무기', lv: 15, hp: 400, ac: 2, dmg: [6, 16], exp: 900, speed: 1.3, color: '#5a3a8a', size: 1.6, boss: true, respawn: 180,
               drops: [['yeopjeon', 1, [300, 600]], ['ench_wpn', 0.5], ['ench_arm', 0.5], ['woldo', 0.08]] },
  },

  // 탐라도 맵 (64x64). 마을 = 안전지대
  map: {
    name: '탐라도',
    w: 64, h: 64,
    village: { x: 26, y: 26, w: 12, h: 12 },
    spawn: { x: 32, y: 32 },
    zones: [
      { name: '마을 앞 들판', x: 18, y: 16, w: 28, h: 8,  mobs: [['rat', 10], ['boar', 4]] },
      { name: '동쪽 수풀',    x: 40, y: 22, w: 18, h: 20, mobs: [['boar', 8], ['rat', 4]] },
      { name: '서쪽 산적굴',  x: 4,  y: 22, w: 18, h: 22, mobs: [['bandit', 9]] },
      { name: '남쪽 도깨비숲', x: 14, y: 44, w: 36, h: 16, mobs: [['dokkaebi', 8], ['bandit', 3]] },
      { name: '오름 꼭대기',  x: 46, y: 4,  w: 12, h: 12, mobs: [['imugi', 1]] },
    ],
  },

  npcs: [
    { id: 'shop', name: '주막 상인 순덕', x: 30, y: 29, sells: ['potion_s', 'potion_m', 'return_tal', 'ench_arm', 'ench_wpn'] },
    { id: 'smith', name: '대장장이 돌쇠', x: 35, y: 29, sells: ['hwando', 'leather', 'woldo', 'iron_armor'] },
  ],
};
