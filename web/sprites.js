'use strict';
// ===== 이미지 그래픽: 텍스처 바닥 + 렌더된 스프라이트 =====
const SS = 2;                 // 월드 해상도 배율 (스프라이트·텍스처는 2배 크기로 만들어짐)
const IMG = {}, TEXD = {};
let ASSETS_READY = false;

function loadAssets(onProgress) {
  if (typeof ASSETS === 'undefined') return Promise.resolve();
  const jobs = [];
  const load = (src) => new Promise(res => { const im = new Image(); im.onload = () => res(im); im.onerror = () => res(null); im.src = src; });
  let done = 0, total = Object.keys(ASSETS.tex).length + Object.keys(ASSETS.spr).length;
  const tick = () => onProgress && onProgress(++done / total);
  Object.entries(ASSETS.tex).forEach(([k, src]) => jobs.push(load(src).then(im => {
    if (im) { const c = document.createElement('canvas'); c.width = im.width; c.height = im.height; const g = c.getContext('2d'); g.drawImage(im, 0, 0);
      TEXD[k] = { w: im.width, h: im.height, d: g.getImageData(0, 0, im.width, im.height).data }; }
    tick();
  })));
  Object.entries(ASSETS.spr).forEach(([k, s]) => jobs.push(load(s.img).then(im => { if (im) IMG[k] = im; tick(); })));
  return Promise.all(jobs).then(() => { ASSETS_READY = true; });
}

// ---------- 스프라이트 ----------
const hasSpr = n => !!(IMG[n] && ASSETS.spr[n]);
const dir8 = a => ((Math.round(a / (Math.PI / 4)) % 8) + 8) % 8;
function drawSprite(name, key, x, y, alpha) {
  const s = ASSETS.spr[name], im = IMG[name]; if (!s || !im) return false;
  if (alpha !== undefined) ctx.globalAlpha = alpha;
  if (s.rects) {
    const r = s.rects[key] || s.rects[Object.keys(s.rects)[0]];
    ctx.drawImage(im, r[0], r[1], s.fw, s.fh, x - s.ax / SS, y - s.ay / SS, s.fw / SS, s.fh / SS);
  } else ctx.drawImage(im, x - s.ax / SS, y - s.ay / SS, s.w / SS, s.h / SS);
  ctx.globalAlpha = 1;
  return true;
}
const sprTop = name => ASSETS.spr[name] ? ASSETS.spr[name].ay / SS : 50;    // 기준점 위쪽 높이
// 동작 프레임 고르기: 공격 > 걷기 > 서 있기
function animKey(name, o, atkLeft, atkDur) {
  const a = ASSETS.spr[name].anims || {}, d = dir8(o.dir || Math.PI / 4);
  if (atkLeft > 0 && a.attack) return `attack_${d}_${Math.min(a.attack - 1, Math.floor((1 - atkLeft / atkDur) * a.attack))}`;
  if (o.step && a.walk) return `walk_${d}_${Math.min(a.walk - 1, Math.floor(o.step.t / o.step.dur * a.walk))}`;
  return `idle_${d}_0`;
}

// ---------- 텍스처 바닥 ----------
let TEX_OF = null;   // 타일 → 텍스처 (T가 정의된 뒤 채움)
function texOf() {
  return TEX_OF || (TEX_OF = { [T.WATER]: 'water', [T.SAND]: 'sand', [T.GRASS]: 'grass', [T.PATH]: 'path', [T.TOWN]: 'stone', [T.DARK]: 'dark',
    [T.ROCK]: 'rock', [T.GRASS2]: 'grass2', [T.WEB]: 'web', [T.MOUNT]: 'mount', [T.CAVE]: 'cave' });
}
const TPU = 128;   // 텍스처 픽셀 / 1칸
const TPU_OF = { stone: 72, water: 60 };   // 돌바닥은 판석을 크게
function texel(t, wx, wy, out, o) {
  const tx = TEXD[texOf()[t]];
  if (!tx) { out[o] = 10; out[o + 1] = 8; out[o + 2] = 6; return; }
  const k = TPU_OF[texOf()[t]] || TPU;
  let u = Math.floor(wx * k) % tx.w, v = Math.floor(wy * k) % tx.h; if (u < 0) u += tx.w; if (v < 0) v += tx.h;
  const i = (v * tx.w + u) * 4; out[o] = tx.d[i]; out[o + 1] = tx.d[i + 1]; out[o + 2] = tx.d[i + 2];
}
function buildChunkTex(cx, cy) {
  const x0 = cx * CS, y0 = cy * CS, cw = CS * TW * SS, ch = CS * TH * SS, ox = cw / 2;
  const c = document.createElement('canvas'); c.width = cw; c.height = ch;
  const g = c.getContext('2d'), img = g.createImageData(cw, ch), d = img.data;
  const A = [0, 0, 0], B = [0, 0, 0];
  let tA = 0, tB = 0, lit = 1, last = -9;
  for (let py = 0; py < ch; py++) for (let px = 0; px < cw; px++) {
    const a = (px - ox) / (TW / 2 * SS), b = py / (TH / 2 * SS), dx = (a + b) / 2, dy = (b - a) / 2;
    if (dx < 0 || dy < 0 || dx >= CS || dy >= CS) continue;
    const wx = x0 + dx, wy = y0 + dy;
    if (!(px & 1) || px !== last + 1) {     // 지형 종류 판정은 2픽셀마다 (속도)
      const n1 = vnoise(wx * 1.1, wy * 1.1), n2 = vnoise(wx * 1.1 + 50, wy * 1.1 + 50);
      const n3 = vnoise(wx * 2.7 + 17, wy * 2.7 + 31);
      tA = tileAt(Math.floor(wx + (n1 - .5) * .95), Math.floor(wy + (n2 - .5) * .95));
      tB = tileAt(Math.floor(wx + (n3 - .5) * .7 + (n1 - .5) * .4), Math.floor(wy + (n2 - .5) * .5 - (n3 - .5) * .5));
      lit = 1 + (vnoise(wx * .22, wy * .22) - .5) * .22;
      // 물가는 젖어서 어둡게
      if (tA !== T.WATER && tA !== T.VOID) {
        const near = tileAt(Math.floor(wx + .55), Math.floor(wy)) === T.WATER || tileAt(Math.floor(wx), Math.floor(wy + .55)) === T.WATER ||
          tileAt(Math.floor(wx - .55), Math.floor(wy)) === T.WATER || tileAt(Math.floor(wx), Math.floor(wy - .55)) === T.WATER;
        if (near) lit *= .84;
      }
    }
    last = px;
    texel(tA, wx, wy, A, 0);
    const i = (py * cw + px) * 4;
    if (tA !== tB) { texel(tB, wx, wy, B, 0); d[i] = (A[0] + B[0]) * .5 * lit; d[i + 1] = (A[1] + B[1]) * .5 * lit; d[i + 2] = (A[2] + B[2]) * .5 * lit; }
    else { d[i] = A[0] * lit; d[i + 1] = A[1] * lit; d[i + 2] = A[2] * lit; }
    d[i + 3] = 255;
  }
  g.putImageData(img, 0, 0);
  return c;
}
// 맵에 들어갈 때 화면에 보이는 바닥을 미리 그려 둠
function prewarmChunks() {
  if (!ASSETS_READY) return;
  const R = Math.ceil(Math.max(W / TW, H / TH)) + 2, cx = Math.floor(P.x), cy = Math.floor(P.y);
  for (let gy = Math.floor((cy - R) / CS); gy <= Math.floor((cy + R) / CS); gy++)
    for (let gx = Math.floor((cx - R) / CS); gx <= Math.floor((cx + R) / CS); gx++) {
      const s0 = toScreen(gx * CS, gy * CS);
      if (s0.x + CS * TW / 2 < 0 || s0.x - CS * TW / 2 > W || s0.y > H || s0.y + CS * TH < 0) continue;
      chunkBudget = 1; getChunk(gx, gy);
    }
}
