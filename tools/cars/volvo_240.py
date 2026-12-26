"""Volvo 240 sedan, early 1980s, drawn after a photo from Claes."""

import numpy as np

from carkit import *

SPEC = dict(length=4.785, width=1.71, height=1.43, wheelbase=2.65, front_overhang=0.89, track_front=1.42, track_rear=1.36)
F, R = 0.89, 3.54  # axles

SILHOUETTE = [
    (0.260, 0.215, 0.03), (0.075, 0.262, 0.015), (0.115, 0.375, 0.03), (0.130, 0.45), (0.105, 0.772, 0.02), (0.150, 0.808, 0.04), (0.75, 0.885, 1.2), (1.520, 0.955, 0.08),
    (1.865, 1.388, 0.11), (2.55, 1.436, 1.6), (3.330, 1.402, 0.20), (3.800, 0.995, 0.06), (4.20, 0.985, 1.5), (4.63, 0.955, 0.05),
    (4.668, 0.60, 0.4), (4.63, 0.33, 0.06), (4.10, 0.27, 0.1), (3.0, 0.215), (1.3, 0.215),
]

section = curve([(0.2, 0.915), (0.30, 0.955), (0.48, 0.985), (0.66, 0.998), (0.79, 1.0), (0.82, 0.992), (0.935, 0.940), (1.15, 0.872), (1.43, 0.775)])
plan = curve([(0.0, 0.945), (0.35, 0.972), (1.0, 0.995), (2.2, 1.0), (3.7, 0.992), (4.4, 0.970), (4.785, 0.935)])


def warp(x, s, z):
    u = np.abs(x) / 0.855
    glass = bump(z, 0.99, 2, 0.06)
    w = section(z) * plan(s)
    for c in (F, R):
        d = np.hypot(s - c, z - 0.31)
        w = w + 0.012 * bump(d, 0.30, 0.385, 0.05) * bump(z, 0.3, 0.9, 0.15)
    s2 = s + 0.045 * u ** 2.6 * bump(s, -1, 0.15, 0.5) - 0.045 * u ** 2.6 * bump(s, 4.6, 9, 0.5)
    s2 = s2 + glass * (0.075 * u ** 2.2 * bump(s, 1.0, 1.85, 0.7) - 0.06 * u ** 2.2 * bump(s, 3.3, 4.0, 0.6))
    z2 = z - 0.020 * u ** 2.2 * bump(z, 0.80, 3, 0.10)
    return x * w, s2, z2


def build(out):
    car = Car("Volvo240", SPEC, SILHOUETTE, warp, {"Paint": ((0.74, 0.72, 0.65), 0.0, 0.25)})
    hw = car.hw

    def radius(s, z):
        if z < 0.4:
            return 0.03
        if z > 1.0:
            return 0.045
        return 0.028

    cabin = rpoly([(1.32, 0.30), (1.32, 0.80), (1.630, 0.985, 0.03), (1.905, 1.340, 0.08), (2.55, 1.391, 1.5), (3.300, 1.360, 0.15), (3.745, 0.985, 0.02), (3.725, 0.90), (3.30, 0.86), (3.20, 0.72), (3.12, 0.30)])
    front_win = rpoly([(1.700, 0.948, 0.015), (2.460, 0.948, 0.015), (2.460, 1.374, 0.015), (1.985, 1.356, 0.04)])
    rear_win = rpoly([(2.535, 0.948, 0.015), (3.165, 0.948, 0.015), (3.090, 1.364, 0.015), (2.535, 1.374, 0.015)])
    quarter = rpoly([(3.215, 0.948, 0.015), (3.690, 0.952, 0.02), (3.350, 1.322, 0.05), (3.140, 1.358, 0.015)])
    windows = [front_win, rear_win, quarter]

    def arch(c):
        up = [(c + 0.385 * np.cos(t), 0.315 + 0.372 * np.sin(t)) for t in np.linspace(0, np.pi, 26)]
        return up + [(c - 0.375, 0.05), (c + 0.375, 0.05)]

    car.shell(radius, cabin, windows, [arch(F), arch(R)])
    screen = rpoly([(-0.80, 0.985, 0.05), (0.80, 0.985, 0.05), (0.785, 1.350, 0.07), (-0.785, 1.350, 0.07)])
    car.opening(screen, 1.2, 2.14)
    car.end_ring(screen, 0.010, 0.006, 0.02, "Rubber", "nose")
    car.end_ring(grow(screen, 0.010), 0.008, 0.008, 0.02, "Chrome", "nose")
    back = rpoly([(-0.78, 1.030, 0.05), (0.78, 1.030, 0.05), (0.76, 1.350, 0.07), (-0.76, 1.350, 0.07)])
    car.opening(back, 3.15, 3.90)
    car.end_ring(back, 0.010, 0.006, 0.02, "Rubber", "tail")
    car.end_ring(grow(back, 0.010), 0.008, 0.008, 0.02, "Chrome", "tail")
    car.roof_glass(1.535, 1.875, 0.803)
    car.roof_glass(3.31, 3.79, 0.79)
    for w in windows:
        car.side_glass(grow(w, 0.012))
        car.frame(w, 0.022, 0.004, "BlackTrim")
    car.side([(2.475, 0.940), (2.521, 0.940), (2.521, 1.386), (2.475, 1.386)], 0.003, 0.004, "BlackTrim")
    car.side([(3.180, 0.940), (3.200, 0.940), (3.125, 1.372), (3.105, 1.372)], 0.003, 0.004, "BlackTrim")

    # panel gaps
    car.gap_side([(1.600, 0.30), (1.595, 0.60, 0.3), (1.625, 0.930)])
    car.gap_side([(2.498, 0.30), (2.498, 0.930)])
    car.gap_side([(3.06, 0.30), (3.09, 0.46, 0.15), (3.300, 0.735, 0.2), (3.300, 0.925)])
    car.gap_side([(1.40, 0.292), (3.10, 0.292)])
    car.gap_side([(0.20, 0.785), (0.80, 0.858, 1.0), (1.42, 0.918)], 0.006)      # hood shut line on the fender side
    car.gap_top([(0.0, 1.300), (0.70, 1.300, 0.05), (0.79, 1.36)])
    car.gap_top([(0.76, 3.86), (0.76, 4.60)])
    car.gap_end([(0.76, 0.935), (0.76, 0.625, 0.03), (0.0, 0.625)], "tail")

    # nose: grille, headlamps, corner indicators
    lamp_z = (0.572, 0.768)
    car.recess(rect(-0.640, lamp_z[0], 0.640, lamp_z[1], 0.008), 0.080)
    grille = rect(-0.268, 0.574, 0.268, 0.768, 0.006)
    car.end_ring(grille, 0.009, 0.012, 0.03, "Chrome")
    for i in range(9):
        z = 0.584 + i * 0.0212
        car.end(rect(-0.268, z, 0.268, z + 0.0075, 0.001), 0.000, 0.035, "BlackTrim")
    for i in range(-5, 6):
        car.end(rect(i * 0.0487 - 0.001, 0.576, i * 0.0487 + 0.001, 0.766), -0.012, 0.035, "BlackTrim")
    # the diagonal bar with its square badge
    car.end([(0.095, 0.574), (0.073, 0.574), (-0.095, 0.768), (-0.073, 0.768)], 0.012, 0.0, "Chrome")
    car.end(rect(-0.036, 0.638, 0.036, 0.706, 0.004), 0.018, 0.0, "Chrome", r=0.003)
    car.end(rect(-0.027, 0.647, 0.027, 0.697, 0.003), 0.020, 0.0, "BlackTrim")
    car.headlamp(0.286, 0.577, 0.632, 0.764)
    # corner lamps: clear above, amber below
    corner = [(0.648, 0.572), (hw + 0.006, 0.572), (hw + 0.006, 0.770), (0.648, 0.770)]
    car.end([(0.644, 0.568), (hw + 0.002, 0.568), (hw + 0.002, 0.774), (0.644, 0.774)], 0.006, 0.12, "BlackTrim", mirror=True)
    car.end(rect(corner[0][0], 0.573, corner[1][0], 0.660, 0.008), 0.016, 0.115, "Indicator", r=0.007, mirror=True)
    car.end(rect(corner[0][0], 0.664, corner[1][0], 0.769, 0.008), 0.016, 0.115, "ClearLens", r=0.007, mirror=True)
    # headlamp wipers
    car.end([(0.300, 0.560), (0.306, 0.553), (0.520, 0.590), (0.518, 0.598)], 0.030, -0.018, "BlackTrim", mirror=True)

    # bumpers: thick black rubber with a bright strip
    car.bumper(True, 0.390, 0.545, 0.46, corner=0.05, strip=(0.532, 0.549, "Chrome"))
    car.bumper(False, 0.390, 0.545, 0.72, corner=0.05, strip=(0.532, 0.549, "Chrome"))
    car.plate("VLV 240", 0, 0.452, -0.002)
    mud_flaps(car, (F, R))
    car.wipers(1.000)
    car.mirrors(1.755, 0.955, "BlackTrim")
    for x in (-0.300, -0.095, 0.110):
        car.recess(rect(x, 0.306, x + 0.180, 0.346, 0.004), 0.05)

    # sides
    # one waist line all the way round, dropping towards the nose
    car.side([(0.300, 0.757), (0.300, 0.775), (1.560, 0.812), (4.600, 0.822), (4.600, 0.804), (1.560, 0.794)], 0.007, 0.01, "BlackTrim")
    for s in (2.375, 3.205):
        car.side(rect(s - 0.060, 0.848, s + 0.060, 0.894, 0.006), 0.006, 0.0, "Gap")
        car.side(rect(s - 0.052, 0.866, s + 0.052, 0.890, 0.005), 0.020, 0.0, "BlackTrim", 0.006)
    car.side(circle(2.430, 0.762, 0.010, 14), 0.004, 0.0, "Chrome")
    # black sills
    car.side(rect(1.285, 0.216, 3.150, 0.292, 0.004), 0.003, 0.01, "BlackTrim")

    # tail: wide wrap-around lamps
    def lamp(x0, z0, x1, z1, mat):
        car.end(rect(x0, z0, x1, z1, 0.004), 0.017, 0.13 if x1 > hw else 0.0, mat, "tail", r=0.005, mirror=True)
    car.end(rect(0.475, 0.612, hw + 0.004, 0.822, 0.012), 0.008, 0.14, "BlackTrim", "tail", mirror=True)
    lamp(0.665, 0.722, hw + 0.010, 0.815, "Indicator")
    lamp(0.665, 0.620, hw + 0.010, 0.714, "BrakeLight")
    lamp(0.575, 0.620, 0.657, 0.815, "BrakeLight")
    lamp(0.483, 0.620, 0.567, 0.714, "ReverseLight")
    lamp(0.483, 0.722, 0.567, 0.815, "BrakeLight")
    car.plate("VLV 240", 0, 0.712, 0, front=False)

    fittings = car.cabin_fittings(1.72, 2.20, 2.98, mirror_at=(1.96, 1.285))
    # exhaust
    ex = prism(circle(-0.52, 0.30, 0.024, 20), "s", 4.45, 4.72, "Chrome")
    car.finish([*fittings, ex])
    car.steering_wheel()

    def rim(r, x):
        # pressed steel wheel with six slots and a bright centre cap
        parts = spokes(6, 0.100, r - 0.020, 0.075, 0.108, x - 0.020, x - 0.016, depth=0.02)
        parts.append(lathe([(x - 0.050, r - 0.030), (x - 0.017, r - 0.028), (x - 0.008, r - 0.020), (x - 0.004, r - 0.008)], "Rim", 48))
        parts.append(lathe([(x - 0.045, 0.113), (x - 0.020, 0.113), (x - 0.012, 0.106), (x - 0.010, 0.088)], "Rim", 48))
        parts.append(lathe([(x - 0.012, 0.090), (x + 0.004, 0.086), (x + 0.010, 0.070), (x + 0.012, 0.028)], "Chrome", 40))
        parts.append(lathe([(x + 0.010, 0.029), (x + 0.017, 0.026), (x + 0.018, 0.0005)], "BlackTrim", 24))
        return parts
    car.wheels(0.307, 0.185, 0.182, rim)
    car.export(out)
