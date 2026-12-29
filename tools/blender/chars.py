"""Fruit athletes: body, limbs, face, wardrobe, skeleton, textures.
blender -b -P tools/blender/chars.py -- [name ...]      Character faces -Y (Godot +Z)."""
import sys, os
sys.path.insert(0, os.path.dirname(__file__))
from yb import *
from mathutils.bvhtree import BVHTree

args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
Z0 = 0.50            # bottom of the body
HIP = (0.125, 0.0, 0.62)
TX = 1024


def sup(t, p=2.0, q=2.0):
    return max(0.0, 1 - abs(2 * t - 1) ** p) ** (1 / q)


# --- body shapes: (u angle, t height) -> point. a=0 is +X, a=-90deg (270) is the face direction (-Y)
def shape_mango(a, t):
    H, R = 0.98, 0.385
    r = R * sup(t, 2.1, 2.0) * (1.0 - 0.16 * t)
    lean = 0.07 * math.sin(t * math.pi * 0.9) - 0.05 * t * t
    return Vector((r * math.cos(a) * 1.02 + lean, r * math.sin(a) * 0.90, Z0 + H * t))

def shape_melon(a, t):
    r = 0.465 * sup(t, 2.05, 2.0)
    return Vector((r * math.cos(a), r * math.sin(a) * 0.93, Z0 - 0.03 + 0.96 * t))

def shape_pine(a, t):
    r = 0.335 * sup(t, 3.0, 2.3) * (1.06 - 0.12 * t)
    return Vector((r * math.cos(a), r * math.sin(a) * 0.95, Z0 + 0.94 * t))

def shape_banana(a, t):
    r = 0.225 * sup(t, 4.5, 2.4) * (1.0 + 0.10 * math.sin(t * math.pi))
    r *= 1 + 0.045 * math.cos(5 * a + 0.5)
    r = r * (1 - smooth(0.93, 1.0, np.float64(t)) * 0.25)
    y = 0.24 * (t - 0.42) ** 2 * 1.9 - 0.02
    return Vector((r * math.cos(a), r * math.sin(a) - y * 1.2 + 0.06, Z0 - 0.02 + 1.24 * t))

def shape_berry(a, t):
    r = 0.415 * (max(t, 0) ** 0.62) * max(0.0, 1 - t ** 7) ** 0.5 * 1.08
    r = max(r, 0.0)
    return Vector((r * math.cos(a), r * math.sin(a) * 0.93, Z0 - 0.04 + 0.98 * t))

def shape_lemon(a, t):
    body = 0.385 * sup(min(max((t - 0.07) / 0.83, 0), 1), 2.2, 1.9)
    nub = 0.105 * sup(min(max((t - 0.80) / 0.2, 0), 1), 2, 2) if t > 0.8 else 0
    nub0 = 0.13 * sup(min(t / 0.2, 1), 2, 2) if t < 0.2 else 0
    k = 9.0
    r = math.log(math.exp(k * body * 6) + math.exp(k * max(nub, nub0) * 6)) / (k * 6) - math.log(2) / (k * 6) * (1 if t in (0.0, 1.0) else 0.0)
    r = max(0.0, r - 0.0128 * (abs(2 * t - 1) ** 12))
    return Vector((r * math.cos(a), r * math.sin(a) * 0.93, Z0 - 0.03 + 1.04 * t))

def shape_avo(a, t):
    lo = 0.41 * sup(min(t / 0.72, 1), 2.0, 2.0)
    hi = 0.262 * sup(min(max((t - 0.18) / 0.82, 0), 1), 2.6, 2.0)
    k = 24
    r = math.log(math.exp(k * lo) + math.exp(k * hi)) / k - (0.029 if t in (0, 1) else 0.029 * (1 - sup(t, 6, 1)))
    r = max(r, 0)
    x, y = r * math.cos(a), r * math.sin(a) * 0.95
    d = -(0.60 * r)                           # sliced open at the front
    if y < d:
        y = d - (d - y) * 0.12
    return Vector((x, y + 0.03, Z0 - 0.03 + 1.10 * t))

def shape_dragon(a, t):
    r = 0.375 * sup(t, 2.3, 2.0) * (1.0 - 0.06 * t)
    return Vector((r * math.cos(a), r * math.sin(a) * 0.94, Z0 + 0.96 * t))


def shape_guava(a, t):
    r = 0.420 * sup(t, 2.1, 2.0) * (1.10 - 0.24 * t)
    r *= 1 + 0.012 * math.cos(6 * a + 1.0) * math.sin(math.pi * t)
    return Vector((r * math.cos(a), r * math.sin(a) * 0.94, Z0 - 0.03 + 1.0 * t))

def shape_orange(a, t):
    r = 0.435 * sup(t, 2.0, 2.0)
    return Vector((r * math.cos(a), r * math.sin(a) * 0.95, Z0 - 0.02 + 0.88 * t))

def shape_apple(a, t):
    th = math.pi * t
    r = 0.425 * math.sin(th) * (1.0 - 0.11 * math.cos(th))
    z = -0.455 * math.cos(th) - (0.105 * math.exp(-(r / 0.15) ** 2) if t > 0.5 else 0.0)
    return Vector((r * math.cos(a), r * math.sin(a) * 0.94, Z0 + 0.43 + z))

def shape_grape(a, t):
    r = 0.375 * max(t, 0) ** 0.50 * max(0.0, 1 - t ** 6) ** 0.5
    return Vector((r * math.cos(a), r * math.sin(a) * 0.93, Z0 - 0.04 + 0.98 * t))


# --- textures. X, Y, Z: surface position arrays; A angle, V height. return rgb (sRGB), height, roughness, ao
def tex_mango(X, Y, Z, A, V):
    n = fbm(X * 3, Y * 3, Z * 3, 4, 1)
    g = np.clip(V * 0.95 + (X * 0.9) + (n - 0.5) * 0.7, 0, 1)
    c = mix([0.98, 0.70, 0.10], [0.98, 0.42, 0.08], smooth(0.2, 0.55, g))
    c = mix_a(c, [0.84, 0.13, 0.10], smooth(0.55, 0.95, g) * 0.92)
    c = mix_a(c, [0.55, 0.66, 0.16], smooth(0.24, 0.0, g) * 0.85)
    d, i = cells(X * 26, Y * 26, Z * 26, 5)
    sp = smooth(0.20, 0.10, d) * (i > 0.45)
    c = mix_a(c, [1.0, 0.86, 0.45], sp * 0.75)
    fr = smooth(0.62, 0.78, fbm(X * 9, Y * 9, Z * 9, 4, 9)) * 0.35
    c = mix_a(c, [0.45, 0.18, 0.08], fr)
    return c, n * 0.4 - sp * 0.12, 0.34 + 0.18 * n + sp * 0.2

def tex_melon(X, Y, Z, A, V):
    w = fbm(X * 5, Y * 5, Z * 3, 4, 2)
    w2 = fbm(X * 22, Y * 22, Z * 11, 3, 3)
    s = np.abs(((A / (2 * np.pi) * 11 + (w - 0.5) * 0.85 + (w2 - 0.5) * 0.28) % 1.0) - 0.5) * 2
    st = smooth(0.42, 0.60, s)
    vein = fbm(X * 14, Y * 14, Z * 7, 4, 6)
    lt = mix([0.50, 0.74, 0.28], [0.68, 0.84, 0.42], vein)
    dk = mix([0.05, 0.24, 0.10], [0.10, 0.36, 0.14], w2)
    c = lt * (1 - st[..., None]) + dk * st[..., None]
    c = mix_a(c, [0.80, 0.80, 0.45], smooth(0.12, 0.0, V) * 0.8)
    return c, w * 0.35 + st * 0.05, 0.24 + 0.16 * w2

def tex_pine(X, Y, Z, A, V):
    k, rows = 13, 10.5
    p, q = A / (2 * np.pi) * k, V * rows
    a, b = (p + q * 0.5), (p - q * 0.5)
    fa, fb = np.abs((a % 1) - 0.5) * 2, np.abs((b % 1) - 0.5) * 2
    m = np.maximum(fa, fb)
    ident = _h2(np.floor(a) % k, np.floor(b) % k + 40)
    dome = np.sqrt(np.clip(1 - m ** 2.6, 0, 1))
    n = fbm(X * 20, Y * 20, Z * 20, 3, 4)
    c = mix([0.93, 0.62, 0.13], [0.86, 0.46, 0.10], ident)
    c = mix_a(c, [0.48, 0.58, 0.16], smooth(0.35, 0.05, V + (ident - 0.5) * 0.2) * 0.55)
    c = mix_a(c, [0.34, 0.19, 0.07], smooth(0.66, 0.96, m))
    eye = smooth(0.26, 0.10, np.hypot(fa - 0.0, fb - 0.0))
    c = mix_a(c, [0.40, 0.22, 0.08], eye * 0.85)
    c = c * (0.86 + 0.28 * n)[..., None]
    return c, dome * 1.6 + eye * 0.35 + n * 0.12, 0.62 + 0.15 * n - dome * 0.12

def tex_banana(X, Y, Z, A, V):
    n = fbm(X * 6, Y * 6, Z * 6, 4, 1)
    c = mix([0.98, 0.80, 0.16], [0.95, 0.70, 0.10], n)
    lines = smooth(0.55, 0.75, noise3(X * 60, Y * 60, Z * 5, 8)) * 0.22
    c = mix_a(c, [0.62, 0.40, 0.08], lines)
    d, i = cells(X * 15, Y * 15, Z * 8, 11)
    sp = smooth(0.26 * i + 0.04, 0.0, d - 0.05) * (i > 0.5)
    c = mix_a(c, [0.30, 0.16, 0.05], np.clip(sp, 0, 1) * 0.85)
    c = mix_a(c, [0.55, 0.62, 0.16], smooth(0.10, 0.0, V))
    c = mix_a(c, [0.20, 0.13, 0.06], smooth(0.018, 0.0, V))
    peel = 0.545 + 0.015 * np.sin(A * 4)
    fl = smooth(peel - 0.004, peel + 0.004, V)
    flesh = mix([1.0, 0.94, 0.76], [0.98, 0.87, 0.62], fbm(X * 30, Y * 30, Z * 6, 3, 3))
    flesh = mix_a(flesh, [0.84, 0.66, 0.36], smooth(0.955, 1.0, V) * 0.8)
    c = c * (1 - fl[..., None]) + flesh * fl[..., None]
    return c, n * 0.2 - lines * 0.4 - sp * 0.05 - fl * 0.6 + fl * noise3(X * 55, Y * 55, Z * 4, 5) * 0.25, 0.42 + 0.12 * n + fl * 0.2

def tex_berry(X, Y, Z, A, V):
    n = fbm(X * 4, Y * 4, Z * 4, 4, 1)
    c = mix([0.86, 0.06, 0.09], [0.70, 0.02, 0.07], n)
    rows = 15.0
    r = V ** 0.9 * rows
    row = np.floor(r)
    cnt = np.maximum(5, np.round(24 * np.clip(np.hypot(X, Y) / 0.42, 0.05, 1)))
    cnt = 22
    p = A / (2 * np.pi) * cnt + (row % 2) * 0.5
    fx, fy = (p % 1) - 0.5, (r % 1) - 0.5
    rad = np.clip(np.hypot(X, Y) / 0.42, 0.1, 1)
    e = np.hypot(fx * rad * 1.35, fy * 0.75)
    pit = smooth(0.30, 0.10, e)
    seed = smooth(0.115, 0.075, np.hypot(fx * rad * 1.7, fy * 0.62))
    c = mix_a(c, [0.55, 0.01, 0.05], pit * 0.6)
    c = mix_a(c, [0.98, 0.80, 0.30], seed)
    c = mix_a(c, [0.99, 0.62, 0.50], smooth(0.90, 1.0, V) * 0.8)
    return c, -pit * 0.9 + seed * 0.55 + n * 0.2, 0.26 + 0.14 * n + seed * 0.25

def tex_lemon(X, Y, Z, A, V):
    n = fbm(X * 4, Y * 4, Z * 4, 4, 1)
    c = mix([1.0, 0.86, 0.12], [0.97, 0.74, 0.06], n)
    c = mix_a(c, [0.62, 0.72, 0.14], smooth(0.86, 1.0, V + (n - 0.5) * 0.1) * 0.8 + smooth(0.12, 0.0, V) * 0.6)
    d, i = cells(X * 34, Y * 34, Z * 34, 3)
    pore = smooth(0.42, 0.12, d)
    c = c * (1 - pore * 0.13)[..., None]
    return c, -pore * 0.42 + n * 0.5, 0.36 + 0.12 * n

def tex_avo(X, Y, Z, A, V):
    d, i = cells(X * 22, Y * 22, Z * 22, 3)
    n = fbm(X * 6, Y * 6, Z * 6, 4, 1)
    skin = mix([0.10, 0.20, 0.07], [0.22, 0.34, 0.10], n)
    skin = mix_a(skin, [0.05, 0.09, 0.05], smooth(0.30, 0.65, d) * 0.7)
    r = np.hypot(X, (Y - 0.03) / 0.95)
    cut = np.array(AVO_CUT)                      # signed distance into the slice, filled by build
    fl = smooth(-0.004, 0.010, cut)
    depth = smooth(0.0, 0.11, cut)
    flesh = mix([0.52, 0.66, 0.16], [0.97, 0.92, 0.52], depth)
    flesh = flesh * (0.95 + 0.1 * fbm(X * 12, Y * 12, Z * 12, 3, 7))[..., None]
    c = skin * (1 - fl[..., None]) + flesh * fl[..., None]
    return c, (1 - d) * 0.9 * (1 - fl) + fl * 0.2, (0.62 - 0.1 * n) * (1 - fl) + 0.42 * fl

def tex_dragon(X, Y, Z, A, V):
    n = fbm(X * 5, Y * 5, Z * 5, 4, 1)
    c = mix([0.90, 0.10, 0.42], [0.97, 0.26, 0.50], n)
    c = mix_a(c, [0.70, 0.04, 0.36], smooth(0.3, 0.0, V) * 0.7)
    c = mix_a(c, [0.98, 0.60, 0.40], smooth(0.62, 0.80, fbm(X * 10, Y * 10, Z * 4, 3, 4)) * 0.35)
    return c, n * 0.5, 0.36 + 0.15 * n

def tex_guava(X, Y, Z, A, V):
    n = fbm(X * 4, Y * 4, Z * 4, 4, 1)
    c = mix([1.0, 0.88, 0.16], [0.95, 0.84, 0.18], n)
    c = mix_a(c, [0.60, 0.74, 0.24], smooth(0.78, 1.05, V + (n - 0.5) * 0.3) * 0.7)
    c = mix_a(c, [0.98, 0.66, 0.42], smooth(0.55, 0.80, fbm(X * 2.4 + 3, Y * 2.4, Z * 2.4, 3, 7)) * 0.40)
    d, i = cells(X * 20, Y * 20, Z * 20, 3)
    sp = smooth(0.20, 0.08, d) * (i > 0.62)
    c = mix_a(c, [0.58, 0.46, 0.16], sp * 0.55)
    lump = fbm(X * 9, Y * 9, Z * 9, 3, 5)
    return c, lump * 0.4 - sp * 0.12, 0.40 + 0.14 * n

def tex_orange(X, Y, Z, A, V):
    n = fbm(X * 4, Y * 4, Z * 4, 4, 1)
    c = mix([1.0, 0.53, 0.04], [0.96, 0.40, 0.03], n)
    c = mix_a(c, [0.62, 0.60, 0.12], smooth(0.94, 1.0, V) * 0.7)
    d, i = cells(X * 46, Y * 46, Z * 46, 3)
    pore = smooth(0.50, 0.05, d)
    c = c * (1 - pore * 0.06)[..., None]
    return c, -pore * 0.24 + n * 0.4, 0.33 + 0.12 * n

def tex_apple(X, Y, Z, A, V):
    n = fbm(X * 4, Y * 4, Z * 4, 4, 1)
    streak = fbm(np.cos(A) * 6, np.sin(A) * 6, V * 1.6, 4, 2)
    c = mix([0.45, 0.72, 0.13], [0.62, 0.82, 0.22], streak)
    c = mix_a(c, [0.93, 0.50, 0.32], smooth(0.10, 0.75, X * 1.3 + (n - 0.5) * 0.8) * 0.42)
    d, i = cells(X * 24, Y * 24, Z * 24, 6)
    sp = smooth(0.15, 0.07, d) * (i > 0.45)
    c = mix_a(c, [0.90, 0.95, 0.62], sp * 0.7)
    c = mix_a(c, [0.46, 0.36, 0.12], smooth(0.955, 1.0, V) * 0.75 + smooth(0.05, 0.0, V) * 0.7)
    return c, n * 0.12, 0.17 + 0.10 * n + sp * 0.1

def tex_grape(X, Y, Z, A, V):
    n = fbm(X * 5, Y * 5, Z * 5, 4, 1)
    c = mix([0.34, 0.08, 0.42], [0.50, 0.14, 0.52], n)
    c = mix_a(c, [0.66, 0.52, 0.80], smooth(0.50, 0.85, fbm(X * 7 + 2, Y * 7, Z * 7, 4, 8)) * 0.35)      # the bloom
    return c, n * 0.15, 0.24 + 0.22 * n

def mix_a(c, col, t):
    return c + (np.asarray(col) - c) * np.clip(t, 0, 1)[..., None]

def _h2(a, b):
    return ((np.sin(a * 127.1 + b * 311.7) * 43758.5453) % 1.0)

AVO_CUT = None

# name: shape, texture, limb colour, accent colour, shoe colour, face height (t), eye gap, eye size, limb scale, arm t
CH = {
    "mango":  dict(sh=shape_mango, tx=tex_mango, limb=(0.86, 0.36, 0.10), acc=(0.08, 0.35, 0.24), shoe=(0.95, 0.93, 0.86), ft=0.70, eg=0.112, er=0.092, lw=1.05, at=0.46),
    "melon":  dict(sh=shape_melon, tx=tex_melon, limb=(0.12, 0.34, 0.14), acc=(0.86, 0.10, 0.14), shoe=(0.10, 0.10, 0.12), ft=0.66, eg=0.118, er=0.090, lw=1.32, at=0.47),
    "pine":   dict(sh=shape_pine, tx=tex_pine, limb=(0.80, 0.48, 0.14), acc=(0.95, 0.25, 0.55), shoe=(0.98, 0.98, 0.98), ft=0.70, eg=0.112, er=0.092, lw=1.0, at=0.48),
    "banana": dict(sh=shape_banana, tx=tex_banana, limb=(0.94, 0.72, 0.14), acc=(0.15, 0.20, 0.55), shoe=(0.16, 0.22, 0.60), ft=0.765, eg=0.098, er=0.086, lw=0.86, at=0.44),
    "berry":  dict(sh=shape_berry, tx=tex_berry, limb=(0.74, 0.06, 0.10), acc=(0.10, 0.10, 0.12), shoe=(0.96, 0.80, 0.22), ft=0.66, eg=0.125, er=0.100, lw=0.92, at=0.50),
    "lemon":  dict(sh=shape_lemon, tx=tex_lemon, limb=(0.93, 0.74, 0.08), acc=(0.20, 0.55, 0.30), shoe=(0.20, 0.55, 0.30), ft=0.60, eg=0.115, er=0.088, lw=0.98, at=0.44),
    "avo":    dict(sh=shape_avo, tx=tex_avo, limb=(0.20, 0.32, 0.10), acc=(0.98, 0.45, 0.10), shoe=(0.98, 0.45, 0.10), ft=0.755, eg=0.095, er=0.082, lw=1.05, at=0.52),
    "dragon": dict(sh=shape_dragon, tx=tex_dragon, limb=(0.80, 0.10, 0.36), acc=(0.35, 0.85, 0.35), shoe=(0.30, 0.10, 0.36), ft=0.68, eg=0.115, er=0.092, lw=1.04, at=0.47),
    "guava":  dict(sh=shape_guava, tx=tex_guava, limb=(0.95, 0.80, 0.16), acc=(0.96, 0.36, 0.46), shoe=(0.98, 0.94, 0.92), ft=0.68, eg=0.112, er=0.092, lw=1.06, at=0.46),
    "orange": dict(sh=shape_orange, tx=tex_orange, limb=(0.94, 0.42, 0.05), acc=(0.08, 0.36, 0.78), shoe=(0.10, 0.30, 0.66), ft=0.66, eg=0.116, er=0.092, lw=1.18, at=0.47),
    "apple":  dict(sh=shape_apple, tx=tex_apple, limb=(0.42, 0.66, 0.14), acc=(0.50, 0.20, 0.56), shoe=(0.94, 0.90, 0.96), ft=0.60, eg=0.118, er=0.086, lw=0.92, at=0.47),
    "grape":  dict(sh=shape_grape, tx=tex_grape, limb=(0.38, 0.10, 0.44), acc=(0.62, 0.84, 0.20), shoe=(0.92, 0.92, 0.88), ft=0.70, eg=0.112, er=0.092, lw=0.94, at=0.50),
}


def make_textures(name, c):
    global AVO_CUT
    n = TX // 4
    u, v = np.meshgrid((np.arange(TX) + 0.5) / TX, (np.arange(TX) + 0.5) / TX)
    # sample the shape on a coarse grid, then upsample
    P = np.zeros((n + 1, n + 1, 3))
    raw = np.zeros((n + 1, n + 1))
    for j in range(n + 1):
        for i in range(n + 1):
            p = c["sh"](i / n * math.tau, j / n)
            P[j, i] = p
    gi, gj = u * n, v * n
    i0, j0 = np.floor(gi).astype(int), np.floor(gj).astype(int)
    i1, j1 = np.minimum(i0 + 1, n), np.minimum(j0 + 1, n)
    fu, fv = (gi - i0)[..., None], (gj - j0)[..., None]
    pos = (P[j0, i0] * (1 - fu) + P[j0, i1] * fu) * (1 - fv) + (P[j1, i0] * (1 - fu) + P[j1, i1] * fu) * fv
    X, Y, Z = pos[..., 0], pos[..., 1], pos[..., 2]
    A = u * math.tau
    if name == "avo":
        rr = np.hypot(X, 0) / np.maximum(np.abs(np.cos(A)), 0.02)
        # distance inside the slice: angle from the cut edge times radius
        edge = math.asin(0.60 / 0.95)
        ang = np.abs(((A - 1.5 * np.pi + np.pi) % (2 * np.pi)) - np.pi)
        half = np.pi / 2 - edge
        rad = np.maximum(np.abs(X).max(axis=1, keepdims=True), 0.02)
        AVO_CUT = np.minimum((half - ang) * np.minimum(rad, 0.45), np.minimum((v - 0.02) * 1.1, (0.985 - v) * 1.1))
    col, hgt, rgh = c["tx"](X, Y, Z, A, v)
    save_png(name + "_albedo", col)
    save_png(name + "_normal", normal_map(hgt, TX / 1024 * 5.0))
    cav = np.clip(0.5 + (hgt - blur(hgt, 9)) * 1.4, 0, 1)
    save_png(name + "_orm", np.dstack([0.55 + 0.45 * smooth(0.1, 0.6, cav), np.clip(rgh, 0.05, 1), np.zeros_like(rgh)]))


def blur(a, r):
    for ax in (0, 1):
        k = sum(np.roll(a, s, ax) for s in range(-r, r + 1)) / (2 * r + 1)
        a = k
    return a


def lerp(a, b, t):
    return a + (b - a) * t


def skeleton(name, c):
    bpy.ops.object.armature_add(enter_editmode=True)
    arm = bpy.context.object
    arm.name = "Rig"
    eb = arm.data.edit_bones
    eb.remove(eb[0])
    sh = c["sh"]
    top = sh(0, 1.0).z
    side = max(abs(sh(0, c["at"]).x), 0.05)
    sz = sh(0, c["at"]).z
    face = face_point(c, 0, 0)
    J = {}

    def bone(n, head, tail, parent=None):
        b = eb.new(n)
        b.head, b.tail = head, tail
        b.roll = 0
        if parent:
            b.parent = eb[parent]
        J[n] = (Vector(head), Vector(tail))
        return b
    # every bone points up (+Z) with zero roll so the game can rotate them in plain model axes
    def up(n, p, parent=None, l=0.08):
        return bone(n, p, (p[0], p[1], p[2] + l), parent)
    up("root", (0, 0, 0))
    up("hips", (0, 0, HIP[2]), "root")
    up("body", (0, 0, Z0 + 0.10), "hips", 0.2)
    up("top", (0, 0, lerp(Z0, top, 0.42)), "body", 0.2)
    up("tuft", (sh(0, 0.99).x * 0, 0, top - 0.04), "top")
    up("tuft2", (0, 0, top + 0.10), "tuft")
    fz = sh(0, c["ft"]).z
    for s, n in ((1, "L"), (-1, "R")):        # character's left is +X when it faces -Y
        sp = (s * (side - 0.03), 0.0, sz)
        up("arm" + n, sp, "body")
        up("fore" + n, (sp[0] + s * 0.27, 0, sz), "arm" + n)
        up("hand" + n, (sp[0] + s * 0.52, 0, sz), "fore" + n)
        up("thigh" + n, (s * HIP[0], 0, HIP[2]), "hips")
        up("shin" + n, (s * HIP[0], 0, 0.345), "thigh" + n)
        up("foot" + n, (s * HIP[0], 0, 0.085), "shin" + n)
    bpy.ops.object.mode_set(mode="OBJECT")
    return arm, J


_bvh = {}

def body_bvh(c):
    k = id(c)
    if k not in _bvh:
        v, f, _ = grid(lambda u, t: c["sh"](u * math.tau, t), 96, 96)
        _bvh[k] = BVHTree.FromPolygons(v, f)
    return _bvh[k]

def face_point(c, x, z, off=0.0):
    """Project (x, height) onto the front of the body; returns point pushed out along the normal."""
    hit = body_bvh(c).ray_cast(Vector((x, -2, z if z else c["sh"](0, c["ft"]).z)), Vector((0, 1, 0)))
    if hit[0] is None:
        n = body_bvh(c).find_nearest(Vector((x, -0.4, z)))
        p, nn = n[0], n[1]
    else:
        p, nn = hit[0], hit[1]
    if nn.y > 0:
        nn = -nn
    return p + nn * off

def eye_center(c, s):
    z = c["sh"](0, c["ft"]).z
    p = face_point(c, s * c["eg"], z)
    return Vector((s * c["eg"], p.y + c["er"] * 0.12, z))

def mouth_z(c):
    return eye_center(c, 1).z - c["er"] * 1.28 - 0.074


def build(name):
    reset()
    c = CH[name]
    sh = c["sh"]
    arm, J = skeleton(name, c)
    M = dict(
        skin=mat("skin", (0.8, 0.5, 0.2)), limb=mat("limb", c["limb"], 0.5), accent=mat("accent", c["acc"], 0.7), shoe=mat("shoe", c["shoe"], 0.45),
        sole=mat("sole", (0.95, 0.95, 0.93), 0.6), white=mat("white", (0.96, 0.96, 0.94), 0.35), eye=mat("eye", (1, 1, 1), 0.1),
        dark=mat("dark", (0.03, 0.025, 0.03), 0.4), mouth=mat("mouth", (0.22, 0.02, 0.04), 0.5),
        gold=mat("gold", (1.0, 0.72, 0.22), 0.22, 1.0), leaf=mat("leaf", (0.13, 0.42, 0.12), 0.5), leaf2=mat("leaf2", (0.42, 0.72, 0.20), 0.5), lens=mat("lens", (0.02, 0.02, 0.03), 0.08, 0.3),
        pit=mat("pit", (0.42, 0.20, 0.08), 0.35), peel=mat("peel", (0.96, 0.76, 0.14), 0.45), peelin=mat("peelin", (0.99, 0.93, 0.70), 0.6))
    zt = J["top"][0].z
    B = Mesh("Main")

    def wb(z):
        t = float(smooth(zt - 0.14, zt + 0.10, np.float64(z)))
        return {"body": 1 - t, "top": t}

    # body
    v, f, uv = grid(lambda u, t: sh(u * math.tau, t), 56, 44)
    B.add(v, f, M["skin"], uv, [wb(p[2]) for p in v])
    top = sh(0, 1.0).z

    # limbs
    lw = c["lw"]
    for s, n in ((1, "L"), (-1, "R")):
        a, e, h = J["arm" + n][0], J["fore" + n][0], J["hand" + n][0]
        pts, rad, w = [], [], []
        for i in range(17):
            t = i / 16
            p = a.lerp(h, t) if True else a
            prof = 0.058 - 0.012 * t + 0.012 * math.exp(-((t - 0.24) / 0.12) ** 2) + 0.009 * math.exp(-((t - 0.64) / 0.10) ** 2) - 0.006 * math.exp(-((t - 0.5) / 0.05) ** 2)
            pts.append(p); rad.append(prof * lw)
        v, f, uv = tube(pts, rad, 14)
        L = (h - a).length
        ws = []
        for p in v:
            t = (p[0] - a.x) * s / L
            k = float(smooth(0.40, 0.60, np.float64(t)))
            if t < 0.06:
                b = float(smooth(-0.08, 0.06, np.float64(t)))
                ws.append({"body": 1 - b, "arm" + n: b})
            else:
                ws.append({"arm" + n: 1 - k, "fore" + n: k})
        B.add(v, f, M["limb"], uv, ws)
        # wristband
        wx = h.x - s * 0.055
        v, f, uv = tube([(wx - s * 0.028, 0, h.z), (wx - s * 0.014, 0, h.z), (wx + s * 0.014, 0, h.z), (wx + s * 0.028, 0, h.z)], [0.052 * lw, 0.058 * lw, 0.058 * lw, 0.052 * lw], 16, caps=False)
        B.add(v, f, M["accent"], uv, {"fore" + n: 1})
        hand(B, M, h, s, n, lw)
        leg(B, M, J, s, n, lw)

    WARDROBE[name](B, M, c, J, top)
    main = B.build(arm)

    # eyes: flat ovals turned to follow the body. UV spans the oval; the right eye is shifted by 2 so the shader can mirror it
    E = Mesh("Eyes")
    for s in (1, -1) if name != "pine" else ():        # nobody has ever seen Colada's eyes
        ec, r = eye_center(c, s), c["er"]
        a, b = face_point(c, s * (c["eg"] - 0.03), ec.z), face_point(c, s * (c["eg"] + 0.03), ec.z)
        turn = Matrix.Rotation(math.atan2(b.y - a.y, b.x - a.x) * 0.85 if s > 0 else math.atan2(a.y - b.y, a.x - b.x) * 0.85, 3, "Z")
        v, f, _ = ellipsoid((0, 0, 0), (r * 0.96, r * 0.42, r * 1.28), 32, 24)
        uv = [((p[0] / (r * 0.96) * 0.5 + 0.5 if p[1] < r * 0.02 else -9) + (0 if s > 0 else 2), p[2] / (r * 1.28) * 0.5 + 0.5) for p in v]
        E.add([ec + turn @ Vector(p) for p in v], f, M["eye"], uv, {"top": 1})
    if E.v:
        E.build(arm)
    mouth(M, c, arm)
    make_textures(name, c)
    export("char_" + name)


def hand(B, M, h, s, n, lw):
    """Right hand is a fist around the racket grip (grip axis = Y); left hand is relaxed."""
    k = 0.92 + 0.12 * (lw - 1)
    w = {"hand" + n: 1}
    c = Vector((h.x + s * 0.055 * k, 0, h.z))
    v, f, uv = ellipsoid(c, (0.060 * k, 0.050 * k, 0.036 * k), 16, 10)
    B.add(v, f, M["limb"], uv, w)
    if s < 0:                                    # fist: fingers wrap around the Y axis
        g = Vector((h.x - 0.085 * k, 0, h.z - 0.030))
        for i in range(4):
            y = (-0.040 + i * 0.027) * k
            pts = [g + Vector((math.cos(a) * 0.036 * k, y, math.sin(a) * 0.036 * k)) for a in np.linspace(1.0, 5.0, 9)]
            v, f, uv = tube(pts, 0.0155 * k, 9)
            B.add(v, f, M["limb"], uv, w)
        pts = [Vector((h.x - 0.040, -0.045 * k, h.z - 0.01)), g + Vector((0.0, -0.062 * k, -0.034 * k)), g + Vector((-0.030 * k, -0.056 * k, -0.030 * k))]
        v, f, uv = tube(bezier(pts[0], pts[0].lerp(pts[1], 0.6), pts[1], pts[2], 7), 0.017 * k, 9)
        B.add(v, f, M["limb"], uv, w)
    else:
        for i in range(4):
            y = (-0.036 + i * 0.024) * k
            ln = (0.075, 0.085, 0.080, 0.062)[i] * k
            b = c + Vector((0.040 * k, y, 0.004))
            pts = bezier(b, b + Vector((ln * 0.5, y * 0.1, 0.004)), b + Vector((ln * 0.85, y * 0.15, -ln * 0.25)), b + Vector((ln * 0.95, y * 0.15, -ln * 0.55)), 7)
            v, f, uv = tube(pts, [0.0165 * k, 0.0165 * k, 0.016 * k, 0.0155 * k, 0.015 * k, 0.0145 * k, 0.014 * k], 9)
            B.add(v, f, M["limb"], uv, w)
        b = c + Vector((-0.010, -0.040 * k, -0.004))
        v, f, uv = tube(bezier(b, b + Vector((0.02, -0.03, 0)), b + Vector((0.04, -0.045, -0.01)), b + Vector((0.065 * k, -0.045 * k, -0.02)), 6), 0.017 * k, 9)
        B.add(v, f, M["limb"], uv, w)


def leg(B, M, J, s, n, lw):
    a, kn, an = J["thigh" + n][0], J["shin" + n][0], J["foot" + n][0]
    x = a.x
    pts, rad, off = [], [], []
    H = a.z - an.z
    for i in range(19):
        t = i / 18
        r = 0.088 - 0.036 * t + 0.010 * math.exp(-((t - 0.22) / 0.16) ** 2) + 0.017 * math.exp(-((t - 0.64) / 0.11) ** 2) - 0.006 * math.exp(-((t - 0.49) / 0.05) ** 2)
        calf = 0.014 * math.exp(-((t - 0.64) / 0.11) ** 2)
        pts.append((x, calf, a.z - H * t)); rad.append(r * lw)
    v, f, uv = tube(pts, rad, 16)
    ws = []
    for p in v:
        t = (a.z - p[2]) / H
        k = float(smooth(0.40, 0.60, np.float64(t)))
        ws.append({"thigh" + n: 1 - k, "shin" + n: k})
    B.add(v, f, M["limb"], uv, ws)
    # sock: ribbed tube with two stripes
    for z0, z1, m, dr in ((0.075, 0.185, "white", 0.006), (0.150, 0.163, "accent", 0.0085), (0.170, 0.181, "accent", 0.0085)):
        zs = np.linspace(z0, z1, 5 if m == "white" else 3)
        rr = []
        for z in zs:
            t = (a.z - z) / H
            r = 0.088 - 0.036 * t + 0.017 * math.exp(-((t - 0.64) / 0.11) ** 2)
            rr.append(r * lw + dr)
        v, f, uv = tube([(x, 0.004, z) for z in zs], rr, 18, caps=False)
        B.add(v, f, M[m], uv, {"shin" + n: 1})
    v, f, uv = grid(lambda u, t: Vector((x + math.cos(u * math.tau) * lerp(0.05 * lw, 0.066 * lw, t), 0.004 + math.sin(u * math.tau) * lerp(0.05 * lw, 0.066 * lw, t), 0.185 + 0.002 * t)), 18, 1)
    shoe(B, M, x, s, n)


def shoe(B, M, x, s, n):
    w = {"foot" + n: 1}
    y0, y1 = 0.095, -0.215                     # heel, toe
    half = lambda t: (0.050 + 0.020 * math.sin(min(t * 1.25, 1) * math.pi * 0.62)) * (1 - max(0, t - 0.80) ** 2 * 9.0)
    def ring(z, grow, lift=0.0):
        pts = []
        N = 32
        for i in range(N):
            a = i / N * math.tau
            t = 0.5 - 0.5 * math.cos(a)        # heel -> toe -> heel
            sd = 1 if a < math.pi else -1
            hw = half(t) * abs(math.sin(a)) ** 0.42 + grow * abs(math.sin(a))
            y = lerp(y0 + grow, y1 - grow, t)
            toe = max(0, t - 0.7) * 0.09
            pts.append(Vector((x + sd * hw + 0.006 * s * math.sin(t * math.pi) , y, z + toe + lift * t)))
        return pts
    def loft(rings, m, cap=(True, True)):
        N = len(rings[0])
        vs = [p for r in rings for p in r]
        fs = []
        for j in range(len(rings) - 1):
            for i in range(N):
                a, b = j * N + i, j * N + (i + 1) % N
                fs.append((a, b, b + N, a + N))
        if cap[0]: fs.append(tuple(reversed(range(N))))
        if cap[1]: fs.append(tuple(range(len(vs) - N, len(vs))))
        # rings run heel->toe on +X first: check orientation
        c0 = sum(vs, Vector()) / len(vs)
        f0 = fs[N // 4]
        nrm = (vs[f0[1]] - vs[f0[0]]).cross(vs[f0[2]] - vs[f0[0]])
        if nrm.dot(vs[f0[0]] - c0) < 0:
            fs = [tuple(reversed(q)) for q in fs]
        B.add(vs, fs, M[m], None, w)
    loft([ring(0.000, 0.000), ring(0.004, 0.009), ring(0.026, 0.011), ring(0.032, 0.006)], "sole")
    loft([ring(0.012, 0.0125), ring(0.020, 0.0125)], "accent", (False, False))
    # upper: shrinks toward an ankle opening
    def up(t):
        base = ring(0.030, 0.004)
        out = []
        for p in base:
            k = t
            fy = (p.y - y0) / (y1 - y0)
            ht = lerp(0.082, 0.028, float(smooth(0.30, 0.95, np.float64(fy))))
            ax, ay = x, 0.012
            q = Vector((lerp(p.x, ax + (p.x - ax) * 0.80, k), lerp(p.y, ay + (p.y - ay) * (0.52 if fy > 0.3 else 0.80), k ** 1.7), p.z + ht * math.sin(k * math.pi / 2)))
            out.append(q)
        return out
    loft([up(t) for t in (0, 0.2, 0.45, 0.7, 0.88, 1.0)], "shoe", (False, True))
    # tongue + laces + side flash
    v, f, uv = tube(bezier((x, -0.060, 0.104), (x, -0.045, 0.120), (x, -0.036, 0.130), (x, -0.030, 0.142), 5), [0.030, 0.031, 0.030, 0.028, 0.024], 12, squash=0.35)
    B.add(v, f, M["white"], uv, w)
    for i in range(3):
        y, z = -0.070 - i * 0.026, 0.103 - i * 0.0125
        v, f, uv = tube([(x - 0.030, y, z - 0.004), (x - 0.012, y - 0.002, z + 0.004), (x + 0.012, y - 0.002, z + 0.004), (x + 0.030, y, z - 0.004)], 0.0048, 7)
        B.add(v, f, M["white"], uv, w)
    for sd in (1, -1):
        pts = bezier((x + sd * 0.060, 0.050, 0.060), (x + sd * 0.071, 0.0, 0.048), (x + sd * 0.078, -0.05, 0.047), (x + sd * 0.071, -0.095, 0.072), 8)
        v, f, uv = tube(pts, [0.003, 0.006, 0.008, 0.009, 0.009, 0.008, 0.006, 0.003], 8)
        B.add(v, f, M["accent"], uv, w)


def outward(v, f, c):
    q = f[len(f) // 2]
    n = (Vector(v[q[1]]) - Vector(v[q[0]])).cross(Vector(v[q[2]]) - Vector(v[q[0]]))
    return n.dot(Vector(v[q[0]]) - c)


def mouth(M, c, arm):
    """A patch that follows the body; mouth.gdshader draws on it."""
    W, zc = 0.15, mouth_z(c)
    v, f, uv = grid(lambda u, t: face_point(c, (u * 2 - 1) * W, zc + (t * 2 - 1) * W, 0.007), 24, 24, wrap=False)
    q = f[len(f) // 2]
    if (Vector(v[q[1]]) - Vector(v[q[0]])).cross(Vector(v[q[2]]) - Vector(v[q[0]])).y > 0:
        f = [tuple(reversed(x)) for x in f]
    Mo = Mesh("Mouth")
    Mo.add(v, f, M["mouth"], uv, {"top": 1})
    Mo.build(arm)


# ---------------------------------------------------------------- wardrobe: what makes each one a character

def leaf(base, d, up, length, width, curl=0.3, n=7, thick=0.004):
    """Pointed, creased leaf as a thin closed strip."""
    d, up = Vector(d).normalized(), Vector(up).normalized()
    sd = d.cross(up).normalized()
    top, bot = [], []
    for j in range(n + 1):
        t = j / n
        w = width * math.sin(math.pi * min(1, (t * 0.86 + 0.14))) ** 0.8 * (1 if t < 1 else 0)
        ctr = Vector(base) + d * length * t + up * (length * curl * (t * t if curl > 0 else -t * t) * (1 if curl > 0 else -1))
        for q, lst in ((thick, top), (-thick, bot)):
            lst.append([ctr + sd * w + up * (0.25 * w + q), ctr + up * q, ctr - sd * w + up * (0.25 * w + q)])
    vs = [p for r in top for p in r] + [p for r in bot for p in r]
    o = len(top) * 3
    fs = []
    for j in range(n):
        for i in range(2):
            a = j * 3 + i
            fs.append((a, a + 1, a + 4, a + 3))
            fs.append((o + a + 3, o + a + 4, o + a + 1, o + a))
        fs.append((j * 3, j * 3 + 3, o + j * 3 + 3, o + j * 3))
        fs.append((j * 3 + 5, j * 3 + 2, o + j * 3 + 2, o + j * 3 + 5))
    f0 = fs[0]
    nn = (vs[f0[1]] - vs[f0[0]]).cross(vs[f0[2]] - vs[f0[0]])
    if nn.dot(up) < 0:
        fs = [tuple(reversed(q)) for q in fs]
    return vs, fs, None

def band(B, m, c, t, h, off=0.010, bones=None, u0=0, u1=1, sag=0.0):
    """Cloth band hugging the body at height t."""
    sh = c["sh"]
    H = sh(0, 1).z - sh(0, 0).z
    def f(u, k):
        a = lerp(u0, u1, u) * math.tau
        tt = t + (k - 0.5) * h / H + sag * math.sin(a)
        p, q = sh(a, tt), sh(a, tt + 0.002)
        n = Vector((math.cos(a), math.sin(a), 0))
        bulge = off * (0.35 + 0.65 * math.sin(k * math.pi) ** 0.5) if 0 < k < 1 else off * 0.1
        return p + n * bulge
    v, fc, uv = grid(f, 48, 6)
    B.add(v, fc, m, uv, bones or {"top": 1})

def stem(B, m, p, w, l=0.07, r=0.016, lean=(0.02, 0.0)):
    v, f, uv = tube(bezier(p, Vector(p) + Vector((0, 0, l * 0.5)), Vector(p) + Vector((lean[0], lean[1], l * 0.8)), Vector(p) + Vector((lean[0] * 2, lean[1] * 2, l)), 6), [r * 1.2, r, r * 0.85, r * 0.85, r, r * 1.15], 9)
    B.add(v, f, m, uv, w)

def w_mango(B, M, c, J, top):
    tip = c["sh"](0, 0.985)
    ctr = Vector((c["sh"](0, 1).x, 0, top - 0.012))
    stem(B, M["pit"], ctr, {"tuft": 1}, 0.07, 0.015, (-0.02, 0))
    for a, l in ((0.5, 0.21), (2.5, 0.16), (-1.3, 0.13)):
        v, f, uv = leaf(ctr + Vector((0, 0, 0.045)), (math.cos(a), math.sin(a), 0.55), (0, 0, 1), l, 0.034, -0.38)
        B.add(v, f, M["leaf"], uv, {"tuft": 0.4, "tuft2": 0.6})
    chain(B, M, c, 0.545, 0.013)

def chain(B, M, c, t, r):
    sh = c["sh"]
    N = 34
    for i in range(N):
        a = i / N * math.tau
        tt = t - 0.15 * max(0, -math.sin(a)) ** 1.5
        p = sh(a, tt)
        n = Vector((math.cos(a), math.sin(a), 0))
        v, f, uv = ellipsoid(p + n * 0.007, (r, r, r * 0.8), 8, 6)
        B.add(v, f, M["gold"], uv, {"body": 0.7, "top": 0.3})
    p = sh(1.5 * math.pi, t - 0.195) + Vector((0, -0.014, 0))
    # medal: a tiny racket
    v, f, uv = ellipsoid(p, (0.032, 0.009, 0.036), 16, 10)
    B.add(v, f, M["gold"], uv, {"body": 0.7, "top": 0.3})
    v, f, uv = tube([p + Vector((0, 0, -0.03)), p + Vector((0, 0, -0.065))], 0.008, 8)
    B.add(v, f, M["gold"], uv, {"body": 0.7, "top": 0.3})

def w_melon(B, M, c, J, top):
    stem(B, M["leaf"], (0, 0, top - 0.012), {"tuft": 1}, 0.10, 0.017, (0.04, 0.01))
    pts = [Vector((0.05 + 0.026 * math.cos(t * 2.4), 0.026 * math.sin(t * 2.4), top + 0.075 + 0.010 * t)) for t in np.linspace(0, 6, 26)]
    v, f, uv = tube(pts, 0.0055, 6)
    B.add(v, f, M["leaf2"], uv, {"tuft": 0.3, "tuft2": 0.7})
    band(B, M["accent"], c, 0.900, 0.080, 0.012, sag=0.010)
    # bandana knot at the back
    k = c["sh"](0.5 * math.pi, 0.900) + Vector((0, 0.022, 0))
    v, f, uv = ellipsoid(k, (0.030, 0.022, 0.026), 12, 8)
    B.add(v, f, M["accent"], uv, {"top": 1})
    for s, l in ((1, 0.17), (-1, 0.13)):
        v, f, uv = leaf(k, (s * 0.5, 0.35, -0.8), (0, 1, 0.3), l, 0.030, 0.25)
        B.add(v, f, M["accent"], uv, {"top": 0.5, "tuft": 0.5})

def w_pine(B, M, c, J, top):
    import random
    rnd = random.Random(4)
    for ring_i, (n, tilt, ln) in enumerate(((9, 1.05, 0.20), (8, 0.70, 0.27), (7, 0.40, 0.32), (4, 0.14, 0.36))):
        for i in range(n):
            a = i / n * math.tau + ring_i * 0.4 + rnd.uniform(-0.1, 0.1)
            d = Vector((math.cos(a) * math.sin(tilt), math.sin(a) * math.sin(tilt), math.cos(tilt)))
            b = Vector((math.cos(a) * 0.05 * (1 - ring_i * 0.22), math.sin(a) * 0.05 * (1 - ring_i * 0.22), top - 0.03 + ring_i * 0.012))
            upv = Vector((-math.cos(a) * math.cos(tilt), -math.sin(a) * math.cos(tilt), math.sin(tilt)))
            v, f, uv = leaf(b, d, upv, ln * rnd.uniform(0.9, 1.08), 0.030, -0.28)
            ws = [{"tuft": 1 - min(1, max(0, (p[2] - top) / 0.22)), "tuft2": min(1, max(0, (p[2] - top) / 0.22))} for p in v]
            B.add(v, f, M["leaf"] if (i + ring_i) % 3 else M["leaf2"], uv, ws)
    shades(B, M, c, 1.18)

def shades(B, M, c, k):
    r = c["er"] * k
    y = min(eye_center(c, 1).y - c["er"] * 0.55, face_point(c, 0, eye_center(c, 1).z).y) - 0.012
    for s in (1, -1):
        ec = eye_center(c, s)
        def rim(a, q=1.0):      # aviator teardrop
            x = math.cos(a) * r * q * 1.06
            z = math.sin(a) * r * q * (0.86 if math.sin(a) > 0 else 1.05)
            x += s * 0.012 * -math.sin(a) * 0.5
            return Vector((ec.x + x, y + 0.045 * (abs(ec.x + x) / 0.22) ** 2, ec.z + z - 0.004))
        ctr = Vector((ec.x, y - 0.006, ec.z - 0.004))
        vs, fs = [ctr], []
        for q in (0.5, 1.0):
            for i in range(28):
                p = rim(i / 28 * math.tau, q)
                p.y -= 0.006 * (1 - q)
                vs.append(p)
        for i in range(28):
            j = (i + 1) % 28
            fs += [(0, 1 + i, 1 + j), (1 + i, 29 + i, 29 + j, 1 + j)]
        q = fs[1]
        if (vs[q[1]] - vs[q[0]]).cross(vs[q[2]] - vs[q[0]]).y > 0:
            fs = [tuple(reversed(x)) for x in fs]
        B.add(vs, fs, M["lens"], None, {"top": 1})
        pts = [rim(i / 28 * math.tau) for i in range(29)]
        v, f, uv = tube(pts, 0.0055, 7, caps=False)
        B.add(v, f, M["gold"], uv, {"top": 1})
        a = rim(0.35 if s > 0 else math.pi - 0.35)
        tp = c["sh"](0.0 if s > 0 else math.pi, c["ft"])
        v, f, uv = tube([a, Vector((tp.x * 0.99 + s * 0.012, a.y * 0.5, a.z)), Vector((tp.x + s * 0.010, 0.03, a.z))], 0.005, 7)
        B.add(v, f, M["gold"], uv, {"top": 1})
    a, b = eye_center(c, 1), eye_center(c, -1)
    g = c["eg"] - r * 1.02
    for dz in (0.012, 0.034):
        v, f, uv = tube([(g, y - 0.0, a.z + dz), (0, y - 0.006, a.z + dz + 0.006), (-g, y - 0.0, a.z + dz)], 0.0048, 7)
        B.add(v, f, M["gold"], uv, {"top": 1})

def w_banana(B, M, c, J, top):
    sh = c["sh"]
    for i in range(4):                             # half-open peel worn like a popped collar
        a0 = (i + 0.5) / 4 * math.tau
        def f(u, t, side=0):
            a = a0 + (u - 0.5) * (math.tau / 4) * 0.99 * (1 - 0.72 * t ** 1.6)
            b = sh(a, 0.55)
            n = Vector((math.cos(a0), math.sin(a0), 0))
            out = 0.012 + 0.22 * math.sin(min(t * 1.25, 1) * math.pi * 0.62)
            z = 0.055 * math.sin(min(1, t * 2.2) * math.pi * 0.5) - 0.42 * max(0, t - 0.28) ** 1.35
            ctr = sh(a0, 0.55)
            p = b.lerp(ctr, 0.55 * t) + n * out * (0.55 + 0.45 * t) + Vector((0, 0, z))
            return p + n * (0.008 if side else 0.0) + Vector((0, 0, 0.004 if side else 0))
        for sd, m in ((0, "peelin"), (1, "peel")):
            v, fc, uv = grid(lambda u, t: f(u, t, sd), 10, 12, wrap=False)
            mid = Vector((0, sh(0, 0.55).y, sh(0, 0.55).z + 0.1))
            o = outward(v, fc, mid)
            if (o < 0) == (sd == 1):
                fc = [tuple(reversed(q)) for q in fc]
            zz = sh(0, 0.605).z
            ws = [{"top": 0.75, "tuft": 0.25} for p in v]
            B.add(v, fc, M[m], uv, ws)
    band(B, M["accent"], c, 0.935, 0.050, 0.010)

def w_berry(B, M, c, J, top):
    ctr = Vector((0, 0, top - 0.030))
    for i in range(11):                             # calyx
        a = i / 11 * math.tau
        v, f, uv = leaf(ctr + Vector((math.cos(a) * 0.05, math.sin(a) * 0.05, 0.028)), (math.cos(a), math.sin(a), 0.05), (0, 0, 1), 0.20 + 0.03 * math.sin(i * 2.3), 0.050, -0.42)
        B.add(v, f, M["leaf"], uv, {"tuft": 0.75, "top": 0.25})
    for i in range(7):                              # mohawk
        y = -0.12 + i * 0.042
        l = 0.15 + 0.07 * math.sin((i + 0.6) / 7 * math.pi)
        v, f, uv = leaf(ctr + Vector((0, y, 0.030)), (0, 0.45, 1), (0, -1, 0.45), l, 0.030, -0.35)
        ws = [{"tuft": 0.5, "tuft2": 0.5}] * len(v)
        B.add(v, f, M["leaf2"], uv, ws)

def w_lemon(B, M, c, J, top):
    stem(B, M["leaf"], (0, 0, top - 0.015), {"tuft": 1}, 0.045, 0.014, (0.01, 0))
    v, f, uv = leaf((0.01, 0, top + 0.012), (0.85, 0.25, 0.5), (0, 0, 1), 0.20, 0.045, -0.3)
    B.add(v, f, M["leaf"], uv, {"tuft": 0.4, "tuft2": 0.6})
    # visor
    band(B, M["accent"], c, 0.825, 0.048, 0.012, sag=0.02)
    sh = c["sh"]
    def br(u, t):
        a = math.pi * (1.13 + 0.74 * u)
        p = sh(a, 0.825 + 0.02 * math.sin(a))
        n = Vector((math.cos(a), math.sin(a) * 1.25, 0))
        fall = math.sin(u * math.pi) ** 0.6
        return p + n * (0.008 + 0.17 * t * fall) + Vector((0, 0, -0.012 - 0.055 * t * t * fall))
    for sd in (0, 1):
        v, f, uv = grid(lambda u, t: br(u, t) + Vector((0, 0, 0.007 * (1 - sd))), 22, 6, wrap=False)
        n0 = (Vector(v[f[60][1]]) - Vector(v[f[60][0]])).cross(Vector(v[f[60][2]]) - Vector(v[f[60][0]]))
        if (n0.z < 0) == (sd == 0):
            f = [tuple(reversed(q)) for q in f]
        B.add(v, f, M["accent"], uv, {"top": 1})

def w_avo(B, M, c, J, top):
    stem(B, M["pit"], (0, 0.03, top - 0.012), {"tuft": 1}, 0.05, 0.016, (0.0, 0.01))
    # the pit is a proud belly
    z = Z0 - 0.03 + 1.10 * 0.31
    p = face_point(c, 0, z)
    v, f, uv = ellipsoid((0, p.y + 0.055, z), (0.150, 0.150, 0.158), 28, 18)
    B.add(v, f, M["pit"], uv, {"body": 1})
    band(B, M["accent"], c, 0.935, 0.050, 0.012)
    v, f, uv = ellipsoid((0, p.y - 0.094, z - 0.01), (0.012, 0.006, 0.014), 8, 6)
    B.add(v, f, M["dark"], uv, {"body": 1})

def w_dragon(B, M, c, J, top):
    sh = c["sh"]
    rows = [(0.16, 7, 0.0), (0.34, 8, 0.5), (0.52, 8, 0.0), (0.70, 8, 0.5), (0.86, 7, 0.0)]
    for t, n, o in rows:
        for i in range(n):
            a = (i + o) / n * math.tau
            fr = abs(((a - 1.5 * math.pi + math.pi) % math.tau) - math.pi)
            if fr < 0.85 and t > 0.40:            # keep the face clear
                continue
            if t < 0.6 and t > 0.3 and abs(math.cos(a)) > 0.93:   # and the arms
                continue
            p, q = sh(a, t), sh(a, t + 0.04)
            up = (q - p).normalized()
            nrm = Vector((math.cos(a), math.sin(a), 0.15)).normalized()
            v, f, uv = leaf(p - nrm * 0.012, (up * 0.75 + nrm * 0.62), nrm, 0.20, 0.062, -0.30, thick=0.007)
            wd = wb2(p.z, J)
            tip = len(v) // 2
            m1 = B.add(v, f, M["accent"], uv, wd)
    for i in range(9):                              # crown of flames
        a = i / 9 * math.tau
        tilt = 0.55 if i % 2 else 0.25
        d = Vector((math.cos(a) * math.sin(tilt), math.sin(a) * math.sin(tilt), math.cos(tilt)))
        upv = Vector((-math.cos(a) * math.cos(tilt), -math.sin(a) * math.cos(tilt), math.sin(tilt)))
        v, f, uv = leaf(Vector((math.cos(a) * 0.045, math.sin(a) * 0.045, top - 0.035)), d, upv, 0.25 + 0.05 * (i % 3), 0.045, -0.30, thick=0.006)
        B.add(v, f, M["accent"], uv, {"tuft": 0.55, "tuft2": 0.45})
    # gold hoop earrings
    for s in (1, -1):
        p = sh(0 if s > 0 else math.pi, 0.60) + Vector((s * 0.006, -0.02, 0))
        pts = [p + Vector((s * 0.012, 0.028 * math.sin(k), -0.030 + 0.030 * math.cos(k))) for k in np.linspace(0, math.tau, 17)]
        v, f, uv = tube(pts, 0.0048, 7, caps=False)
        B.add(v, f, M["gold"], uv, {"top": 1})

def wb2(z, J):
    zt = J["top"][0].z
    t = float(smooth(zt - 0.14, zt + 0.10, np.float64(z)))
    return {"body": 1 - t, "top": t}

def petals(B, m, p, d, n, r, w, ws, curl=0.25):
    d = Vector(d).normalized()
    a = d.cross(Vector((0, 0, 1)) if abs(d.z) < 0.9 else Vector((1, 0, 0))).normalized()
    b = d.cross(a)
    for i in range(n):
        k = i / n * math.tau
        v, f, uv = leaf(p, a * math.cos(k) + b * math.sin(k) + d * 0.25, d, r, w, curl, 6)
        B.add(v, f, m, uv, ws)

def w_guava(B, M, c, J, top):
    ctr = Vector((0, 0, top - 0.012))
    v, f, uv = ellipsoid(ctr + Vector((0, 0, 0.004)), (0.040, 0.040, 0.016), 14, 8)
    B.add(v, f, M["pit"], uv, {"tuft": 1})
    for i in range(5):                              # the dry little crown every guava wears
        a = i / 5 * math.tau + 0.3
        v, f, uv = leaf(ctr + Vector((math.cos(a) * 0.028, math.sin(a) * 0.028, 0)), (math.cos(a) * 0.55, math.sin(a) * 0.55, 0.9), (-math.cos(a), -math.sin(a), 0.5), 0.085, 0.026, -0.35)
        B.add(v, f, M["pit"], uv, {"tuft": 0.8, "tuft2": 0.2})
    band(B, M["accent"], c, 0.885, 0.055, 0.012, sag=0.012)
    # a guava flower behind the ear
    p = c["sh"](0.02 * math.tau, 0.875) + Vector((0.016, -0.010, 0.010))
    d = Vector((0.80, -0.55, 0.25))
    petals(B, M["white"], p, d, 5, 0.085, 0.036, {"top": 1})
    v, f, uv = ellipsoid(p + d.normalized() * 0.022, (0.022, 0.022, 0.022), 12, 8)
    B.add(v, f, M["gold"], uv, {"top": 1})
    v, f, uv = leaf(p - Vector((0.004, 0, 0)), (0.35, 0.65, 0.35), (0.8, -0.2, 0.4), 0.14, 0.036, -0.25)
    B.add(v, f, M["leaf"], uv, {"top": 1})

def w_orange(B, M, c, J, top):
    ctr = Vector((0, 0, top - 0.010))
    petals(B, M["leaf"], ctr + Vector((-0.03, 0.02, 0.006)), (0, 0, 1), 5, 0.055, 0.020, {"tuft": 1}, -0.2)
    for d, l in (((-0.75, -0.45, 0.75), 0.24), ((-0.35, 0.85, 0.60), 0.18)):
        v, f, uv = leaf(ctr + Vector((-0.03, 0.02, 0.012)), d, (0, -0.4, 1), l, 0.058, -0.32)
        B.add(v, f, M["leaf"], uv, {"tuft": 0.5, "tuft2": 0.5})
    # freshly tapped: a bendy straw
    a, b, e = Vector((0.10, -0.03, top - 0.06)), Vector((0.135, -0.045, top + 0.17)), Vector((0.235, -0.105, top + 0.225))
    pts = [a.lerp(b, i / 12) for i in range(13)] + [b.lerp(e, (i + 1) / 6) for i in range(6)]
    n = 10
    v, f, uv = tube(pts, 0.0155, n)
    side = len(pts) - 1
    q = lambda k: k // n if k < side * n else side - 1
    for m, odd in (("white", 0), ("accent", 1)):
        B.add(v, [g for k, g in enumerate(f) if (q(k) // 2) % 2 == odd], M[m], None, {"tuft": 0.7, "tuft2": 0.3})
    band(B, M["accent"], c, 0.870, 0.070, 0.013, sag=0.012)
    band(B, M["white"], c, 0.870, 0.018, 0.0165, sag=0.012)

def w_apple(B, M, c, J, top):
    sh = c["sh"]
    ctr = Vector((0, 0, top - 0.010))
    stem(B, M["pit"], ctr, {"tuft": 1}, 0.17, 0.013, (0.025, 0.01))
    v, f, uv = leaf(ctr + Vector((0.018, 0, 0.105)), (0.85, 0.15, 0.45), (0, 0, 1), 0.21, 0.050, -0.32)
    B.add(v, f, M["leaf"], uv, {"tuft": 0.4, "tuft2": 0.6})
    # reading glasses
    y = min(eye_center(c, 1).y - c["er"] * 0.50, face_point(c, 0, eye_center(c, 1).z).y) - 0.010
    r, g = c["er"] * 1.18, c["eg"] * 1.02
    z = eye_center(c, 1).z - 0.004
    for s in (1, -1):
        pts = [Vector((s * g + math.cos(k) * r, y + 0.040 * (abs(s * g + math.cos(k) * r) / 0.22) ** 2, z + math.sin(k) * r * 1.12)) for k in np.linspace(0, math.tau, 33)]
        v, f, uv = tube(pts, 0.0068, 8, caps=False)
        B.add(v, f, M["accent"], uv, {"top": 1})
        a = max(pts, key=lambda p: p.x * s)
        tp = sh(0.0 if s > 0 else math.pi, c["ft"])
        v, f, uv = tube([a, Vector((tp.x + s * 0.010, a.y * 0.5, z + 0.01)), Vector((tp.x + s * 0.012, 0.03, z + 0.01))], 0.0058, 7)
        B.add(v, f, M["accent"], uv, {"top": 1})
    v, f, uv = tube([(g - r, y, z + 0.012), (0, y - 0.008, z + 0.026), (r - g, y, z + 0.012)], 0.0062, 7)
    B.add(v, f, M["accent"], uv, {"top": 1})
    # her good pearls
    for i in range(30):
        a = i / 30 * math.tau
        p = sh(a, 0.375 - 0.050 * max(0, -math.sin(a)) ** 1.5) + Vector((math.cos(a), math.sin(a), 0)) * 0.010
        v, f, uv = ellipsoid(p, (0.0215, 0.0215, 0.0215), 12, 8)
        B.add(v, f, M["white"], uv, {"body": 1})

def w_grape(B, M, c, J, top):
    sh = c["sh"]
    ez = eye_center(c, 1).z
    rows = 9
    for j in range(rows):
        t = 0.10 + 0.84 * j / (rows - 1)
        rad = sh(0, t).x
        n = max(5, round(math.tau * rad / 0.150))
        for i in range(n):
            a = (i + 0.5 * (j % 2)) / n * math.tau
            p = sh(a, t)
            if p.y < 0 and ((p.x / 0.285) ** 2 + ((p.z - ez + 0.075) / 0.265) ** 2 < 1):      # keep the face clear
                continue
            if abs(p.z - J["armL"][0].z) < 0.060 and abs(math.cos(a)) > 0.90:      # and the shoulders
                continue
            k = 0.088 + 0.010 * math.sin(i * 2.7 + j * 1.9)
            nrm = Vector((math.cos(a), math.sin(a), 0.0))
            v, f, uv = ellipsoid(p - nrm * 0.022, (k, k, k * 1.06), 16, 11)
            B.add(v, f, M["skin"], uv, wb2(p.z, J))
    ctr = Vector((0, 0, top - 0.005))
    stem(B, M["leaf"], ctr, {"tuft": 1}, 0.14, 0.017, (0.03, 0.01))
    v, f, uv = tube([ctr + Vector((-0.075, 0, 0.128)), ctr + Vector((0.05, 0.012, 0.140)), ctr + Vector((0.135, 0.01, 0.128))], 0.013, 9)      # the bit of vine it was cut from
    B.add(v, f, M["leaf"], uv, {"tuft": 0.7, "tuft2": 0.3})
    for d, l, w in (((-0.75, -0.35, 0.10), 0.24, 0.075), ((-0.55, 0.70, 0.12), 0.21, 0.066), ((0.80, 0.45, 0.10), 0.20, 0.062)):
        v, f, uv = leaf(ctr + Vector((0.01, 0, 0.115)), d, (0, 0, 1), l, w, -0.35, 9)
        B.add(v, f, M["accent"], uv, {"tuft": 0.5, "tuft2": 0.5})
    pts = [ctr + Vector((0.135 + 0.022 * math.cos(k * 2.3), -0.02 + 0.022 * math.sin(k * 2.3), 0.128 + 0.012 * k)) for k in np.linspace(0, 6, 26)]
    v, f, uv = tube(pts, 0.0052, 6)
    B.add(v, f, M["leaf2"], uv, {"tuft": 0.3, "tuft2": 0.7})

WARDROBE = {"mango": w_mango, "melon": w_melon, "pine": w_pine, "banana": w_banana, "berry": w_berry, "lemon": w_lemon, "avo": w_avo, "dragon": w_dragon, "guava": w_guava, "orange": w_orange, "apple": w_apple, "grape": w_grape}

for nm in args or CH:
    build(nm)
