"""Shared helpers: mesh parts with materials/weights, 3D noise, texture writing, glTF export."""
import bpy, math, os, sys
import numpy as np
from mathutils import Vector, Matrix

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
MODELS = os.path.join(ROOT, "assets", "models")
TEX = os.path.join(ROOT, "assets", "tex")
os.makedirs(MODELS, exist_ok=True)
os.makedirs(TEX, exist_ok=True)


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


_mats = {}


def mat(name, color=(0.8, 0.8, 0.8), rough=0.5, metal=0.0, emit=0.0):
    m = bpy.data.materials.get(name)
    if m:
        return m
    color = tuple(((c + 0.055) / 1.055) ** 2.4 if c > 0.04045 else c / 12.92 for c in color)   # inputs are sRGB
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes.get("Principled BSDF")
    b.inputs["Base Color"].default_value = (*color, 1)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    if emit:
        b.inputs["Emission Color"].default_value = (*color, 1)
        b.inputs["Emission Strength"].default_value = emit
    m.use_backface_culling = True
    return m


class Mesh:
    """Accumulates geometry, then builds one object."""

    def __init__(self, name):
        self.name, self.v, self.f, self.uv, self.fm, self.w, self.smooth, self.col = name, [], [], [], [], [], [], []
        self.mats = []

    def add(self, verts, faces, m, uv=None, w=None, smooth=True, xf=None, col=None):
        """w: {bone: weight} for all verts, or list of dicts per vertex. uv per vertex."""
        o = len(self.v)
        verts = [Vector(p) for p in verts]
        if xf is not None:
            verts = [xf @ p for p in verts]
            if xf.determinant() < 0:
                faces = [tuple(reversed(f)) for f in faces]
        self.v += verts
        if m not in self.mats:
            self.mats.append(m)
        mi = self.mats.index(m)
        for f in faces:
            self.f.append(tuple(i + o for i in f))
            self.fm.append(mi)
            self.smooth.append(smooth)
        self.uv += list(uv) if uv is not None else [(0, 0)] * len(verts)
        self.w += list(w) if isinstance(w, list) else [w or {}] * len(verts)
        self.col += [col or (1, 1, 1, 1)] * len(verts)
        return range(o, o + len(verts))

    def build(self, arm=None, colors=False):
        me = bpy.data.meshes.new(self.name)
        me.from_pydata([tuple(p) for p in self.v], [], self.f)
        for m in self.mats:
            me.materials.append(m)
        me.polygons.foreach_set("material_index", self.fm)
        me.polygons.foreach_set("use_smooth", self.smooth)
        lay = me.uv_layers.new(name="UVMap")
        li = np.empty(len(me.loops), dtype=np.int32)
        me.loops.foreach_get("vertex_index", li)
        uv = np.array(self.uv, dtype=np.float32)[li]
        # fix the seam: faces spanning u=0/1
        starts = np.empty(len(me.polygons), dtype=np.int32)
        tot = np.empty(len(me.polygons), dtype=np.int32)
        me.polygons.foreach_get("loop_start", starts)
        me.polygons.foreach_get("loop_total", tot)
        for s, t, round_ in zip(starts, tot, self.smooth):      # flat quads really do span 0..1
            u = uv[s:s + t, 0]
            if round_ and u.max() - u.min() > 0.6 and u.max() <= 1.0:
                u[u < 0.3] += 1.0
        lay.data.foreach_set("uv", uv.ravel())
        if colors:
            ca = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
            ca.data.foreach_set("color", np.array(self.col, dtype=np.float32).ravel())
        me.update()
        ob = bpy.data.objects.new(self.name, me)
        bpy.context.scene.collection.objects.link(ob)
        if arm:
            names = {b for d in self.w for b in d}
            vg = {b: ob.vertex_groups.new(name=b) for b in names}
            for i, d in enumerate(self.w):
                s = sum(d.values()) or 1
                for b, x in d.items():
                    if x > 0.001:
                        vg[b].add([i], x / s, "REPLACE")
            mod = ob.modifiers.new("Armature", "ARMATURE")
            mod.object = arm
            ob.parent = arm
        return ob


# ---------------------------------------------------------------- primitives (verts, faces, uvs)

def grid(fn, nu, nv, wrap=True, cap0=False, cap1=False):
    """fn(u, v) -> point, u around, v along. Faces wind outward for u counter-clockwise seen from +v."""
    vs, uv, fs = [], [], []
    for j in range(nv + 1):
        for i in range(nu if wrap else nu + 1):
            vs.append(fn(i / nu, j / nv))
            uv.append((i / nu, j / nv))
    n = nu if wrap else nu + 1
    for j in range(nv):
        for i in range(nu):
            a, b = j * n + i, j * n + (i + 1) % n
            fs.append((a, b, b + n, a + n))
    if cap0:
        fs.append(tuple(reversed(range(n))))
    if cap1:
        fs.append(tuple(range(nv * n, nv * n + n)))
    return vs, fs, uv


def ellipsoid(c, r, nu=20, nv=12):
    rx, ry, rz = (r, r, r) if isinstance(r, (int, float)) else r

    def f(u, v):
        a, b = u * math.tau, (v - 0.5) * math.pi
        cb = max(math.cos(b), 1e-4)
        return (c[0] + rx * cb * math.cos(a), c[1] + ry * cb * math.sin(a), c[2] + rz * math.sin(b))
    return grid(f, nu, nv)


def frame(d):
    d = Vector(d).normalized()
    up = Vector((0, 0, 1)) if abs(d.z) < 0.95 else Vector((0, 1, 0))
    x = up.cross(d).normalized()
    return x, d.cross(x), d


def tube(path, rad, nu=14, caps=True, squash=1.0):
    """Tube along a list of points; rad is a number or a list; rounded ends."""
    path = [Vector(p) for p in path]
    n = len(path)
    rad = [rad] * n if isinstance(rad, (int, float)) else list(rad)
    if caps:
        d0 = (path[0] - path[1]).normalized()
        d1 = (path[-1] - path[-2]).normalized()
        a, ra, b, rb = path[0], rad[0], path[-1], rad[-1]
        L = sum((q - p).length for p, q in zip(path, path[1:])) * 0.35      # short fat tubes get flat ends, not spheres
        pre = [(a + d0 * min(ra, L) * math.sin(t), ra * math.cos(t)) for t in (1.55, 1.1, 0.6)]
        post = [(b + d1 * min(rb, L) * math.sin(t), rb * math.cos(t)) for t in (0.6, 1.1, 1.55)]
        path = [p for p, _ in pre] + path + [p for p, _ in post]
        rad = [r for _, r in pre] + rad + [r for _, r in post]
        n = len(path)
    vs, uv, fs = [], [], []
    x, y, d = frame(path[1] - path[0])
    for j in range(n):
        t = (path[min(j + 1, n - 1)] - path[max(j - 1, 0)]).normalized()
        x = (x - t * x.dot(t)).normalized()
        y = t.cross(x)
        for i in range(nu):
            a = i / nu * math.tau
            vs.append(path[j] + (x * math.cos(a) + y * math.sin(a) * squash) * rad[j])
            uv.append((i / nu, j / (n - 1)))
    for j in range(n - 1):
        for i in range(nu):
            a, b = j * nu + i, j * nu + (i + 1) % nu
            fs.append((a, b, b + nu, a + nu))
    return vs, fs, uv


def box(c, s, bevel=0.0):
    """Box with optional single-segment chamfer."""
    hx, hy, hz = s[0] / 2, s[1] / 2, s[2] / 2
    if bevel <= 0:
        vs = [(c[0] + x * hx, c[1] + y * hy, c[2] + z * hz) for z in (-1, 1) for y in (-1, 1) for x in (-1, 1)]
        fs = [(0, 2, 3, 1), (4, 5, 7, 6), (0, 1, 5, 4), (2, 6, 7, 3), (0, 4, 6, 2), (1, 3, 7, 5)]
        return vs, fs, None
    import bmesh
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co = Vector((v.co.x * s[0], v.co.y * s[1], v.co.z * s[2]))
    bmesh.ops.bevel(bm, geom=list(bm.edges), offset=min(bevel, min(s) * 0.45), segments=2, profile=0.5, affect="EDGES")
    vs = [tuple(v.co + Vector(c)) for v in bm.verts]
    bm.verts.index_update()
    fs = [tuple(v.index for v in f.verts) for f in bm.faces]
    bm.free()
    return vs, fs, None


def bezier(p0, p1, p2, p3, n):
    p0, p1, p2, p3 = map(Vector, (p0, p1, p2, p3))
    return [p0 * (1 - t) ** 3 + p1 * 3 * t * (1 - t) ** 2 + p2 * 3 * t * t * (1 - t) + p3 * t ** 3 for t in np.linspace(0, 1, n)]


# ---------------------------------------------------------------- noise & textures

def _hash(ix, iy, iz, seed):
    h = (ix.astype(np.int64) * 374761393 + iy.astype(np.int64) * 668265263 + iz.astype(np.int64) * 2147483647 + seed * 974711) & 0xFFFFFFFF
    h = ((h ^ (h >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((h ^ (h >> 16)) & 0xFFFF) / 65535.0


def noise3(x, y, z, seed=0):
    ix, iy, iz = np.floor(x), np.floor(y), np.floor(z)
    fx, fy, fz = x - ix, y - iy, z - iz
    ux, uy, uz = (f * f * f * (f * (f * 6 - 15) + 10) for f in (fx, fy, fz))
    r = 0
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1):
                w = (ux if dx else 1 - ux) * (uy if dy else 1 - uy) * (uz if dz else 1 - uz)
                r = r + w * _hash(ix + dx, iy + dy, iz + dz, seed)
    return r


def fbm(x, y, z, oct=4, seed=0):
    r, a, s = 0, 0.5, 0
    for o in range(oct):
        f = 2 ** o
        r = r + a * noise3(x * f, y * f, z * f, seed + o)
        s += a
        a *= 0.5
    return r / s


def cells(x, y, z, seed=0):
    """Worley noise: (distance to nearest point, its random id)."""
    ix, iy, iz = np.floor(x), np.floor(y), np.floor(z)
    best = np.full(x.shape, 9.0)
    ident = np.zeros(x.shape)
    for dx in (-1, 0, 1):
        for dy in (-1, 0, 1):
            for dz in (-1, 0, 1):
                cx, cy, cz = ix + dx, iy + dy, iz + dz
                px = cx + _hash(cx, cy, cz, seed)
                py = cy + _hash(cx, cy, cz, seed + 1)
                pz = cz + _hash(cx, cy, cz, seed + 2)
                d = np.sqrt((px - x) ** 2 + (py - y) ** 2 + (pz - z) ** 2)
                m = d < best
                best = np.where(m, d, best)
                ident = np.where(m, _hash(cx, cy, cz, seed + 3), ident)
    return best, ident


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def mix(a, b, t):
    a, b = np.asarray(a, dtype=float), np.asarray(b, dtype=float)
    return a + (b - a) * t[..., None]


def save_png(name, rgb):
    """rgb: H x W x 3, row 0 is v=0 (bottom). Values are written as-is (sRGB for colour maps)."""
    h, w = rgb.shape[:2]
    im = bpy.data.images.new(name, w, h, alpha=False)
    px = np.ones((h, w, 4), dtype=np.float32)
    px[..., :3] = np.clip(rgb, 0, 1)
    im.pixels.foreach_set(px.ravel())
    im.filepath_raw = os.path.join(TEX, name + ".png")
    im.file_format = "PNG"
    im.save()
    bpy.data.images.remove(im)


def normal_map(height, strength, wrap_u=True):
    dx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * strength
    dy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * strength
    dy[0] = dy[-1] = 0
    n = np.dstack([-dx, -dy, np.ones_like(height)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    return n * 0.5 + 0.5


def export(name, objs=None, anim=False):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs or bpy.context.scene.objects:
        o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(MODELS, name + ".glb"), use_selection=True, export_apply=False,
                              export_animations=anim, export_yup=True, export_morph=True, export_morph_normal=True,
                              export_vertex_color="ACTIVE" if any(o.type == "MESH" and o.data.color_attributes for o in (objs or bpy.context.scene.objects)) else "NONE")
    print("EXPORTED", name)
