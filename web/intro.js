'use strict';
// ===== 타이틀 · 캐릭터 생성 · 초보자 퀘스트 =====

// 리니지식 시작 능력치 (기본 + 보너스 포인트 분배)
const CLASS_INFO = {
  imgeum: { name: '임금', desc: '혈맹을 이끄는 지도자', base: { str: 13, dex: 10, con: 10, wis: 11, int: 10, cha: 13 }, bonus: 8, ready: false },
  mugwan: { name: '무관', desc: '강한 체력과 근접 공격', base: { str: 16, dex: 12, con: 14, wis: 9, int: 8, cha: 12 }, bonus: 4, ready: true },
  seonnyeo:{ name: '선녀', desc: '활과 정령의 힘', base: { str: 11, dex: 12, con: 12, wis: 12, int: 12, cha: 9 }, bonus: 7, ready: false },
  dosa:   { name: '도사', desc: '강력한 도술', base: { str: 8, dex: 7, con: 12, wis: 12, int: 12, cha: 8 }, bonus: 16, ready: false },
};
const STAT_NAMES = { str: '힘', dex: '민첩', con: '체력', wis: '지혜', int: '지능', cha: '매력' };

// 초보자 퀘스트 — 플레이 순서대로
const QUESTS = [
  { id: 'q1', talk: '탐라도에 온 걸 환영하오! 먼저 마을 서쪽 수련장에서 허수아비를 다섯 번 쓰러뜨려 보시오. 공격 버튼만 누르면 된다오.',
    goal: { kind: 'scarecrow', n: 5 }, hud: '허수아비 처치', done: '제법이구려! 사냥 나가기 전에 회복탕을 챙겨 가시오.', reward: { inv: { potion_s: 10 }, gold: 50 } },
  { id: 'q2', talk: '이제 마을 북쪽 들판으로 가 보시오. 들쥐가 곡식을 다 갉아먹고 있소. 다섯 마리만 잡아 주시오.',
    goal: { kind: 'rat', n: 5 }, hud: '들쥐 처치', done: '고맙소. 이 가죽 두정갑을 입으면 한결 든든할 거요. 가방에서 착용하시오.', reward: { item: 'leather' } },
  { id: 'q3', talk: '들판의 멧돼지가 사람까지 들이받는다오. 세 마리를 잡아 오면 쓸 만한 칼을 드리리다.',
    goal: { kind: 'boar', n: 3 }, hud: '멧돼지 처치', done: '훌륭하오! 이 환도를 받으시오. 체력이 줄면 귀환 부적으로 마을에 돌아오는 것도 잊지 마시오.', reward: { item: 'hwando', inv: { return_tal: 3 } } },
  { id: 'q4', talk: '이제 혼자서도 충분하겠구려. 북녘섬에는 늑대가, 서쪽 산채에는 산적이 들끓는다오. 레벨 5가 되면 다시 찾아오시오.',
    goal: { level: 5 }, hud: '레벨 5 달성', done: '이야기는 여기까지요. 더 큰 모험은 다음에 들려드리리다.', reward: { gold: 300, inv: { ench_wpn: 1 } } },
];

function questNow() { return QUESTS.find(q => !(P.qdone || []).includes(q.id)); }
function questProgress(kind) {
  const q = questNow(); if (!q || P.qid !== q.id || !q.goal.kind || q.goal.kind !== kind) return;
  P.qcnt = (P.qcnt || 0) + 1;
  if (P.qcnt === q.goal.n) log(`[${q.hud}] 완료! 길잡이 복실에게 돌아가세요.`, '#9fe');
  updateQuestHUD();
}
function questReady(q) { return P.qid === q.id && (q.goal.level ? P.lv >= q.goal.level : (P.qcnt || 0) >= q.goal.n); }
function updateQuestHUD() {
  const el = document.getElementById('quest'); if (!el || !P) return;
  const q = questNow();
  if (!q || P.qid !== q.id) { el.textContent = q ? '❗ 길잡이 복실과 대화하기' : ''; el.hidden = !q; return; }
  el.hidden = false;
  el.textContent = q.goal.level ? `📜 ${q.hud} (Lv.${P.lv}/${q.goal.level})` : `📜 ${q.hud} ${Math.min(P.qcnt || 0, q.goal.n)}/${q.goal.n}`;
  if (questReady(q)) el.textContent += ' ✔';
}
function renderTalk(body, row, h) {
  const n = panelNpc; $('panelTitle').textContent = n.name;
  const q = questNow();
  const say = t => { const d = document.createElement('p'); d.className = 'talk'; d.textContent = t; body.appendChild(d); };
  const btn = (label, fn) => { const b = document.createElement('button'); b.className = 'talkbtn'; b.textContent = label; b.onclick = fn; body.appendChild(b); };
  if (!q) { say('늘 무운을 비오.'); return; }
  if (P.qid !== q.id) {
    say(q.talk); btn('알겠소', () => { P.qid = q.id; P.qcnt = 0; save(); updateQuestHUD(); closePanel(); });
  } else if (questReady(q)) {
    say(q.done);
    btn('보상 받기', () => {
      const r = q.reward;
      if (r.gold) P.gold += r.gold;
      if (r.inv) Object.entries(r.inv).forEach(([k, v]) => P.inv[k] = (P.inv[k] || 0) + v);
      if (r.item) P.bag.push({ id: r.item, en: 0 });
      const got = [r.item && DATA.items[r.item].name, r.gold && `엽전 ${r.gold}닢`, ...Object.entries(r.inv || {}).map(([k, v]) => `${DATA.items[k].name} ${v}개`)].filter(Boolean).join(', ');
      log(`보상: ${got}`, '#ffd166');
      P.qdone = [...(P.qdone || []), q.id]; P.qid = null; P.qcnt = 0;
      updateHUD(); updateQuestHUD(); save(); renderPanel();
    });
  } else {
    say(q.goal.level ? `레벨 ${q.goal.level}이 되면 다시 오시오.` : `아직 ${q.hud}가 덜 끝났구려. (${P.qcnt || 0}/${q.goal.n})`);
  }
}

// ---------- 타이틀 / 캐릭터 생성 ----------
function showTitle() {
  const el = document.getElementById('title'), has = !!P.name;
  el.hidden = false; paused = true;
  el.innerHTML = `
    <div class="logo"><small>조선 RPG</small>탐라도</div>
    <div class="tbtns">
      ${has ? `<button id="tContinue">이어하기 <small>${P.name} · ${CLASS_INFO[P.cls]?.name || '무관'} Lv.${P.lv}</small></button>` : ''}
      <button id="tNew" class="${has ? 'ghost' : ''}">새로 시작</button>
    </div>`;
  if (has) document.getElementById('tContinue').onclick = startGame;
  document.getElementById('tNew').onclick = () => showCreate(has);
}
function showCreate(overwrite) {
  const el = document.getElementById('title');
  let cls = 'mugwan', pts = {}, warn = overwrite;
  const draw = () => {
    const ci = CLASS_INFO[cls], used = Object.values(pts).reduce((a, b) => a + b, 0), left = ci.bonus - used;
    el.innerHTML = `
      <div class="create">
        <h2>캐릭터 만들기</h2>
        <div class="classes">${Object.entries(CLASS_INFO).map(([k, c]) => `
          <button class="cls ${k === cls ? 'on' : ''}" data-k="${k}" ${c.ready ? '' : 'disabled'}>
            <b>${c.name}</b><small>${c.ready ? c.desc : '준비 중'}</small></button>`).join('')}</div>
        <div class="stats">${Object.keys(STAT_NAMES).map(s => `
          <div class="st"><span>${STAT_NAMES[s]}</span>
            <button data-m="${s}" ${!pts[s] ? 'disabled' : ''}>−</button>
            <b>${ci.base[s] + (pts[s] || 0)}</b>
            <button data-p="${s}" ${left <= 0 || ci.base[s] + (pts[s] || 0) >= 18 ? 'disabled' : ''}>+</button></div>`).join('')}
          <div class="left">남은 보너스 <b>${left}</b></div></div>
        <input id="cname" maxlength="8" placeholder="이름 (최대 8자)" value="${el.dataset.nm || ''}" autocomplete="off">
        ${warn ? '<p class="warn">새로 시작하면 지금 캐릭터가 사라집니다.</p>' : ''}
        <div class="tbtns row2"><button id="cBack" class="ghost">뒤로</button><button id="cGo" ${left ? 'disabled' : ''}>${left ? '보너스를 모두 나눠주세요' : '탐라도로 출발'}</button></div>
      </div>`;
    const nm = document.getElementById('cname'); nm.oninput = () => el.dataset.nm = nm.value;
    el.querySelectorAll('.cls').forEach(b => b.onclick = () => { cls = b.dataset.k; pts = {}; draw(); });
    el.querySelectorAll('[data-p]').forEach(b => b.onclick = () => { pts[b.dataset.p] = (pts[b.dataset.p] || 0) + 1; draw(); });
    el.querySelectorAll('[data-m]').forEach(b => b.onclick = () => { pts[b.dataset.m]--; draw(); });
    document.getElementById('cBack').onclick = showTitle;
    document.getElementById('cGo').onclick = () => {
      const name = (nm.value || '').trim();
      if (!name) { nm.focus(); nm.classList.add('bad'); return; }
      const st = {}; Object.keys(STAT_NAMES).forEach(s => st[s] = CLASS_INFO[cls].base[s] + (pts[s] || 0));
      P = Object.assign(newPlayer(), st, { name, cls });
      P.mhp = P.hp = DATA.classes[cls].hp + (st.con - 14);
      P.mmp = P.mp = DATA.classes[cls].mp + Math.floor((st.wis - 9) / 3);
      P.target = null; P.cd = 0; P.anim = 0; P.regen = 0;
      const sp = DATA.maps.tamra.spawn; enterMap('tamra', sp.x, sp.y); mobs = MAP.mobs;
      el.dataset.nm = ''; save(); startGame(true);
    };
  };
  draw();
}
function startGame(fresh) {
  document.getElementById('title').hidden = true; paused = false;
  prewarmChunks();
  updateHUD(); updateQuestHUD();
  log(fresh === true ? `${P.name}님, 탐라도에 오신 것을 환영합니다.` : `${P.name}님, 돌아오셨군요.`, '#ffd166');
  if (fresh === true) log('마을 가운데 길잡이 복실에게 말을 걸어 보세요. (❗)', '#9fe');
}
