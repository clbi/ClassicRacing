"""Volvo 740 Turbo sedan, late 1980s."""

import numpy as np

from carkit import *

SPEC = dict(length=4.785, width=1.75, height=1.41, wheelbase=2.77, front_overhang=0.915, track_front=1.47, track_rear=1.46)
F, R = 0.915, 3.685

SILHOUETTE = [
    (0.150, 0.215, 0.04), (0.105, 0.40), (0.105, 0.600), (0.150, 0.772, 0.025), (0.185, 0.800, 0.04), (0.80, 0.880, 1.5), (1.480, 0.950, 0.08),
    (2.040, 1.362, 0.13), (2.70, 1.416, 2.0), (3.590, 1.388, 0.09), (3.880, 1.005, 0.05), (4.20, 1.000, 1.5), (4.668, 0.985, 0.03),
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
    s2 = s2 + glass * (0.075 * u ** 2.2 * bump(s, 1.1, 2.0, 0.6) - 0.035 * u ** 2.2 * bump(s, 3.6, 4.1, 0.4))
    z2 = z - 0.014 * u ** 2.4 * bump(z, 0.80, 3, 0.10)
    return x * w, s2, z2


def build(out):
    car = Car("Volvo740Turbo", SPEC, SILHOUETTE, warp, {"Paint": ((0.40, 0.42, 0.44), 0.55, 0.32), "Rim": ((0.60, 0.61, 0.63), 0.75, 0.3)})
    hw = car.hw

    def radius(s, z):
        return 0.035 if z > 1.0 else 0.020

    cabin = rpoly([(1.38, 0.30), (1.38, 0.80), (1.610, 0.985, 0.03), (2.070, 1.318, 0.10), (2.70, 1.370, 2.0), (3.555, 1.345, 0.08), (3.810, 1.000, 0.03), (3.60, 0.90), (3.36, 0.72), (3.28, 0.30)])
    front_win = rpoly([(1.690, 0.952, 0.02), (2.500, 0.952, 0.02), (2.500, 1.350, 0.02), (2.135, 1.328, 0.05)])
    rear_win = rpoly([(2.580, 0.952, 0.02), (3.530, 0.952, 0.02), (3.455, 1.328, 0.04), (2.95, 1.350, 0.8), (2.580, 1.352, 0.02)])

    def arch(c):
        return rpoly([(c - 0.365, 0.10), (c - 0.365, 0.36, 0.10), (c - 0.29, 0.60, 0.12), (c - 0.15, 0.675, 0.12), (c + 0.15, 0.675, 0.12), (c + 0.29, 0.60, 0.12), (c + 0.365, 0.36, 0.10), (c + 0.365, 0.10)])

    car.shell(radius, cabin, [front_win, rear_win], [arch(F), arch(R)])
    screen = rpoly([(-0.82, 0.985, 0.04), (0.82, 0.985, 0.04), (0.805, 1.328, 0.06), (-0.805, 1.328, 0.06)])
    car.opening(screen, 1.2, 2.17)
    car.end_ring(screen, 0.016, 0.004, 0.02, "Rubber", "nose")
    back = rpoly([(-0.80, 1.038, 0.04), (0.80, 1.038, 0.04), (0.79, 1.345, 0.05), (-0.79, 1.345, 0.05)])
    car.opening(back, 3.48, 3.95)
    car.end_ring(back, 0.016, 0.004, 0.02, "Rubber", "tail")
    car.roof_glass(1.50, 2.05, 0.828)
    car.roof_glass(3.575, 3.87, 0.815)
    for w in (front_win, rear_win):
        car.side_glass(grow(w, 0.012))
        car.frame(w, 0.018, 0.004, "BlackTrim")
    car.side(rect(3.275, 0.945, 3.305, 1.338), 0.002, 0.03, "BlackTrim")
    # waist moulding below the windows
    car.side(rect(1.60, 0.922, 3.58, 0.938), 0.007, 0.01, "BlackTrim")

    car.gap_side([(1.560, 0.27), (1.545, 0.60, 0.3), (1.560, 0.915)])
    car.gap_side([(2.540, 0.27), (2.540, 0.935)])
    car.gap_side([(3.20, 0.27), (3.235, 0.46, 0.15), (3.540, 0.735, 0.2), (3.565, 0.915)])
    car.gap_side([(1.40, 0.262), (3.22, 0.262)])
    car.gap_side([(0.22, 0.778), (0.80, 0.856, 1.5), (1.47, 0.922)], 0.006)
    car.gap_top([(0.0, 1.415), (0.80, 1.415)])
    car.gap_top([(0.80, 3.95), (0.80, 4.66)])
    car.gap_end([(0.80, 0.975), (0.80, 0.640, 0.02), (0.0, 0.640)], "tail")

    # nose
    car.recess(rect(-0.706, 0.596, 0.706, 0.762, 0.008), 0.080)
    grille = rect(-0.296, 0.606, 0.296, 0.760, 0.008)
    car.end_ring(grille, 0.013, 0.018, 0.03, "Chrome")
    for i in range(-10, 11):
        car.end(rect(i * 0.0275 - 0.0022, 0.608, i * 0.0275 + 0.0022, 0.758), 0.006, 0.030, "BlackTrim")
    for i in range(1, 6):
        car.end(rect(-0.294, 0.606 + i * 0.0257 - 0.002, 0.294, 0.606 + i * 0.0257 + 0.002), 0.006, 0.030, "BlackTrim")
    car.end([(-0.296, 0.746), (-0.274, 0.760), (0.296, 0.620), (0.274, 0.606)], 0.018, 0.0, "Chrome")
    car.end(circle(0, 0.683, 0.036, 28), 0.026, 0.0, "Chrome", r=0.004)
    car.end(circle(0, 0.683, 0.025, 28), 0.028, 0.0, "BlackTrim")
    car.headlamp(0.322, 0.603, 0.698, 0.756)
    car.end(rect(0.712, 0.600, hw + 0.006, 0.758, 0.006), 0.014, 0.11, "Indicator", r=0.006, mirror=True)

    car.bumper(True, 0.375, 0.572, 0.50, corner=0.06, out=0.016, strip=(0.532, 0.542, "Chrome"))
    car.bumper(False, 0.375, 0.590, 0.70, corner=0.05, out=0.014, strip=(0.550, 0.560, "Chrome"))
    # Turbo front spoiler with fog lamps
    car.bumper(True, 0.205, 0.372, 0.48, corner=0.10, out=-0.030, r=0.02, setback=0.055)
    for sgn in (-1, 1):
        car.add(pillow(rect(sgn * 0.56 - 0.085, 0.250, sgn * 0.56 + 0.085, 0.330, 0.01), "s", 0.040, 0.12, 0.006, "HeadlightGlass", 1))
    car.add(prism(rect(-0.36, 0.250, 0.36, 0.330, 0.01), "s", 0.050, 0.12, "Gap"))
    car.plate("VLV 740", 0, 0.450, -0.002)
    mud_flaps(car, (F, R))
    car.wipers(1.000)
    car.mirrors(1.76, 0.955, "Paint")

    for a, b in ((1.275, 1.545), (1.560, 2.526), (2.554, 3.205)):
        car.side(rect(a, 0.455, b, 0.530, 0.008), 0.016, 0.01, "BlackTrim", 0.007)
        car.side(rect(a + 0.004, 0.498, b - 0.004, 0.506), 0.019, 0.0, "Chrome")
    for s in (2.370, 3.380):
        car.side(rect(s - 0.095, 0.800, s + 0.095, 0.848, 0.010), 0.014, 0.0, "BlackTrim", 0.006)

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

    fittings = car.cabin_fittings(1.73, 2.24, 3.12, mirror_at=(2.05, 1.265))
    ex = prism(circle(0.52, 0.27, 0.030, 20), "s", 4.45, 4.75, "Chrome")
    car.finish([*fittings, ex])
    car.steering_wheel()

    def rim(r, x):
        return spokes(20, 0.070, r - 0.012, 0.012, 0.030, x - 0.004, x - 0.004, depth=0.03) + hub(0.078, x)
    car.wheels(0.3075, 0.195, 0.196, rim)
    car.export(out)
