'use strict';
/* 스쿨붐 - 학교 부수기
   학교는 12px 칸(cell)으로 된 격자다. 칸이 부서지면 지지 계산(checkSupport)을 다시 해서
   땅과 이어지지 않거나 너무 멀리 튀어나온 부분을 덩어리(chunk)로 떼어내 떨어뜨린다. */

// ───────── 조절하기 쉬운 값들 ─────────
const C = 12, COLS = 100, ROWS = 46, AS = 2;      // 칸 크기, 격자 크기, 그림 해상도 배율
const WW = COLS * C, GROUND = ROWS * C;
const OVERHANG = 9;                                // 받침 없이 옆으로 버틸 수 있는 칸 수
const GRAV = 1150;
const CRUSH = 200;                                 // 이 속도보다 느리게 떨어지면 안 부서지고 얹힌다
const PX = C * AS;

const MAT = {
  glass: { hp: 1, pts: 15 }, wall: { hp: 3, pts: 10 },
  conc: { hp: 5, pts: 20 }, roof: { hp: 3, pts: 12 },
};

// 블록: x,w는 칸 단위, floors는 층수. rooms: [블록, 층, 칸(bay), 종류]
const STAGES = [
  { name: '와르르초등학교', time: 45, tough: 2.4, theme: 'day', desc: '아담한 3층',
    blocks: [
      { x: 27, w: 17, floors: 3, wall: '#f3c65f', trim: '#e07a4a' },
      { x: 44, w: 13, floors: 4, wall: '#f7ead0', trim: '#e07a4a', main: 1 },
      { x: 57, w: 17, floors: 3, wall: '#7cc3b4', trim: '#e07a4a' }],
    rooms: [[0, 1, 0, 'sci'], [2, 2, 1, 'staff']] },
  { name: '우지끈중학교', time: 60, tough: 3.2, theme: 'dusk', desc: '4층에 체육관까지',
    blocks: [
      { x: 14, w: 25, floors: 4, wall: '#c9694c', trim: '#f0e2c8' },
      { x: 39, w: 13, floors: 5, wall: '#f0e2c8', trim: '#a94c35', main: 1 },
      { x: 52, w: 17, floors: 4, wall: '#c9694c', trim: '#f0e2c8' },
      { x: 71, w: 18, floors: 2, wall: '#8fa9bd', trim: '#3f6f91', gym: 1 }],
    rooms: [[0, 0, 1, 'sci'], [0, 3, 0, 'staff'], [2, 2, 1, 'sci']] },
  { name: '폭삭고등학교', time: 75, tough: 4, theme: 'night', desc: '5층짜리 대형 학교',
    blocks: [
      { x: 8, w: 33, floors: 5, wall: '#d9d3c4', trim: '#5f7f9c' },
      { x: 41, w: 15, floors: 6, wall: '#a4553f', trim: '#e8dfcd', main: 1 },
      { x: 56, w: 25, floors: 5, wall: '#d9d3c4', trim: '#5f7f9c' },
      { x: 81, w: 9, floors: 3, wall: '#a4553f', trim: '#e8dfcd' }],
    rooms: [[0, 0, 2, 'sci'], [0, 3, 1, 'staff'], [2, 1, 1, 'sci'], [2, 4, 0, 'staff'], [0, 4, 3, 'sci']] },
];

const TOOLS = [
  { id: 'hammer', name: '망치', cd: 0, tip: '누르고 있으면 계속 내려쳐요',
    svg: '<rect x="15" y="12" width="4" height="18" rx="2" fill="#b9793f"/><rect x="6" y="5" width="22" height="10" rx="2" fill="#8d99a3"/><rect x="6" y="5" width="6" height="10" rx="2" fill="#5f6b75"/>' },
  { id: 'ball', name: '철거공', cd: 0, tip: '좌우로 크게 흔들어서 휘두르세요',
    svg: '<path d="M22 2 16 14" stroke="#a9a08c" stroke-width="2.5"/><circle cx="14" cy="21" r="9" fill="#4b535b"/><circle cx="11" cy="18" r="2.6" fill="#8d99a3"/>' },
  { id: 'bomb', name: '폭탄', cd: 1.3, tip: '아래층에 붙이면 위층이 통째로 무너져요',
    svg: '<circle cx="15" cy="20" r="10" fill="#30343a"/><path d="M20 11q2-6 7-5" stroke="#b9793f" stroke-width="2.5" fill="none"/><circle cx="28" cy="6" r="3" fill="#ff9d2e"/><circle cx="12" cy="17" r="2.4" fill="#767d86"/>' },
  { id: 'chalk', name: '분필탄', cd: 4, tip: '누른 곳으로 분필 미사일 10발이 날아가요',
    svg: '<g transform="rotate(45 16 16)"><rect x="6" y="1" width="6" height="22" rx="2" fill="#ffd84d"/><rect x="14" y="5" width="6" height="22" rx="2" fill="#fff" stroke="#a9a08c"/><rect x="22" y="9" width="6" height="22" rx="2" fill="#ff8fa3"/></g>' },
  { id: 'laser', name: 'UFO 레이저', cd: 7, tip: '누른 채로 그으면 건물이 잘려요',
    svg: '<path d="M16 14 8 31h16z" fill="#6ff2c4" opacity=".75"/><ellipse cx="16" cy="12" rx="14" ry="5" fill="#8d99a3"/><path d="M9 10a7 7 0 0 1 14 0z" fill="#7fd4ff"/>' },
  { id: 'paw', name: '냥펀치', cd: 6, tip: '하늘에서 거대한 고양이 발이 내려와요',
    svg: '<ellipse cx="16" cy="21" rx="8" ry="7" fill="#ff8fa3"/><circle cx="6" cy="14" r="3.6" fill="#ff8fa3"/><circle cx="12.5" cy="8" r="3.8" fill="#ff8fa3"/><circle cx="20" cy="8" r="3.8" fill="#ff8fa3"/><circle cx="26" cy="14" r="3.6" fill="#ff8fa3"/>' },
  { id: 'tornado', name: '회오리', cd: 11, tip: '누른 곳에서 시작해 학교를 훑고 지나가요',
    svg: '<g fill="none" stroke="#8fb4c4" stroke-width="3.4" stroke-linecap="round"><path d="M4 6h24M7 12h19M11 18h12M13 24h7M16 29h2"/></g>' },
  { id: 'quake', name: '지진', cd: 13, tip: '아무 데나 누르면 1층부터 금이 가요',
    svg: '<path d="M2 20h8l3-10 5 18 4-13 2 5h6" fill="none" stroke="#e0402b" stroke-width="3.2" stroke-linejoin="round" stroke-linecap="round"/>' },
  { id: 'meteor', name: '운석', cd: 15, tip: '제일 센 한 방. 떨어질 곳을 누르세요',
    svg: '<path d="M30 2 14 12l8 8z" fill="#ff9d2e"/><path d="M26 2 10 14l5 5z" fill="#ffd84d"/><circle cx="12" cy="20" r="9" fill="#7a5442"/><circle cx="9" cy="18" r="2.4" fill="#523527"/><circle cx="14" cy="23" r="2" fill="#523527"/>' },
];

// ───────── 도우미 ─────────
const $ = id => document.getElementById(id);
const rnd = (a = 1, b) => b === undefined ? Math.random() * a : a + Math.random() * (b - a);
const clamp = (v, a, b) => v < a ? a : v > b ? b : v;
const TAU = Math.PI * 2;
const calm = matchMedia('(prefers-reduced-motion:reduce)').matches;
const mkCanvas = (w, h) => { const c = document.createElement('canvas'); c.width = Math.max(1, w); c.height = Math.max(1, h); return c; };
const store = {
  get(k) { try { return +localStorage.getItem('schoolboom.' + k) || 0; } catch { return 0; } },
  set(k, v) { try { localStorage.setItem('schoolboom.' + k, v); } catch { /* 저장 불가 환경 */ } },
};
function shade(hex, k) {
  const n = parseInt(hex.slice(1), 16);
  const f = v => clamp(Math.round(k < 0 ? v * (1 + k) : v + (255 - v) * k), 0, 255);
  return `rgb(${f(n >> 16)},${f(n >> 8 & 255)},${f(n & 255)})`;
}

// ───────── 소리 (파일 없이 합성) ─────────
const snd = {
  ac: null, noise: null, muted: !!store.get('mute'), last: {},
  init() {
    if (!this.ac) {
      const AC = window.AudioContext || window.webkitAudioContext;
      if (!AC) return;
      this.ac = new AC();
      this.out = this.ac.createDynamicsCompressor(); this.out.connect(this.ac.destination);
      const b = this.noise = this.ac.createBuffer(1, this.ac.sampleRate, this.ac.sampleRate), d = b.getChannelData(0);
      for (let i = 0; i < d.length; i++) d[i] = Math.random() * 2 - 1;
    }
    if (this.ac.state === 'suspended') this.ac.resume();
  },
  ok(key, gap) {
    if (!this.ac || this.muted) return false;
    const t = this.ac.currentTime;
    if (t - (this.last[key] ?? -9) < gap) return false;
    this.last[key] = t; return true;
  },
  hiss(f0, f1, dur, vol, type = 'lowpass') {
    const a = this.ac, t = a.currentTime, s = a.createBufferSource(), f = a.createBiquadFilter(), g = a.createGain();
    s.buffer = this.noise; s.loop = true; f.type = type;
    f.frequency.setValueAtTime(f0, t); f.frequency.exponentialRampToValueAtTime(f1, t + dur);
    g.gain.setValueAtTime(vol, t); g.gain.exponentialRampToValueAtTime(.001, t + dur);
    s.connect(f).connect(g).connect(this.out); s.start(t, rnd(.8)); s.stop(t + dur);
  },
  tone(f0, f1, dur, vol, type = 'sine', delay = 0) {
    const a = this.ac, t = a.currentTime + delay, o = a.createOscillator(), g = a.createGain();
    o.type = type; o.frequency.setValueAtTime(f0, t); o.frequency.exponentialRampToValueAtTime(f1, t + dur);
    g.gain.setValueAtTime(.001, t); g.gain.linearRampToValueAtTime(vol, t + .01); g.gain.exponentialRampToValueAtTime(.001, t + dur);
    o.connect(g).connect(this.out); o.start(t); o.stop(t + dur + .02);
  },
  crack(v = .3) { if (this.ok('crack', .05)) this.hiss(rnd(900, 2200), 200, .16, v); },
  glass() { if (this.ok('glass', .07)) { this.hiss(6000, 3500, .16, .16, 'highpass'); this.tone(rnd(2200, 3600), 1800, .1, .05, 'triangle'); } },
  boom(p = 1) { if (this.ok('boom', .06)) { this.hiss(1500 * p, 50, .5 + p * .5, .75 * Math.min(1, p)); this.tone(120, 32, .45 + p * .3, .8 * Math.min(1, p)); } },
  rumble() { if (this.ok('rumble', .18)) this.hiss(260, 60, .5, .5); },
  laser() { if (this.ok('laser', .09)) this.tone(760, 520, .12, .09, 'sawtooth'); },
  whoosh() { if (this.ok('whoosh', .1)) this.hiss(500, 2600, .32, .22, 'bandpass'); },
  meow() { if (this.ok('meow', .3)) { this.tone(520, 880, .16, .2, 'triangle'); this.tone(880, 430, .34, .2, 'triangle', .15); } },
  bell() { if (this.ok('bell', 1)) [659, 523, 587, 392].forEach((f, i) => { this.tone(f, f * .995, 1, .24, 'sine', i * .36); this.tone(f * 2, f * 2, .5, .06, 'sine', i * .36); }); },
  click() { if (this.ok('click', .03)) this.tone(620, 500, .06, .12, 'triangle'); },
};

// ───────── 학교 그리기 + 격자 만들기 ─────────
const FH = 6;   // 한 층 = 6칸
function buildSchool(st) {
  const cv = mkCanvas(COLS * PX, ROWS * PX), g = cv.getContext('2d');
  g.scale(AS, AS);
  const grid = new Array(COLS * ROWS).fill(null);
  const night = st.theme === 'night';
  const put = (x, y, t, col) => {
    if (x < 0 || y < 0 || x >= COLS || y >= ROWS) return null;
    return grid[y * COLS + x] = { t, hp: MAT[t].hp * st.tough, room: -1, col };
  };
  const rect = (x, y, w, h, c) => { g.fillStyle = c; g.fillRect(x * C, y * C, w * C, h * C); };
  const rooms = [];

  st.blocks.forEach((b, bi) => {
    const top = ROWS - b.floors * FH;
    for (let y = top; y < ROWS; y++) for (let x = b.x; x < b.x + b.w; x++) put(x, y, 'wall', b.wall);
    rect(b.x, top, b.w, b.floors * FH, b.wall);
    // 벽돌 결
    g.fillStyle = 'rgba(0,0,0,.055)';
    for (let y = top * C; y < GROUND; y += 6) for (let x = b.x * C + (y / 6 % 2) * 6; x < (b.x + b.w) * C - 5; x += 12)
      if (rnd() < .55) g.fillRect(x, y, 11, 5);
    // 옥상 난간
    for (let x = b.x; x < b.x + b.w; x++) put(x, top - 1, 'roof', b.trim);
    rect(b.x, top - 1, b.w, 1, b.trim);
    g.fillStyle = 'rgba(255,255,255,.3)'; g.fillRect(b.x * C, (top - 1) * C, b.w * C, 3);

    for (let f = 0; f < b.floors; f++) {
      const y0 = ROWS - (f + 1) * FH;
      if (f < b.floors - 1 || !b.gym) {   // 층 사이 콘크리트
        for (let x = b.x; x < b.x + b.w; x++) put(x, y0, 'conc', '#b8b1a3');
        rect(b.x, y0, b.w, 1, shade(b.wall, -.18));
        g.fillStyle = 'rgba(0,0,0,.16)'; g.fillRect(b.x * C, (y0 + 1) * C, b.w * C, 3);
      }
      const bays = Math.floor((b.w - 1) / 8), pad = Math.floor((b.w - bays * 8 + 1) / 2);
      for (let k = 0; k < bays; k++) {
        if (b.main && f === 0) continue;
        const wx = b.x + pad + k * 8;
        const rdef = st.rooms.find(r => r[0] === bi && r[1] === f && r[2] === k);
        const lit = night && rnd() < .55;
        const pane = rdef ? (rdef[3] === 'sci' ? '#8cf06a' : '#ffcf5c') : lit ? '#ffe39a' : night ? '#3a5470' : '#9fd6ea';
        for (let y = y0 + 2; y < y0 + 5; y++) for (let x = wx; x < wx + 7; x++) put(x, y, 'glass', pane);
        rect(wx, y0 + 2, 7, 3, '#fdfaf0');
        for (let i = 0; i < 3; i++) {
          const px = wx * C + 3 + i * 27, py = (y0 + 2) * C + 3;
          g.fillStyle = pane; g.fillRect(px, py, 24, 30);
          g.fillStyle = 'rgba(255,255,255,.35)';
          g.beginPath(); g.moveTo(px + 4, py + 30); g.lineTo(px + 14, py); g.lineTo(px + 20, py); g.lineTo(px + 10, py + 30); g.fill();
          if (!rdef && rnd() < .3) { g.fillStyle = night ? 'rgba(20,30,50,.4)' : 'rgba(255,255,255,.75)'; g.fillRect(px, py, 24, rnd(7, 18)); }
        }
        g.fillStyle = 'rgba(0,0,0,.2)'; g.fillRect(wx * C, (y0 + 5) * C, 84, 3);
        if (rdef) {
          const id = rooms.push({ kind: rdef[3], hit: 0, done: false }) - 1;
          for (let y = y0 + 1; y < y0 + 6; y++) for (let x = wx; x < wx + 7; x++) { const c = grid[y * COLS + x]; if (c) c.room = id; }
          g.fillStyle = '#2b2a28'; g.fillRect(wx * C + 16, (y0 + 1) * C - 1, 52, 15);
          g.fillStyle = '#fff'; g.font = '700 11px "Malgun Gothic",sans-serif'; g.textAlign = 'center'; g.textBaseline = 'middle';
          g.fillText(rdef[3] === 'sci' ? '과학실' : '교무실', wx * C + 42, (y0 + 1) * C + 7);
        }
      }
    }
    // 모서리 기둥
    for (const x of [b.x, b.x + b.w - 1]) {
      for (let y = top; y < ROWS; y++) put(x, y, 'conc', b.trim);
      rect(x, top, 1, b.floors * FH, b.trim);
    }
    if (b.gym) {   // 둥근 체육관 지붕
      const r = b.w / 2;
      g.fillStyle = b.trim; g.beginPath(); g.ellipse((b.x + r) * C, top * C, r * C, 6 * C, 0, Math.PI, TAU); g.fill();
      g.strokeStyle = 'rgba(255,255,255,.25)'; g.lineWidth = 2;
      for (let i = 1; i < 6; i++) { g.beginPath(); g.ellipse((b.x + r) * C, top * C, r * C * i / 6, 6 * C, 0, Math.PI, TAU); g.stroke(); }
      for (let y = top - 6; y < top; y++) for (let x = b.x; x < b.x + b.w; x++) {
        const dx = (x + .5 - b.x - r) / r, dy = (y + .5 - top) / 6;
        if (dx * dx + dy * dy < 1.06) put(x, y, 'roof', b.trim);
        else if (y < top - 1) grid[y * COLS + x] = null;
      }
      g.fillStyle = '#fff'; g.font = '400 22px "Black Han Sans","Malgun Gothic",sans-serif'; g.textAlign = 'center'; g.textBaseline = 'middle';
      g.fillText('체육관', (b.x + r) * C, (top - 2.3) * C);
    }
    if (b.main) {
      const cx = (b.x + b.w / 2) * C;
      // 시계탑 삼각 지붕
      const h = 5;
      g.fillStyle = b.trim; g.beginPath(); g.moveTo(b.x * C, (top - 1) * C); g.lineTo(cx, (top - 1 - h) * C); g.lineTo((b.x + b.w) * C, (top - 1) * C); g.fill();
      for (let i = 0; i < h; i++) {
        const half = (i + 1) / h * b.w / 2, y = top - 1 - h + i;
        for (let x = b.x; x < b.x + b.w; x++) if (Math.abs(x + .5 - b.x - b.w / 2) < half) put(x, y, 'roof', b.trim);
      }
      // 시계
      const cy = (top + 1) * C - 14;
      g.fillStyle = '#2b2a28'; g.beginPath(); g.arc(cx, cy, 25, 0, TAU); g.fill();
      g.fillStyle = '#fffdf4'; g.beginPath(); g.arc(cx, cy, 21, 0, TAU); g.fill();
      g.strokeStyle = '#2b2a28'; g.lineCap = 'round'; g.lineWidth = 3.4;
      g.beginPath(); g.moveTo(cx, cy); g.lineTo(cx + 9, cy + 7); g.stroke();
      g.lineWidth = 2.4; g.beginPath(); g.moveTo(cx, cy); g.lineTo(cx, cy - 15); g.stroke();
      // 현관
      const dw = 7, dx = Math.round(b.x + (b.w - dw) / 2);
      for (let y = ROWS - 4; y < ROWS; y++) for (let x = dx; x < dx + dw; x++) put(x, y, 'glass', '#9fd6ea');
      rect(dx, ROWS - 4, dw, 4, '#3d4a52');
      for (let i = 0; i < 2; i++) { g.fillStyle = night ? '#ffe39a' : '#9fd6ea'; g.fillRect(dx * C + 4 + i * 39, (ROWS - 4) * C + 4, 36, 44); }
      // 간판
      g.fillStyle = '#23483d'; g.fillRect(b.x * C + 2, (ROWS - 6) * C + 1, b.w * C - 4, 21);
      g.fillStyle = '#fff'; g.font = '400 17px "Black Han Sans","Malgun Gothic",sans-serif'; g.textAlign = 'center'; g.textBaseline = 'middle';
      g.fillText(st.name, cx, (ROWS - 6) * C + 12.5, b.w * C - 12);
    }
  });
  return { art: cv, grid, rooms, total: grid.reduce((n, c) => n + (c ? 1 : 0), 0) };
}

// ───────── 상태 ─────────
const cv = $('cv'), ctx = cv.getContext('2d');
let W = 0, H = 0, DPR = 1, S = 1, OX = 0, OY = 0, barH = 90;
let bg = null, G = null, tool = 0, toolCd = TOOLS.map(() => 0), stageIdx = 0, free = false;
const ptr = { x: WW / 2, y: 200, down: false, hold: 0 };

function newGame(i, demo) {
  const st = STAGES[i], b = buildSchool(st);
  const live = mkCanvas(COLS * PX, ROWS * PX), lx = live.getContext('2d');
  lx.drawImage(b.art, 0, 0);
  G = { st, art: b.art, grid: b.grid, rooms: b.rooms, total: b.total, dead: 0, live, lx,
    chunks: [], parts: [], dust: [], ents: [], texts: [], heap: new Float32Array(COLS), jit: Array.from({ length: COLS + 1 }, () => rnd(.6, 1.4)),
    score: 0, streak: 0, streakT: 0, best: 0, time: st.time, state: demo ? 'demo' : 'play', endT: 0, bonus: 0,
    shake: 0, slow: 0, flash: 0, dirty: false, ball: null, laserE: 1, laserOn: false, hammer: null, t: 0 };
  toolCd.fill(0);
  resize();
}

// ───────── 부수기 ─────────
function countKill(c, wx, wy, ix, iy) {
  G.dead++;
  G.streak++; G.streakT = 1.3; G.best = Math.max(G.best, G.streak);
  if (scoring()) G.score += MAT[c.t].pts * mult();
  const gx = clamp(Math.floor(wx / C), 0, COLS - 1);
  G.heap[gx] = Math.min(34, G.heap[gx] + .95);
  const cx = wx + C / 2, cy = wy + C / 2;
  const n = G.parts.length < 350 ? 2 : G.parts.length < 750 ? 1 : 0;
  for (let i = 0; i < n; i++) G.parts.push({ k: 0, x: cx, y: cy, vx: ix * rnd(.4, 1.2) + rnd(-70, 70), vy: iy * rnd(.4, 1.2) + rnd(-130, 30),
    r: rnd(TAU), vr: rnd(-9, 9), w: rnd(4, 11), h: rnd(3, 9), col: shade(/^#/.test(c.col) ? c.col : '#bbbbbb', rnd(-.25, .12)), life: rnd(1.6, 3.6) });
  if (rnd() < .045) paper(cx, cy, 1);
  if (rnd() < .014) G.parts.push({ k: 2, x: cx, y: cy, vx: ix * .6 + rnd(-120, 120), vy: iy * .5 - rnd(80, 280), r: rnd(TAU), vr: rnd(-7, 7), life: 4 });
  if (rnd() < .2) dust(cx, cy, rnd(14, 34));
  c.t === 'glass' ? snd.glass() : snd.crack(.22);
  if (c.room >= 0) {
    const r = G.rooms[c.room];
    if (!r.done && ++r.hit >= 7) { r.done = true; roomEvent(r, cx, cy); }
  }
}
const scoring = () => G.state === 'play' || G.state === 'ending';   // 성적표가 나온 뒤에는 점수 고정
const mult = () => Math.min(8, 1 + Math.floor(G.streak / 80));
function dust(x, y, r) { if (G.dust.length < 130) G.dust.push({ x, y, r, vx: rnd(-26, 26), vy: rnd(-34, -4), a: rnd(.3, .6), life: 1 }); }
function paper(x, y, n) {
  for (let i = 0; i < n; i++) G.parts.push({ k: 1, x, y, vx: rnd(-170, 170) * (n > 1 ? 2 : 1), vy: -rnd(120, n > 1 ? 760 : 300), r: rnd(TAU), vr: rnd(-4, 4), ph: rnd(TAU), life: rnd(3, 6), zero: rnd() < .5 });
}
function text(s, x, y, size, col) { if (G.state !== 'demo') G.texts.push({ s, x: clamp(x, 120, WW - 120), y: Math.max(y, 30), size, col, t: 0 }); }

function roomEvent(r, x, y) {
  if (r.kind === 'sci') {
    if (scoring()) G.score += 1500; text('과학실 폭발! +1500', x, y - 40, 34, '#a6ff7d');
    for (let i = 0; i < 5; i++) G.ents.push({ k: 'delay', t: .12 + i * .13, fn: () => explode(x + rnd(-75, 75), y + rnd(-55, 55), 66, 7, '#8cf06a') });
  } else {
    if (scoring()) G.score += 2000; text('시험지 대방출! +2000', x, y - 40, 34, '#ffd84d');
    paper(x, y, 70); snd.whoosh();
  }
}

function crackMark(g, px, py) {
  g.strokeStyle = 'rgba(25,18,12,.6)'; g.lineWidth = 2; g.beginPath();
  g.moveTo(px + rnd(4, 20), py + 1); g.lineTo(px + rnd(6, 18), py + rnd(8, 16)); g.lineTo(px + rnd(2, 22), py + 23); g.stroke();
}
function hurtGrid(x, y, dmg, ix, iy) {
  const i = y * COLS + x, c = G.grid[i];
  if (!c) return false;
  c.hp -= dmg;
  if (c.hp > 0) { crackMark(G.lx, x * PX, y * PX); return false; }
  G.grid[i] = null; G.lx.clearRect(x * PX, y * PX, PX, PX); G.dirty = true;
  countKill(c, x * C, y * C, ix, iy);
  return true;
}
function hurtChunk(ch, key, c, dmg, ix, iy) {
  c.hp -= dmg;
  const px = (c.x - ch.x0) * PX, py = (c.y - ch.y0) * PX;
  if (c.hp > 0) { crackMark(ch.g, px, py); return false; }
  ch.cells.delete(key); ch.g.clearRect(px, py, PX, PX); ch.bottoms = null;
  countKill(c, c.x * C, c.y * C + ch.off, ix, iy);
  return true;
}
/** 원 안의 모든 칸(서 있는 것 + 떨어지는 것)에 피해. 부순 칸 수를 돌려준다. */
function blast(x, y, r, dmg, push = 200, bx = 0, by = 0) {
  let n = 0;
  const x0 = Math.max(0, Math.floor((x - r) / C)), x1 = Math.min(COLS - 1, Math.floor((x + r) / C));
  const y0 = Math.max(0, Math.floor((y - r) / C)), y1 = Math.min(ROWS - 1, Math.floor((y + r) / C));
  const hit = (dx, dy, fn) => {
    const d = Math.hypot(dx, dy);
    if (d > r + 4) return;
    const k = 1 - .6 * d / r, q = push / (d + 1);
    if (fn(dmg * k * rnd(.8, 1.2), dx * q + bx, dy * q + by)) n++;
  };
  for (let gy = y0; gy <= y1; gy++) for (let gx = x0; gx <= x1; gx++)
    if (G.grid[gy * COLS + gx]) hit((gx + .5) * C - x, (gy + .5) * C - y, (d, ix, iy) => hurtGrid(gx, gy, d, ix, iy));
  for (const ch of G.chunks) {
    if (x + r < ch.x0 * C || x - r > (ch.x1 + 1) * C) continue;
    for (const [k, c] of ch.cells) hit((c.x + .5) * C - x, (c.y + .5) * C + ch.off - y, (d, ix, iy) => hurtChunk(ch, k, c, d, ix, iy));
  }
  return n;
}
function explode(x, y, r, dmg, col = '#ff9d2e') {
  const n = blast(x, y, r, dmg, 420);
  G.ents.push({ k: 'boom', x, y, r, col, t: 0 });
  for (let i = 0; i < r / 7; i++) { const a = rnd(TAU), v = rnd(120, r * 5); G.parts.push({ k: 3, x, y, vx: Math.cos(a) * v, vy: Math.sin(a) * v - 80, col, life: rnd(.3, .8), r: 0, vr: 0 }); }
  for (let i = 0; i < r / 12; i++) dust(x + rnd(-r, r) * .6, y + rnd(-r, r) * .6, rnd(.25, .55) * r);
  for (const p of G.parts) { const dx = p.x - x, dy = p.y - y, d = Math.hypot(dx, dy); if (d < r * 1.5 && d > 1 && p.k !== 3) { p.vx += dx / d * 160; p.vy += dy / d * 160 - 60; } }
  G.shake = Math.max(G.shake, r / 8); snd.boom(clamp(r / 100, .35, 1.4));
  return n;
}

// ───────── 무너짐 계산 ─────────
const distA = new Int16Array(COLS * ROWS);
function checkSupport() {
  G.dirty = false;
  const g = G.grid; distA.fill(999);
  // 버킷 BFS: 위로는 공짜, 옆이나 아래로 매달리면 1씩 부담 증가
  let cur = [];
  for (let x = 0; x < COLS; x++) { const i = (ROWS - 1) * COLS + x; if (g[i]) { distA[i] = 0; cur.push(i); } }
  for (let d = 0; d <= OVERHANG && cur.length; d++) {
    const next = [];
    for (let q = 0; q < cur.length; q++) {
      const i = cur[q]; if (distA[i] !== d) continue;
      const x = i % COLS, up = i - COLS;
      if (up >= 0 && g[up] && distA[up] > d) { distA[up] = d; cur.push(up); }
      if (d < OVERHANG) for (const j of [x > 0 ? i - 1 : -1, x < COLS - 1 ? i + 1 : -1, i + COLS < g.length ? i + COLS : -1])
        if (j >= 0 && g[j] && distA[j] > d + 1) { distA[j] = d + 1; next.push(j); }
    }
    cur = next;
  }
  for (let s = 0; s < g.length; s++) {
    if (!g[s] || distA[s] !== 999) continue;
    const list = [s]; distA[s] = -1;
    for (let q = 0; q < list.length; q++) {
      const i = list[q], x = i % COLS;
      for (const j of [x > 0 ? i - 1 : -1, x < COLS - 1 ? i + 1 : -1, i - COLS, i + COLS])
        if (j >= 0 && j < g.length && g[j] && distA[j] === 999) { distA[j] = -1; list.push(j); }
    }
    detach(list);
  }
}
function detach(list) {
  if (list.length < 5) { for (const i of list) hurtGrid(i % COLS, Math.floor(i / COLS), 99, 0, 0); return; }
  let x0 = COLS, x1 = 0, y0 = ROWS, y1 = 0;
  for (const i of list) { const x = i % COLS, y = Math.floor(i / COLS); x0 = Math.min(x0, x); x1 = Math.max(x1, x); y0 = Math.min(y0, y); y1 = Math.max(y1, y); }
  const cv = mkCanvas((x1 - x0 + 1) * PX, (y1 - y0 + 1) * PX), g = cv.getContext('2d'), cells = new Map();
  for (const i of list) {
    const x = i % COLS, y = Math.floor(i / COLS), c = G.grid[i];
    g.drawImage(G.live, x * PX, y * PX, PX, PX, (x - x0) * PX, (y - y0) * PX, PX, PX);
    G.lx.clearRect(x * PX, y * PX, PX, PX);
    c.x = x; c.y = y; G.grid[i] = null; cells.set(i, c);
  }
  G.chunks.push({ cells, cv, g, x0, x1, y0, y1, off: 0, vy: 20, bottoms: null, n0: list.length });
  if (list.length > 60) snd.rumble();
  if (list.length > 500) { G.slow = .55; text('와르르!', (x0 + x1) / 2 * C, y0 * C, 54, '#fff'); }
}
function bottomsOf(ch) {
  if (!ch.bottoms) { ch.bottoms = []; for (const [k, c] of ch.cells) if (!ch.cells.has(k + COLS)) ch.bottoms.push(k); }
  return ch.bottoms;
}
function stepChunk(ch, dt) {
  ch.vy = Math.min(900, ch.vy + GRAV * dt);
  let left = ch.vy * dt, guard = 0;
  while (left > 0 && ch.cells.size && guard++ < 12) {
    const mv = Math.min(left, C / 2), no = ch.off + mv, dr = Math.ceil(no / C), hits = [];
    for (const k of bottomsOf(ch)) { const c = ch.cells.get(k), r = c.y + dr; if (r >= ROWS || G.grid[r * COLS + c.x]) hits.push(k); }
    if (!hits.length) { ch.off = no; left -= mv; continue; }
    if (ch.vy < CRUSH) { settle(ch); return false; }
    // 충돌: 닿은 칸끼리 서로 부순다
    const v = ch.vy, d = .6 + v / 130;
    for (const k of hits) {
      const c = ch.cells.get(k), r = c.y + dr, x = c.x;
      if (r < ROWS) hurtGrid(x, r, d * rnd(.6, 1.2), rnd(-140, 140), -40);
      hurtChunk(ch, k, c, d * rnd(.6, 1.2), rnd(-190, 190), -rnd(40, 160));
      if (rnd() < .12) dust(x * C, Math.min(GROUND, r * C), rnd(24, 52));
    }
    const ratio = hits.length / (ch.x1 - ch.x0 + 1);
    ch.vy *= 1 - (.07 + .2 * Math.min(1, ratio));
    G.shake = Math.max(G.shake, Math.min(13, hits.length * v / 3600));
    if (hits.length > 6) snd.rumble();
    left -= mv;
  }
  return ch.cells.size > 0;
}
function settle(ch) {
  const dr = Math.ceil(ch.off / C - 1e-6);   // stepChunk가 비어 있음을 확인한 줄 (내림하면 한 칸 떠서 무한 반복)
  for (const [, c] of ch.cells) {
    const y = c.y + dr, i = y * COLS + c.x;
    if (y >= ROWS || G.grid[i]) { countKill(c, c.x * C, Math.min(y, ROWS - 1) * C, 0, -60); continue; }
    G.grid[i] = c;
    G.lx.drawImage(ch.cv, (c.x - ch.x0) * PX, (c.y - ch.y0) * PX, PX, PX, c.x * PX, y * PX, PX, PX);
  }
  ch.cells.clear(); G.dirty = true;
}

// ───────── 도구 ─────────
const solidAt = (x, y) => { const gx = Math.floor(x / C), gy = Math.floor(y / C); return gx >= 0 && gx < COLS && gy >= 0 && gy < ROWS && !!G.grid[gy * COLS + gx]; };
function setCd(i) { toolCd[i] = TOOLS[i].cd * (free ? .12 : 1); }

function useTool() {
  const T = TOOLS[tool].id, x = ptr.x, y = ptr.y;
  if (T === 'hammer') { swing(); return; }
  if (T === 'ball' || toolCd[tool] > 0) return;
  if (T === 'laser') { G.laserOn = true; G.laserAt = null; return; }
  setCd(tool);
  if (T === 'bomb') G.ents.push({ k: 'bomb', x, y: Math.min(y, GROUND - 12), vy: 0, t: 1 });
  if (T === 'chalk') for (let i = 0; i < 10; i++) G.ents.push({ k: 'delay', t: i * .07, fn: () => {
    const left = i % 2, tx = x + rnd(-58, 58), ty = y + rnd(-48, 48);
    G.ents.push({ k: 'chalk', x: left ? -60 : WW + 60, y: rnd(60, 380), vx: left ? 260 : -260, vy: -rnd(260, 460), tx, ty, t: 0, col: ['#fff', '#ffd84d', '#ff8fa3', '#8fd3ff'][i % 4] });
    snd.whoosh();
  } });
  if (T === 'paw') { G.ents.push({ k: 'paw', x, y: -260, ty: Math.max(y, 60), ph: 0, t: 0 }); snd.meow(); }
  if (T === 'tornado') { G.ents.push({ k: 'tornado', x, dir: x < WW / 2 ? 1 : -1, t: 0, tick: 0 }); snd.whoosh(); }
  if (T === 'quake') { G.ents.push({ k: 'quake', t: 2.4, tick: 0 }); text('흔들흔들!', WW / 2, 90, 48, '#ffd84d'); }
  if (T === 'meteor') { G.ents.push({ k: 'meteor', x: x + 620, y: y - 860, tx: x, ty: y, t: 0 }); snd.whoosh(); }
}
function swing() {
  if (ptr.hold > 0) return;
  ptr.hold = .17; G.hammer = { x: ptr.x, y: ptr.y, t: 0 };
  const n = blast(ptr.x, ptr.y, 30, 5.5, 170);
  if (n) { G.shake = Math.max(G.shake, 3); snd.crack(.45); if (rnd() < .22) text(['쾅!', '퍽!', '와직!', '콰직!'][rnd(4) | 0], ptr.x, ptr.y - 26, 28, '#fff'); }
}

function stepEnt(e, dt) {
  switch (e.k) {
    case 'delay': e.t -= dt; if (e.t <= 0) { e.fn(); return false; } return true;
    case 'boom': e.t += dt * 2.6; return e.t < 1;
    case 'bomb':
      e.t -= dt;
      if (!solidAt(e.x, e.y + 6) && e.y < GROUND - 12) { e.vy += GRAV * dt; e.y = Math.min(GROUND - 12, e.y + e.vy * dt); } else e.vy = 0;
      if (e.t <= 0) { explode(e.x, e.y, 88, 11); return false; }
      return true;
    case 'chalk': {
      e.t += dt;
      const dx = e.tx - e.x, dy = e.ty - e.y, d = Math.hypot(dx, dy) || 1, k = Math.min(1, dt * (2 + e.t * 9)), v = 520 + e.t * 700;
      e.vx += (dx / d * v - e.vx) * k; e.vy += (dy / d * v - e.vy) * k; e.x += e.vx * dt; e.y += e.vy * dt;
      if (rnd() < .5) G.dust.length < 130 && G.dust.push({ x: e.x, y: e.y, r: 7, vx: 0, vy: 0, a: .7, life: .45 });
      if (d < 20 || e.t > 3) { explode(e.x, e.y, 36, 7, e.col); return false; }
      return true;
    }
    case 'paw':
      e.t += dt;
      if (e.ph === 0) {
        const s = 2000 * dt; e.y = Math.min(e.ty, e.y + s);
        blast(e.x, e.y, 78, 9, 260, 0, 160);
        if (e.y >= e.ty) { e.ph = 1; e.t = 0; blast(e.x, e.y, 92, 12, 380); G.shake = 15; snd.boom(.9); text('냥!', e.x, e.y - 100, 60, '#ff8fa3'); for (let i = 0; i < 8; i++) dust(e.x + rnd(-90, 90), e.y + 30, rnd(24, 50)); }
      } else if (e.t > .28) { e.y -= 900 * dt; if (e.y < -420) return false; }
      return true;
    case 'tornado':
      e.t += dt; e.tick += dt; e.x += e.dir * 125 * dt;
      while (e.tick > .05) {
        e.tick -= .05;
        for (let i = 0; i < 2; i++) { const h = rnd(1), y = GROUND - h * GROUND; blast(tornX(e, y) + rnd(-1, 1) * (16 + h * 62), y, 18, 3, 60, rnd(-1, 1) * 260, -260); }
      }
      for (const p of G.parts) { const w = 60 + (GROUND - p.y) * .3, dx = tornX(e, p.y) - p.x; if (Math.abs(dx) < w * 1.7) { p.vx += dx * 16 * dt + Math.cos(e.t * 9 + p.y * .02) * 1500 * dt; p.vy -= 2100 * dt; p.vy = Math.max(p.vy, -520); p.life += dt * .7; } }
      G.shake = Math.max(G.shake, 2.5); snd.rumble();
      return e.t < 5.5 && e.x > -120 && e.x < WW + 120;
    case 'quake':
      e.t -= dt; e.tick += dt; G.shake = Math.max(G.shake, 9); snd.rumble();
      while (e.tick > .07) {
        e.tick -= .07;
        const base = []; for (let y = ROWS - 4; y < ROWS; y++) for (let x = 0; x < COLS; x++) if (G.grid[y * COLS + x]) base.push([x, y]);
        if (base.length) { const [x, y] = base[rnd(base.length) | 0]; blast((x + .5) * C, (y + .5) * C, 22, 2.6, 90); }
        const x = rnd(COLS) | 0, y = rnd(ROWS) | 0; blast(x * C, y * C, 26, 1.6, 60);
        dust(rnd(WW), GROUND, rnd(14, 34));
      }
      return e.t > 0;
    case 'meteor': {
      const dx = e.tx - e.x, dy = e.ty - e.y, d = Math.hypot(dx, dy), s = 1250 * dt; e.t += dt;
      if (d <= s) {
        explode(e.tx, e.ty, 158, 17, '#ff7a2e'); G.shake = 26; G.flash = 1; G.slow = .5; text('콰아앙!', e.tx, e.ty - 90, 70, '#ffd84d'); return false;
      }
      e.x += dx / d * s; e.y += dy / d * s; blast(e.x, e.y, 34, 12, 240, dx / d * 200, 0);
      for (let i = 0; i < 2; i++) G.parts.push({ k: 3, x: e.x + rnd(-20, 20), y: e.y + rnd(-20, 20), vx: -dx / d * 140 + rnd(-60, 60), vy: -dy / d * 140 + rnd(-60, 60), col: rnd() < .5 ? '#ffd84d' : '#ff7a2e', life: rnd(.3, .7), r: 0, vr: 0 });
      return true;
    }
  }
}
const tornX = (e, y) => e.x + Math.sin(e.t * 5 + y * .012) * 20 * (1 - y / GROUND * .6);
const ufo = () => ({ x: clamp(WW / 2 + (ptr.x - WW / 2) * .45, 80, WW - 80), y: -46 + Math.sin(G.t * 3) * 5 });

function stepLaser(dt) {
  const i = TOOLS.findIndex(t => t.id === 'laser');
  if (!G.laserOn) { if (toolCd[i] <= 0) G.laserE = 1; return; }
  if (!ptr.down || TOOLS[tool].id !== 'laser' || G.laserE <= 0) {
    G.laserOn = false; toolCd[i] = TOOLS[i].cd * (free ? .12 : 1) * clamp(1.15 - G.laserE, .15, 1); return;
  }
  G.laserE -= dt / (free ? 8 : 2.4);
  // 빔 끝이 지나간 자리만 자른다. 빠르게 그어도 끊기지 않게 직전 위치부터 이어서 처리
  const p = G.laserAt || ptr, dx = ptr.x - p.x, dy = ptr.y - p.y, n = Math.max(1, Math.ceil(Math.hypot(dx, dy) / 8));
  for (let k = 1; k <= n; k++) blast(p.x + dx * k / n, p.y + dy * k / n, 13, 9, 60);
  G.laserAt = { x: ptr.x, y: ptr.y };
  if (rnd() < .7) G.parts.push({ k: 3, x: ptr.x, y: ptr.y, vx: rnd(-260, 260), vy: rnd(-320, 20), col: '#6ff2c4', life: rnd(.2, .5), r: 0, vr: 0 });
  G.shake = Math.max(G.shake, 1.6); snd.laser();
}
const CABLE = 170, BR = 27;
function stepBall(dt) {
  if (TOOLS[tool].id !== 'ball') { G.ball = null; return; }
  const ax0 = ptr.x, ay0 = ptr.y - CABLE;
  const b = G.ball ||= { ax: ax0, ay: ay0, x: ax0, y: ay0 + CABLE, vx: 0, vy: 0 };
  const k = Math.min(1, dt * 13); b.ax += (ax0 - b.ax) * k; b.ay += (ay0 - b.ay) * k;
  b.vy += GRAV * 2.6 * dt; b.x += b.vx * dt; b.y += b.vy * dt;
  let dx = b.x - b.ax, dy = b.y - b.ay; const d = Math.hypot(dx, dy) || 1;
  if (d > CABLE) {   // 줄 길이 유지: 줄 방향으로 멀어지는 속도 제거
    dx /= d; dy /= d; const over = d - CABLE; b.x -= dx * over; b.y -= dy * over;
    b.vx -= dx * over / dt * .55; b.vy -= dy * over / dt * .55;
    const out = b.vx * dx + b.vy * dy; if (out > 0) { b.vx -= dx * out; b.vy -= dy * out; }
  }
  b.vx *= 1 - 1.5 * dt; b.vy *= 1 - 1.5 * dt;
  let sp = Math.hypot(b.vx, b.vy); if (sp > 1500) { b.vx *= 1500 / sp; b.vy *= 1500 / sp; sp = 1500; }
  if (b.y > GROUND - BR) { b.y = GROUND - BR; b.vy *= -.25; }
  if (sp > 170) {
    const n = blast(b.x, b.y, BR + 7, sp / 75, 80, b.vx * .4, b.vy * .4);
    if (n) { const s = Math.max(.72, 1 - n * .018); b.vx *= s; b.vy *= s; G.shake = Math.max(G.shake, Math.min(9, n * .7)); snd.crack(.4); if (n > 5) snd.boom(.4); }
  }
}

// ───────── 한 프레임 진행 ─────────
function step(dt) {
  const g = G; g.t += dt;
  if (g.state === 'play') {
    for (let i = 0; i < toolCd.length; i++) toolCd[i] = Math.max(0, toolCd[i] - dt);
    ptr.hold -= dt;
    if (ptr.down && TOOLS[tool].id === 'hammer') swing();
    stepLaser(dt); stepBall(dt);
    if (!free) { const o = Math.ceil(g.time); g.time -= dt; if (g.time < 5 && g.time > 0 && Math.ceil(g.time) !== o) snd.click(); }
    const done = g.dead >= g.total * .985;
    if (done && !free) g.bonus = Math.ceil(Math.max(0, g.time)) * 300;
    if (done || (!free && g.time <= 0)) endGame(done);
  } else if (g.state === 'ending') { g.laserOn = false; g.ball = null; g.endT -= dt; if (g.endT <= 0) showResult(); }

  // 처리 중에 새 개체가 추가될 수 있어 배열을 갈아끼운다
  const es = g.ents; g.ents = [];
  const keep = es.filter(e => stepEnt(e, dt)); g.ents = keep.concat(g.ents);
  if (g.dirty) checkSupport();
  g.chunks = g.chunks.filter(ch => stepChunk(ch, dt) && ch.cells.size);
  if (g.hammer && (g.hammer.t += dt * 6) > 1) g.hammer = null;

  g.streakT -= dt; if (g.streakT <= 0) g.streak = 0;
  g.parts = g.parts.filter(p => {
    p.life -= dt; if (p.life <= 0) return false;
    if (p.k === 1) { p.ph += dt * 5; p.vx += (Math.sin(p.ph) * 60 - p.vx) * dt * 1.6; p.vy += (75 - p.vy) * dt * 1.7; }
    else p.vy += GRAV * (p.k === 3 ? .4 : 1) * dt;
    p.x += p.vx * dt; p.y += p.vy * dt; p.r += p.vr * dt;
    if (p.y > GROUND - 3 && p.vy > 0) { p.y = GROUND - 3; p.vy *= -.32; p.vx *= .6; p.vr *= .4; if (p.k === 1) { p.vy = 0; p.vr = 0; } }
    return true;
  });
  g.dust = g.dust.filter(d => { d.x += d.vx * dt; d.y += d.vy * dt; d.r += 26 * dt; d.life -= dt * .85; return d.life > 0; });
  g.texts = g.texts.filter(t => (t.t += dt) < 1.1);
}

function endGame(done) {
  G.state = 'ending'; G.endT = done ? 2.2 : 2; snd.bell();
  text(done ? '완전 철거!' : '수업 끝!', WW / 2, 190, 84, '#ffd84d');
  tipHide();
}

// ───────── 화면 그리기 ─────────
const THEMES = {
  day: { sky: ['#4db4dc', '#bfe8ea'], hill: '#7fb98a', apt: '#a9d3d6', ground: '#d9b77c', gd: '#bd9558', tree: '#4c9463', sun: '#fff3b8' },
  dusk: { sky: ['#5a4a86', '#ff9e6b'], hill: '#7a5b7d', apt: '#b9748a', ground: '#b98a62', gd: '#936545', tree: '#4d5a5c', sun: '#ffe08a' },
  night: { sky: ['#101b3c', '#3d5785'], hill: '#1f3050', apt: '#2b3f66', ground: '#6c6d78', gd: '#4e4f5c', tree: '#1c3a40', sun: '#f4efd4' },
};
function resize() {
  DPR = Math.min(2, window.devicePixelRatio || 1); W = innerWidth; H = innerHeight;
  cv.width = W * DPR; cv.height = H * DPR;
  barH = $('tools').hidden ? 60 : $('tools').offsetHeight;
  if (!G) return;
  const bl = G.st.blocks, x0 = bl[0].x * C, x1 = Math.max(...bl.map(b => b.x + b.w)) * C;
  const top = Math.min(...bl.map(b => ROWS - b.floors * FH - 6)) * C;
  const hudH = H < 480 ? 46 : 104, needW = x1 - x0 + (W < 700 ? 40 : 220), needH = GROUND - top + 40;
  S = Math.min(W / needW, Math.max(80, H - barH - hudH) / needH, 1.7);
  // 세로로 긴 화면에서는 땅을 조금 올려서 학교를 가운데 쪽에 둔다
  const spare = H - barH - hudH - needH * S;
  OX = W / 2 - (x0 + x1) / 2 * S; OY = H - barH - 26 * S - Math.max(0, spare) * .35 - GROUND * S;
  drawBg();
}
function blob(g, circles, box) {   // 겹친 원들을 한 덩어리로 칠하기
  g.beginPath();
  for (const [x, y, r] of circles) { g.moveTo(x + r, y); g.arc(x, y, r, 0, TAU); }
  if (box) g.rect(...box);
  g.fill();
}
function drawBg() {
  const T = THEMES[G.st.theme]; bg = mkCanvas(W * DPR, H * DPR);
  const g = bg.getContext('2d'); g.scale(DPR, DPR);
  const gy = OY + GROUND * S, sg = g.createLinearGradient(0, 0, 0, gy);
  sg.addColorStop(0, T.sky[0]); sg.addColorStop(1, T.sky[1]); g.fillStyle = sg; g.fillRect(0, 0, W, H);
  let seed = 7; const R = () => (seed = seed * 16807 % 2147483647) / 2147483647;
  if (G.st.theme === 'night') { g.fillStyle = '#fff'; for (let i = 0; i < 90; i++) { g.globalAlpha = .3 + R() * .6; g.fillRect(R() * W, R() * gy * .7, 2, 2); } g.globalAlpha = 1; }
  g.fillStyle = T.sun; g.beginPath(); g.arc(W * .82, gy * (G.st.theme === 'dusk' ? .68 : .3), 42, 0, TAU); g.fill();
  if (G.st.theme !== 'night') { g.fillStyle = 'rgba(255,255,255,.55)'; for (let i = 0; i < 6; i++) { const x = R() * W, y = gy * (.12 + R() * .4), r = 14 + R() * 16; blob(g, [[x, y, r], [x + r * 1.2, y - r * .4, r * 1.2], [x + r * 2.6, y, r]], [x, y, r * 2.6, r]); } }
  // 아파트 단지와 언덕
  const u = Math.max(.55, S);
  for (let x = -20; x < W; ) { const w = (46 + R() * 40) * u, h = (110 + R() * 150) * u; g.fillStyle = T.apt; g.fillRect(x, gy - h, w, h); g.fillStyle = G.st.theme === 'night' ? 'rgba(255,225,140,.45)' : 'rgba(255,255,255,.28)'; for (let yy = gy - h + 10 * u; yy < gy - 10; yy += 14 * u) for (let xx = x + 7 * u; xx < x + w - 8 * u; xx += 12 * u) if (R() < .6) g.fillRect(xx, yy, 6 * u, 6 * u); x += w + R() * 46 * u; }
  g.fillStyle = T.hill; g.beginPath(); g.moveTo(0, gy); for (let x = 0; x <= W + 20; x += 20) g.lineTo(x, gy - (46 + Math.sin(x * .006 + 1) * 24 + Math.sin(x * .017) * 9) * u); g.lineTo(W, gy); g.fill();
  // 나무
  for (let x = 10; x < W; x += (58 + R() * 50) * u) { const r = (17 + R() * 13) * u; g.fillStyle = '#5b4330'; g.fillRect(x - 3 * u, gy - 34 * u, 6 * u, 34 * u); g.fillStyle = T.tree; blob(g, [[x, gy - 40 * u, r], [x - r * .7, gy - 30 * u, r * .75], [x + r * .7, gy - 30 * u, r * .75]]); }
  // 운동장
  g.fillStyle = T.ground; g.fillRect(0, gy, W, H - gy); g.fillStyle = T.gd; g.fillRect(0, gy, W, 5);
  g.strokeStyle = 'rgba(255,255,255,.5)'; g.lineWidth = 3; g.beginPath(); g.ellipse(W / 2, gy + 90 * u, W * .42, 62 * u, 0, 0, TAU); g.stroke();
}
const puff = (() => { const c = mkCanvas(64, 64), g = c.getContext('2d'), r = g.createRadialGradient(32, 32, 4, 32, 32, 32); r.addColorStop(0, 'rgba(226,214,194,1)'); r.addColorStop(.6, 'rgba(214,200,178,.6)'); r.addColorStop(1, 'rgba(210,196,174,0)'); g.fillStyle = r; g.fillRect(0, 0, 64, 64); return c; })();

function draw() {
  const g = ctx;
  g.setTransform(1, 0, 0, 1, 0, 0); g.drawImage(bg, 0, 0);
  const sh = G.shake * (calm ? .15 : 1), sx = rnd(-sh, sh), sy = rnd(-sh, sh), k = S * DPR;
  const tx = (OX + sx) * DPR, ty = (OY + sy) * DPR;
  const base = () => g.setTransform(k, 0, 0, k, tx, ty); base();

  g.drawImage(G.live, 0, 0, WW, GROUND);
  for (const ch of G.chunks) { const w = Math.min(1.5, ch.vy / 260); g.drawImage(ch.cv, ch.x0 * C + rnd(-w, w), ch.y0 * C + ch.off, ch.cv.width / AS, ch.cv.height / AS); }

  for (const e of G.ents) drawEnt(g, e, base);

  // 잔해 더미
  const hp = G.heap; g.fillStyle = '#8f8372'; g.beginPath(); g.moveTo(-20, GROUND + 2);
  for (let i = 0; i <= COLS; i++) { let s = 0, n = 0; for (let j = -3; j <= 2; j++) { const v = hp[i + j]; if (v !== undefined) { s += v; } n++; } g.lineTo(i * C, GROUND + 2 - s / n * G.jit[i]); }
  g.lineTo(WW + 20, GROUND + 2); g.fill();

  for (const p of G.parts) {
    g.globalAlpha = Math.min(1, p.life * 2.5);
    const c = Math.cos(p.r) * k, s = Math.sin(p.r) * k;
    g.setTransform(c, s, -s, c, tx + p.x * k, ty + p.y * k);
    if (p.k === 0) { g.fillStyle = p.col; g.fillRect(-p.w / 2, -p.h / 2, p.w, p.h); }
    else if (p.k === 1) { g.fillStyle = '#fffdf4'; g.fillRect(-7, -9, 14, 18); g.fillStyle = '#b5b0a2'; g.fillRect(-5, -2, 10, 1.4); g.fillRect(-5, 2, 10, 1.4); g.fillRect(-5, 6, 7, 1.4); g.strokeStyle = '#e0402b'; g.lineWidth = 1.6; g.beginPath(); p.zero ? g.arc(3, -5, 2.6, 0, TAU) : (g.moveTo(-1, -8), g.lineTo(5, -2)); g.stroke(); }
    else if (p.k === 2) { g.fillStyle = '#c8935a'; g.fillRect(-14, -9, 28, 5); g.strokeStyle = '#5f6b75'; g.lineWidth = 2.6; g.beginPath(); g.moveTo(-11, -4); g.lineTo(-11, 11); g.moveTo(11, -4); g.lineTo(11, 11); g.stroke(); }
    else { g.fillStyle = p.col; const z = 3 + p.life * 7; g.fillRect(-z / 2, -z / 2, z, z); }
  }
  base();
  for (const d of G.dust) { g.globalAlpha = d.a * Math.min(1, d.life * 1.6); g.drawImage(puff, d.x - d.r, d.y - d.r, d.r * 2, d.r * 2); }
  g.globalAlpha = 1;
  if (G.state === 'play') drawTool(g);
  g.textAlign = 'center'; g.textBaseline = 'middle'; g.lineJoin = 'round';
  for (const t of G.texts) {
    const p = Math.min(1, t.t * 7), z = t.size * (1.5 - .5 * p) * clamp(.8 / S, 1, 1.5);
    g.globalAlpha = Math.min(1, (1.1 - t.t) * 3); g.font = `400 ${z}px "Black Han Sans","Malgun Gothic",sans-serif`;
    g.strokeStyle = '#2b2a28'; g.lineWidth = z * .17; const y = t.y - t.t * 30, half = g.measureText(t.s).width / 2 + 12, lo = -OX / S + half, hi = (W - OX) / S - half;
    const x = lo > hi ? (lo + hi) / 2 : clamp(t.x, lo, hi); g.strokeText(t.s, x, y); g.fillStyle = t.col; g.fillText(t.s, x, y);
  }
  g.globalAlpha = 1;
  if (G.flash > .02 && !calm) { g.setTransform(1, 0, 0, 1, 0, 0); g.fillStyle = `rgba(255,244,214,${G.flash * .75})`; g.fillRect(0, 0, cv.width, cv.height); }
}
function drawEnt(g, e, base) {
  switch (e.k) {
    case 'boom': {
      const q = 1 - (1 - e.t) ** 3; g.globalAlpha = 1 - e.t;
      g.fillStyle = e.col; g.beginPath(); g.arc(e.x, e.y, e.r * q, 0, TAU); g.fill();
      g.fillStyle = '#fff6d6'; g.beginPath(); g.arc(e.x, e.y, e.r * q * .62 * (1 - e.t * .6), 0, TAU); g.fill();
      g.strokeStyle = '#fff'; g.lineWidth = 7 * (1 - e.t); g.beginPath(); g.arc(e.x, e.y, e.r * (.4 + q), 0, TAU); g.stroke(); g.globalAlpha = 1; break;
    }
    case 'bomb': {
      const z = 1 + Math.max(0, .4 - e.t) * .8; g.translate(e.x, e.y); g.scale(z, z);
      g.fillStyle = e.t < .5 && e.t * 14 % 2 < 1 ? '#e0402b' : '#30343a'; g.beginPath(); g.arc(0, 0, 15, 0, TAU); g.fill();
      g.fillStyle = '#767d86'; g.beginPath(); g.arc(-5, -5, 3.6, 0, TAU); g.fill();
      g.strokeStyle = '#b9793f'; g.lineWidth = 3; g.beginPath(); g.moveTo(7, -13); g.quadraticCurveTo(10, -23, 19, -21); g.stroke();
      g.fillStyle = '#ffd84d'; g.beginPath(); g.arc(19, -21, rnd(3, 7), 0, TAU); g.fill(); base(); break;
    }
    case 'chalk': g.translate(e.x, e.y); g.rotate(Math.atan2(e.vy, e.vx)); g.fillStyle = e.col; g.fillRect(-17, -5, 34, 10); g.fillStyle = 'rgba(0,0,0,.15)'; g.fillRect(-17, 1, 34, 4); g.fillStyle = '#ff9d2e'; g.fillRect(-17 - rnd(6, 18), -3, 14, 6); base(); break;
    case 'paw': {
      g.translate(e.x, e.y);
      g.fillStyle = '#f2a14b'; g.fillRect(-52, -1400, 104, 1370);
      g.fillStyle = '#d27f2c'; for (let i = 1; i < 12; i++) { g.beginPath(); g.moveTo(-52, -60 - i * 82); g.lineTo(-8, -48 - i * 82); g.lineTo(-52, -36 - i * 82); g.moveTo(52, -80 - i * 82); g.lineTo(8, -68 - i * 82); g.lineTo(52, -56 - i * 82); g.fill(); }
      g.fillStyle = '#fff4e2'; g.beginPath(); g.ellipse(0, -10, 80, 68, 0, 0, TAU); g.fill();
      for (const x of [-54, -19, 19, 54]) { g.beginPath(); g.arc(x, 38 - Math.abs(x) * .28, 26, 0, TAU); g.fill(); }
      g.fillStyle = '#ff8fa3'; g.beginPath(); g.ellipse(0, -14, 35, 27, 0, 0, TAU); g.fill();
      for (const x of [-54, -19, 19, 54]) { g.beginPath(); g.arc(x, 36 - Math.abs(x) * .28, 12, 0, TAU); g.fill(); }
      base(); break;
    }
    case 'tornado':
      g.lineCap = 'round';
      for (let i = 0; i < 26; i++) { const h = i / 25, y = GROUND - h * (GROUND + 40), w = 14 + h * 100, a = e.t * 13 + i * .7; g.strokeStyle = i % 3 ? 'rgba(196,205,204,.5)' : 'rgba(110,122,126,.55)'; g.lineWidth = 9 + h * 12; g.beginPath(); g.ellipse(tornX(e, y), y, w, 7 + h * 13, 0, a, a + 4.2); g.stroke(); }
      break;
    case 'meteor': {
      const a = Math.atan2(e.ty - e.y, e.tx - e.x); g.strokeStyle = 'rgba(224,64,43,.85)'; g.lineWidth = 4; g.setLineDash([12, 9]); g.beginPath(); g.arc(e.tx, e.ty, 60, 0, TAU); g.stroke(); g.setLineDash([]);
      g.translate(e.x, e.y); g.rotate(a);
      for (const [l, w, c] of [[230, 44, '#ff7a2e'], [150, 32, '#ffd84d']]) { g.fillStyle = c; g.beginPath(); g.moveTo(0, -w); g.lineTo(-l * rnd(.85, 1.1), 0); g.lineTo(0, w); g.fill(); }
      g.rotate(e.t * 5); g.fillStyle = '#7a5442'; g.beginPath(); for (let i = 0; i < 9; i++) { const q = i / 9 * TAU, r = i % 2 ? 42 : 49; g.lineTo(Math.cos(q) * r, Math.sin(q) * r); } g.fill();
      g.fillStyle = '#523527'; for (const [x, y, r] of [[-14, -10, 10], [16, 6, 8], [-4, 20, 6]]) { g.beginPath(); g.arc(x, y, r, 0, TAU); g.fill(); } base(); break;
    }
  }
}
function drawTool(g) {
  const T = TOOLS[tool].id;
  if (G.hammer) {
    const h = G.hammer; g.save(); g.translate(h.x + 48, h.y + 34); g.rotate(-.1 + (1 - Math.min(1, h.t * 3)) * .9);
    g.fillStyle = '#b9793f'; g.fillRect(-44, -30, 78, 11); g.fillStyle = '#8d99a3'; g.fillRect(-64, -58, 28, 62); g.fillStyle = '#5f6b75'; g.fillRect(-64, -8, 28, 12); g.restore();
  }
  if (T === 'ball' && G.ball) {
    const b = G.ball; g.strokeStyle = '#3a3f45'; g.lineWidth = 4; g.beginPath(); g.moveTo(b.ax, -1500); g.lineTo(b.ax, b.ay); g.lineTo(b.x, b.y); g.stroke();
    g.fillStyle = '#ffd84d'; g.fillRect(b.ax - 11, b.ay - 9, 22, 18);
    g.fillStyle = '#4b535b'; g.beginPath(); g.arc(b.x, b.y, BR, 0, TAU); g.fill(); g.fillStyle = '#8d99a3'; g.beginPath(); g.arc(b.x - 9, b.y - 9, 7, 0, TAU); g.fill();
  }
  if (T === 'laser') {
    const u = ufo();
    if (G.laserOn) { g.lineCap = 'round'; for (const [w, c] of [[20, 'rgba(111,242,196,.35)'], [10, '#6ff2c4'], [4, '#fff']]) { g.strokeStyle = c; g.lineWidth = w * rnd(.8, 1.15); g.beginPath(); g.moveTo(u.x, u.y + 14); g.lineTo(ptr.x, ptr.y); g.stroke(); } }
    g.fillStyle = '#7fd4ff'; g.beginPath(); g.arc(u.x, u.y - 5, 25, Math.PI, TAU); g.fill();
    g.fillStyle = '#8d99a3'; g.beginPath(); g.ellipse(u.x, u.y, 58, 16, 0, 0, TAU); g.fill();
    for (let i = -2; i < 3; i++) { g.fillStyle = (Math.floor(G.t * 6) + i) % 2 ? '#ffd84d' : '#e0402b'; g.beginPath(); g.arc(u.x + i * 20, u.y + 3, 4, 0, TAU); g.fill(); }
    g.fillStyle = 'rgba(0,0,0,.5)'; g.fillRect(u.x - 40, u.y - 44, 80, 7); g.fillStyle = '#6ff2c4'; g.fillRect(u.x - 40, u.y - 44, 80 * Math.max(0, G.laserE), 7);
  } else if (T !== 'ball' && T !== 'quake' && !coarse) {
    const r = { hammer: 28, bomb: 88, chalk: 62, paw: 92, tornado: 40, meteor: 158 }[T];
    g.strokeStyle = toolCd[tool] > 0 ? 'rgba(255,255,255,.3)' : 'rgba(255,255,255,.85)'; g.lineWidth = 2.5; g.setLineDash([9, 7]); g.beginPath(); g.arc(ptr.x, ptr.y, r, 0, TAU); g.stroke(); g.setLineDash([]);
  }
}
let coarse = matchMedia('(pointer:coarse)').matches;

// ───────── HUD ─────────
let shown = {};
const put = (id, v) => { if (shown[id] !== v) { shown[id] = v; $(id).textContent = v; } };
function hud() {
  if (G.state === 'demo') return;
  put('score', G.score.toLocaleString());
  put('combo', G.streak > 9 ? `${G.streak} 연쇄${mult() > 1 ? ` ×${mult()}` : ''}` : '');
  put('time', free ? '자유' : String(Math.ceil(Math.max(0, G.time))));
  $('time').classList.toggle('hurry', !free && G.time < 10);
  const p = pct(); put('pct', `파괴율 ${p}%`); $('barFill').style.transform = `scaleX(${p / 100})`;
  toolEls.forEach((el, i) => {
    const id = TOOLS[i].id, full = TOOLS[i].cd * (free ? .12 : 1);
    const v = id === 'laser' && G.laserOn ? 1 - G.laserE : full ? toolCd[i] / full : 0;
    el.lastChild.style.transform = `scaleY(${clamp(v, 0, 1).toFixed(3)})`;
  });
}
const pct = () => Math.min(100, Math.floor(G.dead / (G.total * .985) * 100));

// ───────── 메뉴 ─────────
const toolEls = TOOLS.map((t, i) => {
  const b = document.createElement('button'); b.className = 'tool';
  b.innerHTML = `<kbd>${i + 1}</kbd><svg viewBox="0 0 32 32">${t.svg}</svg><span>${t.name}</span><div class="cd"></div>`;
  b.onclick = () => { snd.init(); snd.click(); pick(i); }; $('tools').append(b); return b;
});
let tipTimer = 0;
function tipHide() { $('tip').style.opacity = 0; }
function pick(i) {
  tool = i; toolEls.forEach((e, k) => { e.classList.toggle('on', k === i); e.setAttribute('aria-pressed', k === i); });
  $('tip').textContent = TOOLS[i].tip; $('tip').hidden = false; $('tip').style.opacity = 1; clearTimeout(tipTimer); tipTimer = setTimeout(tipHide, 2600);
}
let paused = false;
function screens(name) { for (const s of ['title', 'pause', 'result']) $(s).hidden = s !== name; }
function start(i) {
  snd.init(); stageIdx = i; free = $('freeMode').checked; paused = false; ptr.down = false; shown = {};
  screens(''); $('hud').hidden = false; $('tools').hidden = false; newGame(i); pick(0); snd.bell();
}
function home() { paused = false; screens('title'); $('hud').hidden = $('tools').hidden = $('tip').hidden = true; newGame(stageIdx, true); stageCards(); }
function setPause(p) { if (!G || G.state !== 'play') return; paused = p; ptr.down = false; screens(p ? 'pause' : ''); }
function stageCards() {
  $('stages').replaceChildren(...STAGES.map((s, i) => {
    const b = document.createElement('button'); b.className = 'stage';
    const c = mkCanvas(300, 150), a = buildSchool(s).art; const x0 = s.blocks[0].x * PX, w = Math.max(...s.blocks.map(b => b.x + b.w)) * PX - x0, z = Math.min(280 / w, .17);
    c.getContext('2d').drawImage(a, x0, 0, w, a.height, 150 - w * z / 2, 150 - a.height * z, w * z, a.height * z);
    const best = store.get('best' + i), n = document.createElement('b'), d = document.createElement('span');
    n.textContent = s.name; d.innerText = `${s.desc}, ${s.time}초${best ? `\n최고 ${best.toLocaleString()}점` : ''}`;
    b.append(c, n, d); b.onclick = () => start(i); return b;
  }));
}
function showResult() {
  G.state = 'result'; tipHide();
  const p = pct(), total = G.score + G.bonus;
  const [gr, note] = p >= 95 ? ['수', '남은 게 없네요. 완벽합니다.'] : p >= 80 ? ['우', '거의 다 부쉈어요. 조금만 더!'] : p >= 60 ? ['미', '절반은 넘겼어요. 1층부터 노려보세요.'] : p >= 40 ? ['양', '아직 수업이 가능한 상태입니다.'] : ['가', '학교가 너무 멀쩡해요.'];
  $('rSchool').textContent = G.st.name + (free ? ' (자유 모드)' : ''); $('rPct').textContent = p + '%'; $('rCombo').textContent = G.best.toLocaleString() + '칸';
  $('rBonus').textContent = '+' + G.bonus.toLocaleString(); $('rScore').textContent = total.toLocaleString() + '점'; $('grade').textContent = gr;
  let t = note;
  if (!free && total > store.get('best' + stageIdx)) { store.set('best' + stageIdx, total); t += ' 최고 기록!'; }
  $('rNote').textContent = t; $('rNext').hidden = stageIdx >= STAGES.length - 1;
  screens('result');
}
$('resumeBtn').onclick = () => setPause(false);
$('restartBtn').onclick = $('rAgain').onclick = () => start(stageIdx);
$('finishBtn').onclick = () => { setPause(false); endGame(false); };
$('homeBtn').onclick = $('rHome').onclick = home;
$('rNext').onclick = () => start(stageIdx + 1);
$('pauseBtn').onclick = () => setPause(true);
function muteIcon() { $('muteBtn').innerHTML = `<svg viewBox="0 0 24 24"><path d="M4 9v6h4l5 4V5L8 9z"/>${snd.muted ? '<path d="m17 9 5 6M22 9l-5 6"/>' : '<path d="M17 8.5a5 5 0 0 1 0 7M19.5 6a9 9 0 0 1 0 12"/>'}</svg>`; }
const toggleMute = () => { snd.muted = !snd.muted; store.set('mute', snd.muted ? 1 : 0); muteIcon(); };
$('muteBtn').onclick = toggleMute; muteIcon();

// ───────── 입력 ─────────
const move = e => { coarse = e.pointerType === 'touch'; ptr.x = clamp((e.clientX - OX) / S, -300, WW + 300); ptr.y = Math.min(GROUND - 4, (e.clientY - OY) / S); };
cv.addEventListener('pointerdown', e => { if (!G || G.state !== 'play' || paused || (e.pointerType === 'mouse' && e.button)) return; snd.init(); move(e); ptr.down = true; try { cv.setPointerCapture(e.pointerId); } catch { /* 합성 이벤트 */ } useTool(); });
cv.addEventListener('pointermove', move);
for (const n of ['pointerup', 'pointercancel']) addEventListener(n, () => { ptr.down = false; });
cv.addEventListener('contextmenu', e => e.preventDefault());
addEventListener('keydown', e => {
  if (e.repeat) return;
  if (e.key === 'Escape' || e.code === 'KeyP') setPause(!paused);
  if (e.code === 'KeyM') toggleMute();
  if (G?.state === 'play' && !paused && +e.key >= 1 && +e.key <= TOOLS.length) pick(+e.key - 1);
});
addEventListener('resize', resize);
document.addEventListener('visibilitychange', () => { if (document.hidden) setPause(true); });

// ───────── 루프 ─────────
const DT = 1 / 60; let last = 0, acc = 0;
function frame(now) {
  requestAnimationFrame(frame);
  const real = Math.min(.05, (now - last) / 1000); last = now;
  if (!paused) {
    G.slow = Math.max(0, G.slow - real); G.shake *= Math.exp(-real * 7); G.flash *= Math.exp(-real * 6);
    acc += real * (G.slow > 0 && !calm ? .4 : 1);
    while (acc >= DT) { step(DT); acc -= DT; }
  }
  draw(); hud();
}
(async () => {
  // 간판 글씨가 캔버스에 구워지므로 글꼴을 잠깐 기다린다 (오프라인이면 기본 글꼴)
  try { await Promise.race([document.fonts.load('20px "Black Han Sans"', '학교'), new Promise(r => setTimeout(r, 1500))]); } catch { /* 기본 글꼴 사용 */ }
  home(); last = performance.now(); requestAnimationFrame(frame);
})();
