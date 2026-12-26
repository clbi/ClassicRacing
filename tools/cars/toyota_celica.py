"""Toyota Celica GT-Four (ST185), early 1990s, drawn after a photo from Claes."""

import numpy as np

from carkit import *

SPEC = dict(length=4.41, width=1.745, height=1.30, wheelbase=2.525, front_overhang=0.935, track_front=1.51, track_rear=1.51)
F, R = 0.935, 3.46

SILHOUETTE = [
    (0.110, 0.185, 0.05), (0.030, 0.32, 0.10), (0.000, 0.46, 0.10), (0.040, 0.590, 0.08), (0.150, 0.655, 0.15), (0.65, 0.775, 1.0), (1.330, 0.885, 0.15),
    (2.030, 1.250, 0.28), (2.42, 1.306, 0.8), (2.95, 1.258, 1.0), (3.72, 0.955, 0.35), (4.15, 0.915, 0.15),
    (4.335, 0.850, 0.05), (4.375, 0.62, 0.15), (4.410, 0.46, 0.10), (4.350, 0.26, 0.10), (4.00, 0.205, 0.1), (3.0, 0.185), (1.3, 0.185),
]

section = curve([(0.17, 0.90), (0.28, 0.960), (0.42, 0.995), (0.55, 1.0), (0.70, 0.985), (0.80, 0.955), (0.89, 0.895), (1.05, 0.815), (1.31, 0.655)])
plan = curve([(0.0, 0.875), (0.35, 0.945), (0.9, 0.99), (1.9, 0.985), (3.2, 0.995), (3.9, 0.965), (4.41, 0.890)])


def warp(x, s, z):
    u = np.abs(x) / 0.8725
    glass = bump(z, 0.95, 2, 0.10)
    w = section(z) * plan(s)
    w = w - 0.07 * bump(z, 0.98, 2, 0.20) * bump(s, 4.2, 9, 1.3)
    # wide blistered arches
    for c in (F, R):
        w = w + 0.030 * bump(np.hypot(s - c, z - 0.31), 0.20, 0.385, 0.13) * bump(z, 0.3, 0.70, 0.22)
    s2 = s + 0.200 * u ** 2.3 * bump(s, -1, 0.15, 0.75) - 0.130 * u ** 2.4 * bump(s, 4.2, 9, 0.6)
    s2 = s2 + glass * (0.150 * u ** 2.1 * bump(s, 1.1, 1.95, 0.7))
    z2 = z - (0.050 * bump(z, 0.62, 3, 0.10) + 0.012 * bump(z, 1.15, 3, 0.1)) * u ** 2.2
    # two soft ridges on the hood
    z2 = z2 + 0.012 * bump(np.abs(x), 0.0, 0.34, 0.12) * bump(s, 0.45, 1.20, 0.25) * bump(z, 0.7, 3, 0.05)
    return x * w, s2, z2


def build(out):
    car = Car("ToyotaCelica", SPEC, SILHOUETTE, warp, {"Paint": ((0.56, 0.008, 0.010), 0.0, 0.22), "Rim": ((0.66, 0.67, 0.68), 0.6, 0.3)})
    hw = car.hw
    car.step = 0.045  # the nose is round, so its parts need a finer grid
    car.body_step = 0.065

    def radius(s, z):
        return 0.055 if z > 0.98 else 0.030

    cabin = rpoly([(1.35, 0.27), (1.35, 0.72), (1.460, 0.895, 0.03), (2.055, 1.202, 0.25), (2.42, 1.256, 0.8), (2.93, 1.212, 1.0), (3.55, 0.960, 0.03), (3.25, 0.84), (3.10, 0.75), (3.10, 0.27)])
    door_win = rpoly([(1.640, 0.875, 0.02), (2.655, 0.875, 0.015), (2.730, 1.224, 0.02), (2.42, 1.241, 0.5), (2.105, 1.205, 0.12)])
    quarter = rpoly([(2.715, 0.875, 0.015), (3.480, 0.905, 0.035), (3.330, 1.045, 0.25), (3.02, 1.170, 0.4), (2.785, 1.216, 0.015)])

    def arch(c):
        return [(c + 0.352 * np.cos(t), 0.315 + 0.352 * np.sin(t)) for t in np.linspace(0, np.pi, 24)] + [(c - 0.352, 0.05), (c + 0.352, 0.05)]

    car.shell(radius, cabin, [door_win, quarter], [arch(F), arch(R)])
    screen = rpoly([(-0.790, 0.915, 0.05), (0.790, 0.915, 0.05), (0.745, 1.215, 0.09), (-0.745, 1.215, 0.09)])
    car.opening(screen, 1.2, 2.16)
    car.end_ring(screen, 0.016, 0.004, 0.02, "Rubber", "nose")
    boolean(car.body, car._attach(prism(rpoly([(-0.70, 3.05, 0.09), (0.70, 3.05, 0.09), (0.70, 3.60, 0.09), (-0.70, 3.60, 0.09)]), "z", -0.13, 0.05, "BlackTrim"), "top"))
    car.roof_glass(1.38, 2.06, 0.795)
    car.roof_glass(3.01, 3.64, 0.74)
    for w in (door_win, quarter):
        car.side_glass(grow(w, 0.012))
        car.frame(w, 0.014, 0.003, "BlackTrim")

    car.side([(2.660, 0.872), (2.712, 0.872), (2.782, 1.222), (2.732, 1.226)], 0.002, 0.005, "BlackTrim")
    car.gap_side([(1.530, 0.27), (1.500, 0.60, 0.3), (1.555, 0.865)])
    car.gap_side([(2.690, 0.27), (2.735, 0.60, 0.5), (2.700, 0.865)])
    car.gap_side([(1.40, 0.262), (2.95, 0.262)])
    car.gap_top([(0.430, 0.190), (0.440, 0.480, 0.02), (0.725, 0.495, 0.03), (0.775, 0.85, 0.4), (0.79, 1.320)])
    car.gap_top([(0.0, 1.300), (0.79, 1.320)])
    car.gap_top([(0.0, 2.94), (0.70, 2.94, 0.1), (0.76, 3.5), (0.76, 4.24)])
    car.gap_end([(0.76, 0.86), (0.76, 0.640, 0.03), (0.0, 0.640)], "tail")
    # closed pop-up headlamps
    car.gap_top([(0.430, 0.190), (0.700, 0.200, 0.03), (0.725, 0.495)])

    # nose: one body-coloured piece with openings and driving lamps
    lower = rpoly([(-0.330, 0.240, .03), (0.330, 0.240, .03), (0.440, 0.335, .025), (-0.440, 0.335, .025)])
    car.recess(lower, 0.080)
    for x in (0.0, 0.110, 0.220, 0.320):
        car.end(rect(x - 0.008, 0.244, x + 0.008, 0.332), -0.030, 0.060, "BlackTrim", mirror=x > 0)
    # black band between the hood and the bumper, with a clear lamp at each end
    band = rpoly([(-0.800, 0.550, .02), (0.800, 0.550, .02), (0.815, 0.606, .02), (-0.815, 0.606, .02)])
    car.recess(band, 0.045, "BlackTrim")
    car.end(rect(-0.590, 0.572, 0.590, 0.584, 0.004), -0.004, 0.045, "BlackTrim")
    car.end(rpoly([(0.610, 0.557, .006), (0.785, 0.557, .018), (0.800, 0.599, .014), (0.650, 0.599, .006)]), -0.002, 0.045, "ClearLens", r=0.004, mirror=True)
    fog = rect(0.470, 0.392, 0.670, 0.436, 0.012)
    car.end_ring(fog, 0.006, 0.004, 0.02, "BlackTrim", mirror=True)
    car.end(fog, 0.004, 0.02, "ClearLens", r=0.004, mirror=True)
    car.side(rect(1.385, 0.640, 1.440, 0.662, 0.008), 0.008, 0.0, "ClearLens", 0.004)
    car.plate("TYV 185", 0, 0.440, -0.012, h=0.050)
    mud_flaps(car, (F, R), back=0.365)
    car.wipers(0.945, 0.48)
    car.mirrors(1.79, 0.875, "Paint", arm=0.02)

    # hood scoop and cooling slots
    car.lid(rpoly([(-0.185, 0.880, .03), (0.185, 0.880, .03), (0.215, 1.120, .05), (-0.215, 1.120, .05)]), 0.042, 0.02, "Paint", r=0.022)
    car.end(rect(-0.165, 0.832, 0.165, 0.858, 0.008), -0.700, 0.75, "Gap")
    for i in range(3):
        car.lid(rect(0.330, 0.620 + i * 0.055, 0.520, 0.645 + i * 0.055, 0.008), 0.002, 0.01, "Gap", mirror=True)

    # sides
    car.side(rect(1.300, 0.420, 3.085, 0.455, 0.01), 0.010, 0.01, "Paint", 0.006)
    car.side(rect(1.300, 0.190, 3.090, 0.250, 0.02), 0.014, 0.01, "Paint", 0.010)
    car.side(rect(2.430, 0.745, 2.610, 0.785, 0.014), 0.012, 0.0, "BlackTrim", 0.006)

    # tail: full-width lamp band
    car.recess(rect(-hw - 0.05, 0.658, hw + 0.05, 0.806, 0.010), 0.010, "BlackTrim", "tail")
    a, b, c, bottom, mid, top = 0.330, 0.480, 0.620, 0.664, 0.728, 0.800
    car.tail_lamp(a, bottom, hw, top, [
        (a, mid, hw, top, "BrakeLight"), (c, bottom, hw, mid, "Indicator"),
        (b, bottom, c, mid, "ReverseLight"), (a, bottom, b, mid, "BrakeLight")], corner=0.026)
    car.plate("TYV 185", 0, 0.728, 0, front=False)
    car.badge("CELICA", -0.700, 0.602, 0.046)
    car.badge("GT-FOUR", 0.700, 0.602, 0.046)
    # three ovals
    for z, a, b in ((0.602, 0.033, 0.022), (0.602, 0.010, 0.020), (0.612, 0.021, 0.009)):
        oval = [(a * math.cos(t), z + b * math.sin(t)) for t in np.linspace(0, 2 * math.pi, 32, False)]
        car.end_ring(oval, 0.0045, 0.005, 0.01, "Chrome", "tail")
    car.lock(0.180, 0.602)
    car.gap_side([(4.03, 0.560), (4.45, 0.560)])
    car.gap_end([(0.86, 0.560), (0.0, 0.560)], "tail")
    # bumper: rubber strip, reflectors and a dark lower edge
    car.recess(rect(-hw - 0.05, 0.462, hw + 0.05, 0.486), 0.010, "BlackTrim", "tail")
    car.end(rect(0.560, 0.392, 0.760, 0.424, 0.008), 0.005, 0.01, "RedReflector", "tail", r=0.003, mirror=True)
    car.recess(rpoly([(-0.640, 0.180), (0.640, 0.180), (0.600, 0.318, 0.03), (-0.600, 0.318, 0.03)]), 0.030, "BlackTrim", "tail")

    # rear wing on three feet
    wing = rpoly([(4.060, 0.980, .012), (4.120, 1.002, .03), (4.340, 0.995, .012), (4.330, 0.975, .008), (4.100, 0.962, .02)])
    car.add(pillow(wing, "x", -0.790, 0.790, 0.008, "Paint", 1))
    for x in (-0.765, 0.0, 0.765):
        car.add(prism(rpoly([(4.080, 0.880), (4.300, 0.850), (4.310, 0.982), (4.120, 0.985)]), "x", x - 0.025, x + 0.025, "Paint"))

    fittings = car.cabin_fittings(1.76, 2.18, 2.85, floor=0.25, seat_h=0.25, wheel_z=0.80, half=0.58, eye_z=1.085, mirror_at=(2.08, 1.155))
    ex = car.exhaust(-0.50, 0.25, 0.034, 4.10, 4.40)
    car.finish([*fittings, *ex])
    car.steering_wheel()

    def rim(r, x):
        return spokes(5, 0.050, r - 0.010, 0.050, 0.076, x - 0.004, x - 0.004, depth=0.035) + hub(0.066, x) + [lathe([(x - 0.03, r - 0.026), (x - 0.004, r - 0.022), (x - 0.002, r - 0.006)], "Rim")]
    car.wheels(0.310, 0.215, 0.203, rim)
    car.export(out)
