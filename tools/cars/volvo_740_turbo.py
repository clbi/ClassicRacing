"""Volvo 740 Turbo sedan, late 1980s, drawn after photos from Claes."""

import numpy as np

from carkit import *

SPEC = dict(length=4.785, width=1.75, height=1.41, wheelbase=2.77, front_overhang=0.915, track_front=1.47, track_rear=1.46)
F, R = 0.915, 3.685

SILHOUETTE = [
    (0.150, 0.215, 0.04), (0.105, 0.40), (0.105, 0.600), (0.150, 0.772, 0.025), (0.185, 0.800, 0.04), (0.80, 0.880, 1.5), (1.490, 0.950, 0.08),
    (1.855, 1.366, 0.10), (2.60, 1.416, 2.4), (3.520, 1.392, 0.08), (3.880, 1.005, 0.05), (4.20, 1.000, 1.5), (4.668, 0.985, 0.03),
    (4.685, 0.60, 0.4), (4.65, 0.31, 0.05), (4.20, 0.255, 0.1), (3.1, 0.205), (1.3, 0.205),
]

section = curve([(0.2, 0.925), (0.32, 0.968), (0.50, 0.992), (0.66, 1.0), (0.84, 0.994), (0.905, 0.980), (0.940, 0.955), (1.15, 0.885), (1.42, 0.79)])
plan = curve([(0.0, 0.955), (0.35, 0.978), (1.0, 0.997), (2.2, 1.0), (3.8, 0.995), (4.4, 0.98), (4.785, 0.965)])


def warp(x, s, z):
    u = np.abs(x) / 0.875
    glass = bump(z, 1.0, 2, 0.06)
    w = section(z) * plan(s)
    for c in (F, R):
        w = w + 0.010 * bump(np.hypot(s - c, z - 0.31), 0.30, 0.375, 0.04) * bump(z, 0.3, 0.9, 0.15)
    s2 = s + 0.050 * u ** 2.6 * bump(s, -1, 0.15, 0.5) - 0.025 * u ** 3 * bump(s, 4.6, 9, 0.5)
    s2 = s2 + glass * (0.075 * u ** 2.2 * bump(s, 1.1, 1.85, 0.7) - 0.035 * u ** 2.2 * bump(s, 3.6, 4.1, 0.4))
    z2 = z - 0.014 * u ** 2.4 * bump(z, 0.80, 3, 0.10)
    return x * w, s2, z2


def build(out):
    car = Car("Volvo740Turbo", SPEC, SILHOUETTE, warp, {"Paint": ((0.56, 0.49, 0.35), 0.45, 0.27), "Rim": ((0.60, 0.61, 0.63), 0.75, 0.3)})
    hw = car.hw

    def radius(s, z):
        return 0.035 if z > 1.0 else 0.020

    cabin = rpoly([(1.38, 0.30), (1.38, 0.80), (1.605, 0.985, 0.03), (1.895, 1.322, 0.08), (2.60, 1.370, 2.4), (3.488, 1.348, 0.06), (3.815, 0.995, 0.02), (3.790, 0.90), (3.44, 0.86), (3.36, 0.72), (3.28, 0.30)])
    front_win = rpoly([(1.660, 0.952, 0.02), (2.500, 0.952, 0.02), (2.500, 1.352, 0.02), (1.975, 1.334, 0.05)])
    rear_win = rpoly([(2.590, 0.952, 0.02), (3.450, 0.952, 0.02), (3.345, 1.342, 0.03), (2.590, 1.353, 0.02)])
    quarter = rpoly([(3.500, 0.952, 0.01), (3.740, 0.958, 0.015), (3.475, 1.322, 0.03), (3.405, 1.336, 0.01)])
    windows = [front_win, rear_win, quarter]

    def arch(c):
        up = [(c + 0.378 * np.cos(t), 0.315 + 0.365 * np.sin(t) ** 0.92) for t in np.linspace(0, np.pi, 26)]
        return up + [(c - 0.368, 0.05), (c + 0.368, 0.05)]

    car.shell(radius, cabin, windows, [arch(F), arch(R)])
    screen = rpoly([(-0.82, 0.985, 0.04), (0.82, 0.985, 0.04), (0.805, 1.328, 0.06), (-0.805, 1.328, 0.06)])
    car.opening(screen, 1.2, 2.17)
    car.end_ring(screen, 0.016, 0.004, 0.02, "Rubber", "nose")
    back = rpoly([(-0.80, 1.038, 0.04), (0.80, 1.038, 0.04), (0.79, 1.345, 0.05), (-0.79, 1.345, 0.05)])
    car.opening(back, 3.42, 3.95)
    car.end_ring(back, 0.016, 0.004, 0.02, "Rubber", "tail")
    car.roof_glass(1.505, 1.865, 0.828)
    car.roof_glass(3.510, 3.87, 0.815)
    for w in windows:
        car.side_glass(grow(w, 0.012))
        car.frame(w, 0.018, 0.004, "BlackTrim")
    car.side(rect(3.185, 0.945, 3.212, 1.346), 0.002, 0.03, "BlackTrim")
    # waist moulding below the windows
    car.side(rect(1.60, 0.918, 3.76, 0.938), 0.007, 0.01, "BlackTrim")

    car.gap_side([(1.560, 0.27), (1.545, 0.60, 0.3), (1.560, 0.915)])
    car.gap_side([(2.545, 0.27), (2.545, 0.935)])
    car.gap_side([(3.20, 0.27), (3.235, 0.46, 0.15), (3.455, 0.735, 0.2), (3.470, 0.915)])
    car.gap_side([(1.40, 0.262), (3.22, 0.262)])
    car.gap_side([(0.22, 0.778), (0.80, 0.856, 1.5), (1.47, 0.922)], 0.006)
    car.gap_top([(0.0, 1.415), (0.80, 1.415)])
    # cowl vent and the two soft creases of the hood
    for i in range(16):
        car.lid(rect(-0.31 + i * 0.040, 1.350, -0.29 + i * 0.040, 1.385, 0.003), 0.001, 0.006, "Gap")
    car.gap_top([(0.80, 3.95), (0.80, 4.66)])
    car.gap_end([(0.80, 0.975), (0.80, 0.640, 0.02), (0.0, 0.640)], "tail")

    # nose
    car.recess(rect(-0.666, 0.600, 0.666, 0.764, 0.008), 0.080)
    grille = rect(-0.292, 0.572, 0.292, 0.768, 0.010)
    car.recess(grille, 0.060)
    car.end_ring(grille, 0.014, 0.016, 0.03, "BlackTrim")
    for i in range(-5, 5):
        car.end(rect(i * 0.0584 + 0.0292 - 0.0035, 0.574, i * 0.0584 + 0.0292 + 0.0035, 0.766), 0.004, 0.035, "BlackTrim")
    for i in range(1, 6):
        car.end(rect(-0.290, 0.572 + i * 0.0327 - 0.003, 0.290, 0.572 + i * 0.0327 + 0.003), 0.004, 0.035, "BlackTrim")
    car.end([(-0.180, 0.762), (-0.157, 0.762), (0.180, 0.578), (0.157, 0.578)][::-1], 0.012, 0.0, "Chrome")
    car.end(rect(-0.037, 0.633, 0.037, 0.707, 0.004), 0.018, 0.0, "BlackTrim", r=0.003)
    car.end(circle(0, 0.670, 0.024, 24), 0.020, 0.0, "Chrome")
    car.headlamp(0.318, 0.604, 0.658, 0.760, split=0.500)
    car.end([(0.668, 0.598), (hw + 0.001, 0.598), (hw + 0.001, 0.764), (0.668, 0.764)], 0.004, 0.12, "BlackTrim", mirror=True)
    car.end(rect(0.672, 0.602, hw + 0.006, 0.668, 0.006), 0.012, 0.115, "Indicator", r=0.006, mirror=True)
    car.end(rect(0.672, 0.671, hw + 0.006, 0.760, 0.006), 0.012, 0.115, "ClearLens", r=0.006, mirror=True)

    car.bumper(True, 0.372, 0.558, 0.52, corner=0.06, out=0.012)
    car.bumper(True, 0.470, 0.482, 0.52, corner=0.06, out=0.014, r=0.002, setback=0.002, mat="Gap")
    car.bumper(False, 0.335, 0.585, 0.71, corner=0.05, out=0.012)
    car.bumper(False, 0.470, 0.482, 0.71, corner=0.05, out=0.014, r=0.002, setback=0.002, mat="Gap")
    # Turbo front spoiler with fog lamps
    car.bumper(True, 0.225, 0.372, 0.52, corner=0.10, out=-0.004, r=0.02, setback=0.045)
    car.add(prism(rect(-0.40, 0.300, 0.40, 0.345, 0.006), "s", 0.042, 0.12, "Gap"))
    car.plate("VLV 740", 0, 0.450, -0.012)
    mud_flaps(car, (F, R))
    car.wipers(1.000)
    car.mirrors(1.73, 0.955, "BlackTrim")

    for a, b in ((1.290, 1.545), (1.560, 2.531), (2.559, 3.300)):
        car.side(rect(a, 0.505, b, 0.553, 0.006), 0.012, 0.01, "BlackTrim", 0.006)
    for s in (2.400, 3.370):
        car.side(rect(s - 0.075, 0.838, s + 0.075, 0.884, 0.010), 0.004, 0.0, "Gap")
        car.side(rect(s - 0.085, 0.862, s + 0.070, 0.884, 0.008), 0.024, 0.0, "BlackTrim", 0.007)
    car.side(circle(2.435, 0.800, 0.011, 14), 0.004, 0.0, "Chrome")
    car.side(rect(1.290, 0.206, 3.300, 0.262, 0.004), 0.003, 0.01, "BlackTrim")

    # tail: tall rectangular lamp clusters
    car.end(rect(0.500, 0.640, hw + 0.002, 0.868, 0.010), 0.006, 0.07, "BlackTrim", "tail", mirror=True)

    def lamp(x0, z0, x1, z1, mat):
        car.end(rect(x0, z0, x1, z1, 0.003), 0.013, 0.06 if x1 > hw else 0.0, mat, "tail", r=0.004, mirror=True)
    lamp(0.685, 0.760, hw + 0.007, 0.860, "Indicator")
    lamp(0.685, 0.648, hw + 0.007, 0.752, "BrakeLight")
    lamp(0.508, 0.760, 0.677, 0.860, "BrakeLight")
    lamp(0.508, 0.704, 0.677, 0.752, "ReverseLight")
    lamp(0.508, 0.648, 0.677, 0.696, "BrakeLight")
    car.plate("VLV 740", 0, 0.747, 0, front=False)

    fittings = car.cabin_fittings(1.71, 2.22, 3.10, mirror_at=(1.96, 1.270))
    ex = prism(circle(0.52, 0.27, 0.030, 20), "s", 4.45, 4.75, "Chrome")
    car.finish([*fittings, ex])
    car.steering_wheel()

    def rim(r, x):
        parts = spokes(5, 0.060, r - 0.010, 0.062, 0.088, x - 0.002, x - 0.010, depth=0.03)
        parts.append(lathe([(x - 0.030, 0.082), (x - 0.004, 0.082), (x + 0.002, 0.076), (x + 0.004, 0.0005)], "Rim", 40))
        parts.append(lathe([(x + 0.002, 0.034), (x + 0.006, 0.031), (x + 0.0065, 0.0005)], "BlackTrim", 24))
        return parts
    car.wheels(0.3075, 0.195, 0.196, rim)
    car.export(out)
