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
function saveOgg(name, L, R, peak = 0.9) {
  let m = 1e-6; for (let i = 0; i < L.length; i++) m = Math.max(m, Math.abs(L[i]), Math.abs(R[i]));
  const d = Buffer.alloc(L.length * 4);
  for (let i = 0; i < L.length; i++) { d.writeInt16LE(Math.round(L[i] / m * peak * 32767), i * 4); d.writeInt16LE(Math.round(R[i] / m * peak * 32767), i * 4 + 2); }
  execFileSync('ffmpeg', ['-y', '-loglevel', 'error', '-f', 's16le', '-ar', SR, '-ac', '2', '-i', '-', '-c:a', 'libvorbis', '-q:a', '5', OUT + name + '.ogg'], { input: d });
}
function reverb(x, fb = 0.80, damp = 0.35, spread = 0) {      // eight damped combs into four all-passes
  const o = new Float32Array(x.length);
  for (const n0 of [1116, 1188, 1277, 1356, 1422, 1491, 1557, 1617]) { const n = n0 + spread, l = new Float32Array(n); let k = 0, z = 0; for (let i = 0; i < x.length; i++) { const v = l[k]; z = v * (1 - damp) + z * damp; l[k] = x[i] * 0.03 + z * fb; o[i] += v; k = (k + 1) % n; } }
  for (const n0 of [556, 441, 341, 225]) { const n = n0 + spread, l = new Float32Array(n); let k = 0; for (let i = 0; i < x.length; i++) { const v = l[k], y = v - o[i]; l[k] = o[i] + v * 0.5; o[i] = y; k = (k + 1) % n; } }
  return o;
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
// ---------------------------------------------------------------- crowd: single people, each somewhere in the stands
const place = (S, b, at, g) => { const p = rnd(); add(S[0], b, at, g * Math.cos(p * Math.PI / 2)); add(S[1], b, at + (p - .5) * .0008, g * Math.sin(p * Math.PI / 2)); };
const stands = (d) => [buf(d), buf(d)];
function claps(S, d, n, from = 0, g = 1) {          // everyone keeps their own beat and stops when they have had enough
  for (let i = 0; i < n; i++) {
    const near = .15 + rnd() ** 2 * .85, gap = 1 / (3.3 + rnd() * 1.7), f = 750 + rnd() * 1100, stop = from + (d - from) * (.35 + rnd() * .55);
    const hand = biquad(biquad(mixb(.05, [noise(.05, .0045 + rnd() * .004)], [noise(.012, .002), .003 + rnd() * .004, .6]), 'bp', f, .8), 'lp', 2200 + near * 4200);
    for (let t = from + rnd() * .45; t < stop; t += gap * (.93 + rnd() * .14)) place(S, hand, t, g * near * (.7 + rnd() * .3) * Math.min(1, (stop - t) * 2.2));
  }
}
function shouts(S, d, n, o) {
  for (let i = 0; i < n; i++) {
    const v = o.vow[rnd() * o.vow.length | 0], len = o.len * (.6 + rnd() * .7), t0 = rnd() ** 1.5 * o.late, f = o.f * (rnd() < .45 ? 1.55 : 1) * (.80 + rnd() * .42), w = rnd() * 6, near = .25 + rnd() ** 2 * .75;
    const b = voice(len, (t) => f * (1 + o.bend(t / len)) * (1 + .018 * Math.sin(t * (24 + w) + w)), v[0], hump(o.att, .62), o.breath, v[1]);
    place(S, biquad(b, 'lp', 1300 + near * 2600), t0, near * o.g);
  }
}
function finish(name, S, wet, peak) { const o = S.map((b, k) => { const x = new Float32Array(b.length + Math.round(.7 * SR)); x.set(b); const r = reverb(biquad(x, 'hp', 220), .78, .45, k * 23); return biquad(x.map((v, i) => v + r[i] * wet), 'hp', 180); }); for (const x of o) for (let i = 0; i < x.length; i++) x[i] *= Math.min(1, (x.length - i) / (.35 * SR)); saveOgg(name, o[0], o[1], peak); }
for (let v = 0; v < 3; v++) {
  let S = stands(2.3); claps(S, 2.3, 34 + v * 6); finish('applause' + v, S, .9, .8);
  S = stands(1.5); shouts(S, 1.5, 60, { vow: [['oh', 'oo'], ['oh', 'oh'], ['oo', 'oo']], len: .95, late: .13, f: 165, bend: (x) => .20 * Math.sin(Math.min(1, x * 1.4) * Math.PI) - .10 * x, att: .20, breath: .55, g: 1 }); finish('ooh' + v, S, 1.2, .8);
  S = stands(3.9); claps(S, 3.9, 120, .12, .9);
  shouts(S, 3.9, 95, { vow: [['eh', 'ah'], ['ah', 'ah'], ['oo', 'oo'], ['oh', 'ah']], len: 1.5, late: .9, f: 215, bend: (x) => .30 * Math.min(1, x * 5) - .22 * x, att: .10, breath: .75, g: .55 }); finish('roar' + v, S, 1.3, .9);
}
// ---------------------------------------------------------------- interface and stingers
save('ui_move', tone(.05, 880, .014, 1), .25); save('ui_ok', mixb(.18, [tone(.1, 660, .03, 1)], [tone(.12, 990, .04, 1), .05]), .4); save('ui_back', mixb(.18, [tone(.1, 660, .03, 1)], [tone(.12, 440, .05, 1), .05]), .35);
save('beep', tone(.12, 1040, .05, 1), .35);
function pluck(f, d, br = .5, damp = .996) { const N = Math.round(SR / f), l = new Float32Array(N); for (let i = 0; i < N; i++) l[i] = nz() * (1 - br) + (i < N * .13 ? 1 : -.15) * br; const b = buf(d); let k = 0, z = 0; for (let i = 0; i < b.length; i++) { const v = l[k]; b[i] = v; z = (v + l[(k + 1) % N]) * .5 * damp; l[k] = z; k = (k + 1) % N; } return biquad(b, 'bp', 1200, .3); }
const st = (n) => 146.83 * 2 ** (n / 12);
const arp = (ns, dt, d) => { const b = buf(ns.length * dt + d); ns.forEach((n, i) => { add(b, pluck(st(n), d, .5, .997), i * dt, 1); add(b, pluck(st(n + 12), d * .7, .4, .995), i * dt + .008, .4); }); return room(b, .3, .4); };
save('point_win', arp([12, 16, 19], .075, .5), .6); save('point_lose', arp([7, 3, 0], .11, .5), .5); save('game_win', arp([7, 12, 16, 19, 24], .08, .8), .7); save('match_win', arp([0, 7, 12, 16, 12, 19, 24, 28, 31], .11, 1.4), .8);
// ---------------------------------------------------------------- music: 128 bpm, A minor, straight for the final
const BPM = 128, S16 = 60 / BPM / 4, BARS = 40, N = Math.round(BARS * 16 * S16 * SR), D = N / SR;
const bus = () => [new Float32Array(N), new Float32Array(N)];
const dry = bus(), pump = bus(), send = bus();                     // drums; everything the kick ducks; what goes to the hall
const hz = (m) => 440 * 2 ** ((m - 69) / 12);
const at = (bar, s16) => (bar * 16 + s16) * S16;
const mono = (B, b, t, g, pan = 0) => { add(B[0], b, t, g * Math.min(1, 1 - pan), true); add(B[1], b, t, g * Math.min(1, 1 + pan), true); };
const duo = (B, p, t, g) => { add(B[0], p[0], t, g, true); add(B[1], p[1], t, g, true); };
const blep = (t, dt) => t < dt ? (t /= dt, t + t - t * t - 1) : t > 1 - dt ? (t = (t - 1) / dt, t * t + t + t + 1) : 0;
function saws(ms, d, o) {                                            // detuned saws, wide, through a closing filter
  const L = buf(d + .02), R = buf(d + .02), n = o.n || 5;
  for (const m of ms) for (let k = 0; k < n; k++) {
    const x = n > 1 ? k / (n - 1) * 2 - 1 : 0, inc = hz(m) * 2 ** (x * (o.det ?? .13) / 12) / SR, a = .5 - .42 * x, b = .5 + .42 * x; let p = rnd();
    for (let i = 0; i < L.length; i++) { p += inc; if (p >= 1) p -= 1; let y = p * 2 - 1 - blep(p, inc); if (o.sq) { const q = (p + .5) % 1; y = (y - (q * 2 - 1 - blep(q, inc))) * .7; } L[i] += y * a; R[i] += y * b; }
  }
  const env = (i) => { const t = i / SR; return Math.min(1, t / (o.att || .003)) * Math.min(1, Math.max(0, d - t) / (o.rel || .02)) * ((o.sus ?? 1) + (1 - (o.sus ?? 1)) * Math.exp(-t / (o.dec || .1))); };
  return [L, R].map((b) => { const y = biquad(b, 'lp', o.cut, o.q || .8); for (let i = 0; i < y.length; i++) y[i] *= env(i) / ms.length / Math.sqrt(n); return y; });
}
const memo = {}, once = (k, f) => memo[k] ||= f();
const kick = sat(mixb(.32, [tone(.32, (t) => 47 + 165 * Math.exp(-t * 34), .13, 1.4)], [biquad(noise(.02, .003), 'hp', 2500), 0, .5]), 2.0);
const snare = room(sat(mixb(.24, [tone(.2, (t) => 185 + 90 * Math.exp(-t * 60), .05, .9)], [biquad(noise(.24, .055), 'bp', 2600, .5), 0, 1.7], [biquad(noise(.24, .035), 'hp', 6000), 0, .5]), 1.5), .25);
const snap_ = room(mixb(.2, [biquad(noise(.03, .006), 'bp', 1500, .8), 0, 1.2], [biquad(noise(.03, .006), 'bp', 1500, .8), .011, 1.2], [biquad(noise(.18, .045), 'bp', 1700, .7), .022, 1.6]), .4);
const hat = biquad(noise(.05, .011), 'hp', 8000), open = biquad(noise(.22, .07), 'hp', 7000), crash = biquad(noise(2.2, .55), 'hp', 4500), tom = (f) => sat(tone(.28, (t) => f * (1 + .6 * Math.exp(-t * 30)), .09, 1.2), 1.5);
// Am F C G; the last time round F G Am C
const CH = { Am: [57, 60, 64, 69], F: [53, 60, 65, 69], C: [55, 60, 64, 72], G: [55, 59, 62, 67] }, ROOT = { Am: 33, F: 29, C: 36, G: 31 };
const chord = (b) => (b >= 32 ? ['F', 'G', 'Am', 'C'] : ['Am', 'F', 'C', 'G'])[b % 4];
const HOOK = [[[0, 76], [3, 76], [6, 74], [8, 72], [11, 74], [14, 76]], [[0, 72], [3, 72], [6, 74], [8, 72], [11, 69], [14, 67]], [[0, 79], [3, 79], [6, 76], [8, 74], [11, 76], [14, 72]], [[0, 74], [3, 74], [6, 76], [8, 74], [10, 71], [12, 71], [13, 72], [14, 74]]];
const HOOK2 = [[[0, 81], [3, 79], [6, 76], [8, 77], [11, 76], [14, 72]], [[0, 79], [3, 79], [6, 81], [8, 79], [11, 74], [14, 71]], [[0, 84], [3, 83], [6, 81], [8, 79], [11, 76], [14, 79]], [[0, 76], [2, 79], [4, 84], [8, 83], [10, 79], [12, 76], [14, 79]]];
for (let b = 0; b < BARS; b++) {
  const intro = b < 8, drop1 = b >= 8 && b < 16, brk = b >= 16 && b < 24, drop2 = b >= 24, rise = b >= 20 && b < 24, c = chord(b), hot = drop1 || drop2, last = b % 8 === 7;
  // drums
  if (!brk) for (let q = 0; q < 4; q++) { if (!(last && q === 3)) mono(dry, kick, at(b, q * 4), .85); if (q % 2) { mono(dry, snare, at(b, q * 4), hot ? .42 : .22); mono(dry, snap_, at(b, q * 4), .60); } mono(dry, open, at(b, q * 4 + 2), hot ? .40 : .28, .15); }
  if (!brk || rise) for (let i = 0; i < 16; i++) if (hot || i % 2 === 0 || b >= 4) mono(dry, hat, at(b, i) + (i % 2 ? .006 : 0), [.34, .15, .25, .18][i % 4], i % 2 ? .45 : -.35);
  if (b === 0 || b === 8 || b === 24 || b === 32) { mono(dry, crash, at(b, 0), .50); }
  if (last && !brk) [[12, 210], [13, 180], [14, 150], [15, 118]].forEach(([p, f]) => mono(dry, tom(f), at(b, p), .55, (p - 13.5) * .3));
  if (rise) { const step = b < 22 ? 4 : b < 23 ? 2 : 1; for (let i = 0; i < (b === 23 ? 14 : 16); i += step) mono(dry, snare, at(b, i), .10 + .30 * ((b - 20) * 16 + i) / 64); }
  // bass: driving off-beats with an octave jump
  if (!brk) for (const [p, up, l] of hot ? [[2, 0, 1.6], [3, 12, .8], [6, 0, 1.6], [7, 12, .8], [10, 0, 1.6], [11, 12, .8], [14, 0, 1], [15, 12, .9]] : [[2, 0, 1.7], [6, 0, 1.7], [10, 0, 1.7], [14, 12, 1.5]]) {
    const m = ROOT[c] + up + 12, d = l * S16;
    duo(pump, once('b' + m + l + hot, () => saws([m], d, { n: 3, det: .10, cut: (t) => (hot ? 420 : 260) + (hot ? 1900 : 900) * Math.exp(-t * 16), q: 1.5, rel: .012 })), at(b, p), .50);
    mono(pump, once('s' + m + l, () => tone(d, hz(Math.min(m, ROOT[c] + 12)), 1, 1).map((x, i, a) => x * Math.min(1, (a.length - i) / 500))), at(b, p), .26);
  }
  // chords: stabs in the drops, a long opening pad in the break
  if (hot) for (const [p, l] of [[0, 2.4], [3, 2.4], [6, 1.6], [8, 2.4], [11, 2.4], [14, 1.6]]) { const s = once('c' + c + l, () => saws([...CH[c], CH[c][3] + 12 > 81 ? CH[c][1] + 12 : CH[c][3] + 12], l * S16, { n: 7, det: .20, cut: (t) => 1500 + 5200 * Math.exp(-t * 9), sus: .55, dec: .12, rel: .03 })); duo(pump, s, at(b, p), 1.25); duo(send, s, at(b, p), .30); }
  if (brk) { const s = saws(CH[c].concat(CH[c][1] + 12), 16 * S16, { n: 7, det: .22, att: .05, rel: .12, cut: (t) => 500 + 380 * (b - 16) + (rise ? 260 * t : 0) }); duo(pump, s, at(b, 0), .62); duo(send, s, at(b, 0), .30); }
  // plucked sixteenths keep it running
  if (!drop1) for (let i = 0; i < 16; i++) { const m = [...CH[c], ...CH[c].map((x) => x + 12)][[0, 2, 4, 6, 3, 5, 7, 5, 2, 4, 6, 7, 5, 3, 6, 4][i]] + 12, k = drop2 ? .17 : .34, open_ = Math.min(1, (b % 24 % 16 + i / 16) / 8); const s = once('p' + m + (intro || brk ? Math.floor(open_ * 6) : 9), () => saws([m], .16, { n: 3, det: .12, cut: (t) => (900 + 4600 * (intro || brk ? open_ : .6)) * Math.exp(-t * 14) + 300, sus: 0, dec: .06, q: 1.4 })); const w = i % 2 ? .75 : -.75; mono(pump, s[0], at(b, i), k * 1.6, w * .7); mono(send, s[1], at(b, i), k * .55, -w * .7); }
  // the tune
  if (hot || (brk && b >= 18)) {
    const line = (b >= 32 ? HOOK2 : HOOK)[b % 4], g = brk ? .42 : .74;
    line.forEach(([p, m], k) => { const l = Math.min(2.6, (line[k + 1]?.[0] ?? 16) - p) * S16, s = once('l' + m + l.toFixed(3) + brk, () => saws(drop2 ? [m, m + 12] : [m], l, { n: 5, det: .11, sq: 1, cut: (t) => brk ? 1800 : 3200 + 4200 * Math.exp(-t * 12), sus: .7, dec: .1, rel: .03 })); duo(pump, s, at(b, p), g); duo(send, s, at(b, p), g * .55); mono(pump, s[0], at(b, p + 3), g * .24, -.8); mono(pump, s[1], at(b, p + 6), g * .13, .8); });
  }
}
{ // riser into the drop, and a downward one out of it
  const up = biquad(noise(4 * 16 * S16, 1e9), 'bp', (t) => 400 + 6500 * (t / (4 * 16 * S16)) ** 2, .9); for (let i = 0; i < up.length; i++) up[i] *= (i / up.length) ** 2; mono(dry, up, at(20, 0), .5);
  const dn = biquad(noise(2.4, .8), 'bp', (t) => 200 + 5000 * Math.exp(-t * 2.2), .8); for (const b of [16, 0]) mono(dry, dn, at(b, 0), .45);
}
for (let i = 0; i < N; i++) { const t = i / SR, bar = t / (16 * S16), q = t % (4 * S16), on = !(bar >= 16 && bar < 24); const g = on ? 1 - .72 * Math.exp(-q / .085) : 1; for (const k of [0, 1]) { pump[k][i] *= g; send[k][i] *= g; } }
const twice = (b) => { const x = new Float32Array(N * 2); x.set(b); x.set(b, N); return x; };      // the hall's tail runs over the loop point
const mix = [0, 1].map((k) => { const r = reverb(biquad(twice(send[k]), 'hp', 300), .84, .3, k * 23).subarray(N); const x = new Float32Array(N); for (let i = 0; i < N; i++) x[i] = dry[k][i] * .8 + pump[k][i] * .8 + r[i] * 1.5; return x; });
const rms = Math.sqrt(mix[0].reduce((a, x) => a + x * x, 0) / N);
for (const m of mix) for (let i = 0; i < N; i++) m[i] = Math.tanh(m[i] / rms * .24);
saveOgg('music', mix[0], mix[1], .85);
console.log('sounds:', fs.readdirSync(OUT).filter((f) => /wav|ogg/.test(f) && !/import/.test(f)).length, 'music', D.toFixed(1), 's');
