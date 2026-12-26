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
    "HeadlightGlass": ((0.86, 0.9, 0.93), 0.1, 0.12, 1.0, 0),
    "BrakeLight": ((0.5, 0.008, 0.008), 0.0, 0.18, 1.0, 0),
    "ReverseLight": ((0.8, 0.8, 0.78), 0.0, 0.2, 1.0, 0),
    "Indicator": ((0.80, 0.16, 0.005), 0.0, 0.2, 1.0, 0),
    "Interior": ((0.045, 0.043, 0.042), 0.0, 0.85, 1.0, 0),
    "Seat": ((0.10, 0.09, 0.085), 0.0, 0.95, 1.0, 0),
    "Underbody": ((0.015, 0.015, 0.016), 0.0, 0.95, 1.0, 0),
    "Tyre": ((0.018, 0.018, 0.019), 0.0, 0.85, 1.0, 0),
    "Rim": ((0.55, 0.56, 0.58), 0.75, 0.32, 1.0, 0),
    "Plate": ((0.82, 0.82, 0.8), 0.0, 0.5, 1.0, 0),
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


def join(objs, name=None):
    objs = [o for o in objs if o]
    base = objs[0]
    if len(objs) > 1:
        with bpy.context.temp_override(active_object=base, object=base, selected_editable_objects=objs, selected_objects=objs):
            bpy.ops.object.join()
    if name:
        base.name = base.data.name = name
    return base


def boolean(ob, cutter, op="DIFFERENCE"):
    m = ob.modifiers.new("b", "BOOLEAN")
    m.operation = op
    m.solver = "EXACT"
    m.object = cutter
    m.material_mode = "TRANSFER"
    m.use_self = True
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
        self.body_step = 0.055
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
        a, b = grow(poly, 0.001), grow(poly, w)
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
        # mirroring s flips the winding
        bm = bmesh.new()
        bm.from_mesh(ob.data)
        bmesh.ops.reverse_faces(bm, faces=bm.faces)
        bm.to_mesh(ob.data)
        bm.free()

    def finish(self, unwarped=()):
        for c in self.cutters:
            boolean(self.body, c)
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

    def cabin_fittings(self, dash_s, seat_s, rear_s, floor=0.30, seat_h=0.27, wheel_z=0.86, half=0.60, eye_z=1.17):
        """Dashboard, seats and the steering wheel. Left-hand drive."""
        out = []
        dash = rpoly([(dash_s - 0.30, 0.45), (dash_s - 0.02, 0.52, 0.05), (dash_s + 0.04, 0.84, 0.05), (dash_s - 0.30, 0.90)])
        out.append(pillow(dash, "x", -half - 0.03, half + 0.03, 0.015, "Interior", 2))
        out.append(pillow(rect(dash_s - 0.1, 0.36, seat_s + 0.35, 0.52, 0.04), "x", -0.10, 0.10, 0.02, "Interior", 2))

        def seat(x0, x1, s, head):
            base = rpoly([(s - 0.28, floor + 0.04, 0.03), (s + 0.26, floor + 0.02, 0.03), (s + 0.26, floor + seat_h - 0.05, 0.05), (s - 0.28, floor + seat_h, 0.06)])
            back = rpoly([(s + 0.14, floor + seat_h - 0.08, 0.04), (s + 0.27, floor + seat_h - 0.08, 0.04), (s + 0.46, floor + seat_h + 0.52, 0.05), (s + 0.35, floor + seat_h + 0.54, 0.05)])
            out.append(pillow(base, "x", x0, x1, 0.045, "Seat", 2))
            out.append(pillow(back, "x", x0, x1, 0.045, "Seat", 2))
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
            tyre = [(h * 0.80, rim), (h * 0.98, rim + 0.02), (h, (rim + radius) / 2), (h * 0.93, radius - 0.022), (h * 0.78, radius - 0.004), (h * 0.4, radius),
                    (-h * 0.4, radius), (-h * 0.78, radius - 0.004), (-h * 0.93, radius - 0.022), (-h, (rim + radius) / 2), (-h * 0.98, rim + 0.02), (-h * 0.80, rim)]
            parts = [lathe(tyre, "Tyre")]
            barrel = [(h * 0.80, rim + 0.002), (h * 0.86, rim + 0.004), (h * 0.86, rim - 0.008), (h * 0.70, rim - 0.018), (-h * 0.8, rim - 0.022), (-h * 0.8, rim + 0.002)]
            parts.append(lathe(barrel, "Rim"))
            parts.append(lathe([(-h * 0.2, 0.001), (-h * 0.2, rim - 0.019)], "Underbody"))
            parts.append(lathe([(0.0, 0.05), (0.012, 0.05), (0.012, rim * 0.72), (0.0, rim * 0.72)], "Chrome", 40))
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
    parts.append(lathe([(x - 0.01, cap), (x + 0.006, cap), (x + 0.010, cap - 0.006), (x + 0.010, 0.0005)], "BlackTrim", 24))
    return parts
