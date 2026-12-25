// 효과음을 합성해서 assets/sfx에 저장한다: node tool/make_sounds.mjs
import { writeFileSync, mkdirSync } from 'node:fs';
const SR = 22050, TAU = Math.PI * 2;
const sfx = (sec) => new Float32Array(Math.ceil(sec * SR));
const env = (t, dur) => t < 0 || t > dur ? 0 : Math.min(1, t / .004) * Math.exp(-5 * t / dur) * Math.min(1, (dur - t) / .01);
function noise(b, { f0, f1, dur, vol, high = false, at = 0 }) {
  let l1 = 0, l2 = 0;
  for (let i = Math.floor(at * SR); i < b.length; i++) {
    const t = i / SR - at; if (t > dur) break;
    const a = 1 - Math.exp(-TAU * f0 * (f1 / f0) ** (t / dur) / SR), x = Math.random() * 2 - 1;
    l1 += a * (x - l1); l2 += a * (l1 - l2);
    b[i] += (high ? x - l1 : l2) * env(t, dur) * vol;
  }
}
function tone(b, { f0, f1 = f0, dur, vol, at = 0, tri = false }) {
  let p = 0;
  for (let i = Math.floor(at * SR); i < b.length; i++) {
    const t = i / SR - at; if (t > dur) break;
    p += f0 * (f1 / f0) ** (t / dur) / SR;
    b[i] += (tri ? 1 - 4 * Math.abs((p % 1) - .5) : Math.sin(TAU * p)) * env(t, dur) * vol;
  }
}
function save(name, b, peak) {
  let m = 0; for (const v of b) m = Math.max(m, Math.abs(v));
  const o = Buffer.alloc(44 + b.length * 2);
  o.write('RIFF', 0); o.writeUInt32LE(36 + b.length * 2, 4); o.write('WAVEfmt ', 8); o.writeUInt32LE(16, 16);
  o.writeUInt16LE(1, 20); o.writeUInt16LE(1, 22); o.writeUInt32LE(SR, 24); o.writeUInt32LE(SR * 2, 28);
  o.writeUInt16LE(2, 32); o.writeUInt16LE(16, 34); o.write('data', 36); o.writeUInt32LE(b.length * 2, 40);
  b.forEach((v, i) => o.writeInt16LE(Math.round(v / m * peak * 32767), 44 + i * 2));
  writeFileSync(`assets/sfx/${name}.wav`, o);
}
mkdirSync('assets/sfx', { recursive: true });
let b;
b = sfx(.2); noise(b, { f0: 2400, f1: 250, dur: .18, vol: 1 }); save('crack', b, .5);
b = sfx(.2); noise(b, { f0: 5000, f1: 3500, dur: .16, vol: .6, high: true }); tone(b, { f0: 3100, f1: 2000, dur: .12, vol: .3, tri: true }); save('glass', b, .32);
b = sfx(.6); noise(b, { f0: 1100, f1: 60, dur: .55, vol: 2 }); tone(b, { f0: 130, f1: 36, dur: .5, vol: .8 }); save('boom', b, .75);
b = sfx(1.2); noise(b, { f0: 1700, f1: 45, dur: 1.1, vol: 2.4 }); tone(b, { f0: 110, f1: 28, dur: 1, vol: 1 }); save('bigBoom', b, .95);
b = sfx(.5); noise(b, { f0: 320, f1: 70, dur: .48, vol: 1 }); save('rumble', b, .55);
b = sfx(.14); tone(b, { f0: 760, f1: 520, dur: .13, vol: 1, tri: true }); save('laser', b, .25);
b = sfx(.36); noise(b, { f0: 400, f1: 3000, dur: .34, vol: 1 }); save('whoosh', b, .4);
b = sfx(.6); tone(b, { f0: 520, f1: 900, dur: .2, vol: .7, tri: true }); tone(b, { f0: 900, f1: 430, dur: .42, vol: 1, at: .13, tri: true }); save('meow', b, .5);
b = sfx(2.3); [659, 523, 587, 392].forEach((f, i) => { tone(b, { f0: f, dur: 1.1, vol: 1, at: i * .38 }); tone(b, { f0: f * 2, dur: .6, vol: .25, at: i * .38 }); }); save('bell', b, .5);
b = sfx(.07); tone(b, { f0: 620, f1: 500, dur: .06, vol: 1, tri: true }); save('click', b, .35);
b = sfx(1.1); for (const [k, v] of [[1, 1], [1.5, .6], [2.02, .5]]) tone(b, { f0: 150 * k, f1: 62 * k, dur: 1, vol: v, tri: true }); noise(b, { f0: 900, f1: 180, dur: 1, vol: 2.2 }); save('roar', b, .7);
