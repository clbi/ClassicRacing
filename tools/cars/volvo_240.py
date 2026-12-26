"""Volvo 240 GL sedan, late 1980s."""

import numpy as np

from carkit import *

SPEC = dict(length=4.785, width=1.71, height=1.43, wheelbase=2.65, front_overhang=0.89, track_front=1.42, track_rear=1.36)
F, R = 0.89, 3.54  # axles

SILHOUETTE = [
    (0.150, 0.24, 0.05), (0.125, 0.45), (0.118, 0.775, 0.03), (0.165, 0.812, 0.05), (0.75, 0.885, 1.2), (1.440, 0.952, 0.10),
    (1.965, 1.385, 0.13), (2.55, 1.436, 1.6), (3.330, 1.402, 0.20), (3.800, 0.995, 0.06), (4.20, 0.985, 1.5), (4.63, 0.955, 0.05),
    (4.668, 0.60, 0.4), (4.63, 0.33, 0.06), (4.10, 0.27, 0.1), (3.0, 0.215), (1.3, 0.215),
]

section = curve([(0.2, 0.90), (0.32, 0.955), (0.48, 0.988), (0.66, 1.0), (0.82, 0.992), (0.90, 0.972), (0.935, 0.942), (1.15, 0.873), (1.43, 0.775)])
plan = curve([(0.0, 0.945), (0.35, 0.972), (1.0, 0.995), (2.2, 1.0), (3.7, 0.992), (4.4, 0.970), (4.785, 0.935)])


def warp(x, s, z):
    u = np.abs(x) / 0.855
    glass = bump(z, 0.99, 2, 0.06)
    w = section(z) * plan(s)
    for c in (F, R):
        d = np.hypot(s - c, z - 0.31)
        w = w + 0.012 * bump(d, 0.30, 0.385, 0.05) * bump(z, 0.3, 0.9, 0.15)
    s2 = s + 0.045 * u ** 2.6 * bump(s, -1, 0.15, 0.5) - 0.045 * u ** 2.6 * bump(s, 4.6, 9, 0.5)
    s2 = s2 + glass * (0.075 * u ** 2.2 * bump(s, 1.0, 1.95, 0.6) - 0.06 * u ** 2.2 * bump(s, 3.3, 4.0, 0.6))
    z2 = z - 0.020 * u ** 2.2 * bump(z, 0.80, 3, 0.10)
    return x * w, s2, z2


def build(out):
    car = Car("Volvo240", SPEC, SILHOUETTE, warp, {"Paint": ((0.26, 0.012, 0.016), 0.0, 0.25)})
    hw = car.hw

    def radius(s, z):
        if z < 0.4:
            return 0.03
        if z > 1.0:
            return 0.045
        return 0.028

    cabin = rpoly([(1.32, 0.30), (1.32, 0.80), (1.57, 0.985, 0.03), (1.995, 1.338, 0.10), (2.55, 1.391, 1.5), (3.300, 1.360, 0.15), (3.72, 0.990, 0.03), (3.50, 0.90), (3.20, 0.72), (3.12, 0.30)])
    front_win = rpoly([(1.650, 0.950, 0.02), (2.410, 0.950, 0.02), (2.410, 1.368, 0.02), (2.075, 1.350, 0.05)])
    rear_win = rpoly([(2.495, 0.950, 0.02), (3.370, 0.950, 0.03), (3.245, 1.340, 0.05), (2.85, 1.368, 0.3), (2.495, 1.370, 0.02)])

    def arch(c):
        return rpoly([(c - 0.375, 0.10), (c - 0.375, 0.36, 0.12), (c - 0.30, 0.60, 0.15), (c - 0.12, 0.685, 0.2), (c + 0.12, 0.685, 0.2), (c + 0.30, 0.60, 0.15), (c + 0.375, 0.36, 0.12), (c + 0.375, 0.10)])

    car.shell(radius, cabin, [front_win, rear_win], [arch(F), arch(R)])
    car.opening(rpoly([(-0.80, 0.985, 0.05), (0.80, 0.985, 0.05), (0.785, 1.350, 0.07), (-0.785, 1.350, 0.07)]), 1.2, 2.14)
    car.opening(rpoly([(-0.78, 1.030, 0.05), (0.78, 1.030, 0.05), (0.76, 1.350, 0.07), (-0.76, 1.350, 0.07)]), 3.15, 3.90)
    car.roof_glass(1.46, 1.975, 0.803)
    car.roof_glass(3.31, 3.79, 0.79)
    for w in (front_win, rear_win):
        car.side_glass(grow(w, 0.012))
        car.frame(w, 0.016, 0.005, "Chrome")
    car.side(rect(3.150, 0.945, 3.175, 1.348), 0.002, 0.03, "BlackTrim")          # rear door quarter light
    car.side(rpoly([(3.475, 1.000, .01), (3.510, 1.000, .01), (3.400, 1.270, .01), (3.365, 1.270, .01)]), 0.004, 0.01, "BlackTrim")  # C-pillar vent

    # panel gaps
    car.gap_side([(1.505, 0.30), (1.480, 0.60, 0.3), (1.500, 0.90)])
    car.gap_side([(2.452, 0.30), (2.452, 0.925)])
    car.gap_side([(3.06, 0.30), (3.09, 0.46, 0.15), (3.385, 0.735, 0.2), (3.400, 0.925)])
    car.gap_side([(1.40, 0.292), (3.10, 0.292)])
    car.gap_side([(0.20, 0.785), (0.80, 0.858, 1.0), (1.42, 0.918)], 0.006)      # hood shut line on the fender side
    car.gap_top([(0.0, 1.300), (0.70, 1.300, 0.05), (0.79, 1.36)])
    car.gap_top([(0.76, 3.86), (0.76, 4.60)])
    car.gap_end([(0.76, 0.935), (0.76, 0.625, 0.03), (0.0, 0.625)], "tail")

    # nose: grille, headlamps, corner indicators
    car.end(rect(-0.845, 0.592, 0.845, 0.772, 0.01), 0.004, 0.02, "BlackTrim")
    car.end(rpoly([(-0.300, 0.590, .015), (0.300, 0.590, .015), (0.300, 0.800, .02), (-0.300, 0.800, .02)]), 0.022, 0.02, "Chrome", r=0.006)
    car.end(rect(-0.284, 0.604, 0.284, 0.785, 0.01), 0.024, 0.0, "BlackTrim")
    for i in range(-11, 12):
        car.end(rect(i * 0.0245 - 0.003, 0.606, i * 0.0245 + 0.003, 0.783), 0.029, 0.0, "Chrome")
    car.end([(-0.284, 0.770), (-0.262, 0.785), (0.284, 0.619), (0.262, 0.604)], 0.033, 0.0, "Chrome")
    car.end(circle(0, 0.6945, 0.040, 28), 0.038, 0.0, "Chrome", r=0.004)
    car.end(circle(0, 0.6945, 0.028, 28), 0.040, 0.0, "BlackTrim")
    car.end(rect(0.318, 0.600, 0.685, 0.766, 0.012), 0.014, 0.01, "Chrome", r=0.005, mirror=True)
    car.end(rect(0.327, 0.608, 0.676, 0.758, 0.010), 0.021, 0.0, "HeadlightGlass", r=0.006, mirror=True)
    car.end(rect(0.700, 0.600, hw + 0.008, 0.766, 0.008), 0.016, 0.10, "Indicator", r=0.006, mirror=True)

    # bumpers: thick black rubber with a bright strip
    car.bumper(True, 0.385, 0.565, 0.50, strip=(0.500, 0.518, "Chrome"))
    car.bumper(False, 0.385, 0.565, 0.80, strip=(0.500, 0.518, "Chrome"))
    car.add(prism(rect(-0.26, 0.395, 0.26, 0.495, 0.006), "s", -0.004, 0.02, "Plate"))
    car.end(rect(-0.62, 0.275, 0.62, 0.345, 0.02), 0.004, 0.02, "BlackTrim")

    # sides
    for a, b in ((1.285, 1.490), (1.492, 2.440), (2.464, 3.055)):
        car.side(rect(a, 0.500, b, 0.548, 0.008), 0.014, 0.01, "BlackTrim", 0.006)
        car.side(rect(a + 0.004, 0.532, b - 0.004, 0.541), 0.017, 0.0, "Chrome")
    for s in (2.285, 3.235):
        car.side(rect(s - 0.085, 0.815, s + 0.085, 0.850, 0.012), 0.026, 0.0, "BlackTrim", 0.008)
    car.side(rpoly([(1.675, 0.945, .02), (1.775, 0.945, .02), (1.765, 1.055, .03), (1.695, 1.055, .03)]), 0.165, -0.035, "BlackTrim", 0.02)
    car.side(rect(1.690, 0.935, 1.750, 0.965), 0.07, 0.03, "BlackTrim")

    # tail: wide wrap-around lamps
    def lamp(x0, z0, x1, z1, mat):
        car.end(rect(x0, z0, x1, z1, 0.004), 0.017, 0.13 if x1 > hw else 0.0, mat, "tail", r=0.005, mirror=True)
    car.end(rect(0.475, 0.612, hw + 0.004, 0.822, 0.012), 0.008, 0.14, "BlackTrim", "tail", mirror=True)
    lamp(0.665, 0.722, hw + 0.010, 0.815, "Indicator")
    lamp(0.665, 0.620, hw + 0.010, 0.714, "BrakeLight")
    lamp(0.575, 0.620, 0.657, 0.815, "BrakeLight")
    lamp(0.483, 0.620, 0.567, 0.714, "ReverseLight")
    lamp(0.483, 0.722, 0.567, 0.815, "BrakeLight")
    car.end(rect(-0.26, 0.655, 0.26, 0.768, 0.006), 0.010, 0.0, "Plate", "tail")

    fittings = car.cabin_fittings(1.68, 2.16, 2.96)
    # exhaust
    ex = prism(circle(-0.52, 0.30, 0.024, 20), "s", 4.45, 4.72, "Chrome")
    car.finish([*fittings, ex])
    car.steering_wheel()

    def rim(r, x):
        return spokes(5, 0.055, r - 0.012, 0.085, 0.115, x - 0.012, x - 0.004, depth=0.035) + hub(0.075, x - 0.004)
    car.wheels(0.307, 0.185, 0.182, rim)
    car.export(out)
