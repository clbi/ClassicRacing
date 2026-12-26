"""Saab 900 Turbo, three-door, early 1980s, drawn after a photo from Claes."""

import numpy as np

from carkit import *

SPEC = dict(length=4.687, width=1.695, height=1.405, wheelbase=2.517, front_overhang=0.935, track_front=1.43, track_rear=1.44)
F, R = 0.935, 3.452

SILHOUETTE = [
    (0.170, 0.215, 0.05), (0.115, 0.40), (0.118, 0.575, 0.03), (0.150, 0.765, 0.03), (0.215, 0.815, 0.09), (0.85, 0.940, 1.6), (1.640, 1.000, 0.06),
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
    quarter = rpoly([(2.730, 0.965, 0.02), (3.400, 0.972, 0.06), (3.455, 1.030, 0.05), (3.170, 1.262, 0.16), (2.755, 1.341, 0.03)])

    def arch(c):
        up = [(c + 0.375 * np.cos(t), 0.315 + 0.368 * np.sin(t)) for t in np.linspace(0, np.pi, 26)]
        return up + [(c - 0.365, 0.05), (c + 0.365, 0.05)]

    car.shell(radius, cabin, [door_win, quarter], [arch(F), arch(R)])
    screen = rpoly([(-0.775, 1.025, 0.05), (0.775, 1.025, 0.05), (0.760, 1.328, 0.08), (-0.760, 1.328, 0.08)])
    car.opening(screen, 1.3, 2.12)
    car.end_ring(screen, 0.016, 0.004, 0.02, "Rubber", "nose")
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
    # sunroof
    car.gap_top([(0.0, 2.10), (0.40, 2.10, 0.03), (0.40, 2.50, 0.03), (0.0, 2.50)])
    # clamshell hood: the shut line runs low along the wings
    car.gap_side([(0.28, 0.722), (0.85, 0.800, 1.5), (1.635, 0.862)], 0.007)
    car.gap_top([(0.0, 1.500), (0.80, 1.500)])
    car.gap_top([(0.0, 3.08), (0.70, 3.08, 0.1), (0.76, 3.6), (0.76, 4.40)])
    car.gap_end([(0.76, 0.89), (0.76, 0.600, 0.03), (0.0, 0.600)], "tail")

    # nose: slanted face with the three-part grille
    car.recess(rect(-0.742, 0.588, 0.742, 0.752, 0.010), 0.080)
    centre = rpoly([(-0.150, 0.600, .012), (0.150, 0.600, .012), (0.178, 0.742, .012), (-0.178, 0.742, .012)])
    car.end_ring(centre, 0.012, 0.014, 0.03, "Chrome")
    for i in range(9):
        z = 0.606 + i * 0.0150
        car.end(rect(-0.150, z, 0.150, z + 0.005, 0.001), 0.000, 0.03, "BlackTrim")
    # stepped bars on either side of the centre
    for x in (0.206, 0.236, 0.266, 0.296, 0.326):
        car.end([(x - 0.005, 0.600), (x + 0.005, 0.600), (x + 0.015, 0.744), (x + 0.005, 0.744)], 0.008, 0.03, "Chrome", mirror=True)
    car.headlamp(0.368, 0.596, 0.733, 0.744)
    car.end([(0.742, 0.588), (hw + 0.001, 0.588), (hw + 0.001, 0.750), (0.742, 0.750)], 0.004, 0.19, "BlackTrim", mirror=True)
    car.end(rect(0.746, 0.668, hw + 0.006, 0.746, 0.006), 0.012, 0.185, "Indicator", r=0.005, mirror=True)
    car.end(rect(0.746, 0.592, hw + 0.006, 0.665, 0.006), 0.012, 0.185, "ClearLens", r=0.005, mirror=True)

    car.bumper(True, 0.375, 0.560, 0.52, corner=0.09, out=0.018, r=0.03, strip=(0.462, 0.480, "Plate"))
    car.bumper(False, 0.375, 0.560, 0.82, corner=0.09, out=0.018, r=0.03, strip=(0.462, 0.480, "Plate"))
    car.bumper(True, 0.200, 0.372, 0.50, corner=0.12, out=-0.030, r=0.02, setback=0.060)
    car.plate("SVB 900", 0, 0.425, -0.002, h=0.050)
    mud_flaps(car, (F, R))
    car.wipers(1.045, 0.44)
    car.mirrors(1.88, 0.975, "BlackTrim", arm=0.045)

    for a, b in ((1.330, 1.612), (1.632, 2.688), (2.706, 3.070)):
        car.side(rect(a, 0.440, b, 0.502, 0.008), 0.012, 0.01, "BlackTrim", 0.008)
        car.side(rect(a + 0.004, 0.462, b - 0.004, 0.480), 0.014, 0.0, "Plate")
    car.side(rect(2.440, 0.842, 2.620, 0.890, 0.014), 0.004, 0.0, "Gap")
    car.side(rect(2.440, 0.858, 2.620, 0.880, 0.010), 0.020, 0.0, "BlackTrim", 0.007)
    # air outlets behind the rear side window
    car.side([(3.500, 0.985), (3.830, 0.935), (3.835, 0.968), (3.520, 1.020)], 0.003, 0.004, "BlackTrim")
    for i in range(20):
        t = i / 19.5
        car.side([(3.512 + 0.31 * t, 0.988 - 0.048 * t), (3.518 + 0.31 * t, 0.988 - 0.048 * t), (3.524 + 0.31 * t, 1.014 - 0.048 * t), (3.518 + 0.31 * t, 1.014 - 0.048 * t)], 0.007, 0.0, "BlackTrim")

    # rubber spoiler round the lower edge of the hatch glass
    wing = rpoly([(3.985, 0.960), (4.030, 1.020, .03), (4.200, 1.062, .012), (4.215, 1.045, .008), (4.130, 0.985, .03), (4.110, 0.930)])
    car.add(pillow(wing, "x", -0.770, 0.770, 0.012, "BlackTrim", 3))

    # tail lamps
    a, b, c, bottom, mid, top = 0.385, 0.496, 0.686, 0.606, 0.682, 0.760
    car.tail_lamp(a, bottom, hw, top, [
        (c, bottom, hw, top, "Indicator"), (b, bottom, c, top, "BrakeLight"),
        (a, bottom, b, mid, "ReverseLight"), (a, mid, b, top, "BrakeLight")])
    car.plate("SVB 900", 0, 0.682, 0, front=False)
    car.badge("SAAB", -0.720, 0.796, 0.046)
    car.badge("900 TURBO", 0.720, 0.796, 0.046)
    car.end(circle(0, 0.828, 0.021, 28), 0.003, 0.01, "BlackTrim", "tail")
    car.end_ring(circle(0, 0.828, 0.021, 28), 0.004, 0.005, 0.01, "Chrome", "tail")
    car.lock(0, 0.782)
    car.plate_lamp(0.757, half=0.09)

    fittings = car.cabin_fittings(1.80, 2.22, 2.95, half=0.58, mirror_at=(1.99, 1.270))
    ex = car.exhaust(-0.50, 0.28, 0.030, 4.35, 4.66)
    car.finish([*fittings, *ex])
    car.steering_wheel()

    def rim(r, x):
        # many short vanes round a flat centre with four nuts
        parts = spokes(28, 0.098, r - 0.010, 0.0105, 0.0190, x - 0.002, x - 0.006, depth=0.022)
        parts.append(lathe([(x - 0.030, 0.102), (x - 0.004, 0.102), (x + 0.001, 0.096), (x - 0.002, 0.070), (x - 0.010, 0.030)], "Rim", 48))
        parts.append(lathe([(x - 0.012, 0.034), (x + 0.004, 0.031), (x + 0.006, 0.0005)], "Rim", 28))
        for i in range(4):
            q = math.pi / 4 + i * math.pi / 2
            parts.append(prism(circle(0.054 * math.sin(q), 0.054 * math.cos(q), 0.011, 6), "x", x - 0.02, x + 0.004, "BlackTrim"))
        return parts
    car.wheels(0.3075, 0.195, 0.196, rim)
    car.export(out)
