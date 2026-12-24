// Every sound in the game, synthesised from scratch.  node tools/audio.mjs   (ffmpeg turns loops into ogg)
import fs from 'fs';
import { execFileSync } from 'child_process';
const SR = 44100, OUT = new URL('../assets/audio/', import.meta.url).pathname.replace(/^\/(\w:)/, '$1').replaceAll('%20', ' ');
let seed = 7;
const rnd = () => ((seed = (seed * 1664525 + 1013904223) >>> 0) / 4294967296);
const nz = () => rnd() * 2 - 1;
const buf = (s) => new Float32Array(Math.round(s * SR));
const TAU = Math.PI * 2;
function add(dst, src, at = 0, g = 1, wrap = false) {
  const o = Math.round(at * SR);
  for (let i = 0; i < src.length; i++) { let k = i + o; if (wrap) k %= dst.length; if (k < dst.length) dst[k] += src[i] * g; }
  return dst;
}
function biquad(x, type, f, q = 0.7) {
  const y = new Float32Array(x.length); let x1 = 0, x2 = 0, y1 = 0, y2 = 0;
  for (let i = 0; i < x.length; i++) {
    const w = TAU * Math.min(typeof f === 'function' ? f(i / SR) : f, SR * 0.45) / SR, a = Math.sin(w) / (2 * q), c = Math.cos(w);
    let b0, b1, b2; const a0 = 1 + a, a1 = -2 * c, a2 = 1 - a;
    if (type === 'lp') { b0 = (1 - c) / 2; b1 = 1 - c; b2 = b0; } else if (type === 'hp') { b0 = (1 + c) / 2; b1 = -(1 + c); b2 = b0; } else { b0 = a; b1 = 0; b2 = -a; }
    const v = (b0 * x[i] + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2) / a0;
    x2 = x1; x1 = x[i]; y2 = y1; y1 = v; y[i] = v;
  }
  return y;
}
const tone = (d, f, dec, g = 1, ph = 0) => { const b = buf(d); let p = ph; for (let i = 0; i < b.length; i++) { const t = i / SR; p += TAU * (typeof f === 'function' ? f(t) : f) / SR; b[i] = Math.sin(p) * Math.exp(-t / dec) * g * Math.min(1, t * 2000); } return b; };
const noise = (d, dec, g = 1, att = 0) => { const b = buf(d); for (let i = 0; i < b.length; i++) { const t = i / SR; b[i] = nz() * g * Math.exp(-t / dec) * (att ? Math.min(1, t / att) : 1); } return b; };
const mixb = (d, ...p) => { const b = buf(d); for (const [s, at = 0, g = 1] of p) add(b, s, at, g); return b; };
const sat = (b, k) => b.map((x) => Math.tanh(x * k) / Math.tanh(k));
function room(b, wet = 0.2, len = 0.35, bright = 3500) {   // cheap rooftop slap + tail
  const o = new Float32Array(b.length + Math.round(len * SR)); o.set(b);
  const tail = biquad(b, 'lp', bright);
  for (const [t, g] of [[0.011, .5], [0.019, .42], [0.031, .36], [0.047, .30], [0.071, .22], [0.103, .16], [0.149, .10], [0.211, .06], [0.287, .035]]) if (t < len) add(o, tail, t, g * wet * (rnd() > .5 ? 1 : -1));
  return o;
}
function save(name, b, peak = 0.9, loop = false) {
  let m = 1e-6; for (const x of b) m = Math.max(m, Math.abs(x));
  const n = b.length, d = Buffer.alloc(44 + n * 2);
  d.write('RIFF', 0); d.writeUInt32LE(36 + n * 2, 4); d.write('WAVEfmt ', 8); d.writeUInt32LE(16, 16); d.writeUInt16LE(1, 20); d.writeUInt16LE(1, 22);
  d.writeUInt32LE(SR, 24); d.writeUInt32LE(SR * 2, 28); d.writeUInt16LE(2, 32); d.writeUInt16LE(16, 34); d.write('data', 36); d.writeUInt32LE(n * 2, 40);
  for (let i = 0; i < n; i++) { const f = loop ? 1 : Math.min(1, (n - i) / 200); d.writeInt16LE(Math.round(b[i] / m * peak * 32767 * f), 44 + i * 2); }
  fs.writeFileSync(OUT + name + '.wav', d);
  if (loop) { execFileSync('ffmpeg', ['-y', '-loglevel', 'error', '-i', OUT + name + '.wav', '-c:a', 'libvorbis', '-q:a', '5', OUT + name + '.ogg']); fs.unlinkSync(OUT + name + '.wav'); }
}
// ---------------------------------------------------------------- ball and court
for (let v = 0; v < 3; v++) {
  const k = 1 + (v - 1) * 0.06;
  save('hit_soft' + v, room(mixb(.12, [tone(.12, 430 * k, .022, .8)], [tone(.12, 910 * k, .012, .4)], [tone(.12, 1720 * k, .006, .25)], [biquad(noise(.03, .004), 'bp', 1900, .8), 0, .9]), .12), .75);
  save('hit_mid' + v, room(sat(mixb(.2, [tone(.2, (t) => 95 * k + 190 * Math.exp(-t * 60), .05, 1)], [tone(.15, 395 * k, .026, .75)], [tone(.12, 860 * k, .014, .5)], [biquad(noise(.05, .006), 'bp', 2300, .7), 0, 1.1]), 1.6), .16), .85);
  save('hit_hard' + v, room(sat(mixb(.45, [tone(.45, (t) => 48 * k + 210 * Math.exp(-t * 45), .12, 1.5)], [tone(.2, 340 * k, .035, .8)], [tone(.15, 1240 * k, .012, .5)], [biquad(noise(.12, .013), 'bp', 2700, .5), 0, 1.9], [biquad(noise(.3, .06), 'lp', 900), .004, .7]), 2.6), .30, .45), .97);
  save('bounce' + v, room(mixb(.1, [tone(.1, (t) => 170 * k + 160 * Math.exp(-t * 90), .020, 1)], [biquad(noise(.05, .008), 'bp', 1100 * k, .8), 0, .6]), .08), .6);
  save('glass' + v, room(mixb(.5, [tone(.5, 262 * k, .07, .9)], [tone(.5, 713 * k, .06, .5)], [tone(.5, 1187 * k, .05, .35)], [tone(.5, 2390 * k, .03, .2)], [biquad(noise(.06, .006), 'bp', 3100, .8), 0, .9], [tone(.3, 118, .05, .8)]), .22), .85);
  const ms = buf(.7); for (let i = 0; i < 26; i++) { const t = (rnd() ** 2) * .42; add(ms, tone(.12, 1300 + rnd() * 4200, .012 + rnd() * .03, .5), t, Math.exp(-t * 6) * (rnd() * .8 + .2)); }
  add(ms, biquad(noise(.5, .08), 'bp', 3300, .7), 0, .6); add(ms, tone(.3, 145 * k, .05, 1), 0, .9);
  save('mesh' + v, room(ms, .15), .75);
  save('step' + v, biquad(mixb(.09, [noise(.09, .014)], [tone(.09, 120 * k, .02, .9)]), 'lp', 1500 + v * 250), .4);
  const f0 = 1500 + v * 330; save('squeak' + v, tone(.1, (t) => f0 + 700 * Math.sin(t * 60) + 60 * Math.sin(t * 2200), .03, 1), .22);
}
save('net', biquad(mixb(.3, [noise(.3, .05)], [tone(.3, 90, .06, 1.2)]), 'lp', 700), .7);
save('cord', room(mixb(.4, [tone(.4, (t) => 210 - 40 * t, .09, 1)], [tone(.4, 423, .05, .5)], [biquad(noise(.1, .02), 'bp', 1500, .8), 0, .8]), .1), .7);
save('perfect', room(mixb(.7, [tone(.7, 1568, .16, .6)], [tone(.7, 2349, .13, .45)], [tone(.7, 3136, .08, .3)], [tone(.5, 4699, .04, .2)]), .35, .5, 7000), .5);
const wh = (d, a, b, q) => biquad(buf(d).map((_, i, s) => nz() * Math.sin(Math.PI * Math.min(1, i / s.length)) ** 1.5), 'bp', (t) => a + (b - a) * Math.sin(Math.PI * t / d * .8), q);
save('whoosh', wh(.2, 500, 2600, 1.1), .55); save('whoosh_big', wh(.34, 260, 1900, .9), .8); save('dash', wh(.24, 300, 1200, .8), .5);
save('slowmo_in', biquad(sat(mixb(.9, [tone(.9, (t) => 190 - 150 * t, .5, 1)], [wh(.8, 2400, 300, 1), 0, 1.3]), 1.4), 'lp', 3000), .7);
save('splat', mixb(.3, [biquad(noise(.25, .05), 'lp', (t) => 2600 * Math.exp(-t * 14) + 200, 2)], [tone(.2, (t) => 260 * Math.exp(-t * 16) + 60, .06, .9)]), .7);
// ---------------------------------------------------------------- voices: glottal pulse through vowel formants
const V = { uh: [620, 1190, 2550], ah: [760, 1220, 2600], eh: [560, 1820, 2560], oo: [340, 860, 2300], oh: [470, 900, 2450], ee: [300, 2240, 2950] };
function voice(d, f0, vow, amp, breath = .06, to = null) {
  const src = buf(d); let p = rnd();
  for (let i = 0; i < src.length; i++) { const t = i / SR, f = f0(t) * (1 + .012 * Math.sin(t * 37)); p = (p + f / SR) % 1; src[i] = ((p < .42 ? Math.sin(p / .42 * Math.PI) ** 2 : 0) - .21 + nz() * breath) * amp(t / d); }
  const o = buf(d), A = V[vow], B = V[to || vow];
  for (let k = 0; k < 3; k++) add(o, biquad(src, 'bp', (t) => A[k] + (B[k] - A[k]) * t / d, [6, 9, 10][k]), 0, [1, .6, .28][k] * 3);
  return o;
}
const hump = (a, r) => (x) => Math.min(1, x / a) * Math.min(1, (1 - x) / r);
save('grunt0', sat(voice(.24, (t) => 165 + 60 * Math.sin(t * 13), 'uh', hump(.08, .6), .14), 1.5), .7);
save('grunt1', sat(voice(.32, (t) => 190 + 90 * Math.exp(-t * 9), 'ah', hump(.05, .7), .18, 'uh'), 1.8), .8);
save('grunt2', sat(voice(.42, (t) => 175 + 120 * Math.sin(Math.min(1, t * 5) * Math.PI * .55), 'eh', hump(.06, .6), .16, 'ah'), 2), .85);
save('yell_vamos', room(sat(mixb(.95, [voice(.38, (t) => 210 + 130 * t, 'ah', hump(.08, .25), .08)], [voice(.55, (t) => 270 - 90 * t, 'oh', hump(.07, .55), .08), .36, 1.1]), 1.8), .2), .85);
const laugh = buf(1.1); for (let i = 0; i < 5; i++) add(laugh, voice(.15, (t) => 250 - i * 17 - t * 160, i % 2 ? 'eh' : 'ah', hump(.1, .6), .25), i * .185, 1 - i * .1); save('laugh', laugh, .75);
save('yawn', voice(1.5, (t) => 130 + 120 * Math.sin(Math.min(1, t / 1.4) * Math.PI), 'oh', hump(.3, .5), .12, 'ah'), .6);
save('kiss', mixb(.5, [voice(.2, () => 180, 'oo', hump(.4, .3), .2), 0, .4], [biquad(noise(.05, .008), 'bp', 2700, 2), .22, 2.2], [tone(.06, (t) => 1400 + 9000 * t, .02, .7), .22]), .6);
save('hey', sat(voice(.36, (t) => 230 + 110 * Math.sin(t * 9), 'eh', hump(.08, .5), .08, 'ee'), 1.4), .7);
const clap1 = () => biquad(mixb(.09, [noise(.09, .010)], [noise(.02, .003), .009, .8]), 'bp', 1050 + rnd() * 900, .9);
save('clap', room(clap1(), .3), .8);
// ---------------------------------------------------------------- crowd
function choir(d, n, f, vow, env, to, br = .25) { const b = buf(d); for (let i = 0; i < n; i++) { const k = .62 + rnd() * 1.25, o = rnd() * .12; add(b, voice(d - .15, (t) => f(t) * k, vow, env, br, to), o, .5 + rnd() * .6); } return b; }
save('ooh', room(choir(1.5, 26, (t) => 205 + 85 * Math.sin(Math.min(1, t / 1.1) * Math.PI), 'oh', hump(.22, .55), 'oo'), .35, .5), .85);
save('aww', room(choir(1.5, 24, (t) => 245 - 70 * t, 'ah', hump(.12, .6), 'oh'), .35, .5), .75);
function cheer(d, n, claps) { const b = choir(d, n, (t) => 260 + 90 * Math.min(1, t * 3) + 14 * Math.sin(t * 21), 'eh', hump(.10, .65), 'ah', .5); add(b, biquad(noise(d, d * .5, 1, .1), 'bp', 1500, .5), 0, 1.3);
  for (let i = 0; i < claps; i++) { const t = rnd() ** .9 * (d - .1); add(b, clap1(), t, (1 - t / d) * (1.2 + rnd() * 2)); } for (let i = 0; i < 3; i++) add(b, tone(.5, (t) => 1900 + 900 * Math.sin(t * 7) * (rnd() > .5 ? 1 : .9), .25, .22), rnd() * d * .6); return room(b, .4, .6); }
save('cheer_small', cheer(1.7, 14, 60), .75); save('cheer_big', cheer(3.4, 34, 240), .95);
const amb = buf(12);
for (let i = 0; i < 90; i++) { const d = .3 + rnd() * 1.2, f = 95 + rnd() * 170, a = ['ah', 'eh', 'oh', 'uh', 'ee', 'oo'][rnd() * 6 | 0], c = ['ah', 'eh', 'oh', 'uh', 'ee', 'oo'][rnd() * 6 | 0]; add(amb, voice(d, (t) => f * (1 + .15 * Math.sin(t * 5 + i)), a, (x) => hump(.15, .3)(x) * (.5 + .5 * Math.sin(x * d * 22) ** 2), .12, c), rnd() * 12, .1 + rnd() * .35, true); }
const wind = biquad(noise(12, 1e9), 'lp', 380); for (let i = 0; i < wind.length; i++) wind[i] *= .55 + .25 * Math.sin(TAU * i / wind.length * 3);
add(amb, wind, 0, 1.1); for (let i = 0; i < 14; i++) add(amb, tone(.25, 2300 + rnd() * 2400, .05, .16), rnd() * 11.5, 1, true);   // glasses at the bar
save('crowd', biquad(amb, 'lp', 4200), .6, true);
// ---------------------------------------------------------------- interface and stingers
save('ui_move', tone(.05, 880, .014, 1), .25); save('ui_ok', mixb(.18, [tone(.1, 660, .03, 1)], [tone(.12, 990, .04, 1), .05]), .4); save('ui_back', mixb(.18, [tone(.1, 660, .03, 1)], [tone(.12, 440, .05, 1), .05]), .35);
save('beep', tone(.12, 1040, .05, 1), .35);
function pluck(f, d, br = .5, damp = .996) { const N = Math.round(SR / f), l = new Float32Array(N); for (let i = 0; i < N; i++) l[i] = nz() * (1 - br) + (i < N * .13 ? 1 : -.15) * br; const b = buf(d); let k = 0, z = 0; for (let i = 0; i < b.length; i++) { const v = l[k]; b[i] = v; z = (v + l[(k + 1) % N]) * .5 * damp; l[k] = z; k = (k + 1) % N; } return biquad(b, 'bp', 1200, .3); }
const st = (n) => 146.83 * 2 ** (n / 12), HJ = [0, 1, 4, 5, 7, 8, 10, 12, 13, 16, 17, 19];
const arp = (ns, dt, d) => { const b = buf(ns.length * dt + d); ns.forEach((n, i) => { add(b, pluck(st(n), d, .5, .997), i * dt, 1); add(b, pluck(st(n + 12), d * .7, .4, .995), i * dt + .008, .4); }); return room(b, .3, .4); };
save('point_win', arp([12, 16, 19], .075, .5), .6); save('point_lose', arp([8, 5, 1], .11, .5), .5); save('game_win', arp([7, 12, 16, 19, 24], .08, .8), .7); save('match_win', arp([0, 7, 12, 16, 12, 19, 24, 28, 31], .11, 1.4), .8);
// ---------------------------------------------------------------- music: rooftop house on a maqsum groove, D hijaz
const BPM = 112, S16 = 60 / BPM / 4, BARS = 16, music = buf(BARS * 16 * S16);
const dum = tone(.4, (t) => 72 + 70 * Math.exp(-t * 40), .13, 1.2), tek = mixb(.12, [biquad(noise(.12, .018), 'bp', 2700, 1.2), 0, 2.2], [tone(.1, 720, .014, .5)]), ka = biquad(noise(.06, .010), 'bp', 3600, 1.4);
const kick = sat(tone(.3, (t) => 46 + 130 * Math.exp(-t * 38), .11, 1.5), 1.6), hat = biquad(noise(.05, .012), 'hp', 7500), oh = biquad(noise(.2, .06), 'hp', 6500), clapm = room(clap1(), .4);
const lead = [[0, 12], [3, 13], [6, 12], [8, 8], [10, 7], [12, 8], [14, 5], null, [0, 7], [3, 8], [6, 7], [8, 5], [10, 4], [12, 1], [14, 0]];
const roots = [0, 0, 1, 0, 0, 0, 8, 7], M = (s, at, g) => add(music, s, at, g, true);
for (let b = 0; b < BARS; b++) {
  const t0 = b * 16 * S16, full = b >= 4, r = roots[b % 8];
  for (const [p, s, g] of [[0, dum, .8], [2, tek, .30], [6, tek, .34], [8, dum, .7], [12, tek, .36], [3, ka, .18], [5, ka, .14], [10, ka, .2], [11, ka, .14], [14, ka, .22], [15, ka, .18]]) M(s, t0 + p * S16 + (p % 2 ? .008 : 0), g);
  if (full) for (let q = 0; q < 4; q++) { M(kick, t0 + q * 4 * S16, .75); M(oh, t0 + (q * 4 + 2) * S16, .13); if (q % 2) M(clapm, t0 + q * 4 * S16, .35); }
  for (let i = 0; i < 16; i++) M(hat, t0 + i * S16, .05 + (i % 4 === 2 ? .05 : 0));
  for (const [p, n, l] of [[0, 0, 3], [3, 0, 2], [6, 12, 1], [8, 0, 2], [11, 7, 2], [14, 10, 2]]) { const f = st(r + n - 24), d = l * S16 * .95, x = buf(d); let ph = 0; for (let i = 0; i < x.length; i++) { ph = (ph + f / SR) % 1; x[i] = (ph * 2 - 1) * Math.min(1, i / 90) * Math.min(1, (x.length - i) / 400); } if (full) M(biquad(x, 'lp', (t) => 180 + 700 * Math.exp(-t * 11), 1.6), t0 + p * S16, .55); }
  for (const n of [0, 4, 7]) { const f = st(r + n), d = 16 * S16, x = buf(d); for (let i = 0; i < x.length; i++) { const t = i / SR; x[i] = (Math.sin(TAU * f * t) + .5 * Math.sin(TAU * f * 2.003 * t) + .3 * Math.sin(TAU * f * .998 * t)) * Math.sin(Math.PI * i / x.length) ** .7; } M(biquad(x, 'lp', 1100), t0, .045); }
  if (b % 4 !== 3 || b > 12) { const half = lead.slice(b % 2 ? 8 : 0, b % 2 ? 15 : 7); for (const e of half) if (e) { const n = pluck(st(e[1] + (b >= 8 && b < 12 ? 12 : 0)), .7, .55, .9965); M(n, t0 + e[0] * S16, .5); M(n, t0 + (e[0] + 3) * S16, .13); } }
}
save('music', sat(music, 1.1), .8, true);
console.log('sounds:', fs.readdirSync(OUT).filter((f) => /wav|ogg/.test(f) && !/import/.test(f)).length);
