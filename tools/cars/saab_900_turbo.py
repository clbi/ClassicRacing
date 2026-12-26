"""Saab 900 Turbo 16S, three-door, late 1980s."""

import numpy as np

from carkit import *

SPEC = dict(length=4.687, width=1.695, height=1.405, wheelbase=2.517, front_overhang=0.935, track_front=1.43, track_rear=1.44)
F, R = 0.935, 3.452

SILHOUETTE = [
    (0.170, 0.215, 0.05), (0.115, 0.40), (0.115, 0.575, 0.04), (0.185, 0.770, 0.05), (0.280, 0.822, 0.12), (0.85, 0.940, 1.6), (1.640, 1.000, 0.06),
    (1.925, 1.365, 0.15), (2.32, 1.420, 0.9), (2.95, 1.385, 1.4), (3.52, 1.215, 1.3), (4.13, 0.960, 0.8), (4.42, 0.900, 0.10),
    (4.545, 0.790, 0.08), (4.570, 0.58, 0.3), (4.540, 0.33, 0.06), (4.10, 0.265, 0.1), (3.0, 0.205), (1.3, 0.205),
]

section = curve([(0.2, 0.915), (0.32, 0.960), (0.48, 0.990), (0.62, 1.0), (0.78, 0.988), (0.88, 0.962), (0.945, 0.930), (1.15, 0.850), (1.42, 0.735)])
plan = curve([(0.0, 0.905), (0.35, 0.950), (1.0, 0.990), (2.0, 1.0), (3.2, 0.992), (3.9, 0.955), (4.687, 0.880)])


def warp(x, s, z):
    u = np.abs(x) / 0.8475
    glass = bump(z, 1.03, 2, 0.07)
    w = section(z) * plan(s)
    # the cabin narrows towards the tail
    w = w - 0.10 * bump(z, 1.05, 2, 0.22) * bump(s, 4.4, 9, 1.5)
    for c in (F, R):
        w = w + 0.016 * bump(np.hypot(s - c, z - 0.31), 0.30, 0.375, 0.07) * bump(z, 0.3, 0.9, 0.15)
    s2 = s + 0.085 * u ** 2.4 * bump(s, -1, 0.20, 0.6) - 0.080 * u ** 2.4 * bump(s, 4.5, 9, 0.6)
    s2 = s2 + glass * 0.130 * u ** 2.1 * bump(s, 1.2, 1.90, 0.8)
    z2 = z - (0.035 * bump(z, 0.80, 3, 0.12) + 0.012 * bump(z, 1.25, 3, 0.1)) * u ** 2.2
    return x * w, s2, z2


def build(out):
    car = Car("Saab900Turbo", SPEC, SILHOUETTE, warp, {"Paint": ((0.012, 0.013, 0.016), 0.0, 0.18), "Rim": ((0.60, 0.61, 0.63), 0.75, 0.3)})
    hw = car.hw

    def radius(s, z):
        return 0.055 if z > 1.02 else 0.035

    cabin = rpoly([(1.42, 0.30), (1.42, 0.80), (1.730, 1.010, 0.03), (1.965, 1.315, 0.11), (2.32, 1.373, 0.9), (2.93, 1.338, 1.4), (3.49, 1.170, 1.3), (3.93, 0.985, 0.03), (3.60, 0.88), (3.20, 0.80), (3.15, 0.30)])
    door_win = rpoly([(1.800, 0.965, 0.02), (2.640, 0.965, 0.02), (2.665, 1.345, 0.03), (2.33, 1.350, 0.6), (2.040, 1.330, 0.06)])
    quarter = rpoly([(2.730, 0.965, 0.02), (3.660, 0.975, 0.03), (3.500, 1.120, 0.22), (3.08, 1.292, 0.6), (2.755, 1.341, 0.03)])

    def arch(c):
        return rpoly([(c - 0.360, 0.10), (c - 0.360, 0.36, 0.14), (c - 0.29, 0.59, 0.18), (c - 0.11, 0.68, 0.22), (c + 0.11, 0.68, 0.22), (c + 0.29, 0.59, 0.18), (c + 0.360, 0.36, 0.14), (c + 0.360, 0.10)])

    car.shell(radius, cabin, [door_win, quarter], [arch(F), arch(R)])
    car.opening(rpoly([(-0.775, 1.025, 0.05), (0.775, 1.025, 0.05), (0.760, 1.328, 0.08), (-0.760, 1.328, 0.08)]), 1.3, 2.12)
    # the big hatch window
    car._attach(hatch := prism(rpoly([(-0.70, 3.20, 0.08), (0.70, 3.20, 0.08), (0.70, 3.93, 0.08), (-0.70, 3.93, 0.08)]), "z", -0.12, 0.05, "BlackTrim"), "top")
    boolean(car.body, hatch)
    car.roof_glass(1.65, 1.945, 0.785)
    car.roof_glass(3.16, 3.97, 0.74)
    for w in (door_win, quarter):
        car.side_glass(grow(w, 0.012))
        car.frame(w, 0.018, 0.004, "BlackTrim")

    car.gap_side([(1.640, 0.27), (1.620, 0.60, 0.3), (1.650, 0.955)])
    car.gap_side([(2.690, 0.27), (2.700, 0.60, 0.5), (2.690, 0.955)])
    car.gap_side([(1.45, 0.262), (2.95, 0.262)])
    # clamshell hood: the shut line runs low along the wings
    car.gap_side([(0.28, 0.722), (0.85, 0.800, 1.5), (1.635, 0.862)], 0.007)
    car.gap_top([(0.0, 1.500), (0.80, 1.500)])
    car.gap_top([(0.0, 3.08), (0.70, 3.08, 0.1), (0.76, 3.6), (0.76, 4.40)])
    car.gap_end([(0.76, 0.89), (0.76, 0.600, 0.03), (0.0, 0.600)], "tail")

    # nose: slanted face with the three-part grille
    car.end(rect(-0.835, 0.582, 0.835, 0.752, 0.01), 0.003, 0.02, "BlackTrim")
    car.end(rpoly([(-0.150, 0.590, .02), (0.150, 0.590, .02), (0.185, 0.752, .02), (-0.185, 0.752, .02)]), 0.018, 0.0, "Chrome", r=0.006)
    car.end(rpoly([(-0.138, 0.600, .015), (0.138, 0.600, .015), (0.171, 0.742, .015), (-0.171, 0.742, .015)]), 0.020, 0.0, "BlackTrim")
    car.end(rpoly([(0.172, 0.602, .012), (0.355, 0.602, .012), (0.355, 0.740, .012), (0.205, 0.740, .012)]), 0.012, 0.0, "Chrome", r=0.004, mirror=True)
    car.end(rpoly([(0.184, 0.611, .008), (0.346, 0.611, .008), (0.346, 0.731, .008), (0.212, 0.731, .008)]), 0.014, 0.0, "BlackTrim", mirror=True)
    for z in (0.630, 0.654, 0.678, 0.702):
        car.end(rect(-0.140, z, 0.140, z + 0.006), 0.024, 0.0, "Chrome")
        car.end(rect(0.205, z, 0.344, z + 0.006), 0.017, 0.0, "Chrome", mirror=True)
    car.end(rect(0.372, 0.592, 0.735, 0.746, 0.012), 0.016, 0.0, "HeadlightGlass", r=0.008, mirror=True)
    car.end(rect(0.748, 0.592, hw + 0.006, 0.746, 0.008), 0.014, 0.15, "Indicator", r=0.006, mirror=True)

    car.bumper(True, 0.375, 0.560, 0.52, corner=0.09, out=0.018, r=0.03, strip=(0.470, 0.482, "Chrome"))
    car.bumper(False, 0.375, 0.560, 0.82, corner=0.09, out=0.018, r=0.03, strip=(0.470, 0.482, "Chrome"))
    car.bumper(True, 0.200, 0.372, 0.50, corner=0.12, out=-0.030, r=0.02, setback=0.060)
    car.add(prism(rect(-0.26, 0.390, 0.26, 0.465, 0.006), "s", -0.004, 0.02, "Plate"))

    for a, b in ((1.310, 1.612), (1.632, 2.688), (2.706, 3.080)):
        car.side(rect(a, 0.430, b, 0.530, 0.010), 0.017, 0.01, "BlackTrim", 0.009)
        car.side(rect(a + 0.004, 0.474, b - 0.004, 0.482), 0.020, 0.0, "Chrome")
    car.side(rect(1.300, 0.215, 3.090, 0.290, 0.02), 0.014, 0.01, "BlackTrim", 0.010)
    car.side(rect(2.430, 0.840, 2.620, 0.880, 0.012), 0.018, 0.0, "BlackTrim", 0.007)
    car.side(rpoly([(1.840, 0.970, .02), (1.950, 0.970, .02), (1.935, 1.085, .03), (1.865, 1.085, .03)]), 0.165, -0.045, "BlackTrim", 0.02)
    car.side(rect(1.860, 0.960, 1.925, 0.990), 0.08, 0.03, "BlackTrim")

    # rubber spoiler round the lower edge of the hatch glass
    car.lid(rpoly([(-0.80, 4.025, .05), (0.80, 4.025, .05), (0.80, 4.185, .06), (-0.80, 4.185, .06)]), 0.050, 0.02, "BlackTrim", r=0.03)

    # tail lamps
    car.end(rect(0.375, 0.602, hw + 0.002, 0.765, 0.012), 0.006, 0.14, "BlackTrim", "tail", mirror=True)

    def lamp(x0, z0, x1, z1, mat):
        car.end(rect(x0, z0, x1, z1, 0.004), 0.014, 0.13 if x1 > hw else 0.0, mat, "tail", r=0.005, mirror=True)
    lamp(0.690, 0.610, hw + 0.007, 0.757, "Indicator")
    lamp(0.500, 0.610, 0.682, 0.757, "BrakeLight")
    lamp(0.385, 0.610, 0.492, 0.680, "ReverseLight")
    lamp(0.385, 0.688, 0.492, 0.757, "BrakeLight")
    car.end(rect(-0.26, 0.625, 0.26, 0.738, 0.006), 0.010, 0.0, "Plate", "tail")

    fittings = car.cabin_fittings(1.80, 2.22, 2.95, half=0.58)
    ex = prism(circle(-0.50, 0.28, 0.030, 20), "s", 4.35, 4.66, "Chrome")
    car.finish([*fittings, ex])
    car.steering_wheel()

    def rim(r, x):
        # three broad double spokes
        parts = hub(0.066, x - 0.004)
        for off in (-0.17, 0.17):
            parts += spokes(3, 0.050, r - 0.012, 0.042, 0.052, x - 0.008, x - 0.004, depth=0.035, phase=off)
        return parts + [lathe([(x - 0.03, r - 0.045), (x - 0.006, r - 0.040), (x - 0.004, r - 0.008)], "Rim")]
    car.wheels(0.3075, 0.195, 0.196, rim)
    car.export(out)
