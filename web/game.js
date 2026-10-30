'use strict';
// ===== 조선 RPG — 탐라도 (싱글) =====
const TW = 64, TH = 32;          // 쿼터뷰 타일 크기
const cv = document.getElementById('cv');
const ctx = cv.getContext('2d');
let W = 0, H = 0, DPR = 1;

function resize() {
  DPR = Math.min(window.devicePixelRatio || 1, 2);
  W = window.innerWidth; H = window.innerHeight;
  cv.width = W * DPR; cv.height = H * DPR;
  cv.style.width = W + 'px'; cv.style.height = H + 'px';
  ctx.setTransform(DPR, 0, 0, DPR, 0, 0);
}
window.addEventListener('resize', resize); resize();

// ---------- 유틸 ----------
const rnd = (a, b) => a + Math.floor(Math.random() * (b - a + 1));
const clamp = (v, a, b) => Math.max(a, Math.min(b, v));
const dist = (a, b) => Math.hypot(a.x - b.x, a.y - b.y);
function seeded(s) { return () => (s = (s * 16807) % 2147483647) / 2147483647; }

// ---------- 맵 생성 ----------
const M = DATA.map;
const T_WATER = 0, T_SAND = 1, T_GRASS = 2, T_PATH = 3, T_TOWN = 4, T_DARK = 5, T_ROCK = 6;
const tiles = [], block = [], deco = [];
(function buildMap() {
  const r = seeded(7);
  for (let y = 0; y < M.h; y++) {
    tiles.push([]); block.push([]);
    for (let x = 0; x < M.w; x++) {
      const d = Math.hypot(x - 32, y - 32) + Math.sin(x * 0.4) * 1.6 + Math.cos(y * 0.35) * 1.6;
      let t = d > 30 ? T_WATER : d > 28 ? T_SAND : T_GRASS;
      if (t === T_GRASS && y > 44 && x > 12 && x < 52) t = T_DARK;               // 도깨비숲
      if (t === T_GRASS && x < 22 && y > 20 && y < 46) t = (r() < 0.25 ? T_ROCK : T_GRASS); // 산적굴 바위지대
      tiles[y].push(t);
      block[y].push(t === T_WATER);
    }
  }
  const v = M.village;
  for (let y = v.y; y < v.y + v.h; y++) for (let x = v.x; x < v.x + v.w; x++) tiles[y][x] = T_TOWN;
  // 길
  for (let i = 4; i < 60; i++) {
    if (tiles[32][i] !== T_WATER && tiles[32][i] !== T_TOWN) tiles[32][i] = T_PATH;
    if (tiles[i][32] !== T_WATER && tiles[i][32] !== T_TOWN) tiles[i][32] = T_PATH;
  }
  // 초가집
  [[27, 27], [36, 27], [27, 35], [36, 35]].forEach(([x, y]) => { deco.push({ k: 'house', x: x + 0.5, y: y + 0.5 }); block[y][x] = true; });
  // 나무
  for (let i = 0; i < 260; i++) {
    const x = Math.floor(r() * M.w), y = Math.floor(r() * M.h);
    const t = tiles[y][x];
    if ((t === T_GRASS || t === T_DARK) && !block[y][x] && Math.abs(x - 32) > 1 && Math.abs(y - 32) > 1) {
      deco.push({ k: t === T_DARK ? 'pine' : 'tree', x: x + 0.5, y: y + 0.5 }); block[y][x] = true;
    }
  }
})();
const walkable = (x, y) => { const ix = Math.floor(x), iy = Math.floor(y); return ix >= 0 && iy >= 0 && ix < M.w && iy < M.h && !block[iy][ix]; };
const inVillage = (p) => { const v = M.village; return p.x >= v.x && p.x < v.x + v.w && p.y >= v.y && p.y < v.y + v.h; };

// ---------- 플레이어 ----------
const C = DATA.classes.mugwan;
let P;
function newPlayer() {
  return {
    x: M.spawn.x, y: M.spawn.y, dir: 0, cls: 'mugwan',
    lv: 1, exp: 0, hp: C.hp, mhp: C.hp, mp: C.mp, mmp: C.mp,
    str: C.str, dex: C.dex, con: C.con, gold: 120,
    inv: { potion_s: 10, return_tal: 2 },
    wpn: { id: 'wood_sword', en: 0 }, arm: { id: 'cloth_armor', en: 0 },
    bag: [], // 장착 안 한 장비 [{id,en}]
  };
}
function load() {
  try { const s = localStorage.getItem('joseon_save'); if (s) { P = Object.assign(newPlayer(), JSON.parse(s)); return; } } catch (e) {}
  P = newPlayer();
}
function save() { try { localStorage.setItem('joseon_save', JSON.stringify(P)); } catch (e) {} }
load();
P.target = null; P.cd = 0; P.anim = 0; P.regen = 0;

const playerAC = () => 10 - DATA.items[P.arm.id].ac - P.arm.en;
const needExp = () => DATA.expTable[P.lv] || 1e12;

// ---------- 몬스터 ----------
const mobs = [];
function randInZone(z) {
  for (let i = 0; i < 40; i++) {
    const x = z.x + Math.random() * z.w, y = z.y + Math.random() * z.h;
    if (walkable(x, y) && !inVillage({ x, y })) return { x, y };
  }
  return { x: z.x + z.w / 2, y: z.y + z.h / 2 };
}
function spawnMob(kind, zone) {
  const d = DATA.monsters[kind], p = randInZone(zone);
  return { kind, d, zone, x: p.x, y: p.y, hp: d.hp, alive: true, dead: 0, aggro: false, cd: 0, wander: 0, wx: p.x, wy: p.y, hit: 0 };
}
M.zones.forEach(z => z.mobs.forEach(([k, n]) => { for (let i = 0; i < n; i++) mobs.push(spawnMob(k, z)); }));

// ---------- 드롭/이펙트 ----------
const drops = [], floats = [];
function addFloat(x, y, text, color) { floats.push({ x, y, text, color, t: 0 }); }

// ---------- 메시지 로그 ----------
const logEl = document.getElementById('log');
function log(msg, color) {
  const d = document.createElement('div');
  d.textContent = msg; if (color) d.style.color = color;
  logEl.appendChild(d);
  while (logEl.children.length > 6) logEl.removeChild(logEl.firstChild);
  setTimeout(() => d.classList.add('fade'), 6000);
}

// ---------- 전투 ----------
function playerAttack(m) {
  P.cd = 0.85; P.anim = 0.25;
  P.dir = Math.atan2(m.y - P.y, m.x - P.x);
  const chance = clamp(0.4 + P.lv * 0.02 + (P.dex - 10) * 0.02 + m.d.ac * 0.035 - m.d.lv * 0.025 + P.wpn.en * 0.02, 0.15, 0.95);
  if (Math.random() > chance) { addFloat(m.x, m.y, 'MISS', '#ccc'); return; }
  const w = DATA.items[P.wpn.id];
  let dmg = rnd(w.dmg[0], w.dmg[1]) + P.wpn.en + Math.floor((P.str - 12) / 2);
  dmg = Math.max(1, dmg);
  m.hp -= dmg; m.hit = 0.15; m.aggro = true;
  addFloat(m.x, m.y, dmg, '#fff');
  if (m.hp <= 0) killMob(m);
}
function killMob(m) {
  m.alive = false; m.dead = m.d.respawn || 20;
  if (P.target === m) P.target = null;
  gainExp(m.d.exp);
  m.d.drops.forEach(([id, ch, range]) => {
    if (Math.random() < ch) drops.push({ id, n: range ? rnd(range[0], range[1]) : 1, x: m.x + (Math.random() - .5) * .8, y: m.y + (Math.random() - .5) * .8, t: 60 });
  });
  if (m.d.boss) log(`${m.d.name}을(를) 쓰러뜨렸습니다!`, '#ffd166');
}
function gainExp(n) {
  P.exp += n;
  while (P.exp >= needExp()) {
    P.exp -= needExp(); P.lv++;
    const hp = rnd(C.hpLv[0], C.hpLv[1]) + Math.floor((P.con - 12) / 2), mp = rnd(C.mpLv[0], C.mpLv[1]);
    P.mhp += hp; P.mmp += mp; P.hp = Math.min(P.mhp, P.hp + hp); P.mp = Math.min(P.mmp, P.mp + mp);
    log(`레벨 ${P.lv} 달성! 최대 체력 +${hp}`, '#ffd166');
    addFloat(P.x, P.y, 'LEVEL UP', '#ffd166');
    if (P.lv % 5 === 0) { P.str++; log('힘이 1 올랐습니다.', '#ffd166'); }
  }
  updateHUD();
}
function mobAttack(m) {
  m.cd = 1.4;
  const chance = clamp(0.3 + m.d.lv * 0.04 + playerAC() * 0.035 - P.lv * 0.01, 0.08, 0.95);
  if (Math.random() > chance) { addFloat(P.x, P.y, 'MISS', '#9cf'); return; }
  const dmg = rnd(m.d.dmg[0], m.d.dmg[1]);
  P.hp -= dmg; addFloat(P.x, P.y, '-' + dmg, '#ff6b6b');
  if (P.hp <= 0) playerDie();
  updateHUD();
}
function playerDie() {
  log('쓰러졌습니다... 마을에서 깨어납니다.', '#ff6b6b');
  if (P.lv >= 10) { const lose = Math.floor(needExp() * 0.05); P.exp = Math.max(0, P.exp - lose); log(`경험치 ${lose} 손실`, '#ff6b6b'); }
  P.hp = Math.ceil(P.mhp * 0.5); P.x = M.spawn.x; P.y = M.spawn.y; P.target = null;
  mobs.forEach(m => m.aggro = false);
  save();
}

// ---------- 아이템 사용 ----------
function usePotion() {
  const id = (P.inv.potion_m && P.hp < P.mhp * 0.4) ? 'potion_m' : (P.inv.potion_s ? 'potion_s' : (P.inv.potion_m ? 'potion_m' : null));
  if (!id) { log('회복탕이 없습니다.'); return; }
  if (P.hp >= P.mhp) return;
  P.inv[id]--; if (!P.inv[id]) delete P.inv[id];
  const h = DATA.items[id].heal; P.hp = Math.min(P.mhp, P.hp + h);
  addFloat(P.x, P.y, '+' + h, '#7bf59a'); updateHUD();
}
function useReturn() {
  if (!P.inv.return_tal) { log('귀환 부적이 없습니다.'); return; }
  P.inv.return_tal--; if (!P.inv.return_tal) delete P.inv.return_tal;
  P.x = M.spawn.x; P.y = M.spawn.y; P.target = null;
  mobs.forEach(m => m.aggro = false);
  log('귀환 부적을 태워 마을로 돌아왔습니다.'); updateHUD(); save();
}
// 강화 (리니지 규칙: 안전 강화 수치까지 100%, 그 이상은 확률 + 실패 시 증발)
function enchant(slot) {
  const key = slot === 'wpn' ? 'ench_wpn' : 'ench_arm';
  if (!P.inv[key]) { log(DATA.items[key].name + '이 없습니다.'); return; }
  P.inv[key]--; if (!P.inv[key]) delete P.inv[key];
  const eq = P[slot], it = DATA.items[eq.id];
  const nm = `+${eq.en} ${it.name}`;
  if (eq.en < it.safe || Math.random() < Math.max(0.1, 0.34 - (eq.en - it.safe) * 0.06)) {
    eq.en++; log(`${nm}이(가) 한 순간 파랗게 빛납니다. (+${eq.en})`, '#6cf');
  } else {
    log(`${nm}이(가) 강렬하게 빛나더니 증발했습니다.`, '#ff6b6b');
    P[slot] = { id: slot === 'wpn' ? 'wood_sword' : 'cloth_armor', en: 0 };
  }
  updateHUD(); save(); renderPanel();
}

// ---------- 입력: 조이스틱 ----------
const joy = { on: false, id: null, ox: 0, oy: 0, dx: 0, dy: 0 };
const joyEl = document.getElementById('joy'), knob = document.getElementById('knob');
joyEl.addEventListener('pointerdown', e => {
  joy.on = true; joy.id = e.pointerId; const r = joyEl.getBoundingClientRect();
  joy.ox = r.left + r.width / 2; joy.oy = r.top + r.height / 2; joyMove(e); joyEl.setPointerCapture(e.pointerId);
});
joyEl.addEventListener('pointermove', e => { if (joy.on && e.pointerId === joy.id) joyMove(e); });
const joyEnd = e => { if (e.pointerId !== joy.id) return; joy.on = false; joy.dx = joy.dy = 0; knob.style.transform = ''; };
joyEl.addEventListener('pointerup', joyEnd); joyEl.addEventListener('pointercancel', joyEnd);
function joyMove(e) {
  let dx = e.clientX - joy.ox, dy = e.clientY - joy.oy; const l = Math.hypot(dx, dy), max = 46;
  if (l > max) { dx = dx / l * max; dy = dy / l * max; }
  joy.dx = dx / max; joy.dy = dy / max; knob.style.transform = `translate(${dx}px,${dy}px)`;
  if (l > 8) P.target = null;
}
// 키보드 (PC 테스트용)
const keys = {};
addEventListener('keydown', e => { keys[e.key] = true; if (e.key === ' ') attackBtn(); if (e.key === 'q') usePotion(); });
addEventListener('keyup', e => keys[e.key] = false);

// ---------- 입력: 버튼 ----------
function nearestMob(r) {
  let best = null, bd = r;
  mobs.forEach(m => { if (!m.alive) return; const d = dist(P, m); if (d < bd) { bd = d; best = m; } });
  return best;
}
function attackBtn() {
  const npc = DATA.npcs.find(n => dist(P, n) < 2);
  if (npc) { openShop(npc); return; }
  if (!P.target || !P.target.alive) P.target = nearestMob(7);
  if (!P.target) log('주변에 대상이 없습니다.');
}
document.getElementById('btnAtk').addEventListener('pointerdown', e => { e.preventDefault(); attackBtn(); });
document.getElementById('btnPot').addEventListener('pointerdown', e => { e.preventDefault(); usePotion(); });
document.getElementById('btnRet').addEventListener('pointerdown', e => { e.preventDefault(); useReturn(); });
document.getElementById('btnBag').addEventListener('click', () => openBag());

// 화면 탭 → 몬스터/NPC 선택
cv.addEventListener('pointerdown', e => {
  const pick = (o) => { const s = toScreen(o.x, o.y); return Math.hypot(s.x - e.clientX, s.y - 18 - e.clientY) < 34; };
  const npc = DATA.npcs.find(pick);
  if (npc) { if (dist(P, npc) < 2) openShop(npc); else P.goto = { x: npc.x, y: npc.y + 1 }; return; }
  const m = mobs.find(m => m.alive && pick(m));
  if (m) { P.target = m; P.goto = null; }
});

// ---------- 카메라/투영 ----------
const cam = { x: P.x, y: P.y };
function toScreen(x, y) {
  return { x: W / 2 + (x - y - (cam.x - cam.y)) * TW / 2, y: H / 2 + (x + y - (cam.x + cam.y)) * TH / 2 };
}

// ---------- 업데이트 ----------
function moveTo(o, tx, ty, speed, dt) {
  const dx = tx - o.x, dy = ty - o.y, l = Math.hypot(dx, dy);
  if (l < 0.05) return true;
  const s = Math.min(l, speed * dt), nx = o.x + dx / l * s, ny = o.y + dy / l * s;
  if (walkable(nx, o.y)) o.x = nx;
  if (walkable(o.x, ny)) o.y = ny;
  o.dir = Math.atan2(dy, dx);
  return false;
}
let saveT = 0;
function update(dt) {
  P.cd = Math.max(0, P.cd - dt); P.anim = Math.max(0, P.anim - dt);

  // 이동 입력 (화면 방향 → 쿼터뷰 월드 방향)
  let sx = joy.dx, sy = joy.dy;
  if (keys.ArrowLeft || keys.a) sx -= 1; if (keys.ArrowRight || keys.d) sx += 1;
  if (keys.ArrowUp || keys.w) sy -= 1; if (keys.ArrowDown || keys.s) sy += 1;
  const mag = Math.min(1, Math.hypot(sx, sy));
  if (mag > 0.15) {
    P.goto = null;
    let wx = sx + sy * 2, wy = sy * 2 - sx; const l = Math.hypot(wx, wy); wx /= l; wy /= l;
    const sp = 3.6 * mag;
    const nx = P.x + wx * sp * dt, ny = P.y + wy * sp * dt;
    if (walkable(nx, P.y)) P.x = nx; if (walkable(P.x, ny)) P.y = ny;
    P.dir = Math.atan2(wy, wx); P.moving = true;
  } else P.moving = false;

  if (P.goto && !P.target) { P.moving = true; if (moveTo(P, P.goto.x, P.goto.y, 3.6, dt)) P.goto = null; }

  // 타겟 추적/공격
  if (P.target) {
    const m = P.target;
    if (!m.alive) P.target = null;
    else if (dist(P, m) > 1.3) { if (mag < 0.15) { moveTo(P, m.x, m.y, 3.6, dt); P.moving = true; } }
    else if (P.cd <= 0) playerAttack(m);
  }

  // 자연 회복 (리니지: 가만히 있을 때, 마을에서 더 빠름)
  P.regen += dt;
  if (P.regen > (inVillage(P) ? 2 : 6)) {
    P.regen = 0;
    if (!P.moving && P.hp < P.mhp) { P.hp = Math.min(P.mhp, P.hp + 1 + Math.floor(P.lv / 4)); updateHUD(); }
    if (P.mp < P.mmp) P.mp++;
  }

  // 몬스터 AI
  mobs.forEach(m => {
    m.hit = Math.max(0, m.hit - dt);
    if (!m.alive) {
      m.dead -= dt;
      if (m.dead <= 0) { const n = spawnMob(m.kind, m.zone); Object.assign(m, n); }
      return;
    }
    m.cd = Math.max(0, m.cd - dt);
    const d = dist(P, m);
    const aggressive = m.d.lv >= 6;
    if (aggressive && d < 4.5 && !inVillage(P)) m.aggro = true;
    if (m.aggro && (d > 12 || inVillage(P))) m.aggro = false;
    if (m.aggro) {
      if (d > 1.1) moveTo(m, P.x, P.y, m.d.speed * 1.4, dt);
      else if (m.cd <= 0) mobAttack(m);
    } else {
      m.wander -= dt;
      if (m.wander <= 0) { m.wander = 2 + Math.random() * 4; const p = randInZone(m.zone); m.wx = m.x + clamp(p.x - m.x, -3, 3); m.wy = m.y + clamp(p.y - m.y, -3, 3); }
      moveTo(m, m.wx, m.wy, m.d.speed * 0.5, dt);
    }
  });

  // 드롭 자동 줍기
  for (let i = drops.length - 1; i >= 0; i--) {
    const dr = drops[i]; dr.t -= dt;
    if (dist(P, dr) < 0.9) {
      const it = DATA.items[dr.id];
      if (it.type === 'gold') { P.gold += dr.n; log(`엽전 ${dr.n}닢 획득`, '#ffd166'); }
      else if (['weapon', 'armor'].includes(it.type)) { P.bag.push({ id: dr.id, en: 0 }); log(`${it.name} 획득!`, '#6cf'); }
      else { P.inv[dr.id] = (P.inv[dr.id] || 0) + dr.n; log(`${it.name} 획득`, '#cfe'); }
      drops.splice(i, 1); updateHUD();
    } else if (dr.t <= 0) drops.splice(i, 1);
  }

  floats.forEach(f => f.t += dt);
  for (let i = floats.length - 1; i >= 0; i--) if (floats[i].t > 1) floats.splice(i, 1);

  cam.x += (P.x - cam.x) * Math.min(1, dt * 8); cam.y += (P.y - cam.y) * Math.min(1, dt * 8);

  // 지역 이름 표시
  const z = inVillage(P) ? '탐라 마을 (안전지대)' : (M.zones.find(z => P.x >= z.x && P.x < z.x + z.w && P.y >= z.y && P.y < z.y + z.h) || {}).name || '탐라도';
  if (zoneEl.textContent !== z) zoneEl.textContent = z;

  saveT += dt; if (saveT > 10) { saveT = 0; save(); }
}
const zoneEl = document.getElementById('zone');

// ---------- 그리기 ----------
const TILE_COL = {
  [T_WATER]: ['#2b5d8a', '#2f6594'], [T_SAND]: ['#d9c58f', '#d2bd86'], [T_GRASS]: ['#5f8a3c', '#5a8438'],
  [T_PATH]: ['#a98e62', '#a3885c'], [T_TOWN]: ['#b9a27a', '#b39c74'], [T_DARK]: ['#3e5e33', '#3a582f'], [T_ROCK]: ['#7d7a6c', '#757264'],
};
function drawTile(x, y, t) {
  const s = toScreen(x, y);
  ctx.fillStyle = TILE_COL[t][(x + y) & 1];
  ctx.beginPath();
  ctx.moveTo(s.x, s.y); ctx.lineTo(s.x + TW / 2, s.y + TH / 2); ctx.lineTo(s.x, s.y + TH); ctx.lineTo(s.x - TW / 2, s.y + TH / 2);
  ctx.closePath(); ctx.fill();
}
function shadow(s, r) { ctx.fillStyle = 'rgba(0,0,0,.28)'; ctx.beginPath(); ctx.ellipse(s.x, s.y, r, r * 0.45, 0, 0, 7); ctx.fill(); }

function drawPlayer() {
  const s = toScreen(P.x, P.y);
  shadow(s, 13);
  const bob = P.moving ? Math.sin(performance.now() / 90) * 1.5 : 0;
  const y = s.y - 6 + bob;
  // 몸 (철릭)
  ctx.fillStyle = P.arm.id === 'iron_armor' ? '#6d7680' : P.arm.id === 'leather' ? '#8a5a35' : '#2d4f8a';
  ctx.beginPath(); ctx.moveTo(s.x - 11, y); ctx.lineTo(s.x + 11, y); ctx.lineTo(s.x + 8, y - 22); ctx.lineTo(s.x - 8, y - 22); ctx.fill();
  ctx.fillStyle = '#c33'; ctx.fillRect(s.x - 8, y - 12, 16, 3);              // 띠
  // 얼굴
  ctx.fillStyle = '#f1cfa6'; ctx.beginPath(); ctx.arc(s.x, y - 28, 7, 0, 7); ctx.fill();
  // 갓
  ctx.fillStyle = '#151515';
  ctx.beginPath(); ctx.ellipse(s.x, y - 33, 14, 4, 0, 0, 7); ctx.fill();
  ctx.fillRect(s.x - 5, y - 43, 10, 10);
  // 무기
  const a = P.dir + (P.anim > 0 ? -1.2 + (0.25 - P.anim) * 9 : 0);
  const sx2 = Math.cos(a) - Math.sin(a), sy2 = (Math.cos(a) + Math.sin(a)) * 0.5;
  ctx.strokeStyle = P.wpn.en >= 7 ? '#9ef' : '#ddd'; ctx.lineWidth = 3;
  ctx.beginPath(); ctx.moveTo(s.x + sx2 * 6, y - 14 + sy2 * 6); ctx.lineTo(s.x + sx2 * 26, y - 14 + sy2 * 26); ctx.stroke();
}
function drawMob(m) {
  const s = toScreen(m.x, m.y), r = 12 * m.d.size + 4;
  shadow(s, r);
  const y = s.y - r * 0.9;
  ctx.fillStyle = m.hit > 0 ? '#fff' : m.d.color;
  ctx.beginPath(); ctx.arc(s.x, y, r, 0, 7); ctx.fill();
  if (m.kind === 'dokkaebi' || m.kind === 'imugi') { // 뿔
    ctx.fillStyle = '#f2e6c8';
    ctx.beginPath(); ctx.moveTo(s.x - r * .5, y - r * .7); ctx.lineTo(s.x - r * .3, y - r * 1.4); ctx.lineTo(s.x - r * .1, y - r * .8); ctx.fill();
    ctx.beginPath(); ctx.moveTo(s.x + r * .5, y - r * .7); ctx.lineTo(s.x + r * .3, y - r * 1.4); ctx.lineTo(s.x + r * .1, y - r * .8); ctx.fill();
  }
  if (m.kind === 'bandit') { ctx.fillStyle = '#222'; ctx.fillRect(s.x - r, y - r * .35, r * 2, r * .3); } // 복면
  ctx.fillStyle = m.aggro ? '#ff4040' : '#111';
  ctx.beginPath(); ctx.arc(s.x - r * .35, y - r * .1, 2, 0, 7); ctx.arc(s.x + r * .35, y - r * .1, 2, 0, 7); ctx.fill();
  if (P.target === m || m.d.boss) {
    ctx.font = 'bold 12px sans-serif'; ctx.textAlign = 'center';
    ctx.fillStyle = '#000'; ctx.fillText(m.d.name, s.x + 1, y - r - 9);
    ctx.fillStyle = m.d.boss ? '#ffd166' : '#fff'; ctx.fillText(m.d.name, s.x, y - r - 10);
    ctx.fillStyle = '#300'; ctx.fillRect(s.x - 18, y - r - 6, 36, 4);
    ctx.fillStyle = '#e33'; ctx.fillRect(s.x - 18, y - r - 6, 36 * Math.max(0, m.hp / m.d.hp), 4);
  }
  if (P.target === m) { ctx.strokeStyle = '#ffd166'; ctx.lineWidth = 2; ctx.beginPath(); ctx.ellipse(s.x, s.y, r + 4, (r + 4) * .45, 0, 0, 7); ctx.stroke(); }
}
function drawDeco(o) {
  const s = toScreen(o.x, o.y);
  if (o.k === 'house') {
    ctx.fillStyle = '#e8dcc0'; ctx.fillRect(s.x - 26, s.y - 30, 52, 30);   // 흙벽
    ctx.fillStyle = '#5a3d22'; ctx.fillRect(s.x - 6, s.y - 20, 12, 20);    // 문
    ctx.fillStyle = '#c9a75a';                                              // 초가지붕
    ctx.beginPath(); ctx.ellipse(s.x, s.y - 34, 36, 16, 0, Math.PI, 0); ctx.lineTo(s.x + 36, s.y - 28); ctx.lineTo(s.x - 36, s.y - 28); ctx.fill();
  } else {
    shadow(s, 14);
    ctx.fillStyle = '#5a3d22'; ctx.fillRect(s.x - 3, s.y - 18, 6, 18);
    ctx.fillStyle = o.k === 'pine' ? '#234a2a' : '#3f7a34';
    if (o.k === 'pine') { ctx.beginPath(); ctx.moveTo(s.x, s.y - 58); ctx.lineTo(s.x + 18, s.y - 14); ctx.lineTo(s.x - 18, s.y - 14); ctx.fill(); }
    else { ctx.beginPath(); ctx.arc(s.x, s.y - 30, 17, 0, 7); ctx.fill(); }
  }
}
function drawNpc(n) {
  const s = toScreen(n.x, n.y); shadow(s, 12);
  ctx.fillStyle = n.id === 'shop' ? '#b5466a' : '#7a6a58';
  ctx.beginPath(); ctx.moveTo(s.x - 11, s.y - 6); ctx.lineTo(s.x + 11, s.y - 6); ctx.lineTo(s.x + 7, s.y - 28); ctx.lineTo(s.x - 7, s.y - 28); ctx.fill();
  ctx.fillStyle = '#f1cfa6'; ctx.beginPath(); ctx.arc(s.x, s.y - 34, 7, 0, 7); ctx.fill();
  ctx.fillStyle = '#222'; ctx.beginPath(); ctx.arc(s.x, s.y - 38, 6, Math.PI, 0); ctx.fill();
  ctx.font = 'bold 12px sans-serif'; ctx.textAlign = 'center';
  ctx.fillStyle = '#000'; ctx.fillText(n.name, s.x + 1, s.y - 47); ctx.fillStyle = '#9fe'; ctx.fillText(n.name, s.x, s.y - 48);
}
function drawDrop(d) {
  const s = toScreen(d.x, d.y);
  ctx.font = '18px sans-serif'; ctx.textAlign = 'center'; ctx.fillText(DATA.items[d.id].icon, s.x, s.y);
}

function render() {
  ctx.fillStyle = '#1d3f5e'; ctx.fillRect(0, 0, W, H);
  // 화면 범위 타일만 그림
  const R = Math.ceil(Math.max(W / TW, H / TH)) + 2;
  const cx = Math.floor(cam.x), cy = Math.floor(cam.y);
  for (let y = cy - R; y <= cy + R; y++) for (let x = cx - R; x <= cx + R; x++) {
    if (x < 0 || y < 0 || x >= M.w || y >= M.h) continue;
    const s = toScreen(x, y);
    if (s.x < -TW || s.x > W + TW || s.y < -TH * 2 || s.y > H + TH) continue;
    drawTile(x, y, tiles[y][x]);
  }
  // 엔티티 깊이 정렬
  const list = [];
  const vis = o => { const s = toScreen(o.x, o.y); return s.x > -80 && s.x < W + 80 && s.y > -40 && s.y < H + 120; };
  deco.forEach(o => vis(o) && list.push([o.x + o.y, () => drawDeco(o)]));
  drops.forEach(o => vis(o) && list.push([o.x + o.y - 0.1, () => drawDrop(o)]));
  DATA.npcs.forEach(o => vis(o) && list.push([o.x + o.y, () => drawNpc(o)]));
  mobs.forEach(o => o.alive && vis(o) && list.push([o.x + o.y, () => drawMob(o)]));
  list.push([P.x + P.y, drawPlayer]);
  list.sort((a, b) => a[0] - b[0]).forEach(e => e[1]());

  ctx.textAlign = 'center';
  floats.forEach(f => {
    const s = toScreen(f.x, f.y);
    ctx.globalAlpha = 1 - f.t; ctx.font = 'bold 16px sans-serif';
    ctx.fillStyle = '#000'; ctx.fillText(f.text, s.x + 1, s.y - 50 - f.t * 30 + 1);
    ctx.fillStyle = f.color; ctx.fillText(f.text, s.x, s.y - 50 - f.t * 30);
    ctx.globalAlpha = 1;
  });
}

// ---------- HUD ----------
const $ = id => document.getElementById(id);
function updateHUD() {
  $('lv').textContent = 'Lv.' + P.lv;
  $('hpbar').style.width = (P.hp / P.mhp * 100) + '%'; $('hptx').textContent = `${Math.max(0, P.hp)} / ${P.mhp}`;
  $('mpbar').style.width = (P.mp / P.mmp * 100) + '%'; $('mptx').textContent = `${P.mp} / ${P.mmp}`;
  $('expbar').style.width = (P.exp / needExp() * 100) + '%'; $('exptx').textContent = (P.exp / needExp() * 100).toFixed(2) + '%';
  $('gold').textContent = '🪙 ' + P.gold.toLocaleString();
  $('potN').textContent = (P.inv.potion_s || 0) + (P.inv.potion_m || 0);
  $('retN').textContent = P.inv.return_tal || 0;
}

// ---------- 패널 (가방/상점) ----------
const panel = $('panel');
let panelMode = null, panelNpc = null;
function closePanel() { panel.classList.add('hide'); panelMode = null; }
$('panelX').addEventListener('click', closePanel);
function openBag() { panelMode = 'bag'; renderPanel(); panel.classList.remove('hide'); }
function openShop(n) { panelMode = 'shop'; panelNpc = n; renderPanel(); panel.classList.remove('hide'); }
const eqName = e => `${e.en ? '+' + e.en + ' ' : ''}${DATA.items[e.id].name}`;

function renderPanel() {
  const body = $('panelBody'); body.innerHTML = '';
  const row = (html, btns) => {
    const d = document.createElement('div'); d.className = 'row'; d.innerHTML = `<span>${html}</span>`;
    btns.forEach(([label, fn, dis]) => { const b = document.createElement('button'); b.textContent = label; b.disabled = !!dis; b.onclick = fn; d.appendChild(b); });
    body.appendChild(d);
  };
  const h = t => { const d = document.createElement('h4'); d.textContent = t; body.appendChild(d); };

  if (panelMode === 'bag') {
    $('panelTitle').textContent = `가방 — ${DATA.classes[P.cls].name} Lv.${P.lv}`;
    const w = DATA.items[P.wpn.id];
    h(`능력치  힘 ${P.str} · 민첩 ${P.dex} · 체력 ${P.con} · AC ${playerAC()}`);
    h('착용 장비');
    row(`${w.icon} ${eqName(P.wpn)} <small>(${w.dmg[0] + P.wpn.en}~${w.dmg[1] + P.wpn.en})</small>`, [['강화', () => enchant('wpn'), !P.inv.ench_wpn]]);
    row(`${DATA.items[P.arm.id].icon} ${eqName(P.arm)} <small>(AC ${DATA.items[P.arm.id].ac + P.arm.en})</small>`, [['강화', () => enchant('arm'), !P.inv.ench_arm]]);
    h('소지품');
    Object.entries(P.inv).forEach(([id, n]) => {
      const it = DATA.items[id];
      const btns = it.type === 'potion' ? [['사용', () => { usePotion(); renderPanel(); }]] : it.type === 'return' ? [['사용', () => { useReturn(); closePanel(); }]] : [];
      row(`${it.icon} ${it.name} × ${n}`, btns);
    });
    P.bag.forEach((e, i) => {
      const it = DATA.items[e.id];
      row(`${it.icon} ${eqName(e)}`, [['착용', () => {
        const slot = it.type === 'weapon' ? 'wpn' : 'arm';
        const old = P[slot]; P[slot] = e; P.bag.splice(i, 1);
        if (!['wood_sword', 'cloth_armor'].includes(old.id) || old.en) P.bag.push(old);
        log(`${eqName(e)} 착용`); updateHUD(); save(); renderPanel();
      }]]);
    });
  } else if (panelMode === 'shop') {
    $('panelTitle').textContent = panelNpc.name;
    h(`보유 엽전: ${P.gold.toLocaleString()}닢`);
    panelNpc.sells.forEach(id => {
      const it = DATA.items[id];
      const buy = (n) => () => {
        if (P.gold < it.price * n) { log('엽전이 부족합니다.'); return; }
        P.gold -= it.price * n;
        if (['weapon', 'armor'].includes(it.type)) P.bag.push({ id, en: 0 }); else P.inv[id] = (P.inv[id] || 0) + n;
        log(`${it.name}${n > 1 ? ' ×' + n : ''} 구입`); updateHUD(); save(); renderPanel();
      };
      const btns = [['구입', buy(1), P.gold < it.price]];
      if (it.type === 'potion') btns.push(['×10', buy(10), P.gold < it.price * 10]);
      row(`${it.icon} ${it.name} <small>${it.price}닢</small>`, btns);
    });
  }
}

// ---------- 루프 ----------
let last = performance.now();
function loop(now) {
  const dt = Math.min(0.05, (now - last) / 1000); last = now;
  if (!panelMode) update(dt);
  render();
  requestAnimationFrame(loop);
}
updateHUD();
log('탐라도에 오신 것을 환영합니다.', '#ffd166');
log('공격 버튼: 가까운 적 자동 공격 · NPC 옆에서 누르면 대화');
requestAnimationFrame(loop);
document.addEventListener('visibilitychange', () => { if (document.hidden) save(); });
