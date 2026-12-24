"""Padel racket with real holes, and the ball. Racket: grip at the origin, head along -Y (Godot +Z), face normal Z (Godot +Y)."""
import sys, os
sys.path.insert(0, os.path.dirname(__file__))
from yb import *

reset()
cu = bpy.data.curves.new("face", "CURVE")
cu.dimensions = "2D"
cu.fill_mode = "BOTH"
cu.extrude = 0.0135
cu.bevel_depth = 0.0045
cu.bevel_resolution = 2

def poly(pts):
    s = cu.splines.new("POLY")
    s.points.add(len(pts) - 1)
    for p, q in zip(s.points, pts):
        p.co = (q[0], q[1], 0, 1)
    s.use_cyclic_u = True

CY, RX, RY = -0.345, 0.130, 0.145
def outline(a):
    x, y = math.cos(a), math.sin(a)
    k = max(0, y)                         # toward the handle: teardrop
    return (x * RX * (1 - 0.62 * k ** 2.2), CY + y * RY * (1 + 0.42 * k ** 2))
poly([outline(i / 72 * math.tau) for i in range(72)])
for iy in range(-5, 5):
    for ix in range(-5, 6):
        x, y = (ix + (0.5 if iy % 2 else 0)) * 0.0215, CY + 0.012 + iy * 0.0205
        if (x / (RX - 0.030)) ** 2 + ((y - CY) / (RY - 0.032)) ** 2 < 1:
            poly([(x + 0.0052 * math.cos(a), y + 0.0052 * math.sin(a)) for a in np.linspace(0, math.tau, 11)[:-1]])
tri = [(0, -0.185), (0.026, -0.150), (0.017, -0.118), (0, -0.108), (-0.017, -0.118), (-0.026, -0.150)]   # throat
poly(tri)
ob = bpy.data.objects.new("face", cu)
bpy.context.scene.collection.objects.link(ob)
bpy.context.view_layer.objects.active = ob
ob.select_set(True)
bpy.ops.object.convert(target="MESH")
ob = bpy.context.object
me = ob.data
R = Mesh("Racket")
face, rim, grip, white = mat("r_face", (0.1, 0.1, 0.12), 0.35), mat("r_rim", (0.9, 0.2, 0.2), 0.4), mat("r_grip", (0.05, 0.05, 0.06), 0.8), mat("r_white", (0.95, 0.95, 0.95), 0.4)
vs = [v.co.copy() for v in me.vertices]
uvs = [((v.x / 0.30) + 0.5, (v.y - (CY - 0.15)) / 0.30) for v in vs]
flat = [tuple(p.vertices) for p in me.polygons if abs(p.normal.z) > 0.9]
side = [tuple(p.vertices) for p in me.polygons if abs(p.normal.z) <= 0.9]
R.add(vs, flat, face, uvs, smooth=False)
R.add(vs, side, rim, uvs)
bpy.data.objects.remove(ob)
# handle with an overgrip spiral
pts, rad = [], []
for i in range(60):
    t = i / 59
    pts.append((0, 0.075 - 0.215 * t, 0))
    rad.append(0.0155 + 0.0012 * abs(math.sin(t * 26)))
v, f, uv = tube(pts, rad, 14, squash=0.82)
R.add(v, f, grip, uv)
v, f, uv = tube([(0, 0.070, 0), (0, 0.084, 0)], [0.0195, 0.0195], 14)
R.add(v, f, white, uv)
v, f, uv = tube([(0, -0.128, 0), (0, -0.142, 0)], [0.0185, 0.019], 14, squash=0.85)
R.add(v, f, white, uv)
R.build()
export("racket")

reset()
B = Mesh("Ball")
v, f, uv = ellipsoid((0, 0, 0), 1.0, 28, 18)
B.add(v, f, mat("felt", (0.8, 0.95, 0.2), 0.9), uv)
B.build()
export("ball")
