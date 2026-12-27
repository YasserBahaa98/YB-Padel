"""The rooftop club: court.glb (frame, glass, fences, net), venue.glb (deck, bar, stands, palms...), crowd.glb (4 spectators).
Coordinates below are Godot's (x right, y up, z toward the home camera); G() converts to Blender."""
import sys, os, random
sys.path.insert(0, os.path.dirname(__file__))
from yb import *

def G(x, y, z):
    return (x, -z, y)

def bx(M, m, c, s, bevel=0.0, col=None, w=None):
    v, f, uv = box(G(*c), (s[0], s[2], s[1]), bevel)
    M.add(v, f, m, None, w, smooth=False, col=col)

def quad(M, m, a, b, c, d, uv):
    M.add([G(*p) for p in (a, b, c, d)], [(0, 1, 2, 3)], m, uv, smooth=False)

def tb(M, m, pts, r, nu=10, **k):
    v, f, uv = tube([G(*p) for p in pts], r, nu, **k)
    M.add(v, f, m, uv)

def ell(M, m, c, r, nu=14, nv=9, col=None):
    v, f, uv = ellipsoid(G(*c), (r[0], r[2], r[1]) if not isinstance(r, float) else r, nu, nv)
    M.add(v, f, m, uv, col=col)

def wall_h(z): return 4.0 if abs(z) > 8 else 3.0

# ================================================================ court
def court(name, HW):                             # HW: half the width, 5 m or 3 m for singles
    reset()
    steel, paint = mat("steel", (0.07, 0.08, 0.10), 0.35, 0.6), mat("frame", (0.10, 0.12, 0.16), 0.4, 0.3)
    glass, mesh, netm = mat("glass", (0.8, 0.95, 1.0), 0.05), mat("mesh", (0.2, 0.2, 0.22), 0.5, 0.5), mat("net", (0.1, 0.1, 0.1), 0.8)
    tape, pad, lamp = mat("tape", (0.95, 0.95, 0.95), 0.7), mat("pad", (0.95, 0.55, 0.12), 0.6), mat("lamp", (1.0, 0.95, 0.85), 0.3, 0, 1)
    C0 = Mesh("Frame")
    Gl, Fe0, Ne = Mesh("Glass"), Mesh("Fence"), Mesh("Net")
    BK = {1: (Mesh("BackS"), Mesh("BackFenceS")), -1: (Mesh("BackN"), Mesh("BackFenceN"))}   # hidden for the camera behind them
    P = 0.09
    for s in (1, -1):
        C, Fe = BK[s]
        for i in range(HW + 1):                           # back wall posts
            x = -HW + i * 2
            bx(C, steel, (x + (0.045 if i == HW else -0.045 if i == 0 else 0), 2.0, s * 10.06), (P, 4.0, P), 0.012)
        for y in (3.0, 4.0):
            bx(C, steel, (0, y, s * 10.06), (HW * 2 + 0.2, 0.06, 0.06), 0.01)
        bx(C, steel, (0, 0.04, s * 10.06), (HW * 2 + 0.2, 0.08, 0.07), 0.01)
        for i in range(HW):
            a, b = -HW + i * 2 + 0.05, -HW + i * 2 + 1.95
            quad(Gl, glass, (a, 0.08, s * 10.0), (b, 0.08, s * 10.0), (b, 2.97, s * 10.0), (a, 2.97, s * 10.0), [(0, 0), (1, 0), (1, 1), (0, 1)])
            quad(Fe, mesh, (a, 3.03, s * 10.02), (b, 3.03, s * 10.02), (b, 3.97, s * 10.02), (a, 3.97, s * 10.02), [(a, 0), (b, 0), (b, 0.94), (a, 0.94)])
            for x in (a + 0.10, b - 0.10):           # glass clamps
                for y in (0.7, 2.3):
                    bx(C, tape, (x - (0.10 if x < (a + b) / 2 else -0.10), y, s * 9.985), (0.10, 0.10, 0.03), 0.01)
        C, Fe = C0, Fe0
        for sx in (1, -1):
            X = sx * (HW + 0.06)
            for z in (2.0, 4.0, 6.0, 8.0):
                bx(C, steel, (X, (4.0 if z >= 8 else 3.0) / 2, s * z), (P, 4.0 if z >= 8 else 3.0, P), 0.012)
            bx(C, steel, (X, 4.0, s * 9.0), (0.06, 0.06, 2.1), 0.01)
            bx(C, steel, (X, 3.0, s * 9.0), (0.06, 0.06, 2.0), 0.01)
            bx(C, steel, (X, 3.0, s * 5.0), (0.06, 0.06, 6.0), 0.01)
            bx(C, steel, (X, 2.0, s * 7.0), (0.06, 0.06, 2.0), 0.01)
            bx(C, steel, (X, 0.04, s * 6.0), (0.07, 0.08, 8.1), 0.01)
            bx(C, steel, (X, 1.0, s * 4.0), (0.05, 0.05, 4.0), 0.01)
            for z0, z1, h in ((8.05, 9.95, 2.97), (6.05, 7.95, 1.97)):
                quad(Gl, glass, (sx * HW, 0.08, s * z0), (sx * HW, 0.08, s * z1), (sx * HW, h, s * z1), (sx * HW, h, s * z0), [(0, 0), (1, 0), (1, 1), (0, 1)])
            for z0, z1, y0, y1 in ((8.05, 9.95, 3.03, 3.97), (6.05, 7.95, 2.03, 2.97), (4.05, 5.95, 0.08, 2.97), (2.05, 3.95, 0.08, 2.97)):
                quad(Fe, mesh, (sx * (HW + 0.02), y0, s * z0), (sx * (HW + 0.02), y0, s * z1), (sx * (HW + 0.02), y1, s * z1), (sx * (HW + 0.02), y1, s * z0), [(z0, y0), (z1, y0), (z1, y1), (z0, y1)])
            # door jamb pads
            bx(C, pad, (X, 0.95, s * 1.96), (0.13, 1.9, 0.05), 0.02)
            # floodlights
            # fence post 4 m from the back wall that goes on up in a bow, bent outward and back over the court, with one lamp panel at its end. Only for show: no ball meets it
            px, pz = X, s * 6.0
            arc = []
            for i in range(25):
                t = i / 24
                a = math.radians(-50 + 118 * t)             # a bow: out from the fence, up, and back over the court
                arc.append((px + sx * (2.4 * math.cos(a) - 2.4 * math.cos(math.radians(-50))), 2.9 + 2.4 * (math.sin(a) - math.sin(math.radians(-50))), pz))
            tb(C, steel, [(px, 2.5, pz)] + arc, [0.06] * 14 + [0.052] * 12, 10)
            ex, ey, _ = arc[-1]
            for M_, mt, c, sz in ((C, paint, (ex - sx * 0.35, ey + 0.05, pz), (0.95, 0.09, 1.5)), (C, lamp, (ex - sx * 0.35, ey - 0.005, pz), (0.86, 0.03, 1.4))):
                v, f, uv = box(G(0, 0, 0), (sz[0], sz[2], sz[1]), 0.0)
                an = -sx * 0.22
                off = c[1] - ey
                v = [(ex - sx * 0.35 + p[0] * math.cos(an) + (p[2] + off) * math.sin(an), p[1] - pz, ey - p[0] * math.sin(an) + (p[2] + off) * math.cos(an)) for p in v]
                M_.add(v, f, mt, None, None, smooth=False)
    # net
    for sx in (1, -1):
        tb(C, steel, [(sx * HW, 0, 0), (sx * HW, 0.98, 0)], 0.045, 14)
        ell(C, pad, (sx * HW, 1.0, 0), (0.055, 0.045, 0.055))
    N = 24
    hy = lambda x: 0.88 + 0.04 * (abs(x) / HW) ** 2
    vs, uv, fs = [], [], []
    for i in range(N + 1):
        x = -(HW - 0.04) + (HW * 2 - 0.08) * i / N
        for k in range(5):
            y = 0.02 + (hy(x) - 0.03) * k / 4
            vs.append(G(x, y, 0.0)); uv.append((x, y))
    for i in range(N):
        for k in range(4):
            a = i * 5 + k
            fs.append((a, a + 5, a + 6, a + 1))
    Ne.add(vs, fs, netm, uv, smooth=False)
    for i in range(N):
        x0, x1 = -(HW - 0.04) + (HW * 2 - 0.08) * i / N, -(HW - 0.04) + (HW * 2 - 0.08) * (i + 1) / N
        for z in (0.012, -0.012):
            q = [(x0, hy(x0) - 0.055, z), (x1, hy(x1) - 0.055, z), (x1, hy(x1), z), (x0, hy(x0), z)]
            quad(Ne, tape, *(q if z > 0 else reversed(q)), [(0, 0)] * 4)
        quad(Ne, tape, (x0, hy(x0), 0.012), (x1, hy(x1), 0.012), (x1, hy(x1), -0.012), (x0, hy(x0), -0.012), [(0, 0)] * 4)
    bx(Ne, tape, (0, 0.44, 0), (0.05, 0.86, 0.02))
    for m in (C0, Gl, Fe0, Ne, *BK[1], *BK[-1]):
        m.build()
    export(name)
court("court", 5)
court("court_single", 3)

# ================================================================ venue
reset()
rnd = random.Random(11)
wood, dark, conc = mat("wood", (0.42, 0.25, 0.13), 0.6), mat("darkwood", (0.16, 0.10, 0.07), 0.5), mat("concrete", (0.55, 0.50, 0.45), 0.9)
cush, cush2, cream = mat("cushion", (0.88, 0.38, 0.22), 0.9), mat("cushion2", (0.10, 0.42, 0.44), 0.9), mat("cream", (0.93, 0.87, 0.76), 0.85)
black, chrome, gold = mat("black", (0.03, 0.03, 0.035), 0.4), mat("chrome", (0.8, 0.8, 0.82), 0.15, 1.0), mat("brass", (0.95, 0.70, 0.30), 0.25, 1.0)
leafm, leafd, trunk, pot = mat("palm", (0.16, 0.42, 0.13), 0.6), mat("palm2", (0.10, 0.30, 0.10), 0.6), mat("trunk", (0.40, 0.28, 0.18), 0.9), mat("pot", (0.80, 0.42, 0.26), 0.8)
bulb, neonp, neonc = mat("bulb", (1.0, 0.75, 0.38), 0.3, 0, 4), mat("neon_pink", (1.0, 0.18, 0.48), 0.3, 0, 5), mat("neon_cyan", (0.12, 0.85, 0.95), 0.3, 0, 5)
seat, seatw = mat("seat", (0.15, 0.24, 0.42), 0.7), mat("standframe", (0.13, 0.13, 0.15), 0.5, 0.4)
bot = [mat("bottle%d" % i, c, 0.12) for i, c in enumerate([(0.10, 0.45, 0.20), (0.75, 0.35, 0.08), (0.80, 0.85, 0.90), (0.55, 0.08, 0.14)])]
V = Mesh("Venue")
# parapet with a neon line
for a, b in (((-24, -26), (24, -26)), ((24, -26), (24, 26)), ((24, 26), (-24, 26)), ((-24, 26), (-24, -26))):
    cx, cz = (a[0] + b[0]) / 2, (a[1] + b[1]) / 2
    sx, sz = abs(a[0] - b[0]) + 0.5, abs(a[1] - b[1]) + 0.5
    bx(V, conc, (cx, 0.5, cz), (max(sx, 0.5) if sx > 1 else 0.5, 1.0, max(sz, 0.5) if sz > 1 else 0.5), 0.05)
    bx(V, wood, (cx, 1.03, cz), (sx + 0.1 if sx > 1 else 0.62, 0.07, sz + 0.1 if sz > 1 else 0.62), 0.02)
    k = 0.27
    bx(V, neonp, (cx - (k if cx > 1 else -k if cx < -1 else 0), 0.86, cz - (k if cz > 1 else -k if cz < -1 else 0)), (sx - 0.6 if sx > 1 else 0.03, 0.035, sz - 0.6 if sz > 1 else 0.03))
bx(V, conc, (0, -4.05, 0), (48.5, 8, 52.5))
# stands
for sx in (1, -1):
    for r in range(4):
        x = sx * (14.6 + r * 1.0)
        y = 0.42 * (r + 1)
        bx(V, seatw, (x, y / 2, 0), (1.0, y, 23.0))
        bx(V, wood, (x, y + 0.02, 0), (1.0, 0.04, 23.0), 0.01)
        for k in range(28):
            z = -11.0 + k * 0.815
            bx(V, seat if (k + r) % 5 else cush, (x + sx * 0.16, y + 0.22, z), (0.46, 0.09, 0.56), 0.03)
            bx(V, seat if (k + r) % 5 else cush, (x + sx * 0.38, y + 0.46, z), (0.07, 0.42, 0.56), 0.03)
    for z in (-11.6, 11.6):
        tb(V, chrome, [(sx * 14.2, 0.9, z), (sx * 18.4, 2.7, z)], 0.028, 8)
        for r in range(5):
            tb(V, chrome, [(sx * (14.2 + r), 0.0 + r * 0.42, z), (sx * (14.2 + r), 0.93 + r * 0.43, z)], 0.022, 8)
    bx(V, black, (sx * 14.02, 0.45, 0), (0.10, 0.90, 23.0), 0.02)       # ad board backing
# bar at the far end
def bar(z0, s):
    bx(V, dark, (0, 0.55, z0), (9.0, 1.10, 0.8), 0.04)
    bx(V, wood, (0, 1.13, z0 + s * 0.05), (9.4, 0.07, 1.05), 0.025)
    for i in range(18):
        bx(V, wood, (-4.35 + i * 0.512, 0.55, z0 + s * 0.42), (0.40, 0.95, 0.04), 0.015)
    bx(V, neonc, (0, 0.05, z0 + s * 0.46), (9.0, 0.03, 0.03))
    bx(V, neonp, (0, 1.06, z0 + s * 0.56), (9.2, 0.025, 0.025))
    bz = z0 - s * 2.0
    bx(V, dark, (0, 1.6, bz), (9.4, 3.2, 0.25), 0.03)
    for y in (1.25, 1.85, 2.45):
        bx(V, wood, (0, y, bz + s * 0.28), (8.8, 0.05, 0.34), 0.01)
        bx(V, bulb, (0, y - 0.04, bz + s * 0.18), (8.6, 0.012, 0.012))
        x = -4.2
        while x < 4.2:
            h, r = rnd.uniform(0.20, 0.36), rnd.uniform(0.035, 0.055)
            z = bz + s * 0.28
            tb(V, rnd.choice(bot), [(x, y + 0.03, z), (x, y + 0.03 + h * 0.6, z), (x, y + 0.03 + h * 0.75, z), (x, y + 0.03 + h, z)], [r, r, r * 0.35, r * 0.32], 9, caps=False)
            x += rnd.uniform(0.13, 0.24)
    bx(V, wood, (0, 3.35, z0 - s * 0.7), (10.4, 0.12, 3.6), 0.03)            # canopy
    for x in (-5.0, 5.0):
        tb(V, dark, [(x, 0, z0 + s * 0.9), (x, 3.3, z0 + s * 0.9)], 0.07, 10)
    for i in range(7):
        x = -3.9 + i * 1.3
        tb(V, chrome, [(x, 0.02, z0 + s * 1.25), (x, 0.74, z0 + s * 1.25)], 0.03, 8)
        tb(V, chrome, [(x, 0.0, z0 + s * 1.25), (x, 0.03, z0 + s * 1.25)], 0.20, 14)
        tb(V, cush, [(x, 0.74, z0 + s * 1.25), (x, 0.82, z0 + s * 1.25)], 0.19, 16)
        tb(V, black, [(x, 3.3, z0), (x, 2.55, z0)], 0.008, 5)
        ell(V, bulb, (x, 2.47, z0), 0.075, 10, 7)
        tb(V, gold, [(x, 2.60, z0), (x, 2.52, z0)], [0.03, 0.12], 14, caps=False)
bar(-20.5, 1)
# DJ booth at the home end, facing the court
bx(V, black, (0, 0.6, 20.0), (3.6, 1.2, 0.9), 0.06)
for i in range(9):
    bx(V, (neonp, neonc)[i % 2], (-1.6 + i * 0.4, 0.6, 19.54), (0.05, 0.25 + 0.7 * abs(math.sin(i * 1.7)), 0.02))
for x in (-0.9, 0.9):
    tb(V, chrome, [(x, 1.2, 20.0), (x, 1.24, 20.0)], 0.26, 24)
    tb(V, black, [(x, 1.24, 20.0), (x, 1.255, 20.0)], 0.24, 24)
bx(V, chrome, (0, 1.24, 20.0), (0.6, 0.08, 0.5), 0.02)
for x in (-3.4, 3.4, -4.6, 4.6):
    bx(V, black, (x, 1.1, 20.3), (0.95, 2.2, 0.8), 0.05)
    for y, r in ((0.55, 0.34), (1.30, 0.34), (1.92, 0.15)):
        tb(V, chrome, [(x, y, 19.90), (x, y, 19.87)], r, 20)
        ell(V, black, (x, y, 19.88), (r * 0.82, r * 0.82, 0.07))
# lounge sets
def sofa(x, z, rot, m, w=2.2):
    c, s = math.cos(rot), math.sin(rot)
    def p(a, y, b): return (x + a * c + b * s, y, z - a * s + b * c)
    X = Matrix.Translation(Vector(G(x, 0, z))) @ Matrix.Rotation(rot, 4, "Z")
    for cc, ss, mm in (((0, 0.18, 0), (w, 0.24, 0.95), dark), ((0, 0.38, 0.03), (w - 0.1, 0.22, 0.85), m), ((0, 0.68, -0.38), (w - 0.1, 0.50, 0.22), m),
                       ((-w / 2 + 0.1, 0.48, 0), (0.20, 0.40, 0.95), m), ((w / 2 - 0.1, 0.48, 0), (0.20, 0.40, 0.95), m), ((-0.55, 0.66, -0.18), (0.42, 0.40, 0.14), cream)):
        v, f, _ = box(G(*cc), (ss[0], ss[2], ss[1]), 0.05)
        V.add(v, f, mm, None, None, smooth=False, xf=X)
def table(x, z, umb=None):
    tb(V, wood, [(x, 0.42, z), (x, 0.47, z)], 0.48, 24)
    tb(V, dark, [(x, 0.0, z), (x, 0.42, z)], 0.05, 8)
    for i in range(3):
        a = i * 2.1 + x
        gx, gz = x + 0.24 * math.cos(a), z + 0.24 * math.sin(a)
        tb(V, rnd.choice(bot), [(gx, 0.48, gz), (gx, 0.62, gz)], [0.030, 0.042], 10)
    if umb:
        tb(V, wood, [(x, 0.4, z), (x, 2.7, z)], 0.03, 8)
        n = 16
        for i in range(n):
            a, b = i / n * math.tau, (i + 1) / n * math.tau
            m = umb if i % 2 else cream
            top, r = (x, 2.85, z), 1.65
            q1, q2 = (x + r * math.cos(a), 2.32, z + r * math.sin(a)), (x + r * math.cos(b), 2.32, z + r * math.sin(b))
            quad(V, m, q2, q1, top, top, [(0, 0)] * 4)
            quad(V, m, q1, q2, (x, 2.82, z), (x, 2.82, z), [(0, 0)] * 4)
for z, rs in ((-17.5, 0), (17.0, math.pi)):
    s = 1 if z > 0 else -1
    for x, m in ((-13.5, cush), (13.5, cush2), (-19.5, cush2), (19.5, cush)):
        sofa(x, z + s * 1.5, rs, m)
        sofa(x + 1.9, z, rs + math.pi / 2 * -s * -1, m, 1.5)
        table(x, z - s * 0.1, cush if m is cush2 else cush2)
# palms
def palm(x, z, h, seed):
    r = random.Random(seed)
    tb(V, pot, [(x, 0, z), (x, 0.55, z), (x, 0.70, z), (x, 0.72, z), (x, 0.66, z)], [0.40, 0.55, 0.58, 0.50, 0.44], 18, caps=False)
    tb(V, trunk, [(x, 0.60, z), (x, 0.655, z)], [0.5, 0.47], 14)
    lx, lz = r.uniform(-0.5, 0.5), r.uniform(-0.5, 0.5)
    pts = [(x + lx * (t ** 2), 0.5 + h * t, z + lz * (t ** 2)) for t in np.linspace(0, 1, 26)]
    tb(V, trunk, pts, [0.17 - 0.06 * t + (0.018 if i % 2 else 0) for i, t in enumerate(np.linspace(0, 1, 26))], 10)
    top = Vector(pts[-1])
    for i in range(15):
        a = i / 15 * math.tau + r.uniform(-0.15, 0.15)
        el = r.uniform(-0.1, 0.95)
        L = r.uniform(1.9, 2.5)
        prev = None
        for j in range(12):
            t = j / 11
            rad = L * t * math.cos(el * (1 - t * 0.6))
            y = L * (math.sin(el) * t - 0.95 * t * t)
            c = top + Vector((math.cos(a) * rad, y, math.sin(a) * rad))
            w = 0.36 * math.sin(math.pi * (0.10 + 0.88 * t)) ** 0.7
            sd = Vector((-math.sin(a), 0, math.cos(a)))
            cur = (c + sd * w - Vector((0, w * 0.5, 0)), c, c - sd * w - Vector((0, w * 0.5, 0)))
            if prev and True:
                for k in range(2):
                    p0, p1, q0, q1 = prev[k], prev[k + 1], cur[k], cur[k + 1]
                    gap = 0.72                     # notched fronds
                    q0b = p0.lerp(q0, gap) if k == 0 else q0
                    q1b = p1.lerp(q1, gap) if k == 1 else q1
                    m = leafm if (i + j) % 3 else leafd
                    quad(V, m, p0, p1, q1b, q0b, [(0, 0)] * 4)
                    quad(V, m, p1, p0, q0b, q1b, [(0, 0)] * 4)
            prev = cur
    for i in range(3):
        ell(V, trunk, top + Vector((0.13 * math.cos(i * 2.1), -0.12, 0.13 * math.sin(i * 2.1))), 0.10, 9, 7)
for i, (x, z, h) in enumerate(((-8.5, -18, 4.6), (8.5, -18, 5.2), (-21.5, -14, 4.2), (21.5, -14, 4.8), (-8, 21, 4.8), (8, 21, 4.4), (-21.5, 14, 5.0), (21.5, 14, 4.3), (-16.5, -23.5, 5.4), (16.5, -23.5, 5.0), (-16.5, 23.5, 5.0), (16.5, 23.5, 5.5))):
    palm(x, z, h, i)
# string lights zig-zag above the lounge ends and along the court
def cat(a, b, sag, n):
    pts = [(lerp_(a[0], b[0], t), lerp_(a[1], b[1], t) - sag * 4 * t * (1 - t), lerp_(a[2], b[2], t)) for t in np.linspace(0, 1, n)]
    tb(V, black, pts, 0.010, 5, caps=False)
    for p in pts[1:-1]:
        ell(V, bulb, (p[0], p[1] - 0.07, p[2]), 0.055, 8, 6)
def lerp_(a, b, t): return a + (b - a) * t
for s in (1, -1):
    pol = [(-12.3, 5.6, s * 14.5), (12.3, 5.6, s * 14.5), (-12.3, 5.6, s * 24.5), (12.3, 5.6, s * 24.5), (0, 6.4, s * 25)]
    for p in pol:
        tb(V, dark, [(p[0], 0, p[2]), p], 0.06, 8)
    cat(pol[0], pol[3], 0.8, 28); cat(pol[1], pol[2], 0.8, 28); cat(pol[2], pol[4], 0.5, 14); cat(pol[4], pol[3], 0.5, 14)
for sx in (1, -1):
    cat((sx * 12.3, 5.6, 14.5), (sx * 12.3, 5.6, -14.5), 1.1, 34)
# umpire chair and benches stand by the boards: players run all the way round the court
CH = 6.2
for a, b in ((-0.3, -0.3), (0.3, -0.3), (-0.3, 0.3), (0.3, 0.3)):
    tb(V, dark, [(CH + 6.9 + a * 1.5, 0, 0 + b * 1.6), (CH + 6.9 + a * 0.8, 1.75, b * 0.9)], 0.028, 7)
for i in range(4):
    tb(V, wood, [(CH + 6.52 + i * 0.05, 0.4 + i * 0.36, -0.38 + i * 0.04), (CH + 6.52 + i * 0.05, 0.4 + i * 0.36, 0.38 - i * 0.04)], 0.02, 6)
bx(V, wood, (CH + 6.95, 1.80, 0), (0.62, 0.07, 0.62), 0.02)
bx(V, cush, (CH + 7.22, 2.12, 0), (0.08, 0.60, 0.58), 0.03)
# benches with bags and towels
for sx in (-1,):
    for z in (-4.2, 4.2):
        bx(V, wood, (sx * 13.1, 0.46, z), (0.45, 0.06, 2.4), 0.02)
        for dz in (-1.0, 1.0):
            bx(V, dark, (sx * 13.1, 0.22, z + dz), (0.40, 0.44, 0.06), 0.015)
        bx(V, cush2 if z > 0 else cush, (sx * 13.1, 0.64, z + 0.5), (0.34, 0.30, 0.75), 0.09)
        bx(V, cream, (sx * 13.1, 0.51, z - 0.6), (0.40, 0.05, 0.45), 0.02)
        for k in range(3):
            tb(V, bot[2], [(sx * 12.85, 0.0, z - 0.2 + k * 0.12), (sx * 12.85, 0.2, z - 0.2 + k * 0.12)], 0.033, 9)
V.build()
export("venue")

# ================================================================ crowd: 4 spectators, vertex colour R = body tint mask, G = arm mask, B = face
reset()
skin, face = mat("c_body", (1, 1, 1), 0.6), mat("c_dark", (0.04, 0.03, 0.03), 0.5)     # simple faces only: two dots and a mouth
shapes = [(0.30, 0.34, 1.0, "round"), (0.21, 0.46, 1.0, "tall"), (0.27, 0.36, 0.75, "cone"), (0.32, 0.29, 1.0, "wide")]
for si, (rx, rz, tp, nm) in enumerate(shapes):
    M = Mesh("crowd_%d" % si)
    def f(u, t):
        a = u * math.tau
        r = rx * math.sqrt(max(0, 1 - (2 * t - 1) ** 2)) * (lerp_(tp, 2 - tp, t) if tp != 1 else 1)
        return Vector((r * math.cos(a), r * math.sin(a), 0.30 + 2 * rz * t))
    v, fc, uv = grid(f, 16, 10)
    M.add(v, fc, skin, uv, col=(1, 0, 0, 1))
    top = 0.30 + 2 * rz
    for i in range(5):
        a = i / 5 * math.tau
        p = Vector((0, 0, top - 0.01))
        d = Vector((math.cos(a) * 0.12, math.sin(a) * 0.12, 0.10))
        sd = Vector((-math.sin(a), math.cos(a), 0)) * 0.035
        M.add([p - sd, p + sd, p + d], [(0, 1, 2), (2, 1, 0)], skin, None, col=(0.3, 0, 0, 1), smooth=False)
    ez = 0.30 + 2 * rz * 0.64
    def skin_at(x, z):                                  # point on the front of the body
        t = (z - 0.30) / (2 * rz)
        r = rx * math.sqrt(1 - (2 * t - 1) ** 2) * (lerp_(tp, 2 - tp, t) if tp != 1 else 1)
        return (x, -math.sqrt(r * r - x * x), z)
    for s in (1, -1):
        v, fc, uv = ellipsoid(skin_at(s * 0.080, ez), (0.030, 0.016, 0.042), 10, 8)
        M.add(v, fc, face, uv, col=(0, 0, 1, 1))
        # arm: green channel = weight for the cheer animation
        v, fc, uv = tube([(s * rx * 0.88, 0, 0.30 + rz), (s * (rx + 0.13), -0.10, 0.22 + rz), (s * (rx + 0.12), -0.24, 0.32 + rz)], [0.042, 0.038, 0.050], 7)
        M.add(v, fc, skin, uv, col=(0.75, 1.0, 0.5 + 0.5 * s, 1))
        v, fc, uv = tube([(s * 0.10, 0.0, 0.34), (s * 0.11, -0.26, 0.30), (s * 0.11, -0.30, 0.04)], [0.055, 0.05, 0.055], 7)
        M.add(v, fc, skin, uv, col=(0.55, 0, 0, 1))
    v, fc, uv = tube([skin_at(x * 0.014, ez - 0.13 + 0.0014 * x * x) for x in range(-5, 6)], [0.006] + [0.010] * 9 + [0.006], 6)
    M.add(v, fc, face, uv, col=(0, 0, 1, 1))
    M.build(colors=True)
export("crowd")
