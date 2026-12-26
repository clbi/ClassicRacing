"""Small kit for building stylised cars with Blender's Python module (bpy).

A car is drawn in "flat space": the side silhouette is extruded to a constant
half width, so windows, grooves, lamps and trim can be cut and placed on flat
surfaces. Every part is then sliced into a fine grid and sent through the car's
warp(), which adds taper, tumblehome, flares and curvature to everything at once.

Flat space coordinates, in metres:
    x  right of the car's centre line
    s  distance behind the front bumper
    z  height above the ground
"""

import math

import bpy  # must come first: it provides bmesh and mathutils
import bmesh
import numpy as np
from mathutils import Vector

MATERIALS = {
    # name: (rgb, metallic, roughness, alpha, emission)
    "Paint": ((0.5, 0.5, 0.5), 0.0, 0.28, 1.0, 0),
    "Gap": ((0.012, 0.012, 0.013), 0.0, 0.9, 1.0, 0),
    "BlackTrim": ((0.022, 0.022, 0.024), 0.0, 0.55, 1.0, 0),
    "Chrome": ((0.78, 0.78, 0.8), 1.0, 0.18, 1.0, 0),
    "Glass": ((0.03, 0.045, 0.05), 0.0, 0.05, 0.28, 0),
    "HeadlightGlass": ((0.9, 0.93, 0.95), 0.0, 0.05, 0.22, 0),
    "BrakeLight": ((0.52, 0.006, 0.008), 0.0, 0.12, 1.0, 0),
    "RedReflector": ((0.40, 0.006, 0.008), 0.0, 0.15, 1.0, 0),
    "ReverseLight": ((0.8, 0.8, 0.78), 0.0, 0.2, 1.0, 0),
    "ClearLens": ((0.8, 0.8, 0.78), 0.0, 0.2, 1.0, 0),
    "Indicator": ((0.85, 0.20, 0.008), 0.0, 0.12, 1.0, 0),
    "Interior": ((0.045, 0.043, 0.042), 0.0, 0.85, 1.0, 0),
    "Seat": ((0.10, 0.09, 0.085), 0.0, 0.95, 1.0, 0),
    "Underbody": ((0.015, 0.015, 0.016), 0.0, 0.95, 1.0, 0),
    "Tyre": ((0.018, 0.018, 0.019), 0.0, 0.85, 1.0, 0),
    "Rim": ((0.55, 0.56, 0.58), 0.75, 0.32, 1.0, 0),
    "Plate": ((0.82, 0.82, 0.8), 0.0, 0.5, 1.0, 0),
    "Rubber": ((0.012, 0.012, 0.012), 0.0, 0.7, 1.0, 0),
    "Reflector": ((0.85, 0.86, 0.88), 1.0, 0.12, 1.0, 0),
    "Mirror": ((0.9, 0.9, 0.92), 1.0, 0.02, 1.0, 0),
    "Bulb": ((0.95, 0.93, 0.85), 0.0, 0.2, 1.0, 0),
    "BrakeDisc": ((0.30, 0.29, 0.28), 0.9, 0.38, 1.0, 0),
    "Caliper": ((0.10, 0.10, 0.10), 0.4, 0.6, 1.0, 0),
    "Headliner": ((0.42, 0.40, 0.36), 0.0, 0.95, 1.0, 0),
    "DoorCard": ((0.075, 0.068, 0.062), 0.0, 0.9, 1.0, 0),
    "Dial": ((0.75, 0.75, 0.72), 0.0, 0.6, 1.0, 0),
    "Needle": ((0.8, 0.12, 0.02), 0.0, 0.5, 1.0, 0),
}


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def material(name, override=None):
    mat = bpy.data.materials.get(name)
    if mat:
        return mat
    rgb, metallic, roughness, alpha, _ = MATERIALS[name]
    if override and name in override:
        rgb, metallic, roughness = override[name]
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (*rgb, 1)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Alpha"].default_value = alpha
    if alpha < 1:
        mat.surface_render_method = "BLENDED"
    mat.diffuse_color = (*rgb, alpha)
    return mat


# ---------- 2D outlines ----------

def rpoly(points, step=math.radians(9)):
    """Closed polygon from (a, b) or (a, b, radius) points, with rounded corners."""
    out = []
    n = len(points)
    for i in range(n):
        p = np.array(points[i][:2], float)
        r = points[i][2] if len(points[i]) > 2 else 0
        if r <= 0:
            out.append(tuple(p))
            continue
        a = np.array(points[i - 1][:2], float) - p
        b = np.array(points[(i + 1) % n][:2], float) - p
        la, lb = np.linalg.norm(a), np.linalg.norm(b)
        a, b = a / la, b / lb
        ang = math.acos(np.clip(a @ b, -1, 1))
        if math.pi - ang < 0.01:
            out.append(tuple(p))
            continue
        d = min(r / math.tan(ang / 2), la * 0.499, lb * 0.499)
        r = d * math.tan(ang / 2)
        centre = p + (a + b) / np.linalg.norm(a + b) * (r / math.sin(ang / 2))
        v0, v1 = p + a * d - centre, p + b * d - centre
        sweep = math.pi - ang
        k = max(2, int(math.ceil(sweep / step)))
        for j in range(k + 1):
            t = j / k
            v = (v0 * math.sin((1 - t) * sweep) + v1 * math.sin(t * sweep)) / math.sin(sweep)
            out.append(tuple(centre + v))
    clean = []
    for p in out:
        if not clean or math.dist(p, clean[-1]) > 1e-4:
            clean.append(p)
    if math.dist(clean[0], clean[-1]) < 1e-4:
        clean.pop()
    return clean


def area(poly):
    p = np.array(poly)
    q = np.roll(p, -1, 0)
    return 0.5 * float(np.sum(p[:, 0] * q[:, 1] - q[:, 0] * p[:, 1]))


def normals(poly):
    """Outward mitred offsets per vertex."""
    p = np.array(poly)
    e = np.roll(p, -1, 0) - p
    e /= np.linalg.norm(e, axis=1)[:, None]
    n = np.stack([e[:, 1], -e[:, 0]], 1) * (1 if area(poly) > 0 else -1)
    m = n + np.roll(n, 1, 0)
    m /= np.linalg.norm(m, axis=1)[:, None]
    c = np.clip(np.sum(m * n, 1), 0.35, 1)
    return m / c[:, None]


def grow(poly, d):
    return [tuple(v) for v in np.array(poly) + normals(poly) * d]


def rect(a0, b0, a1, b1, r=0.0):
    return rpoly([(a0, b0, r), (a1, b0, r), (a1, b1, r), (a0, b1, r)])


def circle(a, b, r, n=32):
    return [(a + r * math.cos(2 * math.pi * i / n), b + r * math.sin(2 * math.pi * i / n)) for i in range(n)]


def ribbon(path, w):
    """Thin closed outline around an open path; used for panel gaps."""
    p = np.array(path, float)
    d = np.gradient(p, axis=0)
    d /= np.linalg.norm(d, axis=1)[:, None]
    n = np.stack([-d[:, 1], d[:, 0]], 1) * w / 2
    return [tuple(v) for v in np.concatenate([p + n, (p - n)[::-1]])]


def path(points):
    """Open path with rounded corners."""
    ends = rpoly([points[0][:2], *points[1:-1], points[-1][:2]])
    return ends


# ---------- meshes ----------

def obj_from(verts, faces, mat, name="part"):
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(map(float, v)) for v in verts], [], faces)
    me.materials.append(material(mat))
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    return ob


AXES = {"x": lambda a, b, h: (h, a, b), "s": lambda a, b, h: (a, h, b), "z": lambda a, b, h: (a, b, h)}


def prism(poly, axis, lo, hi, mat):
    """Extrude an outline: axis x takes (s, z), axis s takes (x, z), axis z takes (x, s)."""
    n = len(poly)
    f = AXES[axis]
    verts = [f(a, b, lo) for a, b in poly] + [f(a, b, hi) for a, b in poly]
    faces = [list(range(n))[::-1], list(range(n, 2 * n))]
    faces += [[i, (i + 1) % n, n + (i + 1) % n, n + i] for i in range(n)]
    return obj_from(verts, faces, mat)


def pillow(poly, axis, lo, hi, r, mat, seg=4, both=True):
    """Extrusion with rounded rims. r is one radius, or one per outline point."""
    p = np.array(poly)
    nr = normals(poly)
    r = np.broadcast_to(np.asarray(r, float), (len(p),))
    rings = []
    th = [i / seg * math.pi / 2 for i in range(seg + 1)]
    low = [(lo + r * (1 - math.sin(t)), p - nr * (r * (1 - math.cos(t)))[:, None]) for t in reversed(th)]
    high = [(hi - r * (1 - math.sin(t)), p - nr * (r * (1 - math.cos(t)))[:, None]) for t in th]
    rings = low + high
    if not both:
        rings = [(np.full(len(p), lo), p)] + high
    f = AXES[axis]
    n = len(p)
    verts = [f(q[i][0], q[i][1], h[i]) for h, q in rings for i in range(n)]
    faces = [list(range(n))]
    for k in range(len(rings) - 1):
        faces += [[k * n + i, k * n + (i + 1) % n, (k + 1) * n + (i + 1) % n, (k + 1) * n + i] for i in range(n)]
    faces.append(list(range((len(rings) - 1) * n, len(rings) * n)))
    return obj_from(verts, faces, mat)


def ring(inner, outer, axis, lo, hi, mat):
    """Flat band between two outlines with the same number of points."""
    n = len(inner)
    f = AXES[axis]
    v = [f(*q, h) for h in (lo, hi) for loop in (inner, outer) for q in loop]
    faces = []
    for i in range(n):
        j = (i + 1) % n
        faces += [[2 * n + i, 2 * n + j, 3 * n + j, 3 * n + i], [i, j, n + j, n + i], [i, j, 2 * n + j, 2 * n + i], [n + i, n + j, 3 * n + j, 3 * n + i]]
    return obj_from(v, faces, mat)


def text(string, size, depth, mat, squeeze=1.0, extrude=0.0):
    """Raised letters facing -s, centred on the origin."""
    cu = bpy.data.curves.new("text", "FONT")
    cu.body = string
    cu.size = size
    cu.align_x, cu.align_y = "CENTER", "CENTER"
    cu.resolution_u = 2
    cu.extrude = extrude
    ob = bpy.data.objects.new("text", cu)
    bpy.context.scene.collection.objects.link(ob)
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    bpy.data.objects.remove(ob)
    out = bpy.data.objects.new("text", me)
    bpy.context.scene.collection.objects.link(out)
    me.materials.clear()
    me.materials.append(material(mat))
    move(out, lambda x, y, z: (x * squeeze, z - depth, y))
    if extrude:
        reverse(out)
    return out


def join(objs, name=None):
    objs = [o for o in objs if o]
    base = objs[0]
    if len(objs) > 1:
        with bpy.context.temp_override(active_object=base, object=base, selected_editable_objects=objs, selected_objects=objs):
            bpy.ops.object.join()
    if name:
        base.name = base.data.name = name
    return base


def reverse(ob):
    """Turn the faces round again after a mirroring move."""
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    bmesh.ops.reverse_faces(bm, faces=bm.faces)
    bm.to_mesh(ob.data)
    bm.free()


def boolean(ob, cutter, op="DIFFERENCE"):
    m = ob.modifiers.new("b", "BOOLEAN")
    m.operation = op
    m.solver = "MANIFOLD"
    m.object = cutter
    m.material_mode = "TRANSFER"
    with bpy.context.temp_override(object=ob, active_object=ob):
        bpy.ops.object.modifier_apply(modifier=m.name)
    bpy.data.objects.remove(cutter)
    return ob


def slice_mesh(ob, step):
    """Cut every face along a grid so that the warp bends it smoothly."""
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    if step:
        for axis in range(3):
            vals = [v.co[axis] for v in bm.verts]
            lo, hi = min(vals), max(vals)
            for k in range(math.ceil(lo / step), math.floor(hi / step) + 1):
                c = k * step + 1e-5
                if lo + 1e-3 < c < hi - 1e-3:
                    no = Vector((0, 0, 0))
                    no[axis] = 1
                    bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=no * c, plane_no=no, dist=1e-5)
    bm.to_mesh(ob.data)
    bm.free()


def move(ob, fn):
    co = np.empty(len(ob.data.vertices) * 3)
    ob.data.vertices.foreach_get("co", co)
    co = co.reshape(-1, 3)
    x, s, z = fn(co[:, 0].copy(), co[:, 1].copy(), co[:, 2].copy())
    ob.data.vertices.foreach_set("co", np.stack([x, s, z], 1).ravel())
    ob.data.update()


def smooth(ob, angle=32, flat=0.9):
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=2e-4)
    bmesh.ops.dissolve_degenerate(bm, edges=bm.edges, dist=1e-4)
    # merge the grid again wherever the warp left the surface flat
    bmesh.ops.dissolve_limit(bm, angle_limit=math.radians(flat), verts=bm.verts, edges=bm.edges, delimit={"MATERIAL"})
    bmesh.ops.triangulate(bm, faces=bm.faces)
    lim = math.radians(angle)
    for e in bm.edges:
        e.smooth = len(e.link_faces) == 2 and e.calc_face_angle(0) < lim and e.link_faces[0].material_index == e.link_faces[1].material_index
    for f in bm.faces:
        f.smooth = True
    bm.to_mesh(ob.data)
    bm.free()
    m = ob.modifiers.new("wn", "WEIGHTED_NORMAL")
    m.keep_sharp = True
    with bpy.context.temp_override(object=ob, active_object=ob):
        bpy.ops.object.modifier_apply(modifier=m.name)


def bump(v, lo, hi, soft):
    """1 between lo and hi, fading to 0 over soft on each side."""
    def ss(t):
        t = np.clip(t, 0, 1)
        return t * t * (3 - 2 * t)
    return ss((v - lo) / soft + 1) * ss((hi - v) / soft + 1)


def curve(points):
    """Smooth monotone interpolation through (position, value) points."""
    xs, ys = np.array(points, float).T
    h = np.diff(xs)
    d = np.diff(ys) / h
    m = np.zeros(len(xs))
    m[0], m[-1] = d[0], d[-1]
    for i in range(1, len(xs) - 1):
        if d[i - 1] * d[i] > 0:
            w1, w2 = 2 * h[i] + h[i - 1], h[i] + 2 * h[i - 1]
            m[i] = (w1 + w2) / (w1 / d[i - 1] + w2 / d[i])

    def f(v):
        v = np.clip(v, xs[0], xs[-1])
        i = np.clip(np.searchsorted(xs, v) - 1, 0, len(h) - 1)
        t = (v - xs[i]) / h[i]
        return ((1 + 2 * t) * (1 - t) ** 2 * ys[i] + t * (1 - t) ** 2 * h[i] * m[i]
                + t * t * (3 - 2 * t) * ys[i + 1] + t * t * (t - 1) * h[i] * m[i + 1])
    return f


class Car:
    """Collects parts in flat space and turns them into named glTF nodes."""

    def __init__(self, name, spec, silhouette, warp, colours):
        reset()
        self.name = name
        self.spec = spec
        self.hw = spec["width"] / 2
        self.warp = warp
        for key in MATERIALS:
            material(key, colours)
        self.sil = rpoly(silhouette)
        self.parts = []
        self.cutters = []
        self.step = 0.07
        self.body_step = 0.042
        self.origin_s = spec["front_overhang"] + spec["wheelbase"] / 2

    # silhouette lookups
    def _hits(self, v, axis):
        p = np.array(self.sil)
        q = np.roll(p, -1, 0)
        a, b = p[:, axis], q[:, axis]
        other = 1 - axis
        out = []
        for i in range(len(p)):
            if (a[i] - v) * (b[i] - v) <= 0 and abs(a[i] - b[i]) > 1e-9:
                out.append(p[i, other] + (q[i, other] - p[i, other]) * (v - a[i]) / (b[i] - a[i]))
        return out

    def _table(self, axis, pick):
        p = np.array(self.sil)[:, axis]
        vs = np.linspace(p.min() + 1e-4, p.max() - 1e-4, 900)
        return vs, np.array([pick(self._hits(v, axis)) for v in vs])

    def nose(self, z):
        if not hasattr(self, "_nose"):
            self._nose = self._table(1, min)
        return np.interp(z, *self._nose)

    def tail(self, z):
        if not hasattr(self, "_tail"):
            self._tail = self._table(1, max)
        return np.interp(z, *self._tail)

    def top(self, s):
        if not hasattr(self, "_top"):
            self._top = self._table(0, max)
        return np.interp(s, *self._top)

    # part placement
    def _attach(self, ob, where):
        slice_mesh(ob, self.step)
        if where == "nose":
            move(ob, lambda x, s, z: (x, s + self.nose(z), z))
        elif where == "tail":
            move(ob, lambda x, s, z: (x, self.tail(z) - s, z))
            reverse(ob)  # or the boolean solver takes the cutter for a hole
        elif where == "top":
            move(ob, lambda x, s, z: (x, s, z + self.top(s)))
        return ob

    def add(self, ob):
        self.parts.append(ob)
        return ob

    def side(self, poly, out, inn, mat, r=0.0, sides=(-1, 1)):
        """Outline in (s, z) placed on the body sides, from out outside to inn inside."""
        for sgn in sides:
            lo, hi = sorted((sgn * (self.hw + out), sgn * (self.hw - inn)))
            self.add(pillow(poly, "x", lo, hi, r, mat, 2) if r else prism(poly, "x", lo, hi, mat))

    def end(self, poly, out, inn, mat, where="nose", r=0.0, mirror=False):
        """Outline in (x, z) placed on the nose or tail."""
        polys = [poly] + ([[(-a, b) for a, b in poly]] if mirror else [])
        for p in polys:
            ob = pillow(p, "s", -out, inn, r, mat, 2) if r else prism(p, "s", -out, inn, mat)
            self.add(self._attach(ob, where))

    def lid(self, poly, out, inn, mat, r=0.0, mirror=False):
        """Outline in (x, s) placed on hood, roof or boot."""
        polys = [poly] + ([[(-a, b) for a, b in poly]] if mirror else [])
        for p in polys:
            ob = pillow(p, "z", -inn, out, r, mat, 2) if r else prism(p, "z", -inn, out, mat)
            self.add(self._attach(ob, "top"))

    def bumper(self, front, z0, z1, reach, corner=0.07, out=0.018, r=0.022, mat="BlackTrim", strip=None, setback=0.005):
        """Bumper that wraps round to the wheel arches, with an optional trim strip (z0, z1, material)."""
        a, o = (1, 0.0) if front else (-1, self.spec["length"])

        def shape(w, near, c):
            return rpoly([(-w, o + a * reach), (-w, o + a * near, c), (w, o + a * near, c), (w, o + a * reach)])
        self.add(pillow(shape(self.hw + out, setback, corner), "z", z0, z1, r, mat, 3))
        if strip:
            self.add(pillow(shape(self.hw + out + 0.005, setback - 0.005, corner + 0.005), "z", strip[0], strip[1], 0.004, strip[2], 1))

    def recess(self, poly, depth, mat="Gap", where="nose"):
        """Cut a pocket into the nose or tail."""
        boolean(self.body, self._attach(prism(poly, "s", -0.06, depth, mat), where))

    def end_ring(self, poly, w, out, inn, mat, where="nose", mirror=False):
        polys = [poly] + ([[(-a, b) for a, b in poly]] if mirror else [])
        for p in polys:
            self.add(self._attach(ring(p, grow(p, w), "s", -out, inn, mat), where))

    def lid_ring(self, poly, w, out, inn, mat):
        self.add(self._attach(ring(poly, grow(poly, w), "z", -inn, out, mat), "top"))

    def headlamp(self, x0, z0, x1, z1, depth=0.065, proud=0.004, split=None):
        """Lamp with a deep reflector, a bulb and a clear lens. Needs a recess behind it."""
        for sgn in (1, -1):
            cz = (z0 + z1) / 2
            cells = [(x0, x1)] if split is None else [(x0, split), (split, x1)]
            for a, b in cells:
                nu, nv = 18, 12
                v, f = [], []
                for j in range(nv + 1):
                    for i in range(nu + 1):
                        u, w = 2 * i / nu - 1, 2 * j / nv - 1
                        d = depth * math.sqrt(max(0.0, (1 - abs(u) ** 5) * (1 - abs(w) ** 5))) * (1 - 0.30 * (u * u + w * w))
                        v.append((sgn * ((a + b) / 2 + u * (b - a) / 2), 0.002 + max(d, 0), cz + w * (z1 - z0) / 2))
                for j in range(nv):
                    for i in range(nu):
                        k = j * (nu + 1) + i
                        f.append([k, k + 1, k + nu + 2, k + nu + 1])
                self.add(self._attach(obj_from(v, f, "Reflector"), "nose"))
                bulb = lathe([(0, 0.0005), (0.002, 0.012), (0.010, 0.017), (0.035, 0.017)], "Bulb", 16)
                move(bulb, lambda x, y, z: (sgn * (a + b) / 2 + y, x + depth * 0.45, z + cz))
                self.add(self._attach(bulb, "nose"))
            lens = rect(x0, z0, x1, z1, 0.008)
            if sgn < 0:
                lens = [(-p, q) for p, q in lens]
            self.add(self._attach(self._lens(lens, proud), "nose"))
            self.add(self._attach(ring(lens, grow(lens, 0.006), "s", -proud - 0.001, 0.02, "Rubber"), "nose"))

    def _lens(self, poly, proud):
        return obj_from([(x, -proud, z) for x, z in poly], [list(range(len(poly)))], "HeadlightGlass")

    def plate(self, string, x, z, s, front=True, w=0.26, h=0.0555):
        """Swedish style plate. s is the outer face; use None to place it on the tail."""
        frame = rect(-w - 0.006, z - h - 0.006, w + 0.006, z + h + 0.006, 0.008)
        face = rect(-w, z - h, w, z + h, 0.006)
        letters = text(string, 0.098, 0.0015, "Gap", 0.95)
        move(letters, lambda a, b, c: (a, b, c + z))
        parts = [prism(frame, "s", -0.002, 0.030, "Rubber"), prism(face, "s", -0.005, 0.004, "Plate")]
        move(letters, lambda a, b, c: (a, b - 0.005, c))
        for ob in (*parts, letters):
            if front:
                move(ob, lambda a, b, c: (-a, b + s, c))
                self.add(ob)
            else:
                move(ob, lambda a, b, c: (a, b + 0.001, c))
                self.add(self._attach(ob, "tail"))

    def tail_lamp(self, x0, z0, x1, z1, cells, corner=0.014, wrap=0.13, housing=True):
        """One lamp unit per side, sunk into the tail. Cells are (x0, z0, x1, z1, material) that share edges.

        A unit whose x1 is the body half width wraps round the corner and follows the car's side.
        """
        wraps = x1 > self.hw - 0.01
        if housing:
            edge = 0.05 if wraps else 0.004
            outline = [(x0 - 0.004, z0 - 0.004, corner), (x1 + edge, z0 - 0.004), (x1 + edge, z1 + 0.004), (x0 - 0.004, z1 + 0.004, corner)]
            for sgn in (1, -1):
                self.recess(rpoly([(sgn * p[0], *p[1:]) for p in outline][::sgn]), wrap if wraps else 0.03, "BlackTrim", "tail")
        for a, b, c, d, mat in cells:
            seam = 0.0013  # half the dark line between two cells
            left, right = a == x0, c == x1
            a2, c2 = a + (0 if left else seam), c - (0 if right else seam)
            b2, d2 = b + (0 if b == z0 else seam), d - (0 if d == z1 else seam)
            r = lambda on, end: corner if on and end else 0.0015
            keep = lambda end: 0.0015 if wraps else (corner if end else 0.0015)
            poly = rpoly([(a2, b2, r(left, b == z0)), (c2, b2, keep(right and b == z0)), (c2, d2, keep(right and d == z1)), (a2, d2, r(left, d == z1))])
            round_side = [0.016 if wraps and right and x > c2 - 0.003 else 0.0012 for x, _ in poly]
            self.end(poly, 0.003, wrap - 0.002 if wraps and right else 0.024, mat, "tail", r=round_side, mirror=True)

    def plate_lamp(self, z, half=0.115):
        self.end(rect(-half, z - 0.009, half, z + 0.009, 0.004), 0.016, 0.0, "BlackTrim", "tail", r=0.004)

    def badge(self, string, x, z, size=0.050, squeeze=1.0):
        """Chrome letters on the tail. Negative x is the left edge of the text, positive x the right edge."""
        ob = text(string, size, 0.0020, "Chrome", squeeze, extrude=0.0025)
        edge = [v.co.x for v in ob.data.vertices]
        dx = x - (min(edge) if x < 0 else max(edge))
        move(ob, lambda a, b, c: (a + dx, b, c + z))
        self.add(self._attach(ob, "tail"))

    def lock(self, x, z):
        """Boot lock with a keyhole."""
        self.end(circle(x, z, 0.0155, 20), 0.002, 0.01, "BlackTrim", "tail")
        self.end(circle(x, z, 0.0125, 20), 0.004, 0.01, "Chrome", "tail", r=0.002)
        self.end(rect(x - 0.0012, z - 0.006, x + 0.0012, z + 0.006), 0.0045, 0.0, "Gap", "tail")

    def exhaust(self, x, z, r, s0, s1):
        """Open tailpipe that ends at s1. Give the result to finish()."""
        wall = r - 0.003
        pipe = lathe([(s0, r), (s1 - 0.002, r), (s1, r - 0.0015), (s1 - 0.002, wall), (s1 - 0.030, wall)], "Chrome", 28)
        soot = lathe([(s1 - 0.030, wall), (s1 - 0.200, wall), (s1 - 0.200, 0.0005)], "Gap", 28)
        for ob in (pipe, soot):
            move(ob, lambda a, b, c: (x - b, a, z + c))
        return [pipe, soot]

    def wipers(self, z0, length=0.46, where="nose"):
        """Two parked wipers along the lower edge of the windscreen."""
        for x in (-0.62, 0.02):
            a = np.array([x, z0])
            b = a + np.array([length, 0.035])
            arm = ribbon([tuple(a), tuple(a + (b - a) * 0.5 + (0, 0.004)), tuple(a + (b - a) * 0.62)], 0.012)
            blade = ribbon([tuple(a + (b - a) * 0.18 + (0, 0.012)), tuple((a + b) / 2 + (0, 0.014)), tuple(b + (0.05, 0.010))], 0.009)
            self.end(arm, 0.022, -0.012, "BlackTrim", where)
            self.end(blade, 0.014, 0.004, "Rubber", where)

    def mirrors(self, s, z, mat, w=0.185, h=0.115, reach=0.15, arm=0.06):
        """Door mirrors with real mirror glass facing back."""
        for sgn in (-1, 1):
            x0 = self.hw + arm - 0.045
            shell = pillow(rpoly([(sgn * x0, z, .03), (sgn * (x0 + w), z + 0.012, .035), (sgn * (x0 + w - 0.01), z + h, .04), (sgn * x0, z + h - 0.008, .03)]), "s", s, s + 0.085, 0.028, mat, 4, both=True)
            glass = prism(rpoly([(sgn * (x0 + 0.012), z + 0.012, .02), (sgn * (x0 + w - 0.014), z + 0.022, .025), (sgn * (x0 + w - 0.022), z + h - 0.012, .03), (sgn * (x0 + 0.012), z + h - 0.018, .02)]), "s", s + 0.080, s + 0.087, "Mirror")
            lo, hi = sorted((sgn * (self.hw - 0.10), sgn * (x0 + 0.05)))
            foot = pillow(rpoly([(s + 0.005, z - 0.012, .012), (s + 0.095, z - 0.012, .012), (s + 0.075, z + 0.045, .015), (s + 0.018, z + 0.045, .015)]), "x", lo, hi, 0.010, "BlackTrim", 2)
            for ob in (shell, glass, foot):
                self.add(ob)

    # cuts
    def gap_side(self, pts, w=0.007, depth=0.012):
        for sgn in (-1, 1):
            lo, hi = sorted((sgn * (self.hw + 0.02), sgn * (self.hw - depth)))
            self.cutters.append(prism(ribbon(path(pts), w), "x", lo, hi, "Gap"))

    def gap_top(self, pts, w=0.007, depth=0.012, mirror=True):
        for sgn in (1, -1) if mirror else (1,):
            rib = ribbon(path([(p[0] * sgn, *p[1:]) for p in pts]), w)
            self.cutters.append(self._attach(prism(rib, "z", -depth, 0.03, "Gap"), "top"))

    def gap_end(self, pts, where, w=0.007, depth=0.012, mirror=True):
        for sgn in (1, -1) if mirror else (1,):
            rib = ribbon(path([(p[0] * sgn, *p[1:]) for p in pts]), w)
            self.cutters.append(self._attach(prism(rib, "s", -0.03, depth, "Gap"), where))

    def shell(self, radius, cabin, windows, arches, arch_depth=0.36):
        """Body with cabin, window openings and wheel arches.

        radius:  function (s, z) -> edge rounding along the silhouette
        cabin:   outline in (s, z) of the hollow inside
        windows: list of side outlines in (s, z)
        arches:  list of outlines in (s, z)
        """
        r = np.array([radius(s, z) for s, z in self.sil])
        body = pillow(self.sil, "x", -self.hw, self.hw, r, "Paint", 6)
        boolean(body, prism(cabin, "x", -self.hw + 0.055, self.hw - 0.055, "Interior"))
        for w in windows:
            boolean(body, prism(w, "x", -self.hw - 0.1, self.hw + 0.1, "BlackTrim"))
        for a in arches:
            for sgn in (-1, 1):
                lo, hi = sorted((sgn * (self.hw + 0.1), sgn * (self.hw - arch_depth)))
                boolean(body, prism(a, "x", lo, hi, "Underbody"))
        self.body = body
        return body

    def opening(self, poly, s0, s1):
        """Windscreen or rear window opening: outline in (x, z), cut from s0 to s1."""
        boolean(self.body, prism(poly, "s", s0, s1, "BlackTrim"))

    def roof_glass(self, s0, s1, half, inset=0.016):
        """Glass sheet that follows the silhouette's upper side between s0 and s1."""
        p = np.array(self.sil)
        nr = normals(self.sil)
        pts = p - nr * inset
        keep = [i for i in range(len(p)) if s0 <= p[i, 0] <= s1 and nr[i, 1] > 0.1]
        prof = sorted([tuple(pts[i]) for i in keep])
        ss = np.linspace(s0, s1, 14)
        zz = np.array([self.top(s) for s in ss])
        d = np.gradient(zz, ss)
        k = 1 / np.sqrt(1 + d * d)
        prof = [(s + d_ * k_ * inset, z - k_ * inset) for s, z, d_, k_ in zip(ss, zz, d, k)]
        xs = np.linspace(-half, half, 25)
        verts = [(x, s, z) for s, z in prof for x in xs]
        n = len(xs)
        faces = [[i * n + j, i * n + j + 1, (i + 1) * n + j + 1, (i + 1) * n + j] for i in range(len(prof) - 1) for j in range(n - 1)]
        self.add(obj_from(verts, faces, "Glass"))

    def side_glass(self, poly, inset=0.018):
        for sgn in (-1, 1):
            x = sgn * (self.hw - inset)
            self.add(obj_from([(x, s, z) for s, z in poly], [list(range(len(poly)))], "Glass"))

    def frame(self, poly, w, out, mat, inn=0.004):
        """Trim ring around a window, on the body sides."""
        a, b = grow(poly, -0.003), grow(poly, w)  # covers the cut edge of the body
        n = len(a)
        for sgn in (-1, 1):
            x0, x1 = sgn * (self.hw - inn), sgn * (self.hw + out)
            v = [(x, *q) for x in (x0, x1) for ring in (a, b) for q in ring]
            f = []
            for i in range(n):
                j = (i + 1) % n
                f += [[2 * n + i, 2 * n + j, 3 * n + j, 3 * n + i], [i, j, 2 * n + j, 2 * n + i], [n + i, n + j, 3 * n + j, 3 * n + i], [i, j, n + j, n + i]]
            self.add(obj_from(v, f, mat))

    # output
    def _place(self, ob):
        move(ob, lambda x, s, z: (x, self.origin_s - s, z))
        reverse(ob)

    def finish(self, unwarped=()):
        for c in self.cutters:
            boolean(self.body, c)
        self._line_cabin()
        slice_mesh(self.body, self.body_step)
        for p in self.parts:
            slice_mesh(p, self.step)
        ob = join([self.body, *self.parts])
        move(ob, self.warp)
        ob = join([ob, *unwarped], "Body")
        self._place(ob)
        smooth(ob)
        self.nodes = [ob]
        return ob

    def _line_cabin(self):
        """Give the hollow inside a light roof lining and cloth door cards."""
        me = self.body.data
        names = [m.name for m in me.materials]
        for m in ("Headliner", "DoorCard"):
            me.materials.append(material(m))
        for p in me.polygons:
            if names[p.material_index] == "Interior":
                if p.center.z > 1.02:
                    p.material_index = len(names)
                elif abs(p.normal.x) > 0.9:
                    p.material_index = len(names) + 1

    def cabin_fittings(self, dash_s, seat_s, rear_s, floor=0.30, seat_h=0.27, wheel_z=0.86, half=0.60, eye_z=1.17, mirror_at=None):
        """Dashboard, seats and the steering wheel. Left-hand drive."""
        out = []
        dash = rpoly([(dash_s - 0.30, 0.45), (dash_s - 0.02, 0.52, 0.05), (dash_s + 0.04, 0.84, 0.05), (dash_s - 0.30, 0.90)])
        out.append(pillow(dash, "x", -half - 0.03, half + 0.03, 0.015, "Interior", 2))
        out.append(pillow(rect(dash_s - 0.1, 0.30, seat_s + 0.35, floor + 0.20, 0.04), "x", -0.10, 0.10, 0.02, "Interior", 2))
        face = dash_s + 0.045
        # instrument binnacle with speedometer, rev counter and two small gauges
        d = wheel_z - 0.86
        hood = rpoly([(dash_s - 0.20, 0.80 + d), (face + 0.005, 0.80 + d), (face + 0.045, 0.945 + d, 0.02), (dash_s - 0.20, 0.930 + d, 0.04)])
        out.append(pillow(hood, "x", -0.555, -0.165, 0.015, "Interior", 3))
        panel = rect(-0.535, 0.815 + d, -0.185, 0.925 + d, 0.015)
        out.append(prism(panel, "s", face, face + 0.043, "Gap"))
        for cx, r, start in ((-0.430, 0.046, 0), (-0.290, 0.046, 1), (-0.360, 0.020, 0), (-0.505, 0.020, 1), (-0.215, 0.020, 1)):
            cz = 0.870 + d + (0.018 if r < 0.03 and abs(cx + 0.36) < 0.01 else 0)
            for k in range(11 if r > 0.03 else 5):
                a = math.radians(225 - 270 * k / (10 if r > 0.03 else 4))
                c, sn = math.cos(a), math.sin(a)
                w = 0.0011
                q = [(cx - c * r * 0.80 - sn * w, cz + sn * r * 0.80 - c * w), (cx - c * r - sn * w, cz + sn * r - c * w), (cx - c * r + sn * w, cz + sn * r + c * w), (cx - c * r * 0.80 + sn * w, cz + sn * r * 0.80 + c * w)]
                q = [(2 * cx - x, z) for x, z in q]
                out.append(prism(q, "s", face + 0.043, face + 0.0445, "Dial"))
            a = math.radians(225)
            c, sn = math.cos(a), math.sin(a)
            out.append(prism([(cx - sn * 0.002, cz + c * 0.002), (cx + c * r * 0.85, cz + sn * r * 0.85), (cx + sn * 0.002, cz - c * 0.002)], "s", face + 0.0445, face + 0.047, "Needle"))
        # centre stack: vents, radio, heater knobs
        for x0 in (-0.115, 0.005, 0.42):
            for k in range(5):
                out.append(pillow(rect(x0, 0.745 + d + k * 0.013, x0 + 0.105, 0.751 + d + k * 0.013, 0.002), "s", face - 0.03, face + 0.006, 0.002, "BlackTrim", 1))
        out.append(pillow(rect(-0.095, 0.655 + d, 0.095, 0.710 + d, 0.004), "s", face - 0.06, face - 0.002, 0.003, "BlackTrim", 1))
        out.append(prism(rect(-0.045, 0.675 + d, 0.045, 0.698 + d, 0.002), "s", face - 0.01, face, "Dial"))
        for x in (-0.075, 0.075):
            out.append(pillow(circle(x, 0.683 + d, 0.010, 14), "s", face - 0.02, face + 0.010, 0.002, "Chrome", 1))
        for x in (-0.06, 0.0, 0.06):
            out.append(pillow(circle(x, 0.615 + d, 0.017, 18), "s", face - 0.06, face + 0.004, 0.003, "BlackTrim", 1))
        out.append(pillow(rect(0.22, 0.58 + d, 0.58, 0.70 + d, 0.01), "s", face - 0.06, face - 0.008, 0.004, "Interior", 1))
        # gear lever, handbrake, pedals
        out.append(pillow(circle(0.0, seat_s - 0.27, 0.050, 20), "z", floor + 0.19, floor + 0.235, 0.02, "Rubber", 2))
        out.append(prism(circle(0.0, seat_s - 0.27, 0.007, 10), "z", floor + 0.22, floor + 0.36, "Chrome"))
        out.append(pillow(circle(0.0, seat_s - 0.27, 0.024, 18), "z", floor + 0.345, floor + 0.400, 0.018, "BlackTrim", 3))
        out.append(pillow(rect(seat_s - 0.10, floor + 0.215, seat_s + 0.16, floor + 0.245, 0.012), "x", 0.055, 0.080, 0.010, "BlackTrim", 2))
        for x, w in ((-0.27, 0.022), (-0.37, 0.032), (-0.47, 0.032)):
            out.append(pillow(rect(x - w, floor + 0.10, x + w, floor + 0.17, 0.008), "s", dash_s - 0.10, dash_s - 0.085, 0.004, "Rubber", 1))
        # rear-view mirror
        if mirror_at:
            ms, mz = mirror_at
            out.append(pillow(rect(-0.115, mz - 0.030, 0.115, mz + 0.030, 0.018), "s", ms - 0.018, ms + 0.012, 0.008, "BlackTrim", 2))
            out.append(prism(rect(-0.108, mz - 0.024, 0.108, mz + 0.024, 0.014), "s", ms + 0.011, ms + 0.0135, "Mirror"))
            out.append(prism(rect(-0.008, mz, 0.008, mz + 0.07), "s", ms - 0.012, ms - 0.004, "BlackTrim"))
        # seat belts on the B-pillar side
        for x in (-0.625, 0.625):
            out.append(prism(rect(seat_s + 0.30, floor + 0.10, seat_s + 0.345, 1.10), "x", x - 0.0015, x + 0.0015, "Seat"))

        def seat(x0, x1, s, head):
            base = rpoly([(s - 0.28, floor + 0.04, 0.03), (s + 0.26, floor + 0.02, 0.03), (s + 0.26, floor + seat_h - 0.05, 0.05), (s - 0.28, floor + seat_h, 0.06)])
            back = rpoly([(s + 0.14, floor + seat_h - 0.08, 0.04), (s + 0.27, floor + seat_h - 0.08, 0.04), (s + 0.46, floor + seat_h + 0.52, 0.05), (s + 0.35, floor + seat_h + 0.54, 0.05)])
            out.append(pillow(base, "x", x0, x1, 0.045, "Seat", 2))
            out.append(pillow(back, "x", x0, x1, 0.045, "Seat", 2))
            for lo, hi in ([(x0 + 0.085, x1 - 0.085)] if head else [(x0 + 0.08, -0.05), (0.05, x1 - 0.08)]):
                # pleats
                for k in range(5):
                    a = lo + (hi - lo) * k / 5
                    b = lo + (hi - lo) * (k + 1) / 5 - 0.004
                    pad = [(s + 0.115 + 0.19 * t, floor + seat_h + 0.02 + 0.44 * t) for t in (0, 1)]
                    pl = rpoly([(pad[0][0] - 0.010, pad[0][1]), (pad[1][0] - 0.010, pad[1][1]), (pad[1][0] + 0.05, pad[1][1]), (pad[0][0] + 0.05, pad[0][1])])
                    out.append(pillow(pl, "x", a, b, 0.012, "Seat", 2))
                    bs = rpoly([(s - 0.24, floor + seat_h - 0.03), (s + 0.12, floor + seat_h - 0.075), (s + 0.12, floor + seat_h - 0.028), (s - 0.24, floor + seat_h + 0.014)])
                    out.append(pillow(bs, "x", a, b, 0.012, "Seat", 2))
            for c in head:
                hr = rpoly([(s + 0.37, floor + seat_h + 0.55, 0.03), (s + 0.46, floor + seat_h + 0.55, 0.03), (s + 0.49, floor + seat_h + 0.72, 0.03), (s + 0.41, floor + seat_h + 0.72, 0.03)])
                out.append(pillow(hr, "x", c - 0.12, c + 0.12, 0.03, "Seat", 2))
        seat(-0.60, -0.12, seat_s, [-0.36])
        seat(0.12, 0.60, seat_s, [0.36])
        if rear_s:
            seat(-0.61, 0.61, rear_s, [])
        self.steering = (-0.36, dash_s + 0.20, wheel_z)
        self.eye = (-0.36, seat_s + 0.12, eye_z)
        return out

    def steering_wheel(self, r=0.185, tilt=24):
        parts = []
        n, m = 32, 8
        v = [((r + 0.014 * math.cos(b)) * math.cos(a), 0.014 * math.sin(b), (r + 0.014 * math.cos(b)) * math.sin(a))
             for a in np.linspace(0, 2 * math.pi, n, False) for b in np.linspace(0, 2 * math.pi, m, False)]
        f = [[i * m + j, i * m + (j + 1) % m, ((i + 1) % n) * m + (j + 1) % m, ((i + 1) % n) * m + j] for i in range(n) for j in range(m)]
        parts.append(obj_from(v, f, "Interior"))
        parts.append(pillow(rect(-0.075, -0.06, 0.075, 0.05, 0.025), "s", -0.02, 0.03, 0.012, "Interior", 2))
        for poly in (rect(-r, -0.022, -0.05, 0.02), rect(0.05, -0.022, r, 0.02), rect(-0.03, -r, 0.03, -0.04)):
            parts.append(prism(poly, "s", -0.006, 0.006, "Interior"))
        parts.append(prism(circle(0, 0, 0.025, 12), "s", 0.02, 0.30, "Interior"))
        ob = join(parts, "SteeringWheel")
        smooth(ob)
        x, s, z = self.steering
        ob.location = (x, self.origin_s - s, z)
        ob.rotation_euler = (-math.radians(tilt), 0, 0)
        self.nodes.append(ob)
        eye = bpy.data.objects.new("DriverEye", None)
        bpy.context.scene.collection.objects.link(eye)
        x, s, z = self.eye
        eye.location = (x, self.origin_s - s, z)
        self.eye_node = eye

    def wheels(self, radius, width, rim, build_rim):
        """Four wheels. build_rim(rim radius, face x) returns parts for the outer side at +x."""
        sp = self.spec
        for name, sgn, s, track in (
            ("WheelFL", -1, sp["front_overhang"], sp["track_front"]), ("WheelFR", 1, sp["front_overhang"], sp["track_front"]),
            ("WheelRL", -1, sp["front_overhang"] + sp["wheelbase"], sp["track_rear"]), ("WheelRR", 1, sp["front_overhang"] + sp["wheelbase"], sp["track_rear"])):
            h = width / 2
            mid = (rim + radius) / 2
            half = [(h * 0.80, rim), (h * 0.90, rim + 0.004), (h * 0.945, rim + 0.012), (h * 0.95, rim + 0.016), (h * 0.985, mid - 0.018), (h * 0.992, mid - 0.016), (h, mid),
                    (h * 0.992, mid + 0.016), (h * 0.985, mid + 0.018), (h * 0.93, radius - 0.026), (h * 0.80, radius - 0.012), (h * 0.4, radius - 0.009)]
            tyre = half + [(-a, b) for a, b in reversed(half)]
            parts = [lathe(tyre, "Tyre", 64)]
            barrel = [(h * 0.80, rim + 0.002), (h * 0.865, rim + 0.005), (h * 0.88, rim + 0.002), (h * 0.875, rim - 0.004), (h * 0.80, rim - 0.012), (h * 0.66, rim - 0.020), (-h * 0.8, rim - 0.024), (-h * 0.8, rim + 0.002)]
            parts.append(lathe(barrel, "Rim", 64))
            parts.append(lathe([(-h * 0.2, 0.001), (-h * 0.2, rim - 0.019)], "Underbody"))
            parts.append(lathe([(-0.010, 0.05), (0.012, 0.05), (0.012, rim * 0.76), (-0.010, rim * 0.76)], "BrakeDisc", 48))
            parts.append(lathe([(0.012, 0.0005), (0.030, 0.0005), (0.030, 0.066), (0.012, 0.070)][1:], "BrakeDisc", 32))
            parts += self._tread(radius, h)
            parts += build_rim(rim, h * 0.80)
            ob = join(parts, name)
            if sgn < 0:
                move(ob, lambda x, y, z: (-x, y, z))
                bm = bmesh.new()
                bm.from_mesh(ob.data)
                bmesh.ops.reverse_faces(bm, faces=bm.faces)
                bm.to_mesh(ob.data)
                bm.free()
            smooth(ob, 38)
            ob.location = (sgn * track / 2, self.origin_s - s, radius)
            self.nodes.append(ob)

    def _tread(self, radius, h, count=44):
        """Gravel tyre blocks and shoulder lugs."""
        verts, faces = [], []

        def block(x0, x1, a0, a1, r0, r1, skew=0.0):
            k = len(verts)
            for r, inset in ((r0, 0.0), (r1, 0.0012)):
                for x, a in ((x0 + inset, a0), (x1 - inset, a0 + skew), (x1 - inset, a1 + skew), (x0 + inset, a1)):
                    verts.append((x, r * math.sin(a), r * math.cos(a)))
            for f in ((4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)):
                faces.append([k + i for i in f])
        step = 2 * math.pi / count
        top = radius
        base = radius - 0.010
        for i in range(count):
            a = i * step
            block(-h * 0.26, h * 0.26, a, a + step * 0.66, base, top, step * 0.35)
            block(h * 0.32, h * 0.66, a + step * 0.3, a + step * 0.96, base, top - 0.001, step * 0.3)
            block(-h * 0.66, -h * 0.32, a, a + step * 0.66, base, top - 0.001, step * 0.3)
            block(h * 0.71, h * 0.97, a + step * 0.5, a + step * 1.08, base - 0.012, top - 0.007)
            block(-h * 0.97, -h * 0.71, a + step * 0.5, a + step * 1.08, base - 0.012, top - 0.007)
        return [obj_from(verts, faces, "Tyre")]

    def export(self, filename):
        root = bpy.data.objects.new(self.name, None)
        bpy.context.scene.collection.objects.link(root)
        self.eye_node.parent = root
        for ob in self.nodes:
            ob.parent = root
            # drop unused material slots
            used = {p.material_index for p in ob.data.polygons}
            for i in reversed(range(len(ob.data.materials))):
                if i not in used:
                    ob.data.materials.pop(index=i)
        bpy.ops.export_scene.gltf(filepath=str(filename), export_format="GLB", export_yup=True, export_apply=True, export_animations=False)
        tris = sum(len(p.vertices) - 2 for ob in self.nodes for p in ob.data.polygons)
        co = np.array([ob.matrix_world @ v.co for ob in self.nodes for v in ob.data.vertices])
        size = co.max(0) - co.min(0)
        print(f"{self.name}: {tris} triangles, width {size[0]:.3f} length {size[1]:.3f} height {co[:, 2].max():.3f}")


def lathe(profile, mat, n=40):
    """Revolve (x, radius) points around the x axis."""
    k = len(profile)
    v = [(x, r * math.sin(a), r * math.cos(a)) for a in np.linspace(0, 2 * math.pi, n, False) for x, r in profile]
    f = [[i * k + j, i * k + j + 1, ((i + 1) % n) * k + j + 1, ((i + 1) % n) * k + j] for i in range(n) for j in range(k - 1)]
    ob = obj_from(v, f, mat)
    # normals must face away from the axis or towards the outer side
    return ob


def spokes(count, r0, r1, w0, w1, x0, x1, mat="Rim", depth=0.03, phase=0.0):
    """Radial spokes from r0 to r1; x is the outer face position at hub and rim."""
    parts = []
    for i in range(count):
        a = phase + 2 * math.pi * i / count
        ob = pillow(rpoly([(-w0 / 2, r0, .004), (w0 / 2, r0, .004), (w1 / 2, r1), (-w1 / 2, r1)]), "x", -depth, 0, 0.005, mat, 1, both=False)
        move(ob, lambda x, y, z: (x + x0 + (x1 - x0) * (z - r0) / (r1 - r0), y, z))
        move(ob, lambda x, y, z: (x, y * math.cos(a) + z * math.sin(a), -y * math.sin(a) + z * math.cos(a)))
        parts.append(ob)
    return parts


def hub(r, x, mat="Rim", cap=0.028):
    parts = [lathe([(x - 0.04, r), (x - 0.006, r), (x, r - 0.006), (x, cap)], mat, 32)]
    for i in range(5):
        a = 2 * math.pi * (i + 0.5) / 5
        q = (cap + r) / 2 + 0.002
        parts.append(prism(circle(q * math.sin(a), q * math.cos(a), 0.0095, 6), "x", x - 0.02, x + 0.007, "Chrome"))
    parts.append(lathe([(x - 0.01, cap), (x + 0.006, cap), (x + 0.010, cap - 0.006), (x + 0.010, 0.0005)], "BlackTrim", 24))
    return parts


def mud_flaps(car, wheels, x0=0.60, x1=0.80, z0=0.13, z1=0.36, back=0.385):
    for s in wheels:
        for sgn in (-1, 1):
            car.add(pillow(rect(sgn * x0, z0, sgn * x1, z1, 0.012), "s", s + back, s + back + 0.006, 0.002, "Rubber", 1))
