'use strict';
// ===== 조선 RPG — 탐라도 (싱글) =====
const TW = 64, TH = 32;
const cv = document.getElementById('cv');
const sctx = cv.getContext('2d');                        // 화면 (글자용, 선명)
const world = document.createElement('canvas');          // 월드 (1배율 도트)
let ctx = world.getContext('2d');
let W = 0, H = 0, DPR = 1;
const ZOOM = 0.8;          // 원작처럼 한 화면에 더 넓게 (작을수록 멀리)
function resize() {
  DPR = Math.min(window.devicePixelRatio || 1, 2);
  W = window.innerWidth / ZOOM; H = window.innerHeight / ZOOM;
  cv.width = Math.round(window.innerWidth * DPR); cv.height = Math.round(window.innerHeight * DPR);
  cv.style.width = window.innerWidth + 'px'; cv.style.height = window.innerHeight + 'px';
  world.width = Math.round(W * SS); world.height = Math.round(H * SS);
}
// 글자는 월드 위에 따로 선명하게 찍음
const labels = [];
function txt(t, x, y, col, size = 12, alpha = 1, font = 'bold') { labels.push({ t, x, y, col, size, alpha, font }); }
function flushLabels() {
  sctx.setTransform(DPR * ZOOM, 0, 0, DPR * ZOOM, 0, 0); sctx.textAlign = 'center';
  labels.forEach(l => {
    sctx.globalAlpha = l.alpha; sctx.font = `${l.font} ${l.size / ZOOM}px "Noto Sans KR", sans-serif`;
    sctx.lineWidth = 3 / ZOOM; sctx.strokeStyle = 'rgba(0,0,0,.85)'; sctx.lineJoin = 'round';
    if (l.col) { sctx.strokeText(l.t, l.x, l.y); sctx.fillStyle = l.col; }
    sctx.fillText(l.t, l.x, l.y);
  });
  sctx.globalAlpha = 1; labels.length = 0;
}
window.addEventListener('resize', resize); resize();

const rnd = (a, b) => a + Math.floor(Math.random() * (b - a + 1));
const clamp = (v, a, b) => Math.max(a, Math.min(b, v));
const dist = (a, b) => Math.hypot(a.x - b.x, a.y - b.y);
function seeded(s) { return () => (s = (s * 16807) % 2147483647) / 2147483647; }
const inRect = (p, r) => p.x >= r.x && p.x < r.x + r.w && p.y >= r.y && p.y < r.y + r.h;

// ---------- 타일 ----------
const T = { WATER: 0, SAND: 1, GRASS: 2, PATH: 3, TOWN: 4, DARK: 5, ROCK: 6, GRASS2: 7, WEB: 8, MOUNT: 9, CAVE: 10, VOID: 11 };
const PAINT = { grass2: T.GRASS2, rock: T.ROCK, dark: T.DARK, web: T.WEB, mount: T.MOUNT };
const TILE_COL = {
  [T.WATER]: ['#2b5d8a', '#2f6594'], [T.SAND]: ['#d9c58f', '#d2bd86'], [T.GRASS]: ['#5f8a3c', '#5a8438'],
  [T.PATH]: ['#a98e62', '#a3885c'], [T.TOWN]: ['#b9a27a', '#b39c74'], [T.DARK]: ['#3e5e33', '#3a582f'],
  [T.ROCK]: ['#7d7a6c', '#757264'], [T.GRASS2]: ['#6f9548', '#6a9044'], [T.WEB]: ['#6e7560', '#69705b'],
  [T.MOUNT]: ['#7a6450', '#735e4a'], [T.CAVE]: ['#4a4038', '#453b33'], [T.VOID]: ['#120e0b', '#120e0b'],
};

// ---------- 노이즈 ----------
function hash2(x, y) { let h = (x * 374761393 + y * 668265263) | 0; h = (h ^ (h >>> 13)) * 1274126177 | 0; return ((h ^ (h >>> 16)) >>> 0) / 4294967296; }
function vnoise(x, y) {
  const ix = Math.floor(x), iy = Math.floor(y), fx = x - ix, fy = y - iy;
  const u = fx * fx * (3 - 2 * fx), v = fy * fy * (3 - 2 * fy);
  const a = hash2(ix, iy), b = hash2(ix + 1, iy), c = hash2(ix, iy + 1), d = hash2(ix + 1, iy + 1);
  return a + (b - a) * u + (c - a) * v + (a - b - c + d) * u * v;
}

// ---------- 땅 그리기 (원작처럼 경계가 자연스럽게 섞이는 바닥) ----------
// 타일 종류별 색: [기본 r,g,b], 얼룩 세기, 잔무늬 종류
const GROUND = {
  [T.WATER]: [[36, 70, 104], .18, 'water'], [T.SAND]: [[188, 168, 118], .12, 'sand'], [T.GRASS]: [[78, 104, 44], .22, 'grass'],
  [T.PATH]: [[118, 98, 68], .16, 'dirt'], [T.TOWN]: [[132, 118, 92], .12, 'stone'], [T.DARK]: [[50, 72, 38], .25, 'grass'],
  [T.ROCK]: [[108, 104, 90], .18, 'dirt'], [T.GRASS2]: [[92, 118, 52], .2, 'grass'], [T.WEB]: [[86, 90, 72], .2, 'dirt'],
  [T.MOUNT]: [[104, 84, 64], .2, 'dirt'], [T.CAVE]: [[62, 52, 44], .2, 'stone'], [T.VOID]: [[12, 10, 8], 0, ''],
};
const CS = 8, chunks = new Map();
let chunkBudget = 0;
function tileAt(x, y) { const t = MAP.tiles[y]; return t ? (t[x] ?? T.WATER) : (MAP.M.type === 'cave' ? T.VOID : T.WATER); }
function buildChunk(cx, cy) {
  const x0 = cx * CS, y0 = cy * CS, cw = CS * TW, ch = CS * TH, ox = cw / 2;
  const c = document.createElement('canvas'); c.width = cw; c.height = ch;
  const g = c.getContext('2d'), img = g.createImageData(cw, ch), d = img.data;
  for (let py = 0; py < ch; py++) for (let px = 0; px < cw; px++) {
    const a = (px - ox) / (TW / 2), b = py / (TH / 2), dx = (a + b) / 2, dy = (b - a) / 2;
    if (dx < 0 || dy < 0 || dx >= CS || dy >= CS) continue;
    const wx = x0 + dx, wy = y0 + dy;
    // 경계를 비틀어서 칸 모양이 안 보이게
    const wx2 = wx + (vnoise(wx * 1.3, wy * 1.3) - .5) * .9, wy2 = wy + (vnoise(wx * 1.3 + 50, wy * 1.3 + 50) - .5) * .9;
    const t = tileAt(Math.floor(wx2), Math.floor(wy2)), gd = GROUND[t];
    const big = vnoise(wx * .35, wy * .35), mid = vnoise(wx * 1.7, wy * 1.7), grain = hash2(px + x0 * 977, py + y0 * 613);
    let k = 1 + (big - .5) * gd[1] * 2 + (mid - .5) * gd[1] + (grain - .5) * .08;
    let [R, G, B] = gd[0];
    if (gd[2] === 'grass') {               // 풀잎 · 흙 얼룩
      if (grain > .93) k *= .78; else if (grain < .04) k *= 1.18;
      const dirt = vnoise(wx * .6 + 9, wy * .6 + 9); if (dirt > .72) { const m = (dirt - .72) * 2.4; R += (110 - R) * m; G += (92 - G) * m; B += (60 - B) * m; }
    } else if (gd[2] === 'dirt' || gd[2] === 'sand') {   // 자갈
      if (grain > .965) k *= 1.3; else if (grain < .03) k *= .75;
    } else if (gd[2] === 'stone') {        // 깔아 둔 돌
      const sx = wx * 2 + (Math.floor(wy * 2) % 2) * .5, edge = Math.min(sx % 1, (wy * 2) % 1);
      if (edge < .06) k *= .78; if (grain > .97) k *= 1.15;
    } else if (gd[2] === 'water') {
      k = 1 + (big - .5) * .25 + (mid - .5) * .12;
    }
    // 물가는 젖은 흙처럼 어둡게
    if (t !== T.WATER && t !== T.VOID) { const nw = tileAt(Math.floor(wx2 + .6), Math.floor(wy2)) === T.WATER || tileAt(Math.floor(wx2), Math.floor(wy2 + .6)) === T.WATER || tileAt(Math.floor(wx2 - .6), Math.floor(wy2)) === T.WATER || tileAt(Math.floor(wx2), Math.floor(wy2 - .6)) === T.WATER; if (nw) k *= .86; }
    const i = (py * cw + px) * 4;
    d[i] = Math.min(255, R * k); d[i + 1] = Math.min(255, G * k); d[i + 2] = Math.min(255, B * k); d[i + 3] = 255;
  }
  g.putImageData(img, 0, 0);
  return c;
}
function getChunk(cx, cy) {
  const key = MAP.id + ':' + cx + ',' + cy;
  let c = chunks.get(key);
  if (!c) { if (chunkBudget <= 0) return null; chunkBudget--; c = ASSETS_READY && Object.keys(TEXD).length ? buildChunkTex(cx, cy) : buildChunk(cx, cy); chunks.set(key, c); if (chunks.size > 90) chunks.delete(chunks.keys().next().value); }
  return c;
}

// ---------- 맵 생성 ----------
const built = {};
function buildMap(id) {
  if (built[id]) return built[id];
  const M = DATA.maps[id], r = seeded(M.seed);
  const tiles = [], block = [], deco = [], rooms = [];
  const fill = (t, b) => { for (let y = 0; y < M.h; y++) { tiles.push(new Array(M.w).fill(t)); block.push(new Array(M.w).fill(b)); } };

  if (M.type === 'island') {
    fill(T.WATER, true);
    for (let y = 0; y < M.h; y++) for (let x = 0; x < M.w; x++) {
      const n = (vnoise(x / 11, y / 11) - .5) * .22 + (vnoise(x / 4, y / 4) - .5) * .07;
      let land = 0;
      M.land.forEach(([cx, cy, rx, ry]) => { land = Math.max(land, 1 - Math.hypot((x - cx) / rx, (y - cy) / ry) + n); });
      M.bridges.forEach(b => { if (inRect({ x, y }, { x: b[0], y: b[1], w: b[2], h: b[3] })) land = Math.max(land, .05); });
      if (land > 0) { tiles[y][x] = land < .09 ? T.SAND : T.GRASS; block[y][x] = false; }
    }
    M.paint.forEach(p => { for (let y = p.y; y < p.y + p.h; y++) for (let x = p.x; x < p.x + p.w; x++) if (tiles[y][x] === T.GRASS) tiles[y][x] = PAINT[p.t]; });
    const v = M.village;
    // 마을: 가운데 광장만 돌바닥, 나머지는 다져진 흙과 풀
    for (let y = v.y; y < v.y + v.h; y++) for (let x = v.x; x < v.x + v.w; x++) {
      const px = (x - (v.x + v.w / 2)) / 9, py = (y - (v.y + v.h / 2)) / 8;
      tiles[y][x] = px * px + py * py < 1 ? T.TOWN : (vnoise(x / 3, y / 3) > .42 ? T.PATH : T.GRASS);
    }
    // 길: 마을 → 북녘섬 / 산채 / 도깨비 마을 / 거미 밭 / 동굴
    const road = (x0, y0, x1, y1) => {
      let x = x0, y = y0;
      while (x !== x1 || y !== y1) {
        if (tiles[y][x] !== T.WATER && tiles[y][x] !== T.TOWN) tiles[y][x] = T.PATH;
        if (x !== x1 && (y === y1 || r() < .5)) x += Math.sign(x1 - x); else y += Math.sign(y1 - y);
      }
    };
    M.roads.forEach(([a, b, c, e]) => { road(a, b, c, e); road(a + 1, b, c + 1, e); });
    // 초가집
    // 광장 북쪽 큰 기와집
    const gx_ = Math.floor(v.x + v.w / 2), gy_ = v.y + 5;
    deco.push({ k: 'giwa', x: gx_ + .5, y: gy_ + .5 });
    for (let yy = gy_ - 2; yy <= gy_ + 1; yy++) for (let xx = gx_ - 2; xx <= gx_ + 1; xx++) block[yy][xx] = true;
    [['barrels', 3, 3], ['crate', -3, 3], ['basket', -2, 4], ['lantern', 2, 3], ['lantern', -2, 3], ['basket', 4, 2]].forEach(([k, dx, dy]) => {
      const x = gx_ + dx, y = gy_ + dy; if (!block[y][x]) { deco.push({ k, x: x + .5, y: y + .5 }); if (k !== 'basket') block[y][x] = true; }
    });
    { const fx = Math.floor(v.x + v.w / 2) - 4, fy = Math.floor(v.y + v.h / 2) + 3; deco.push({ k: 'firepit', x: fx + .5, y: fy + .5 }); block[fy][fx] = true; }
    // 마을 집: 광장(가운데)과 길을 비우고 둘레에
    const npcT = (M.npcs || []).map(id => DATA.npcs[id]), cxv = v.x + v.w / 2, cyv = v.y + v.h / 2;
    for (let y = v.y + 2; y < v.y + v.h - 1; y += 6) for (let x = v.x + 2; x < v.x + v.w - 1; x += 7) {
      if (Math.abs(x - cxv) < 9 && Math.abs(y - cyv) < 8) continue;
      if (Math.abs(x - cxv) < 2 || Math.abs(y - cyv) < 2) continue;
      if (Math.abs(x - gx_) < 5 && Math.abs(y - gy_) < 5) continue;
      if (npcT.some(n => Math.abs(n.x - x) < 3 && Math.abs(n.y - y) < 3)) continue;
      const hx = x + Math.floor(r() * 2), hy = y + Math.floor(r() * 2);
      deco.push({ k: 'house', x: hx + .5, y: hy + .5 });
      for (let yy = hy - 1; yy <= hy; yy++) for (let xx = hx - 1; xx <= hx; xx++) block[yy][xx] = true;
    }
    // 마을 둘레 돌담 (네 방향 입구)
    for (let x = v.x - 1; x <= v.x + v.w; x++) for (const y of [v.y - 1, v.y + v.h]) if (Math.abs(x - cxv) > 2 && tiles[y][x] !== T.WATER) { deco.push({ k: 'wall_s', x: x + .5, y: y + .5 }); block[y][x] = true; }
    for (let y = v.y; y < v.y + v.h; y++) for (const x of [v.x - 1, v.x + v.w]) if (Math.abs(y - cyv) > 2 && tiles[y][x] !== T.WATER) { deco.push({ k: 'wall_s', x: x + .5, y: y + .5 }); block[y][x] = true; }
    // 산채 목책 (동쪽 가운데 문)
    M.fences.forEach(([fx, fy, fw, fh]) => {
      for (let x = fx; x <= fx + fw; x++) for (const y of [fy, fy + fh]) { deco.push({ k: 'fence', x: x + .5, y: y + .5 }); block[y][x] = true; }
      for (let y = fy; y <= fy + fh; y++) for (const x of [fx, fx + fw]) {
        if (x === fx + fw && Math.abs(y - (fy + fh / 2)) < 2) continue;
        deco.push({ k: 'fence', x: x + .5, y: y + .5 }); block[y][x] = true;
      }
    });
    // 나무·바위·거미줄
    const nearPortal = (x, y) => M.portals.some(p => Math.abs(p.x - x) < 4 && Math.abs(p.y - y) < 4);
    for (let i = 0; i < M.w * M.h * .26; i++) {
      const x = Math.floor(r() * M.w), y = Math.floor(r() * M.h), t = tiles[y][x];
      if (block[y][x] || nearPortal(x, y) || inRect({ x, y }, { x: v.x - 1, y: v.y - 1, w: v.w + 2, h: v.h + 2 })) continue;
      if (inRect({ x, y }, M.zones[0])) continue;
      const k = (t === T.GRASS && r() < .09) ? 'tree' : (t === T.GRASS2 && r() < .07) ? 'tree' : (t === T.DARK && r() < .16) ? 'pine'
        : (t === T.ROCK && r() < .06) ? 'rock' : (t === T.MOUNT && r() < .35) ? 'rock' : null;
      if (k) { deco.push({ k, x: x + .5, y: y + .5 }); block[y][x] = true; }
      else if (t === T.WEB && r() < .05) deco.push({ k: 'web', x: x + .5, y: y + .5, flat: true });
      // 덤불·고사리·그루터기 (지나갈 수 있는 풀은 막지 않음)
      else if ((t === T.GRASS || t === T.GRASS2) && r() < .035) deco.push({ k: 'shrub', x: x + .5, y: y + .5 });
      else if (t === T.DARK && r() < .07) deco.push({ k: r() < .7 ? 'fern' : 'stump', x: x + .5, y: y + .5 });
      else if ((t === T.ROCK || t === T.SAND) && r() < .01) { deco.push({ k: 'rock', x: x + .5, y: y + .5 }); block[y][x] = true; }
    }
  } else { // 동굴: 방 + 통로
    fill(T.VOID, true);
    const carve = (x, y) => { if (x > 0 && y > 0 && x < M.w - 1 && y < M.h - 1) { tiles[y][x] = T.CAVE; block[y][x] = false; } };
    for (let tries = 0; rooms.length < M.rooms && tries < 400; tries++) {
      const w = 7 + Math.floor(r() * 9), h = 7 + Math.floor(r() * 9);
      const x = 2 + Math.floor(r() * (M.w - w - 4)), y = 2 + Math.floor(r() * (M.h - h - 4));
      if (rooms.some(o => x < o.x + o.w + 2 && x + w + 2 > o.x && y < o.y + o.h + 2 && y + h + 2 > o.y)) continue;
      rooms.push({ x, y, w, h, cx: x + w / 2, cy: y + h / 2 });
    }
    rooms.forEach(o => { for (let y = o.y; y < o.y + o.h; y++) for (let x = o.x; x < o.x + o.w; x++) carve(x, y); });
    // 가까운 순서로 연결
    const order = [rooms[0]], left = rooms.slice(1);
    while (left.length) {
      const a = order[order.length - 1]; left.sort((p, q) => Math.hypot(p.cx - a.cx, p.cy - a.cy) - Math.hypot(q.cx - a.cx, q.cy - a.cy));
      order.push(left.shift());
    }
    rooms.length = 0; order.forEach(o => rooms.push(o));
    for (let i = 1; i < rooms.length; i++) {
      let x = Math.floor(rooms[i - 1].cx), y = Math.floor(rooms[i - 1].cy); const x1 = Math.floor(rooms[i].cx), y1 = Math.floor(rooms[i].cy);
      while (x !== x1) { carve(x, y); carve(x, y + 1); x += Math.sign(x1 - x); }
      while (y !== y1) { carve(x, y); carve(x + 1, y); y += Math.sign(y1 - y); }
    }
    // 벽 (바닥과 닿은 곳만)
    for (let y = 1; y < M.h - 1; y++) for (let x = 1; x < M.w - 1; x++) {
      if (tiles[y][x] !== T.VOID) continue;
      if ([[1, 0], [-1, 0], [0, 1], [0, -1], [1, 1], [-1, -1], [1, -1], [-1, 1]].some(([dx, dy]) => tiles[y + dy][x + dx] === T.CAVE)) deco.push({ k: 'wall', x: x + .5, y: y + .5 });
    }
    for (let i = 0; i < 60; i++) { const o = rooms[1 + Math.floor(r() * (rooms.length - 1))]; deco.push({ k: 'bones', x: o.x + 1 + r() * (o.w - 2), y: o.y + 1 + r() * (o.h - 2), flat: true }); }
  }

  // 포탈 위치 확정
  const portals = (M.portals || []).map(p => {
    const q = Object.assign({}, p);
    if (p.room !== undefined) { const o = rooms[p.room < 0 ? rooms.length + p.room : p.room]; q.x = Math.floor(o.cx) + .5; q.y = Math.floor(o.cy) + .5; }
    return q;
  });
  // 존 확정
  const zones = M.zones.map(z => {
    if (z.all) { const o = rooms[0]; return Object.assign({}, z, { x: 1, y: 1, w: M.w - 2, h: M.h - 2, avoid: { x: o.x - 2, y: o.y - 2, w: o.w + 4, h: o.h + 4 } }); }
    if (z.lastRoom) { const o = rooms[rooms.length - 1]; return Object.assign({}, z, { x: o.x + 1, y: o.y + 1, w: o.w - 2, h: o.h - 2 }); }
    return z;
  });
  const npcs = (M.npcs || []).map(id => { const n = Object.assign({ id }, DATA.npcs[id]); n.x = Math.floor(n.x) + .5; n.y = Math.floor(n.y) + .5; block[Math.floor(n.y)][Math.floor(n.x)] = true; return n; });
  // 미니맵 그림
  const mini = document.createElement('canvas'); mini.width = M.w; mini.height = M.h;
  const mc = mini.getContext('2d');
  for (let y = 0; y < M.h; y++) for (let x = 0; x < M.w; x++) { mc.fillStyle = TILE_COL[tiles[y][x]][0]; mc.fillRect(x, y, 1, 1); }
  deco.forEach(d => { if (d.k === 'house' || d.k === 'fence') { mc.fillStyle = '#3a2a1a'; mc.fillRect(Math.floor(d.x), Math.floor(d.y), 1, 1); } });

  built[id] = { id, M, tiles, block, deco, rooms, portals, zones, npcs, mini, mobs: null };
  return built[id];
}

// ---------- 현재 맵 ----------
let MAP;
const walkable = (x, y) => { const ix = Math.floor(x), iy = Math.floor(y); return ix >= 0 && iy >= 0 && ix < MAP.M.w && iy < MAP.M.h && !MAP.block[iy][ix]; };
const inVillage = (p) => MAP.M.village && inRect(p, MAP.M.village);

// ---------- 플레이어 ----------
const C = DATA.classes.mugwan;
let P;
function newPlayer() {
  const s = DATA.maps.tamra.spawn;
  return {
    map: 'tamra', x: s.x, y: s.y, dir: 0, cls: 'mugwan',
    lv: 1, exp: 0, hp: C.hp, mhp: C.hp, mp: C.mp, mmp: C.mp,
    str: C.str, dex: C.dex, con: C.con, wis: 9, int: 8, cha: 12, gold: 120, name: '', qdone: [], qid: null, qcnt: 0,
    inv: { potion_s: 10, return_tal: 2 },
    wpn: { id: 'wood_sword', en: 0 }, arm: { id: 'cloth_armor', en: 0 }, bag: [],
  };
}
function load() {
  try { const s = localStorage.getItem('joseon_save'); if (s) { P = Object.assign(newPlayer(), JSON.parse(s)); if (!DATA.maps[P.map]) P.map = 'tamra'; return; } } catch (e) {}
  P = newPlayer();
}
function save() {
  try { const { target, goto, cd, anim, regen, moving, ...rest } = P; localStorage.setItem('joseon_save', JSON.stringify(rest)); } catch (e) {}
}
load();
P.target = null; P.cd = 0; P.anim = 0; P.regen = 0;
const playerAC = () => 10 - DATA.items[P.arm.id].ac - P.arm.en;
const needExp = () => DATA.expTable[P.lv] || 1e12;

// ---------- 칸 단위 이동 (리니지식) ----------
const STEP_P = .42;                                   // 플레이어 한 칸 걷는 시간
const snap = o => { o.gx = Math.floor(o.x); o.gy = Math.floor(o.y); o.x = o.gx + .5; o.y = o.gy + .5; o.step = null; return o; };
const cheb = (a, b) => Math.max(Math.abs(a.gx - b.gx), Math.abs(a.gy - b.gy));
const DIRS = [[1, 0], [-1, 0], [0, 1], [0, -1], [1, 1], [-1, -1], [1, -1], [-1, 1]];
function occupied(x, y, self) {
  if (self !== P && P.gx === x && P.gy === y) return true;
  if (MAP.npcs.some(n => Math.floor(n.x) === x && Math.floor(n.y) === y)) return true;
  return mobs.some(m => m !== self && m.alive && m.gx === x && m.gy === y);
}
function canStep(o, dx, dy, ignoreMobs) {
  const nx = o.gx + dx, ny = o.gy + dy;
  if (!walkable(nx, ny)) return false;
  if (dx && dy && (!walkable(o.gx + dx, o.gy) || !walkable(o.gx, o.gy + dy))) return false; // 모서리 끼기 금지
  return ignoreMobs || !occupied(nx, ny, o);
}
function startStep(o, dx, dy, dur) {
  o.step = { fx: o.gx, fy: o.gy, t: 0, dur };
  o.gx += dx; o.gy += dy; o.dir = Math.atan2(dy, dx);
}
function advanceStep(o, dt) {
  if (!o.step) return;
  o.step.t += dt;
  const p = Math.min(1, o.step.t / o.step.dur), q = Math.floor(p * 4) / 4;      // 4프레임으로 끊어서 이동
  o.x = o.step.fx + .5 + (o.gx - o.step.fx) * q; o.y = o.step.fy + .5 + (o.gy - o.step.fy) * q;
  if (p >= 1) { o.step = null; o.x = o.gx + .5; o.y = o.gy + .5; }
}
// 8방향 길찾기 (A*)
function findPath(sx, sy, tx, ty, near, limit = 15000) {
  const W_ = MAP.M.w, key = (x, y) => y * W_ + x;
  const goal = (x, y) => near ? Math.max(Math.abs(x - tx), Math.abs(y - ty)) <= 1 && !(x === tx && y === ty) : x === tx && y === ty;
  if (goal(sx, sy)) return [];
  // 이진 힙
  const heap = [], push = n => { heap.push(n); let i = heap.length - 1; while (i) { const p = (i - 1) >> 1; if (heap[p].f <= heap[i].f) break; [heap[p], heap[i]] = [heap[i], heap[p]]; i = p; } };
  const pop = () => { const top = heap[0], last = heap.pop(); if (heap.length) { heap[0] = last; let i = 0; for (;;) { const l = i * 2 + 1, r = l + 1; let m = i; if (l < heap.length && heap[l].f < heap[m].f) m = l; if (r < heap.length && heap[r].f < heap[m].f) m = r; if (m === i) break; [heap[m], heap[i]] = [heap[i], heap[m]]; i = m; } } return top; };
  const came = new Map(), gs = new Map([[key(sx, sy), 0]]);
  push({ x: sx, y: sy, g: 0, f: 0 });
  let n = 0;
  while (heap.length && n++ < limit) {
    const c = pop();
    if (c.g > (gs.get(key(c.x, c.y)) ?? 1e9)) continue;
    if (goal(c.x, c.y)) { const path = []; let k = key(c.x, c.y); while (came.has(k)) { path.unshift([k % W_, Math.floor(k / W_)]); k = came.get(k); } return path; }
    for (const [dx, dy] of DIRS) {
      const nx = c.x + dx, ny = c.y + dy;
      if (!walkable(nx, ny) || (dx && dy && (!walkable(c.x + dx, c.y) || !walkable(c.x, c.y + dy)))) continue;
      const g = c.g + (dx && dy ? 1.01 : 1), k = key(nx, ny);
      if (g < (gs.get(k) ?? 1e9)) { gs.set(k, g); came.set(k, key(c.x, c.y)); push({ x: nx, y: ny, g, f: g + Math.max(Math.abs(nx - tx), Math.abs(ny - ty)) * 1.001 }); }
    }
  }
  return null;
}

// ---------- 몬스터 ----------
function randInZone(z) {
  for (let i = 0; i < 80; i++) {
    const x = z.x + Math.random() * z.w, y = z.y + Math.random() * z.h, p = { x, y };
    if (walkable(x, y) && !inVillage(p) && !(z.avoid && inRect(p, z.avoid))) return p;
  }
  return { x: z.x + z.w / 2, y: z.y + z.h / 2 };
}
function spawnMob(kind, zone) {
  const d = DATA.monsters[kind], p = randInZone(zone);
  return snap({ kind, d, zone, x: p.x, y: p.y, hp: d.hp, alive: true, dead: 0, aggro: false, cd: 0, wander: Math.random() * 3, hit: 0 });
}
function enterMap(id, x, y) {
  MAP = buildMap(id); P.map = id;
  if (!MAP.mobs) { MAP.mobs = []; MAP.zones.forEach(z => z.mobs.forEach(([k, n]) => { for (let i = 0; i < n; i++) MAP.mobs.push(spawnMob(k, z)); })); }
  P.x = x; P.y = y; snap(P); P.target = null; P.dest = null; P.talkTo = null; tapMark = null;
  MAP.mobs.forEach(m => m.aggro = false);
  drops.length = 0;
  if (cam) { cam.x = P.x; cam.y = P.y; }
}
let mobs = [];
const drops = [], floats = [];
let cam = null;
function addFloat(x, y, text, color) { floats.push({ x, y, text, color, t: 0 }); }

// 포탈 도착 위치: 상대 맵에서 이 맵으로 돌아오는 포탈 옆
function travel(p) {
  const from = MAP.id, dest = buildMap(p.to);
  let x = p.tx, y = p.ty;
  if (!(x > 0)) {
    const back = dest.portals.find(q => q.to === from) || { x: dest.M.w / 2, y: dest.M.h / 2 };
    x = back.x; y = back.y;
    for (const [dx, dy] of [[1, 1], [0, 1], [1, 0], [-1, 0], [0, -1], [2, 0], [0, 2]]) { if (!dest.block[Math.floor(y + dy)][Math.floor(x + dx)]) { x += dx; y += dy; break; } }
  }
  enterMap(p.to, x, y); mobs = MAP.mobs; prewarmChunks();
  log(`${MAP.M.name}에 들어섰습니다.`, '#ffd166'); save();
}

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
  P.cd = 1.0; P.anim = .3; P.dir = Math.atan2(m.gy - P.gy, m.gx - P.gx);
  if (m.d.passive) m.hit = .15;
  const chance = clamp(.4 + P.lv * .02 + (P.dex - 10) * .02 + m.d.ac * .035 - m.d.lv * .025 + P.wpn.en * .02, .15, .95);
  if (Math.random() > chance) { addFloat(m.x, m.y, 'MISS', '#ccc'); return; }
  const w = DATA.items[P.wpn.id];
  let dmg = rnd(w.dmg[0], w.dmg[1]) + P.wpn.en + Math.floor((P.str - 12) / 2);
  if (w.silver && m.d.undead) dmg += rnd(1, 20);          // 은 무기 → 언데드 추가 피해
  dmg = Math.max(1, dmg);
  m.hp -= dmg; m.hit = .15; if (!m.d.passive) m.aggro = true;
  addFloat(m.x, m.y, dmg, '#fff');
  if (m.hp <= 0) killMob(m);
}
function killMob(m) {
  m.alive = false; m.dead = m.d.respawn || 20;
  if (P.target === m) P.target = null;
  gainExp(m.d.exp);
  m.d.drops.forEach(([id, ch, range]) => {
    if (Math.random() < ch) {
      const [dx, dy] = [[0, 0], ...DIRS][rnd(0, 8)], ok = walkable(m.gx + dx, m.gy + dy);
      drops.push({ id, n: range ? rnd(range[0], range[1]) : 1, x: (ok ? m.gx + dx : m.gx) + .5 + (Math.random() - .5) * .3, y: (ok ? m.gy + dy : m.gy) + .5 + (Math.random() - .5) * .3, t: 60 });
    }
  });
  if (m.d.boss) log(`${m.d.name}을(를) 쓰러뜨렸습니다!`, '#ffd166');
  questProgress(m.kind);
}
function gainExp(n) {
  P.exp += n;
  while (P.exp >= needExp()) {
    P.exp -= needExp(); P.lv++;
    const hp = rnd(C.hpLv[0], C.hpLv[1]) + Math.floor((P.con - 12) / 2), mp = rnd(C.mpLv[0], C.mpLv[1]);
    P.mhp += hp; P.mmp += mp; P.hp = Math.min(P.mhp, P.hp + hp); P.mp = Math.min(P.mmp, P.mp + mp);
    log(`레벨 ${P.lv} 달성! 최대 체력 +${hp}`, '#ffd166'); updateQuestHUD();
    addFloat(P.x, P.y, 'LEVEL UP', '#ffd166');
    if (P.lv % 5 === 0) { P.str++; log('힘이 1 올랐습니다.', '#ffd166'); }
  }
  updateHUD();
}
function mobAttack(m) {
  m.cd = 1.6; m.atk = .4; m.dir = Math.atan2(P.gy - m.gy, P.gx - m.gx);
  if (m.d.range) arrows.push({ x: m.x, y: m.y, t: 0 });
  const chance = clamp(.3 + m.d.lv * .04 + playerAC() * .035 - P.lv * .01, .08, .95);
  if (Math.random() > chance) { addFloat(P.x, P.y, 'MISS', '#9cf'); return; }
  const dmg = rnd(m.d.dmg[0], m.d.dmg[1]);
  P.hp -= dmg; addFloat(P.x, P.y, '-' + dmg, '#ff6b6b'); P.hurt = .3;
  if (P.hp <= 0 && !P.dying) { P.dying = 1.8; P.target = null; P.dest = null; log('쓰러졌습니다...', '#ff6b6b'); }
  updateHUD();
}
const arrows = [];
function playerDie() {
  P.dying = 0;
  log('마을에서 깨어납니다.', '#ff6b6b');
  if (P.lv >= 10) { const lose = Math.floor(needExp() * .05); P.exp = Math.max(0, P.exp - lose); log(`경험치 ${lose} 손실`, '#ff6b6b'); }
  P.hp = Math.ceil(P.mhp * .5);
  goHome(); save();
}
function goHome() { const s = DATA.maps.tamra.spawn; enterMap('tamra', s.x, s.y); mobs = MAP.mobs; }

// ---------- 아이템 ----------
function usePotion() {
  const id = (P.inv.potion_m && P.hp < P.mhp * .4) ? 'potion_m' : (P.inv.potion_s ? 'potion_s' : (P.inv.potion_m ? 'potion_m' : null));
  if (!id) { log('회복탕이 없습니다.'); return; }
  if (P.hp >= P.mhp) return;
  P.inv[id]--; if (!P.inv[id]) delete P.inv[id];
  const h = DATA.items[id].heal; P.hp = Math.min(P.mhp, P.hp + h);
  addFloat(P.x, P.y, '+' + h, '#7bf59a'); updateHUD();
}
function useReturn() {
  if (!P.inv.return_tal) { log('귀환 부적이 없습니다.'); return; }
  P.inv.return_tal--; if (!P.inv.return_tal) delete P.inv.return_tal;
  goHome(); log('귀환 부적을 태워 마을로 돌아왔습니다.'); updateHUD(); save();
}
function enchant(slot) {
  const key = slot === 'wpn' ? 'ench_wpn' : 'ench_arm';
  if (!P.inv[key]) { log(DATA.items[key].name + '이 없습니다.'); return; }
  P.inv[key]--; if (!P.inv[key]) delete P.inv[key];
  const eq = P[slot], it = DATA.items[eq.id], nm = `+${eq.en} ${it.name}`;
  if (eq.en < it.safe || Math.random() < Math.max(.1, .34 - (eq.en - it.safe) * .06)) {
    eq.en++; log(`${nm}이(가) 한 순간 파랗게 빛납니다. (+${eq.en})`, '#6cf');
  } else {
    log(`${nm}이(가) 강렬하게 빛나더니 증발했습니다.`, '#ff6b6b');
    P[slot] = { id: slot === 'wpn' ? 'wood_sword' : 'cloth_armor', en: 0 };
  }
  updateHUD(); save(); renderPanel();
}

// ---------- 입력 (터치 이동이 기본) ----------
const keys = {};
addEventListener('keydown', e => {
  keys[e.key] = true;
  if (e.key === ' ') attackBtn(); if (e.key === 'q') usePotion(); if (e.key === 'm') openMap();
  const k = { ArrowUp: [-1, -1], ArrowDown: [1, 1], ArrowLeft: [-1, 1], ArrowRight: [1, -1] }[e.key];
  if (k) { P.target = null; P.dest = { gx: P.gx + k[0], gy: P.gy + k[1] }; }
});
addEventListener('keyup', e => keys[e.key] = false);

function nearestMob(r) {
  let best = null, bd = r;
  mobs.forEach(m => { if (!m.alive || m.d.passive && r > 3) return; const d = cheb(P, m); if (d < bd) { bd = d; best = m; } });
  return best;
}
function attackBtn() {
  const npc = MAP.npcs.find(n => dist(P, n) < 2);
  if (npc) { openShop(npc); return; }
  if (!P.target || !P.target.alive) P.target = nearestMob(7) || nearestMob(3);
  if (!P.target) log('주변에 대상이 없습니다.'); else P.dest = null;
}
document.getElementById('btnAtk').addEventListener('pointerdown', e => { e.preventDefault(); attackBtn(); });
document.getElementById('btnPot').addEventListener('pointerdown', e => { e.preventDefault(); usePotion(); });
document.getElementById('btnRet').addEventListener('pointerdown', e => { e.preventDefault(); useReturn(); });
document.getElementById('btnBag').addEventListener('click', () => openBag());
document.getElementById('btnMap').addEventListener('click', () => openMap());

function screenToTile(sx, sy) {
  const a = (sx - W / 2) / (TW / 2), b = (sy - H / 2) / (TH / 2);
  return { gx: Math.floor((a + b) / 2 + cam.x), gy: Math.floor((b - a) / 2 + cam.y) };
}
const hold = { on: false, id: null, x: 0, y: 0, ground: false };
let tapMark = null;
function setGroundDest(sx, sy) {
  const t = screenToTile(sx, sy);
  P.target = null; P.talkTo = null; P.dest = t;
  tapMark = { gx: t.gx, gy: t.gy, t: 0 };
}
cv.addEventListener('pointerdown', e => {
  if (paused || panelMode) return;
  const ex = e.clientX / ZOOM, ey = e.clientY / ZOOM;
  const pick = o => { const s = toScreen(o.x, o.y); return Math.hypot(s.x - ex, s.y - 22 - ey) < 34; };
  hold.on = true; hold.id = e.pointerId; hold.x = ex; hold.y = ey; hold.ground = false;
  cv.setPointerCapture(e.pointerId);
  const npc = MAP.npcs.find(pick);
  if (npc) { P.target = null; P.dest = null; P.talkTo = npc; return; }
  const m = mobs.find(m => m.alive && pick(m));
  if (m) { P.target = m; P.dest = null; P.talkTo = null; return; }
  hold.ground = true; setGroundDest(ex, ey);
});
cv.addEventListener('pointermove', e => { if (hold.on && e.pointerId === hold.id) { hold.x = e.clientX / ZOOM; hold.y = e.clientY / ZOOM; } });
const holdEnd = e => { if (e.pointerId === hold.id) hold.on = false; };
cv.addEventListener('pointerup', holdEnd); cv.addEventListener('pointercancel', holdEnd);

function toScreen(x, y) {
  return { x: W / 2 + (x - y - (cam.x - cam.y)) * TW / 2, y: H / 2 + (x + y - (cam.x + cam.y)) * TH / 2 };
}

// ---------- 업데이트 ----------
function stepAlong(goalX, goalY, near) {
  // 같은 목적지면 찾아 둔 길을 그대로 씀 (큰 맵에서 매 칸 다시 찾지 않도록)
  const gk = goalX + ',' + goalY + ',' + near;
  let path = P.path && P.pathKey === gk && P.path.length && P.path[0][0] - P.gx <= 1 && P.path[0][0] - P.gx >= -1 && P.path[0][1] - P.gy <= 1 && P.path[0][1] - P.gy >= -1 ? P.path : null;
  if (!path) { path = findPath(P.gx, P.gy, goalX, goalY, near, near ? 3000 : 15000); P.path = path; P.pathKey = gk; }
  if (!path || !path.length) return false;
  path = P.path;
  const [nx, ny] = path[0], dx = nx - P.gx, dy = ny - P.gy;
  if (canStep(P, dx, dy)) { startStep(P, dx, dy, STEP_P); path.shift(); return true; }
  P.path = null;
  // 몬스터가 막고 있으면 옆으로 비켜 감
  for (const [ax, ay] of DIRS) if (Math.abs(ax - dx) + Math.abs(ay - dy) <= 1 && canStep(P, ax, ay)) { startStep(P, ax, ay, STEP_P); return true; }
  return false;
}
function playerThink() {
  if (P.step || P.dying) return;
  // 손가락을 누르고 있으면 그쪽으로 계속 걸어감
  if (hold.on && hold.ground) { const t = screenToTile(hold.x, hold.y); P.dest = t; }
  if (P.talkTo) {
    const n = P.talkTo, nt = { gx: Math.floor(n.x), gy: Math.floor(n.y) };
    if (cheb(P, nt) <= 1) { P.talkTo = null; P.dir = Math.atan2(nt.gy - P.gy, nt.gx - P.gx); openShop(n); return; }
    if (!stepAlong(nt.gx, nt.gy, true)) P.talkTo = null;
    return;
  }
  if (P.target) {
    const m = P.target;
    if (!m.alive) { P.target = null; return; }
    if (cheb(P, m) <= 1) { if (P.cd <= 0 && !m.step) playerAttack(m); return; }
    stepAlong(m.gx, m.gy, true);
    return;
  }
  if (P.dest) {
    if (P.dest.gx === P.gx && P.dest.gy === P.gy) { P.dest = null; return; }
    if (!walkable(P.dest.gx, P.dest.gy)) { // 막힌 곳을 누르면 그 옆까지
      const alt = DIRS.map(([dx, dy]) => ({ gx: P.dest.gx + dx, gy: P.dest.gy + dy })).filter(t => walkable(t.gx, t.gy))
        .sort((a, b) => cheb(a, P) - cheb(b, P))[0];
      if (!alt) { P.dest = null; return; } P.dest = alt;
    }
    if (!stepAlong(P.dest.gx, P.dest.gy, false) && !hold.on) P.dest = null;
  }
}
function mobThink(m) {
  if (m.step || m.d.passive || P.dying) return;
  const d = cheb(P, m), sp = .8 / m.d.speed;
  if (m.d.aggr && d <= 4 && !inVillage(P)) m.aggro = true;
  if (m.aggro && (d > 12 || inVillage(P))) m.aggro = false;
  if (m.aggro) {
    const reach = m.d.range || 1;
    if (d <= reach) { if (m.cd <= 0 && !P.step) mobAttack(m); return; }
    const opts = DIRS.filter(([dx, dy]) => canStep(m, dx, dy))
      .map(([dx, dy]) => ({ dx, dy, s: Math.max(Math.abs(m.gx + dx - P.gx), Math.abs(m.gy + dy - P.gy)) + Math.hypot(m.gx + dx - P.gx, m.gy + dy - P.gy) * .01 }))
      .sort((a, b) => a.s - b.s);
    if (opts.length && opts[0].s < d + .5) startStep(m, opts[0].dx, opts[0].dy, sp);
  } else {
    m.wander -= 1;
    if (m.wander <= 0) {
      m.wander = 1 + Math.random() * 3;
      const [dx, dy] = DIRS[rnd(0, 7)];
      const z = m.zone, nx = m.gx + dx, ny = m.gy + dy;
      if (nx >= z.x && ny >= z.y && nx < z.x + z.w && ny < z.y + z.h && !inVillage({ x: nx, y: ny }) && canStep(m, dx, dy)) startStep(m, dx, dy, sp * 1.6);
    }
  }
}
let saveT = 0, thinkT = 0;
function update(dt) {
  P.cd = Math.max(0, P.cd - dt); P.anim = Math.max(0, P.anim - dt); P.hurt = Math.max(0, (P.hurt || 0) - dt);
  if (P.dying) { P.dying -= dt; if (P.dying <= 0) { playerDie(); return; } }
  const wasStep = !!P.step;
  advanceStep(P, dt);
  // 칸에 도착한 순간: 포탈 확인
  if (wasStep && !P.step) {
    const p = MAP.portals.find(p => Math.floor(p.x) === P.gx && Math.floor(p.y) === P.gy);
    if (p) { if (p.kind === 'blocked') { log(p.msg, '#aab'); P.dest = null; } else { travel(p); return; } }
  }
  playerThink();
  P.moving = !!P.step;

  P.regen += dt;
  if (P.regen > (inVillage(P) ? 2 : 6)) {
    P.regen = 0;
    if (!P.moving && P.hp < P.mhp) { P.hp = Math.min(P.mhp, P.hp + 1 + Math.floor(P.lv / 4)); updateHUD(); }
    if (P.mp < P.mmp) P.mp++;
  }

  // 몬스터: 걷기는 매 프레임, 판단은 0.25초마다 (리니지처럼 뚝뚝 끊기는 느낌)
  thinkT += dt; const think = thinkT >= .25; if (think) thinkT = 0;
  mobs.forEach(m => {
    m.hit = Math.max(0, m.hit - dt);
    if (!m.alive) { m.dead -= dt; if (m.dead <= 0) Object.assign(m, spawnMob(m.kind, m.zone)); return; }
    m.cd = Math.max(0, m.cd - dt); m.atk = Math.max(0, (m.atk || 0) - dt);
    advanceStep(m, dt);
    if (think) mobThink(m);
  });

  for (let i = drops.length - 1; i >= 0; i--) {
    const dr = drops[i]; dr.t -= dt;
    if (!P.step && Math.floor(dr.x) === P.gx && Math.floor(dr.y) === P.gy || (!P.step && !P.target && dist(P, dr) < 1.5)) {
      const it = DATA.items[dr.id];
      if (it.type === 'gold') { P.gold += dr.n; log(`엽전 ${dr.n}닢 획득`, '#ffd166'); }
      else if (['weapon', 'armor'].includes(it.type)) { P.bag.push({ id: dr.id, en: 0 }); log(`${it.name} 획득!`, '#6cf'); }
      else { P.inv[dr.id] = (P.inv[dr.id] || 0) + dr.n; log(`${it.name} 획득`, '#cfe'); }
      drops.splice(i, 1); updateHUD();
    } else if (dr.t <= 0) drops.splice(i, 1);
  }
  floats.forEach(f => f.t += dt);
  for (let i = floats.length - 1; i >= 0; i--) if (floats[i].t > 1) floats.splice(i, 1);
  arrows.forEach(a => a.t += dt * 3);
  for (let i = arrows.length - 1; i >= 0; i--) if (arrows[i].t >= 1) arrows.splice(i, 1);
  if (tapMark) { tapMark.t += dt; if (tapMark.t > .6) tapMark = null; }

  cam.x = P.x; cam.y = P.y;                      // 카메라는 캐릭터에 딱 붙어서
  const z = currentZone();
  if (zoneEl.textContent !== z) zoneEl.textContent = z;
  saveT += dt; if (saveT > 10) { saveT = 0; save(); }
}
function currentZone() {
  if (inVillage(P)) return '탐라 마을 (안전지대)';
  const z = MAP.zones.find(z => !z.all && inRect(P, z));
  return z ? z.name : MAP.M.name;
}
const zoneEl = document.getElementById('zone');

// ---------- 그리기 ----------
// 타일 그림을 미리 만들어 둠 (질감 + 잔디/자갈 무늬)
const SPR = {};
function tileSprite(t, v) {
  const key = t * 10 + v; if (SPR[key]) return SPR[key];
  const c = document.createElement('canvas'); c.width = TW * 2; c.height = TH * 2;
  const g = c.getContext('2d'); g.scale(2, 2);
  g.beginPath(); g.moveTo(TW / 2, 0); g.lineTo(TW, TH / 2); g.lineTo(TW / 2, TH); g.lineTo(0, TH / 2); g.closePath(); g.clip();
  g.fillStyle = TILE_COL[t][v & 1]; g.fillRect(0, 0, TW, TH);
  const r = seeded(t * 97 + v * 131 + 5);
  const dots = (n, cols, w, h) => { for (let i = 0; i < n; i++) { g.fillStyle = cols[Math.floor(r() * cols.length)]; g.fillRect(r() * TW, r() * TH, w, h); } };
  if (t === T.GRASS || t === T.GRASS2 || t === T.DARK) {
    dots(26, ['rgba(255,255,200,.10)', 'rgba(0,40,0,.14)'], 2, 2);
    g.strokeStyle = t === T.DARK ? 'rgba(20,50,20,.5)' : 'rgba(40,80,20,.45)'; g.lineWidth = 1;
    for (let i = 0; i < 9; i++) { const x = r() * TW, y = 4 + r() * (TH - 6); g.beginPath(); g.moveTo(x, y); g.lineTo(x - 1.5, y - 4); g.moveTo(x, y); g.lineTo(x + 1.5, y - 3.5); g.stroke(); }
    if (v === 5 && t !== T.DARK) { ['#f5e663', '#f2f2f2', '#e88ab0'].forEach((col, i) => { g.fillStyle = col; g.beginPath(); g.arc(14 + i * 14 + r() * 6, 10 + r() * 12, 1.6, 0, 7); g.fill(); }); }
  } else if (t === T.PATH || t === T.TOWN || t === T.SAND) {
    dots(30, ['rgba(255,255,255,.12)', 'rgba(60,40,20,.16)'], 2, 1.5);
    if (t === T.TOWN) { g.strokeStyle = 'rgba(80,60,40,.25)'; g.beginPath(); g.moveTo(TW / 2, 0); g.lineTo(TW / 2, TH); g.moveTo(0, TH / 2); g.lineTo(TW, TH / 2); g.stroke(); }
  } else if (t === T.ROCK || t === T.MOUNT || t === T.CAVE) {
    dots(18, ['rgba(255,255,255,.10)', 'rgba(0,0,0,.18)'], 3, 2);
    for (let i = 0; i < 3; i++) { g.fillStyle = 'rgba(0,0,0,.15)'; g.beginPath(); g.ellipse(r() * TW, r() * TH, 4, 2, 0, 0, 7); g.fill(); }
  } else if (t === T.WEB) {
    dots(24, ['rgba(220,220,200,.12)', 'rgba(0,0,0,.15)'], 2, 2);
  } else if (t === T.WATER) {
    dots(10, ['rgba(255,255,255,.06)'], 6, 1);
  }
  // 위쪽 모서리 빛, 아래쪽 그늘 → 입체감
  g.strokeStyle = 'rgba(255,255,255,.07)'; g.beginPath(); g.moveTo(0, TH / 2); g.lineTo(TW / 2, 0); g.lineTo(TW, TH / 2); g.stroke();
  return (SPR[key] = c);
}
function drawTile(x, y, t, plain) {
  const s = toScreen(x, y);
  const hsh = ((x * 73856093) ^ (y * 19349663)) >>> 0, v = hsh % 11 === 0 ? 5 : hsh % 4;
  ctx.drawImage(tileSprite(t, v), s.x - TW / 2, s.y, TW, TH);
}
function drawWaterFx(x, y, t, s) {
  if (t === T.WATER) { // 물결
    const k = Math.sin(performance.now() / 700 + x * .9 + y * 1.3);
    if (k > .55) { ctx.strokeStyle = `rgba(200,230,255,${(k - .55) * .6})`; ctx.lineWidth = 1.5; ctx.beginPath(); ctx.moveTo(s.x - 10, s.y + TH / 2); ctx.quadraticCurveTo(s.x, s.y + TH / 2 - 3, s.x + 10, s.y + TH / 2); ctx.stroke(); }
  } else if (t === T.SAND && MAP.tiles[y - 1] && (MAP.tiles[y][x + 1] === T.WATER || MAP.tiles[y + 1]?.[x] === T.WATER)) { // 파도 거품
    const k = (Math.sin(performance.now() / 500 + x + y) + 1) / 2;
    ctx.fillStyle = `rgba(255,255,255,${.12 + k * .18})`; ctx.beginPath(); ctx.ellipse(s.x + 8, s.y + TH * .75, 12, 3, -.45, 0, 7); ctx.fill();
  }
}
function shadow(s, r) { ctx.fillStyle = 'rgba(0,0,0,.28)'; ctx.beginPath(); ctx.ellipse(s.x, s.y, r, r * .45, 0, 0, 7); ctx.fill(); }

function drawPlayer() {
  const s = toScreen(P.x, P.y);
  if (hasSpr('hero')) {
    const A = ASSETS.spr.hero.anims || {}, d = dir8(P.dir || Math.PI / 4);
    let key = animKey('hero', P, P.anim, .3);
    if (P.dying && A.death) key = `death_${d}_${Math.min(A.death - 1, Math.floor((1.8 - P.dying) / .9 * A.death))}`;
    else if (P.hurt > 0 && A.hit && !P.anim) key = `hit_${d}_${P.hurt > .15 ? 0 : 1}`;
    drawSprite('hero', key, s.x, s.y);
    if (P.name) txt(P.name, s.x, s.y - 62, '#fff');
    return;
  }
  shadow(s, 13);
  const walk = P.step ? [0, 1, 0, -1][Math.min(3, Math.floor(P.step.t / P.step.dur * 4))] : 0, bob = Math.abs(walk) * 1.5, y = s.y - 6 - bob;
  const base = P.arm.id === 'iron_armor' ? '#6d7680' : P.arm.id === 'leather' ? '#8a5a35' : '#2d4f8a';
  ctx.lineJoin = 'round'; ctx.strokeStyle = 'rgba(0,0,0,.55)'; ctx.lineWidth = 2;
  // 다리
  ctx.fillStyle = '#e8e0d0';
  ctx.fillRect(s.x - 6 + walk * 2, y - 2, 4, 6); ctx.fillRect(s.x + 2 - walk * 2, y - 2, 4, 6);
  ctx.fillStyle = '#222'; ctx.fillRect(s.x - 7 + walk * 2, y + 3, 6, 3); ctx.fillRect(s.x + 1 - walk * 2, y + 3, 6, 3);
  // 철릭 (명암)
  const gr = ctx.createLinearGradient(s.x - 11, 0, s.x + 11, 0);
  gr.addColorStop(0, base); gr.addColorStop(.6, base); gr.addColorStop(1, 'rgba(0,0,0,.35)');
  ctx.fillStyle = base; ctx.beginPath(); ctx.moveTo(s.x - 12, y); ctx.lineTo(s.x + 12, y); ctx.lineTo(s.x + 8, y - 22); ctx.lineTo(s.x - 8, y - 22); ctx.closePath(); ctx.fill(); ctx.stroke();
  ctx.fillStyle = gr; ctx.fill();
  ctx.fillStyle = 'rgba(255,255,255,.18)'; ctx.fillRect(s.x - 1, y - 22, 2, 22);         // 앞섶
  ctx.fillStyle = '#b02a2a'; ctx.fillRect(s.x - 9, y - 13, 18, 3);                       // 띠
  ctx.fillStyle = '#b02a2a'; ctx.fillRect(s.x + 5, y - 11, 2, 7);
  // 얼굴
  ctx.fillStyle = '#f1cfa6'; ctx.beginPath(); ctx.arc(s.x, y - 28, 7, 0, 7); ctx.fill(); ctx.stroke();
  ctx.fillStyle = '#222'; ctx.fillRect(s.x - 3.5, y - 29, 2, 2); ctx.fillRect(s.x + 1.5, y - 29, 2, 2);
  // 갓 (챙 + 모자 + 갓끈)
  ctx.fillStyle = 'rgba(20,20,20,.85)'; ctx.beginPath(); ctx.ellipse(s.x, y - 33, 15, 4.5, 0, 0, 7); ctx.fill();
  ctx.fillStyle = '#111'; ctx.beginPath(); ctx.moveTo(s.x - 6, y - 33); ctx.lineTo(s.x - 5, y - 44); ctx.lineTo(s.x + 5, y - 44); ctx.lineTo(s.x + 6, y - 33); ctx.fill();
  ctx.strokeStyle = '#3a2a5a'; ctx.lineWidth = 1; ctx.beginPath(); ctx.moveTo(s.x - 6, y - 32); ctx.quadraticCurveTo(s.x - 4, y - 22, s.x, y - 20); ctx.stroke();
  // 이름
  if (P.name) txt(P.name, s.x, y - 51, '#fff');
  const a = P.dir + (P.anim > 0 ? -1.2 + (.25 - P.anim) * 9 : 0);
  const sx2 = Math.cos(a) - Math.sin(a), sy2 = (Math.cos(a) + Math.sin(a)) * .5;
  ctx.strokeStyle = P.wpn.en >= 7 ? '#9ef' : DATA.items[P.wpn.id].silver ? '#e6f0ff' : '#ddd'; ctx.lineWidth = 3;
  ctx.beginPath(); ctx.moveTo(s.x + sx2 * 6, y - 14 + sy2 * 6); ctx.lineTo(s.x + sx2 * 26, y - 14 + sy2 * 26); ctx.stroke();
}
const MOB_SPR = { rat: 'rat', boar: 'boar', scarecrow: 'scarecrow' };
function drawMob(m) {
  const sp = MOB_SPR[m.kind];
  if (sp && hasSpr(sp)) {
    const s = toScreen(m.x, m.y);
    if (m.hit > 0) ctx.filter = 'brightness(1.8)';
    drawSprite(sp, ASSETS.spr[sp].rects ? animKey(sp, m, m.atk || 0, .4) : '', s.x, s.y);
    ctx.filter = 'none';
    mobLabel(m, s, s.y - sprTop(sp) * .78, 0);
    return;
  }
  const s = toScreen(m.x, m.y), r = 12 * m.d.size + 4, sh = m.d.shape; shadow(s, r);
  const y = s.y - r * .9, col = m.hit > 0 ? '#fff' : m.d.color;
  ctx.fillStyle = col;
  if (sh === 'scarecrow') {
    ctx.fillStyle = '#6b4a2a'; ctx.fillRect(s.x - 2, y - 14, 4, 30); ctx.fillRect(s.x - 16, y - 6, 32, 4);
    ctx.fillStyle = col; ctx.beginPath(); ctx.arc(s.x, y - 16, 8, 0, 7); ctx.fill();
    ctx.fillStyle = '#7a5a2a'; ctx.beginPath(); ctx.ellipse(s.x, y - 22, 12, 3, 0, 0, 7); ctx.fill();
  } else if (sh === 'beast' || sh === 'tiger') {
    ctx.beginPath(); ctx.ellipse(s.x, y + 2, r * 1.2, r * .75, 0, 0, 7); ctx.fill();
    ctx.beginPath(); ctx.arc(s.x + r * .9, y - r * .3, r * .55, 0, 7); ctx.fill();
    ctx.beginPath(); ctx.moveTo(s.x + r * .7, y - r * .7); ctx.lineTo(s.x + r * .8, y - r * 1.2); ctx.lineTo(s.x + r * 1, y - r * .75); ctx.fill();
    if (sh === 'tiger' && !m.hit) { ctx.strokeStyle = '#2a1a0a'; ctx.lineWidth = 2; for (let i = -1; i <= 1; i++) { ctx.beginPath(); ctx.moveTo(s.x + i * r * .4, y - r * .5); ctx.lineTo(s.x + i * r * .4 + 3, y + r * .5); ctx.stroke(); } }
  } else if (sh === 'spider') {
    ctx.strokeStyle = col; ctx.lineWidth = 2;
    for (let i = 0; i < 4; i++) for (const sg of [-1, 1]) { ctx.beginPath(); ctx.moveTo(s.x, y); ctx.lineTo(s.x + sg * r * 1.3, y - r * .4 + i * r * .35); ctx.lineTo(s.x + sg * r * 1.6, y + r * .2 + i * r * .3); ctx.stroke(); }
    ctx.beginPath(); ctx.arc(s.x, y, r * .8, 0, 7); ctx.fill();
  } else if (sh === 'ghost') {
    ctx.globalAlpha = .75; ctx.beginPath(); ctx.arc(s.x, y - 4, r, Math.PI, 0); ctx.lineTo(s.x + r, y + r);
    for (let i = 0; i < 4; i++) ctx.lineTo(s.x + r - (i + .5) * r / 2, y + r - (i % 2 ? 0 : 6));
    ctx.lineTo(s.x - r, y + r); ctx.fill(); ctx.globalAlpha = 1;
    ctx.fillStyle = '#111'; ctx.fillRect(s.x - r * .6, y - r * .9, r * 1.2, r * .5); // 흐트러진 머리
  } else {
    ctx.beginPath(); ctx.arc(s.x, y, r, 0, 7); ctx.fill();
    if (sh === 'horn') {
      ctx.fillStyle = '#f2e6c8';
      ctx.beginPath(); ctx.moveTo(s.x - r * .5, y - r * .7); ctx.lineTo(s.x - r * .3, y - r * 1.4); ctx.lineTo(s.x - r * .1, y - r * .8); ctx.fill();
      ctx.beginPath(); ctx.moveTo(s.x + r * .5, y - r * .7); ctx.lineTo(s.x + r * .3, y - r * 1.4); ctx.lineTo(s.x + r * .1, y - r * .8); ctx.fill();
    }
    if (sh === 'mask') { ctx.fillStyle = '#222'; ctx.fillRect(s.x - r, y - r * .35, r * 2, r * .3); }
    if (sh === 'skull') { ctx.fillStyle = '#222'; ctx.fillRect(s.x - r * .4, y + r * .3, r * .8, r * .15); }
  }
  if (sh !== 'scarecrow' && sh !== 'beast' && sh !== 'tiger') {
    ctx.fillStyle = m.aggro ? '#ff4040' : (sh === 'skull' ? '#000' : '#111');
    const er = sh === 'skull' ? 3.5 : 2;
    ctx.beginPath(); ctx.arc(s.x - r * .35, y - r * .1, er, 0, 7); ctx.arc(s.x + r * .35, y - r * .1, er, 0, 7); ctx.fill();
  } else if (sh !== 'scarecrow') { ctx.fillStyle = m.aggro ? '#ff4040' : '#111'; ctx.beginPath(); ctx.arc(s.x + r * 1.1, y - r * .4, 2, 0, 7); ctx.fill(); }
  mobLabel(m, s, y, r);
}
function mobLabel(m, s, y, r) {
  if (P.target === m || m.d.boss) {
    txt(m.d.name, s.x, y - r - 10, m.d.boss ? '#ffd166' : '#fff');
    ctx.fillStyle = '#300'; ctx.fillRect(s.x - 18, y - r - 6, 36, 4);
    ctx.fillStyle = '#e33'; ctx.fillRect(s.x - 18, y - r - 6, 36 * Math.max(0, m.hp / m.d.hp), 4);
  }
  if (P.target === m) { ctx.strokeStyle = '#ffd166'; ctx.lineWidth = 2; ctx.beginPath(); ctx.ellipse(s.x, s.y, r + 4, (r + 4) * .45, 0, 0, 7); ctx.stroke(); }
}
function drawDeco(o) {
  const s = toScreen(o.x, o.y);
  const h = hash2(Math.floor(o.x * 3), Math.floor(o.y * 7));
  const img = { house: 'choga', giwa: 'giwa', tree: ['tree1', 'tree2', 'tree3'][Math.floor(h * 3)], pine: ['pine1', 'pine2'][Math.floor(h * 2)],
    rock: ['rock1', 'rock2', 'rock3'][Math.floor(h * 3)], fence: 'fence', wall_s: 'stonewall', shrub: ['shrub1', 'shrub2'][Math.floor(h * 2)],
    fern: 'fern', stump: 'stump', barrels: 'barrels', crate: 'crate', basket: 'basket', lantern: 'lantern', firepit: 'firepit' }[o.k];
  if (img && !hasSpr(img) && ['shrub', 'fern', 'stump', 'barrels', 'crate', 'basket', 'lantern', 'firepit'].includes(o.k)) return;
  if (img && hasSpr(img)) {
    if (o.k === 'house' || o.k === 'giwa') { const c = toScreen(o.x - .5, o.y - .5); drawSprite(img, '', c.x, c.y); }
    else drawSprite(img, '', s.x, s.y);
    return;
  }
  switch (o.k) {
    case 'house': drawHouse(o); break;
    case 'wall_s': {   // 마을 돌담
      const top = s.y - 14;
      ctx.fillStyle = '#5f5848'; ctx.beginPath(); ctx.moveTo(s.x - TW / 2, s.y + TH / 2); ctx.lineTo(s.x, s.y + TH); ctx.lineTo(s.x, top + TH); ctx.lineTo(s.x - TW / 2, top + TH / 2); ctx.fill();
      ctx.fillStyle = '#6e6656'; ctx.beginPath(); ctx.moveTo(s.x + TW / 2, s.y + TH / 2); ctx.lineTo(s.x, s.y + TH); ctx.lineTo(s.x, top + TH); ctx.lineTo(s.x + TW / 2, top + TH / 2); ctx.fill();
      ctx.fillStyle = '#8a8170'; ctx.beginPath(); ctx.moveTo(s.x, top); ctx.lineTo(s.x + TW / 2, top + TH / 2); ctx.lineTo(s.x, top + TH); ctx.lineTo(s.x - TW / 2, top + TH / 2); ctx.fill();
      ctx.fillStyle = 'rgba(0,0,0,.18)'; for (let i = 0; i < 4; i++) ctx.fillRect(s.x - 24 + i * 12 + (o.x % 2) * 4, s.y + 4 + (i % 2) * 5, 8, 2);
      break;
    }
    case 'fence':
      ctx.fillStyle = '#6b4a2a'; ctx.fillRect(s.x - 3, s.y - 26, 6, 26);
      ctx.beginPath(); ctx.moveTo(s.x - 3, s.y - 26); ctx.lineTo(s.x, s.y - 32); ctx.lineTo(s.x + 3, s.y - 26); ctx.fill();
      ctx.fillStyle = '#5a3d22'; ctx.fillRect(s.x - TW / 4, s.y - 18, TW / 2, 3);
      break;
    case 'rock':
      shadow(s, 16); ctx.fillStyle = '#8a8476'; ctx.beginPath(); ctx.ellipse(s.x, s.y - 10, 18, 13, 0, 0, 7); ctx.fill();
      ctx.fillStyle = '#a39d8e'; ctx.beginPath(); ctx.ellipse(s.x - 4, s.y - 14, 9, 6, 0, 0, 7); ctx.fill();
      break;
    case 'web':
      ctx.strokeStyle = 'rgba(230,230,230,.45)'; ctx.lineWidth = 1;
      for (let i = 0; i < 6; i++) { const a = i * Math.PI / 3; ctx.beginPath(); ctx.moveTo(s.x, s.y + 16); ctx.lineTo(s.x + Math.cos(a) * 22, s.y + 16 + Math.sin(a) * 11); ctx.stroke(); }
      ctx.beginPath(); ctx.ellipse(s.x, s.y + 16, 12, 6, 0, 0, 7); ctx.stroke();
      break;
    case 'bones':
      ctx.strokeStyle = '#d8d0bc'; ctx.lineWidth = 3; ctx.beginPath(); ctx.moveTo(s.x - 8, s.y + 14); ctx.lineTo(s.x + 8, s.y + 18); ctx.stroke();
      ctx.fillStyle = '#d8d0bc'; ctx.beginPath(); ctx.arc(s.x + 10, s.y + 12, 4, 0, 7); ctx.fill();
      break;
    case 'wall': {
      const top = s.y - 34;
      ctx.fillStyle = '#2e2620'; ctx.beginPath(); ctx.moveTo(s.x - TW / 2, s.y + TH / 2); ctx.lineTo(s.x, s.y + TH); ctx.lineTo(s.x, top + TH); ctx.lineTo(s.x - TW / 2, top + TH / 2); ctx.fill();
      ctx.fillStyle = '#3a3029'; ctx.beginPath(); ctx.moveTo(s.x + TW / 2, s.y + TH / 2); ctx.lineTo(s.x, s.y + TH); ctx.lineTo(s.x, top + TH); ctx.lineTo(s.x + TW / 2, top + TH / 2); ctx.fill();
      ctx.fillStyle = '#5a4c40'; ctx.beginPath(); ctx.moveTo(s.x, top); ctx.lineTo(s.x + TW / 2, top + TH / 2); ctx.lineTo(s.x, top + TH); ctx.lineTo(s.x - TW / 2, top + TH / 2); ctx.fill();
      break;
    }
    default: drawTree(o, s);
  }
}
// 초가집 (2×2칸, 둥근 이엉 지붕)
function drawHouse(o) {
  const hx = o.x - .5, hy = o.y - .5, Hh = 30, c = (x, y) => toScreen(x, y), up = (v, h = Hh) => ({ x: v.x, y: v.y - h });
  const T0 = c(hx - 1, hy - 1), R0 = c(hx + 1, hy - 1), B0 = c(hx + 1, hy + 1), L0 = c(hx - 1, hy + 1), C0 = c(hx, hy);
  const poly = (pts, col) => { ctx.fillStyle = col; ctx.beginPath(); pts.forEach((p, i) => i ? ctx.lineTo(p.x, p.y) : ctx.moveTo(p.x, p.y)); ctx.closePath(); ctx.fill(); };
  // 그림자 (해는 왼쪽 위)
  ctx.fillStyle = 'rgba(0,0,0,.28)'; ctx.beginPath(); ctx.ellipse(B0.x + 10, B0.y - 14, 46, 16, -.1, 0, 7); ctx.fill();
  // 토방 (기단)
  poly([L0, B0, R0, { x: R0.x, y: R0.y + 4 }, { x: B0.x, y: B0.y + 4 }, { x: L0.x, y: L0.y + 4 }], '#6d6250');
  // 흙벽 + 기둥
  poly([L0, B0, up(B0), up(L0)], '#d9c7a0'); poly([B0, R0, up(R0), up(B0)], '#b6a37e');
  ctx.fillStyle = '#5a4128';
  [L0, B0, R0].forEach(p => ctx.fillRect(p.x - 2, p.y - Hh, 4, Hh));
  const lerp = (a, b, t) => ({ x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t });
  [.5].forEach(t => { const p = lerp(L0, B0, t); ctx.fillRect(p.x - 2, p.y - Hh, 4, Hh); const q = lerp(B0, R0, t); ctx.fillRect(q.x - 2, q.y - Hh, 4, Hh); });
  // 문 (왼쪽 벽), 창호지 창 (오른쪽 벽)
  const d0 = lerp(L0, B0, .2), d1 = lerp(L0, B0, .42);
  poly([d0, d1, up(d1, 22), up(d0, 22)], '#6b4a2a');
  ctx.strokeStyle = '#4a3018'; ctx.lineWidth = 1; ctx.beginPath(); const dm = lerp(d0, d1, .5); ctx.moveTo(dm.x, dm.y); ctx.lineTo(dm.x, dm.y - 22); ctx.stroke();
  const w0 = lerp(B0, R0, .58), w1 = lerp(B0, R0, .82);
  poly([up(w0, 10), up(w1, 10), up(w1, 22), up(w0, 22)], '#efe6cc');
  ctx.strokeStyle = '#7a5a36'; ctx.beginPath(); for (let i = 1; i < 3; i++) { const a = lerp(w0, w1, i / 3); ctx.moveTo(a.x, a.y - 10); ctx.lineTo(a.x, a.y - 22); } const wm = lerp(up(w0, 16), up(w1, 16), 0); ctx.moveTo(wm.x, wm.y); const wn = up(w1, 16); ctx.lineTo(wn.x, wn.y); ctx.stroke();
  // 둥근 이엉 지붕
  const ex = (p, k) => ({ x: C0.x + (p.x - C0.x) * k, y: C0.y - Hh + (p.y - C0.y) * k });
  const eT = ex(T0, 1.22), eR = ex(R0, 1.22), eB = ex(B0, 1.22), eL = ex(L0, 1.22), apex = { x: C0.x, y: C0.y - Hh - 30 };
  const face = (a, b, col) => { ctx.fillStyle = col; ctx.beginPath(); ctx.moveTo(a.x, a.y);
    ctx.quadraticCurveTo((a.x + apex.x) / 2 + (a.x - C0.x) * .25, (a.y + apex.y) / 2 - 6, apex.x, apex.y);
    ctx.quadraticCurveTo((b.x + apex.x) / 2 + (b.x - C0.x) * .25, (b.y + apex.y) / 2 - 6, b.x, b.y);
    ctx.quadraticCurveTo((a.x + b.x) / 2, (a.y + b.y) / 2 + 3, a.x, a.y); ctx.fill(); };
  face(eT, eL, '#9c8146'); face(eT, eR, '#8a7038'); face(eL, eB, '#c8a95e'); face(eB, eR, '#a88a48');
  // 이엉 결 + 새끼줄
  ctx.strokeStyle = 'rgba(80,60,20,.35)'; ctx.lineWidth = 1; ctx.beginPath();
  for (let i = 0; i <= 8; i++) { const a = lerp(eL, eB, i / 8), b = lerp(eB, eR, i / 8); ctx.moveTo(a.x, a.y); ctx.lineTo(lerp(a, apex, .8).x, lerp(a, apex, .8).y); ctx.moveTo(b.x, b.y); ctx.lineTo(lerp(b, apex, .8).x, lerp(b, apex, .8).y); }
  ctx.stroke();
  ctx.strokeStyle = 'rgba(60,40,15,.5)'; ctx.beginPath();
  for (let k = .3; k < 1; k += .3) { const a = lerp(eL, apex, k), b = lerp(eB, apex, k), d = lerp(eR, apex, k); ctx.moveTo(a.x, a.y); ctx.quadraticCurveTo((a.x + b.x) / 2, (a.y + b.y) / 2 + 4, b.x, b.y); ctx.quadraticCurveTo((b.x + d.x) / 2, (b.y + d.y) / 2 + 4, d.x, d.y); }
  ctx.stroke();
  ctx.fillStyle = 'rgba(255,240,190,.18)'; ctx.beginPath(); ctx.ellipse(apex.x - 8, apex.y + 12, 10, 5, -.4, 0, 7); ctx.fill();   // 햇빛
}
// 나무: 잎 덩어리를 겹쳐 명암 (빛은 왼쪽 위)
function drawTree(o, s) {
  const h = hash2(Math.floor(o.x * 3), Math.floor(o.y * 7)), sc = .85 + h * .4;
  ctx.fillStyle = 'rgba(0,0,0,.3)'; ctx.beginPath(); ctx.ellipse(s.x + 8, s.y + 2, 20 * sc, 8 * sc, 0, 0, 7); ctx.fill();
  if (o.k === 'pine') {
    ctx.fillStyle = '#4a3220'; ctx.fillRect(s.x - 2, s.y - 14 * sc, 5, 14 * sc);
    for (let i = 0; i < 4; i++) {
      const y = s.y - (14 + i * 13) * sc, w = (22 - i * 4.5) * sc, hh = 18 * sc;
      ctx.fillStyle = '#1e3a22'; ctx.beginPath(); ctx.moveTo(s.x, y - hh); ctx.lineTo(s.x + w, y); ctx.lineTo(s.x - w, y); ctx.fill();
      ctx.fillStyle = '#2f5530'; ctx.beginPath(); ctx.moveTo(s.x, y - hh); ctx.lineTo(s.x - w * .1, y - 1); ctx.lineTo(s.x - w, y); ctx.fill();
      ctx.fillStyle = '#3f6a3a'; ctx.fillRect(s.x - w * .7, y - 3, 2, 2); ctx.fillRect(s.x - w * .3, y - hh * .5, 2, 2);
    }
    return;
  }
  // 줄기
  ctx.fillStyle = '#4e3622'; ctx.beginPath(); ctx.moveTo(s.x - 4, s.y); ctx.lineTo(s.x - 2, s.y - 26 * sc); ctx.lineTo(s.x + 3, s.y - 26 * sc); ctx.lineTo(s.x + 5, s.y); ctx.fill();
  ctx.fillStyle = '#6a4a2e'; ctx.fillRect(s.x - 3, s.y - 24 * sc, 2, 22 * sc);
  const blob = (dx, dy, r, col) => { ctx.fillStyle = col; ctx.beginPath(); ctx.arc(s.x + dx * sc, s.y + dy * sc, r * sc, 0, 7); ctx.fill(); };
  const base = [[-12, -34, 12], [10, -36, 13], [0, -46, 14], [-8, -52, 10], [9, -52, 10], [0, -30, 11]];
  base.forEach(([dx, dy, r]) => blob(dx, dy, r, '#2c4a22'));
  base.forEach(([dx, dy, r]) => blob(dx - 2, dy - 2, r * .78, '#3d6630'));
  base.forEach(([dx, dy, r]) => blob(dx - 4, dy - 4, r * .45, '#55833d'));
  // 잎 반짝임 점
  ctx.fillStyle = '#6f9d4a'; for (let i = 0; i < 6; i++) { const a = hash2(i, Math.floor(o.x * 13 + o.y)); ctx.fillRect(s.x + (a * 30 - 18) * sc, s.y + (-56 + hash2(Math.floor(o.y), i) * 26) * sc, 2, 2); }
}
function drawPortal(p) {
  const s = toScreen(p.x, p.y);
  if (p.kind === 'cave' || p.kind === 'blocked') {
    ctx.fillStyle = '#5a4a3a'; ctx.beginPath(); ctx.ellipse(s.x, s.y - 14, 30, 26, 0, Math.PI, 0); ctx.lineTo(s.x + 30, s.y); ctx.lineTo(s.x - 30, s.y); ctx.fill();
    ctx.fillStyle = '#0d0a08'; ctx.beginPath(); ctx.ellipse(s.x, s.y - 8, 16, 18, 0, Math.PI, 0); ctx.lineTo(s.x + 16, s.y); ctx.lineTo(s.x - 16, s.y); ctx.fill();
    if (p.kind === 'blocked') { ctx.fillStyle = '#8a8476'; ctx.beginPath(); ctx.arc(s.x - 6, s.y - 6, 7, 0, 7); ctx.arc(s.x + 7, s.y - 4, 8, 0, 7); ctx.arc(s.x, s.y - 14, 6, 0, 7); ctx.fill(); }
  } else {
    const t = performance.now() / 400;
    ctx.fillStyle = p.kind === 'down' ? 'rgba(120,80,200,.55)' : 'rgba(230,200,120,.55)';
    ctx.beginPath(); ctx.ellipse(s.x, s.y, 22 + Math.sin(t) * 3, 11 + Math.sin(t) * 1.5, 0, 0, 7); ctx.fill();
    ctx.strokeStyle = '#fff'; ctx.lineWidth = 1.5; ctx.beginPath(); ctx.ellipse(s.x, s.y, 16, 8, 0, 0, 7); ctx.stroke();
  }
  txt(p.name, s.x, s.y - 40, '#e8d8a8');
}
function drawNpc(n) {
  const s = toScreen(n.x, n.y);
  if (hasSpr('npc_' + n.id)) {
    drawSprite('npc_' + n.id, 'idle_1_0', s.x, s.y);
    txt(n.name, s.x, s.y - 62, '#9fe');
    if (n.quest && typeof questNow === 'function' && questNow() && (P.qid !== questNow().id || questReady(questNow()))) {
      const b = Math.round(Math.sin(performance.now() / 200) * 2) * 2; txt(P.qid ? '?' : '!', s.x, s.y - 80 + b, '#ffd166', 22);
    }
    return;
  }
  shadow(s, 12);
  ctx.fillStyle = n.id === 'shop' ? '#b5466a' : n.id === 'guide' ? '#4a7a4a' : '#7a6a58';
  ctx.beginPath(); ctx.moveTo(s.x - 11, s.y - 6); ctx.lineTo(s.x + 11, s.y - 6); ctx.lineTo(s.x + 7, s.y - 28); ctx.lineTo(s.x - 7, s.y - 28); ctx.fill();
  ctx.fillStyle = '#f1cfa6'; ctx.beginPath(); ctx.arc(s.x, s.y - 34, 7, 0, 7); ctx.fill();
  ctx.fillStyle = '#222'; ctx.beginPath(); ctx.arc(s.x, s.y - 38, 6, Math.PI, 0); ctx.fill();
  txt(n.name, s.x, s.y - 48, '#9fe');
  if (n.quest && typeof questNow === 'function' && questNow() && (P.qid !== questNow().id || questReady(questNow()))) {
    const b = Math.round(Math.sin(performance.now() / 200) * 2) * 2; txt(P.qid ? '?' : '!', s.x, s.y - 64 + b, '#ffd166', 22);
  }
}
function drawDrop(d) { const s = toScreen(d.x, d.y); shadow({ x: s.x, y: s.y + 2 }, 6); txt(DATA.items[d.id].icon, s.x, s.y, null, 16, 1, ''); }

function render() {
  ctx.setTransform(SS, 0, 0, SS, 0, 0); ctx.imageSmoothingEnabled = true; ctx.imageSmoothingQuality = 'high';
  ctx.fillStyle = MAP.M.type === 'cave' ? '#0b0907' : '#203c58'; ctx.fillRect(0, 0, W, H);
  chunkBudget = 1;                                        // 한 프레임에 새로 그리는 땅 덩어리 수 제한
  const R = Math.ceil(Math.max(W / TW, H / TH)) + 3, cx = Math.floor(cam.x), cy = Math.floor(cam.y);
  const c0x = Math.floor((cx - R) / CS), c1x = Math.floor((cx + R) / CS), c0y = Math.floor((cy - R) / CS), c1y = Math.floor((cy + R) / CS);
  // 가까운 덩어리부터 그림
  const want = [];
  for (let gy = c0y; gy <= c1y; gy++) for (let gx = c0x; gx <= c1x; gx++) {
    const s0 = toScreen(gx * CS, gy * CS);
    if (s0.x + CS * TW / 2 < 0 || s0.x - CS * TW / 2 > W || s0.y > H || s0.y + CS * TH < 0) continue;
    want.push([gx, gy, Math.abs(gx * CS + CS / 2 - cam.x) + Math.abs(gy * CS + CS / 2 - cam.y)]);
  }
  want.sort((p, q) => p[2] - q[2]).forEach(([gx, gy]) => {
    const c = getChunk(gx, gy), s0 = toScreen(gx * CS, gy * CS);
    if (c) ctx.drawImage(c, s0.x - CS * TW / 2, s0.y, CS * TW, CS * TH);
    else for (let y = gy * CS; y < gy * CS + CS; y++) for (let x = gx * CS; x < gx * CS + CS; x++) { // 아직이면 임시 타일
      if (x < 0 || y < 0 || x >= MAP.M.w || y >= MAP.M.h) continue; drawTile(x, y, MAP.tiles[y][x], true);
    }
  });
  // 물결 · 파도
  for (let y = cy - R; y <= cy + R; y++) for (let x = cx - R; x <= cx + R; x++) {
    if (x < 0 || y < 0 || x >= MAP.M.w || y >= MAP.M.h) continue;
    const t = MAP.tiles[y][x]; if (t !== T.WATER && t !== T.SAND) continue;
    const s = toScreen(x, y); if (s.x < -TW || s.x > W + TW || s.y < -TH || s.y > H + TH) continue;
    drawWaterFx(x, y, t, s);
  }
  const list = [];
  const vis = o => { const s = toScreen(o.x, o.y); return s.x > -160 && s.x < W + 160 && s.y > -60 && s.y < H + 220; };
  MAP.deco.forEach(o => vis(o) && list.push([o.flat ? -1e9 + o.x + o.y : o.x + o.y + (o.k === 'house' ? 1 : o.k === 'giwa' ? 1.5 : 0), () => drawDeco(o)]));
  MAP.portals.forEach(o => vis(o) && list.push([o.x + o.y - .2, () => drawPortal(o)]));
  drops.forEach(o => vis(o) && list.push([o.x + o.y - .1, () => drawDrop(o)]));
  MAP.npcs.forEach(o => vis(o) && list.push([o.x + o.y, () => drawNpc(o)]));
  mobs.forEach(o => o.alive && vis(o) && list.push([o.x + o.y, () => drawMob(o)]));
  list.push([P.x + P.y, drawPlayer]);
  if (tapMark) list.push([-1e8, () => { const s = toScreen(tapMark.gx, tapMark.gy), a = 1 - tapMark.t / .6;
    ctx.strokeStyle = `rgba(255,230,140,${a})`; ctx.lineWidth = 2; ctx.beginPath();
    ctx.moveTo(s.x, s.y); ctx.lineTo(s.x + TW / 2, s.y + TH / 2); ctx.lineTo(s.x, s.y + TH); ctx.lineTo(s.x - TW / 2, s.y + TH / 2); ctx.closePath(); ctx.stroke(); }]);
  list.sort((a, b) => a[0] - b[0]).forEach(e => e[1]());

  arrows.forEach(a => {
    const s0 = toScreen(a.x, a.y), s1 = toScreen(P.x, P.y), t = a.t;
    const x = s0.x + (s1.x - s0.x) * t, y = s0.y - 20 + (s1.y - s0.y) * t;
    ctx.strokeStyle = '#d8c8a0'; ctx.lineWidth = 2; ctx.beginPath(); ctx.moveTo(x, y); ctx.lineTo(x - (s1.x - s0.x) * .08, y - (s1.y - s0.y) * .08); ctx.stroke();
  });
  ctx.textAlign = 'center';
  floats.forEach(f => {
    const s = toScreen(f.x, f.y);
    txt(String(f.text), s.x, s.y - 50 - Math.floor(f.t * 6) * 5, f.color, 15, 1 - f.t * .7);
  });
  if (MAP.M.type === 'cave') { // 동굴 어둠 (아래에서 이어짐)
    const g = ctx.createRadialGradient(W / 2, H / 2 - 20, 80, W / 2, H / 2 - 20, Math.max(W, H) * .6);
    g.addColorStop(0, 'rgba(0,0,0,0)'); g.addColorStop(1, 'rgba(0,0,0,.75)');
    ctx.fillStyle = g; ctx.fillRect(0, 0, W, H);
  }
  // 월드를 화면 배율로 키워서 출력 (도트가 또렷하게)
  sctx.setTransform(1, 0, 0, 1, 0, 0); sctx.imageSmoothingEnabled = true; sctx.imageSmoothingQuality = 'high';
  sctx.drawImage(world, 0, 0, cv.width, cv.height);
  flushLabels();
}

// ---------- HUD ----------
const $ = id => document.getElementById(id);
function updateHUD() {
  $('lv').textContent = 'Lv.' + P.lv;
  $('hpbar').style.width = (Math.max(0, P.hp) / P.mhp * 100) + '%'; $('hptx').textContent = `${Math.max(0, P.hp)} / ${P.mhp}`;
  $('mpbar').style.width = (P.mp / P.mmp * 100) + '%'; $('mptx').textContent = `${P.mp} / ${P.mmp}`;
  $('expbar').style.width = (P.exp / needExp() * 100) + '%'; $('exptx').textContent = (P.exp / needExp() * 100).toFixed(2) + '%';
  $('gold').textContent = '🪙 ' + P.gold.toLocaleString();
  $('potN').textContent = (P.inv.potion_s || 0) + (P.inv.potion_m || 0);
  $('retN').textContent = P.inv.return_tal || 0;
}

// ---------- 패널 ----------
const panel = $('panel');
let panelMode = null, panelNpc = null;
function closePanel() { panel.classList.add('hide'); panelMode = null; }
$('panelX').addEventListener('click', closePanel);
function openBag() { panelMode = 'bag'; renderPanel(); panel.classList.remove('hide'); }
function openShop(n) { panelMode = n.quest ? 'talk' : 'shop'; panelNpc = n; renderPanel(); panel.classList.remove('hide'); }
function openMap() { panelMode = 'map'; renderPanel(); panel.classList.remove('hide'); }
const eqName = e => `${e.en ? '+' + e.en + ' ' : ''}${DATA.items[e.id].name}`;

function renderPanel() {
  const body = $('panelBody'); body.innerHTML = '';
  const row = (html, btns) => {
    const d = document.createElement('div'); d.className = 'row'; d.innerHTML = `<span>${html}</span>`;
    btns.forEach(([label, fn, dis]) => { const b = document.createElement('button'); b.textContent = label; b.disabled = !!dis; b.onclick = fn; d.appendChild(b); });
    body.appendChild(d);
  };
  const h = t => { const d = document.createElement('h4'); d.textContent = t; body.appendChild(d); };

  if (panelMode === 'talk') { renderTalk(body, row, h); return; }
  if (panelMode === 'map') {
    $('panelTitle').textContent = MAP.M.name;
    const c = document.createElement('canvas'), S = MAP.M.w > 150 ? 2 : 3; c.width = MAP.M.w * S; c.height = MAP.M.h * S; c.className = 'minimap';
    const g = c.getContext('2d'); g.imageSmoothingEnabled = false; g.drawImage(MAP.mini, 0, 0, c.width, c.height);
    g.font = 'bold 13px sans-serif'; g.textAlign = 'center';
    const label = (t, x, y, col) => { g.fillStyle = '#000'; g.fillText(t, x * S + 1, y * S + 1); g.fillStyle = col; g.fillText(t, x * S, y * S); };
    MAP.zones.forEach(z => { if (!z.all) label(z.name, z.x + z.w / 2, z.y + z.h / 2, '#fff'); });
    if (MAP.M.village) label('탐라 마을', MAP.M.village.x + MAP.M.village.w / 2, MAP.M.village.y - 1, '#ffd166');
    MAP.portals.forEach(p => { g.fillStyle = '#e8d8a8'; g.fillRect(p.x * S - 4, p.y * S - 4, 8, 8); label(p.name, p.x, p.y - 3, '#e8d8a8'); });
    g.fillStyle = '#ff3b3b'; g.beginPath(); g.arc(P.x * S, P.y * S, 6, 0, 7); g.fill(); g.strokeStyle = '#fff'; g.lineWidth = 2; g.stroke();
    body.appendChild(c);
    return;
  }
  if (panelMode === 'bag') {
    $('panelTitle').textContent = `가방 — ${DATA.classes[P.cls].name} Lv.${P.lv}`;
    const w = DATA.items[P.wpn.id];
    h(`능력치  힘 ${P.str} · 민첩 ${P.dex} · 체력 ${P.con} · 지혜 ${P.wis} · 지능 ${P.int} · 매력 ${P.cha} · AC ${playerAC()}`);
    h('착용 장비');
    row(`${w.icon} ${eqName(P.wpn)} <small>(${w.dmg[0] + P.wpn.en}~${w.dmg[1] + P.wpn.en}${w.silver ? ', 은' : ''})</small>`, [['강화', () => enchant('wpn'), !P.inv.ench_wpn]]);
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
        const slot = it.type === 'weapon' ? 'wpn' : 'arm', old = P[slot]; P[slot] = e; P.bag.splice(i, 1);
        if (!['wood_sword', 'cloth_armor'].includes(old.id) || old.en) P.bag.push(old);
        log(`${eqName(e)} 착용`); updateHUD(); save(); renderPanel();
      }]]);
    });
  } else if (panelMode === 'shop') {
    $('panelTitle').textContent = panelNpc.name;
    h(`보유 엽전: ${P.gold.toLocaleString()}닢`);
    panelNpc.sells.forEach(id => {
      const it = DATA.items[id];
      const buy = n => () => {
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

// ---------- 시작 ----------
cam = { x: P.x, y: P.y }; P.gx = Math.floor(P.x); P.gy = Math.floor(P.y);
{ const s = { x: P.x, y: P.y }; enterMap(P.map, s.x, s.y); mobs = MAP.mobs;
  if (!walkable(P.x, P.y)) { const sp = DATA.maps.tamra.spawn; enterMap('tamra', sp.x, sp.y); mobs = MAP.mobs; } }
let last = performance.now(), paused = true;
function loop(now) {
  const dt = Math.min(.05, (now - last) / 1000); last = now;
  if (!panelMode && !paused) update(dt);
  render();
  requestAnimationFrame(loop);
}
updateHUD(); updateQuestHUD();
requestAnimationFrame(loop);
{
  const t = document.getElementById('title'); t.hidden = false;
  t.innerHTML = '<div class="logo"><small>조선 RPG</small>탐라도</div><div class="loading">그림 불러오는 중… <b id="ldp">0%</b></div>';
  loadAssets(p => { const e = document.getElementById('ldp'); if (e) e.textContent = Math.round(p * 100) + '%'; })
    .then(() => { chunks.clear(); prewarmChunks(); showTitle(); });
}
document.addEventListener('visibilitychange', () => { if (document.hidden) save(); });
