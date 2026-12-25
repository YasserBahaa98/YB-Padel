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
// ---------------------------------------------------------------- music: match-day anthem, 116 bpm, D. A band in a stadium: stomps,
// claps, drumline, two guitars, bass guitar and a brass section. No synth leads.
const BPM = 116, S16 = 60 / BPM / 4, BARS = 40, N = Math.round(BARS * 16 * S16 * SR), D = N / SR;
const bus = () => [new Float32Array(N), new Float32Array(N)];
const dry = bus(), band = bus(), send = bus();                     // drums; the instruments; what the stadium throws back
const hz = (m) => 440 * 2 ** ((m - 69) / 12);
const at = (bar, s16) => (bar * 16 + s16) * S16;
const mono = (B, b, t, g, pan = 0) => { add(B[0], b, t, g * Math.min(1, 1 - pan), true); add(B[1], b, t, g * Math.min(1, 1 + pan), true); };
const duo = (B, p, t, g) => { add(B[0], p[0], t, g, true); add(B[1], p[1], t, g, true); };
const blep = (t, dt) => t < dt ? (t /= dt, t + t - t * t - 1) : t > 1 - dt ? (t = (t - 1) / dt, t * t + t + t + 1) : 0;
const memo = {}, once = (k, f) => memo[k] ||= f();
const hum = () => rnd() * .010;                                    // nobody plays like a machine
const kick = sat(mixb(.30, [tone(.30, (t) => 52 + 110 * Math.exp(-t * 40), .10, 1.3)], [biquad(noise(.02, .004), 'bp', 3200, .8), 0, .6], [biquad(noise(.10, .02), 'lp', 400), 0, .5]), 1.6);
const snares = [0, 1, 2].map((v) => room(sat(mixb(.26, [tone(.2, (t) => 196 + v * 3 + 60 * Math.exp(-t * 60), .06, .9)], [tone(.12, 331, .03, .35)], [biquad(noise(.26, .075), 'bp', 3100, .4), 0, 1.6]), 1.3), .45, .35, 5000));
const field = [0, 1, 2].map((v) => room(mixb(.10, [tone(.08, 290 + v * 8, .016, .7)], [biquad(noise(.10, .024), 'bp', 4300, .5), 0, 1.5]), .35, .3, 6000));      // tight marching snare
const hat = biquad(noise(.06, .014), 'hp', 7600), open = biquad(noise(.30, .10), 'hp', 6600), crash = biquad(noise(2.6, .70), 'hp', 3800), ride = mixb(.5, [biquad(noise(.5, .13), 'hp', 6500), 0, .5], [tone(.5, 3170, .10, .16)], [tone(.5, 4630, .08, .11)]);
const tom = (f) => room(sat(mixb(.42, [tone(.42, (t) => f * (1 + .45 * Math.exp(-t * 28)), .13, 1.2)], [biquad(noise(.03, .006), 'bp', 2400, .8), 0, .4]), 1.3), .3);
const stomp = room(mixb(.4, [tone(.4, (t) => 62 + 50 * Math.exp(-t * 30), .11, 1.3)], [biquad(noise(.12, .03), 'lp', 700), 0, 1.6], [biquad(noise(.12, .03), 'lp', 520), .016, 1.2]), .7, .35, 900);
const hands = () => { const L = buf(.4), R = buf(.4); for (let i = 0; i < 26; i++) { const c = clap1(), p = rnd(), t = .004 + rnd() * .030; add(L, c, t, (1 - p) * .3); add(R, c, t, p * .3); } return [room(L, .6, .35), room(R, .6, .35)]; };
const handsv = [hands(), hands(), hands()];
const timp = (m) => room(tone(1.2, (t) => hz(m) * (1 + .06 * Math.exp(-t * 20)), .38, 1).map((x, i) => x + Math.sin(i / SR * TAU * hz(m) * 1.5) * .35 * Math.exp(-i / SR / .22)), .5);
function string(f, d, pick, damp) {                                   // plucked steel string
  const P = SR / f, n = Math.ceil(P - .5), fr = n - (P - .5), l = new Float32Array(n + 2), b = buf(d); let z = 0, k = 0, y0 = 0;
  for (let i = 0; i < n; i++) l[i] = nz();
  const src = l.slice(); const c = Math.max(1, Math.floor(n * pick)); for (let i = 0; i < n; i++) l[i] = src[i] - src[(i + c) % n];
  for (let i = 0; i < b.length; i++) { const a = l[k], c2 = l[(k + 1) % n], v = a * (1 - fr) + c2 * fr; b[i] = a; z = (v + y0) * .5 * damp; y0 = v; l[k] = z; k = (k + 1) % n; }
  return b;
}
function guitar(root, d, mute) {                                      // root, fifth and octave through one hot amp
  const mk = () => { const x = buf(d + .03); for (const [n, g] of [[0, 1], [7, .8], [12, .7]]) add(x, string(hz(root + n) * (1 + (rnd() - .5) * .003), d, .13, mute ? .955 : .9965), rnd() * .006, g);
    let y = biquad(x, 'hp', 110); y = y.map((v) => Math.tanh(v * (mute ? 5 : 7) + .15) - .148); y = biquad(biquad(y, "lp", 4600, .8), 'hp', 95); const m = biquad(y, 'bp', 1500, .7);
    for (let i = 0; i < y.length; i++) y[i] = (y[i] + m[i] * .6) * Math.min(1, i / 60) * Math.min(1, (y.length - i) / (mute ? 500 : 1400)) * (mute ? Math.exp(-i / SR / .075) : 1); return y; };
  return [mk(), mk()];                                                // two takes, left and right
}
const bassg = (m, d) => { const x = string(hz(m), d, .22, .991), lo = tone(d, hz(m), .5, .55); let y = x.map((v, i) => Math.tanh((v * .9 + lo[i]) * 1.8)); y = biquad(y, 'lp', 1500, .7); for (let i = 0; i < y.length; i++) y[i] *= Math.min(1, (y.length - i) / 700); return y; };
function brass(ms, d, o = {}) {                                       // several players: a scoop into the note, bright only while they blow hard, late vibrato
  const L = buf(d + .12), R = buf(d + .12), hard = o.hard ?? 1;
  for (const m of ms) for (let k = 0; k < 3; k++) {
    const det = (rnd() - .5) * .10, late = rnd() * .014, pan = .5 + (k - 1) * .28 + (rnd() - .5) * .1, vr = 5 + rnd() * .7, vp = rnd() * TAU, x = new Float32Array(L.length); let p = rnd();
    for (let i = 0; i < x.length; i++) { const t = i / SR - late; if (t < 0) continue; const inc = hz(m + det - .55 * Math.exp(-t * 38) + .11 * Math.min(1, Math.max(0, t - .22) * 5) * Math.sin(TAU * vr * t + vp)) / SR; p += inc; if (p >= 1) p -= 1; x[i] = p * 2 - 1 - blep(p, inc) + nz() * .05 * Math.exp(-t * 30); }
    const blow = (t) => Math.min(1, Math.max(0, t - late) / .035) * (.62 + .38 * Math.exp(-Math.max(0, t - .05) * 5)) * Math.min(1, Math.max(0, d + .08 - t) / .08);
    let y = biquad(x, 'lp', (t) => 350 + hz(m) * 1.2 + 2900 * hard * blow(t) ** 1.6, .75); const f1 = biquad(y, 'bp', 1250, 1.1);
    for (let i = 0; i < y.length; i++) { const e = blow(i / SR), v = Math.tanh((y[i] + f1[i] * .5) * 1.1) * e; L[i] += v * (1 - pan); R[i] += v * pan; }
  }
  return [L, R].map((b) => b.map((v) => v / Math.sqrt(ms.length)));
}
// roots of the power chords and the tune: [16th, note, length]
const RT = { D: 38, F: 41, C: 36, G: 43, Bb: 34, A: 33 };
const A_ = ['D', 'F', 'C', 'G', 'D', 'F', 'C', 'G'], B_ = ['Bb', 'C', 'D', 'D', 'Bb', 'C', 'F', 'A'];
const TA = [[[0, 74, 3], [3, 74, 1], [4, 74, 2], [6, 69, 2], [8, 74, 4], [12, 76, 4]], [[0, 77, 6], [6, 76, 2], [8, 74, 4], [12, 72, 4]], [[0, 76, 3], [3, 76, 1], [4, 76, 2], [6, 72, 2], [8, 76, 4], [12, 79, 4]], [[0, 74, 10], [12, 71, 2], [14, 72, 2]],
  [[0, 74, 3], [3, 74, 1], [4, 74, 2], [6, 69, 2], [8, 74, 4], [12, 76, 4]], [[0, 77, 3], [3, 77, 1], [4, 79, 4], [8, 81, 8]], [[0, 79, 4], [4, 76, 4], [8, 72, 4], [12, 76, 4]], [[0, 74, 13]]];
const TB = [[[0, 74, 6], [6, 77, 2], [8, 82, 8]], [[0, 79, 3], [3, 79, 1], [4, 79, 4], [8, 76, 8]], [[0, 81, 6], [6, 79, 2], [8, 78, 4], [12, 76, 4]], [[0, 74, 14]], [[0, 74, 6], [6, 77, 2], [8, 82, 8]], [[0, 84, 4], [4, 82, 4], [8, 79, 4], [12, 76, 4]], [[0, 81, 6], [6, 84, 2], [8, 81, 8]], [[0, 76, 4], [4, 76, 4], [8, 73, 4], [12, 76, 4]]];
for (let b = 0; b < BARS; b++) {
  const k8 = b % 8, intro = b < 8, brk = b >= 16 && b < 24, fin = b >= 32, full = !intro && !brk, last = k8 === 7, c = (fin ? B_ : A_)[k8], root = RT[c];
  // stomp stomp clap, all the way through the stands
  if (!full || fin) for (const h of [0, 8]) { mono(dry, stomp, at(b, h) + hum(), full ? .5 : .66); mono(dry, stomp, at(b, h + 2) + hum(), full ? .4 : .56); duo(dry, handsv[(b + h) % 3], at(b, h + 4) + hum(), full ? 1.2 : 2.3); }
  // the kit
  if (full) {
    for (const p of last ? [0, 3, 8] : [0, 3, 8, 10, b % 2 ? 14 : 11]) mono(dry, kick, at(b, p) + hum() * .4, .95);
    for (const p of last ? [4] : [4, 12]) mono(dry, snares[(b + p) % 3], at(b, p) + hum() * .5, .82);
    if (!last) for (const p of [7, 9]) mono(dry, snares[p % 3], at(b, p) + hum(), .10);
    for (let i = 0; i < 16; i += 2) mono(dry, fin ? ride : hat, at(b, i) + hum() * .6, (i % 4 ? .42 : .68) * (fin ? .9 : 1), .35);
    mono(dry, open, at(b, 14), .38, .35);
    if (k8 === 0 || k8 === 4) mono(dry, crash, at(b, 0), .60, k8 ? -.4 : .4);
    if (last) [[8, 196], [9, 196], [10, 165], [11, 165], [12, 131], [13, 131], [14, 98], [15, 98]].forEach(([p, f], j) => mono(dry, once('t' + f, () => tom(f)), at(b, p) + hum() * .6, .62 + j * .03, (j - 3.5) * .12));
  }
  // the drumline: joins half way through the intro, takes over in the break, rolls into every new part
  if (brk || (intro && b >= 4)) { const acc = b % 2 ? [0, 3, 6, 10, 12, 14] : [0, 3, 6, 8, 11, 14]; for (let i = 0; i < 16; i++) { const a = acc.includes(i); mono(dry, field[i % 3], at(b, i) + hum() * .5, (a ? .95 : .26) * (brk ? 1 : .75), i % 2 ? .28 : -.28); } }
  if (b === 7 || b === 23) for (let i = 0; i < 32; i++) mono(dry, field[i % 3], at(b, i / 2), .10 + .42 * (i / 32) ** 1.5, (i % 2 - .5) * .5);
  if (k8 === 0 && !full) mono(dry, timp(38), at(b, 0), .8);
  if (brk && b % 2) { mono(dry, once('T45', () => timp(45)), at(b, 12), .55); mono(dry, once('T38', () => timp(38)), at(b, 14), .6); }
  // guitars: muted chugs build it up, open chords carry the tune
  if (intro && b >= 2 || brk && b >= 20) for (let i = 0; i < 16; i += 2) { const up = [0, 0, 0, 3, 0, 0, 5, 3][i / 2] * (b % 2); duo(band, guitar(38 + up, .20, true), at(b, i) + hum() * .4, .34 + .02 * k8); }
  if (full) for (const [p, l] of last ? [[0, 6], [6, 2], [8, 8]] : [[0, 3], [3, 3], [6, 2], [8, 3], [11, 3], [14, 2]]) { const g = guitar(root < 36 ? root + 12 : root, l * S16 * .96, false); duo(band, g, at(b, p) + hum() * .3, .34); duo(send, g, at(b, p), .05); }
  // bass guitar
  if (full || b >= 4) for (let i = 0; i < 16; i += 2) { const m = (full ? root : 38) + ([0, 0, 12, 0, 0, 7, 12, 10][i / 2] * (i > 8 && b % 2 ? 1 : i === 4 ? 1 : 0)); mono(band, once('B' + m, () => bassg(m, 2 * S16 * .97)), at(b, i) + hum() * .3, .62); }
  // brass: the tune with an octave below, answers in the break, short punches under the finale
  if (full) for (const [p, m, l] of (fin ? TB : TA)[k8]) { const s = brass(b >= 24 ? [m, m - 12, m - (fin ? 5 : 12)] : [m, m - 12], l * S16 * .92, { hard: b >= 24 ? 1.15 : .95 }); duo(band, s, at(b, p), .50); duo(send, s, at(b, p), .34); }
  if (brk && b >= 18 && b % 2 === 1) for (const [p, m, l] of [[0, 62, 1.6], [3, 62, 1.6], [6, 65, 1.6], [8, b % 4 === 3 ? 67 : 60, 5]]) { const s = brass([m, m - 12, m + 7], l * S16, { hard: .8 }); duo(band, s, at(b, p), .42); duo(send, s, at(b, p), .30); }
  if (b === 7 || b === 23) { const s = brass([57, 64, 69], 16 * S16, { hard: 1 }); for (const x of s) for (let i = 0; i < x.length; i++) x[i] *= (i / x.length) ** 1.5; duo(band, s, at(b, 0), .5); duo(send, s, at(b, 0), .3); }
}
for (const k of [0, 1]) for (let i = 0; i < N; i++) send[k][i] += dry[k][i] * .10;
const twice = (b) => { const x = new Float32Array(N * 2); x.set(b); x.set(b, N); return x; };      // the hall's tail runs over the loop point
const mix = [0, 1].map((k) => { const r = reverb(biquad(twice(send[k]), 'hp', 250), .84, .45, k * 23).subarray(N); const x = new Float32Array(N); for (let i = 0; i < N; i++) x[i] = dry[k][i] * .95 + band[k][i] * .9 + r[i] * 1.3; return x; });
const rms = Math.sqrt(mix[0].reduce((a, x) => a + x * x, 0) / N);
for (const m of mix) for (let i = 0; i < N; i++) m[i] = Math.tanh(m[i] / rms * .24);
if (process.argv[2] === 'stems') for (const [n, B] of Object.entries({ dry, band, send })) console.log(n, Math.sqrt(B[0].reduce((a, x) => a + x * x, 0) / N).toFixed(3));
saveOgg('music', mix[0], mix[1], .85);
console.log('sounds:', fs.readdirSync(OUT).filter((f) => /wav|ogg/.test(f) && !/import/.test(f)).length, 'music', D.toFixed(1), 's');
if (process.argv[2] === 'stems') {                                    // are the strings in tune? cents off, by counting the wave against itself
  for (const m of [33, 38, 43, 45, 50]) {
    const x = string(hz(m), 1.2, .13, .9965); let best = 0, bp = 0; const P0 = SR / hz(m);
    for (let p = P0 * .97; p < P0 * 1.03; p += P0 * .0003) { let c = 0; const L = p * 8; for (let i = 9000; i < 30000; i++) { const j = i + L, k = Math.floor(j), f = j - k; c += x[i] * (x[k] * (1 - f) + x[k + 1] * f); } if (c > best) { best = c; bp = p; } }
    console.log('string', m, (1200 * Math.log2(P0 / bp)).toFixed(1), 'cents');
  }
}
