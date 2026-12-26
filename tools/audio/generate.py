"""Synthesises every sound in assets/audio from scratch. Needs only numpy.

    python3 tools/audio/generate.py            # everything
    python3 tools/audio/generate.py volvo_240  # files whose path contains the text

No recordings are used, so the sounds belong to this project. The output is
deterministic: the same code gives the same files.
"""

import sys
import wave
import zlib
from pathlib import Path

import numpy as np

OUT = Path(__file__).resolve().parents[2] / "assets" / "audio"
RATE = 44100

# Every engine loop has the same number of samples per engine cycle (two
# crankshaft turns). All loops can then play at one shared pitch and stay in
# phase, whatever the engine speed. car_audio.gd relies on both constants.
SAMPLES_PER_CYCLE = 2048
BANDS = {800: 12, 1400: 16, 2200: 24, 3300: 32, 4700: 40, 6500: 48}  # rpm: cycles

# formants: (Hz, bandwidth Hz, gain) of exhaust and body.
# uneven: strength of each cylinder's pulse, timing: its delay in crank degrees.
# Differences between cylinders give the half orders that make an engine burble.
ENGINES = {
    # B230: big, slow four with a simple exhaust. Boxy and a bit coarse.
    "volvo_240": dict(
        uneven=(1.0, 0.86, 0.94, 0.8), timing=(0, 5, -3, 4), pipe=(5.2, 0.5),
        formants=((95, 60, 1.6), (240, 120, 1.5), (520, 200, 0.9), (1300, 700, 0.35)),
        muffler=900, intake=(330, 0.55), breath=0.2, clatter=0.10, drive=1.5),
    # B230ET: same block, but the turbine evens out and muffles the pulses.
    "volvo_740_turbo": dict(
        uneven=(1.0, 0.93, 0.97, 0.9), timing=(0, 3, -2, 2), pipe=(6.4, 0.42),
        formants=((75, 50, 2.0), (170, 90, 1.7), (400, 180, 0.7), (1000, 600, 0.2)),
        muffler=600, intake=(260, 0.4), breath=0.35, clatter=0.07, drive=1.8),
    # B202: smaller 16-valve turbo. Hollow, raspy mid range.
    "saab_900_turbo": dict(
        uneven=(1.0, 0.78, 0.9, 0.97), timing=(0, 7, 2, -5), pipe=(4.3, 0.55),
        formants=((120, 70, 1.4), (330, 110, 1.8), (720, 240, 1.0), (1700, 800, 0.4)),
        muffler=1000, intake=(420, 0.35), breath=0.4, clatter=0.12, drive=2.0),
    # Twin cam that likes to rev: brighter, with a hard intake note.
    "toyota_celica": dict(
        uneven=(1.0, 0.95, 0.98, 0.92), timing=(0, 2, -1, 2), pipe=(3.4, 0.45),
        formants=((140, 80, 1.1), (450, 160, 1.3), (980, 300, 1.2), (2400, 1000, 0.6)),
        muffler=1700, intake=(620, 0.8), breath=0.18, clatter=0.08, drive=1.3),
}


def rng(name):
    return np.random.default_rng(zlib.crc32(name.encode()))


def write(name, signal, loop, peak=0.8, rate=RATE):
    """Saves 16 bit WAV. Loops get a 'smpl' chunk, which Godot's importer reads."""
    signal = np.atleast_2d(signal)
    signal = signal / np.abs(signal).max() * peak
    path = OUT / f"{name}.wav"
    path.parent.mkdir(parents=True, exist_ok=True)
    with wave.open(str(path), "wb") as f:
        f.setnchannels(signal.shape[0])
        f.setsampwidth(2)
        f.setframerate(rate)
        f.writeframes(np.round(signal.T * 32767).astype("<i2").tobytes())
    if loop:
        fields = [0, 0, 1_000_000_000 // rate, 60, 0, 0, 0, 1, 0, 0, 0, 0, signal.shape[1] - 1, 0, 0]
        chunk = b"smpl" + (60).to_bytes(4, "little") + np.array(fields, "<u4").tobytes()
        data = bytearray(path.read_bytes() + chunk)
        data[4:8] = (len(data) - 8).to_bytes(4, "little")
        path.write_bytes(data)


def shape(signal, response, rate=RATE):
    """Filters in the frequency domain. Wraps around, so loops stay seamless."""
    f = np.fft.rfftfreq(signal.shape[-1], 1 / rate)
    return np.fft.irfft(np.fft.rfft(signal) * response(f), signal.shape[-1])


def band(low, high, order=2):
    def response(f):
        f = np.maximum(f, 1e-3)
        return 1 / np.sqrt((1 + (low / f) ** (2 * order)) * (1 + (f / high) ** (2 * order)))
    return response


def resonance(centre, width):
    return lambda f: 1j * f * width / (centre**2 - f**2 + 1j * f * width)


def unit(signal):
    return signal / np.sqrt(np.mean(signal**2))


def slow_wobble(r, n, rate_hz, depth):
    """Random gain around 1 that varies at about rate_hz and wraps around."""
    return np.exp(depth * unit(shape(r.standard_normal(n), band(0.01, rate_hz))))


# --- Engine -----------------------------------------------------------------


def pulses(times, gains, cycles, rise, fall):
    """Pressure pulses in the exhaust port. Times and lengths are in cycles."""
    n = cycles * SAMPLES_PER_CYCLE
    out = np.zeros(n)
    x = np.arange(SAMPLES_PER_CYCLE * 2) / SAMPLES_PER_CYCLE
    for t, g in zip(times, gains):
        start = int(np.ceil(t * SAMPLES_PER_CYCLE))
        d = x + start / SAMPLES_PER_CYCLE - t
        out[(start + np.arange(len(x))) % n] += g * (1 - np.exp(-d / rise)) * np.exp(-d / fall)
    return out


def engine(name, rpm, cycles, load):
    e = ENGINES[name]
    r = rng(f"{name}{rpm}{load}")
    rate = rpm / 120 * SAMPLES_PER_CYCLE
    n = cycles * SAMPLES_PER_CYCLE
    firings = np.arange(cycles * 4)
    revs = (rpm - 800) / 5700  # 0 at idle, 1 at the top

    # A closed throttle burns unevenly, and so does an idling engine.
    scatter = (0.05 if load else 0.22) + 0.08 * (1 - revs)
    times = firings / 4 + np.tile(e["timing"], cycles) / 720
    times = times + r.normal(0, 0.0015 + 0.002 * (1 - revs), len(firings))
    gains = np.tile(e["uneven"], cycles) * np.clip(1 + r.normal(0, scatter, len(firings)), 0.1, None)

    fall = 0.055 if load else 0.075
    exhaust = pulses(times, gains, cycles, rise=0.004 if load else 0.012, fall=fall)
    flow = exhaust / exhaust.max()
    hiss = r.standard_normal(n) * flow**1.5
    source = unit(exhaust - exhaust.mean()) + e["breath"] * (1.0 if load else 0.6) * unit(hiss)

    length, reflection = e["pipe"]
    muffler = e["muffler"] * (1 + 1.2 * revs) * (1.0 if load else 0.6)

    def exhaust_response(f):
        echo = np.exp(-2j * np.pi * f * 2 * length / 480) * reflection / (1 + f / 900)
        body = 0.35 + sum(g * resonance(c, w)(f) for c, w, g in e["formants"])
        return body / (1 + echo) * band(28, muffler, 1)(f) * band(20, 9000)(f)

    out = unit(shape(source, exhaust_response, rate))

    if load:  # the induction growl is only there with the throttle open
        centre, level = e["intake"]
        suck = pulses(times + 0.13, gains, cycles, rise=0.03, fall=0.05)
        suck = suck - suck.mean() + 0.25 * r.standard_normal(n) * suck
        growl = lambda f: (resonance(centre, 160)(f) + 0.5 * resonance(centre * 2.3, 400)(f)) * band(60, 5000)(f)
        out += level * (0.5 + 0.6 * revs) * unit(shape(suck, growl, rate))
    elif rpm >= 2200:  # unburnt fuel popping in the exhaust on the overrun
        pops = r.random(len(firings)) < 0.05
        burst = pulses(times[pops] + 0.05, r.uniform(0.4, 1, pops.sum()), cycles, 0.002, 0.03)
        noise = shape(r.standard_normal(n) * burst, band(120, 1500), rate)
        if pops.any():
            out += 0.5 * unit(noise)

    valves = pulses(np.arange(cycles * 8) / 8 + r.normal(0, 0.001, cycles * 8),
                    r.uniform(0.5, 1, cycles * 8), cycles, 0.0005, 0.006)
    out += e["clatter"] * unit(shape(r.standard_normal(n) * valves, band(1800, 6000), rate))

    drive = e["drive"] * (1.0 if load else 0.5)
    out = np.tanh(unit(out) * 0.6 * drive)
    # Same loudness in every loop. The game decides how loud each one plays.
    return unit(shape(out, band(25, 11000), rate)) * 0.2


def make_engines():
    for name in ENGINES:
        for rpm, cycles in BANDS.items():
            for load in (True, False):
                path = f"engine/{name}_{rpm}_{'on' if load else 'off'}"
                yield path, lambda a=(name, rpm, cycles, load): dict(signal=engine(*a), loop=True, peak=None)


# --- Turbo and gearbox --------------------------------------------------------


def turbo_whistle(r):
    n = RATE * 3
    t = np.arange(n) / RATE
    wobble = 0.15 * np.sin(2 * np.pi * t * 2 / 3) + 0.1 * np.sin(2 * np.pi * t * 7 / 3)
    tone = np.sin(2 * np.pi * 3000 * t + wobble) + 0.25 * np.sin(2 * np.pi * 4500 * t + 1.5 * wobble)
    air = unit(shape(r.standard_normal(n), band(2200, 4200, 3)))
    return (0.35 * tone + 0.3 * air) * slow_wobble(r, n, 4, 0.1)


def turbo_release(r):
    """The bypass valve opening: a sigh back into the intake, not a race car's hiss."""
    n = int(RATE * 0.5)
    t = np.arange(n) / RATE
    bright = shape(r.standard_normal(n), band(900, 5000))
    dull = shape(r.standard_normal(n), band(300, 1400))
    flutter = 1 + 0.35 * np.sin(2 * np.pi * (26 * t - 8 * t**2))
    return (unit(bright) * np.exp(-t / 0.06) + unit(dull) * np.exp(-t / 0.13)) * flutter * fades(n, 0.01, 0.1)


def fades(n, attack, release):
    t = np.arange(n) / RATE
    return np.clip(t / attack, 0, 1) * np.clip((t[-1] - t) / release, 0, 1)


def modes(r, seconds, frequencies, decays, gains):
    t = np.arange(int(RATE * seconds)) / RATE
    return sum(g * np.exp(-t / d) * np.sin(2 * np.pi * f * t + r.uniform(0, 6))
               for f, d, g in zip(frequencies, decays, gains))


def gear_shift(r):
    """Lever in the gate and the drivetrain taking up the slack."""
    out = np.zeros(int(RATE * 0.35))
    for start, level in ((0.0, 0.6), (0.07, 1.0)):
        thud = modes(r, 0.25, (90, 210, 640, 1450), (0.05, 0.03, 0.015, 0.008), (1, 0.7, 0.4, 0.25))
        i = int(start * RATE)
        out[i:i + len(thud)] += level * thud
    return out * fades(len(out), 0.001, 0.05)


def impact(r):
    """Suspension hitting the bump stops, with loose things rattling after."""
    n = int(RATE * 0.7)
    t = np.arange(n) / RATE
    thump = np.sin(2 * np.pi * (48 * t + 1.6 * (1 - np.exp(-t / 0.03)))) * np.exp(-t / 0.12)
    body = modes(r, 0.7, r.uniform(110, 900, 9), r.uniform(0.02, 0.08, 9), r.uniform(0.1, 0.35, 9))
    crunch = unit(shape(r.standard_normal(n), band(300, 3500))) * np.exp(-t / 0.05)
    return np.tanh(1.6 * (thump + body + 0.3 * crunch)) * fades(n, 0.001, 0.2)


# --- Tyres on the ground ------------------------------------------------------


def grains(r, n, per_second, low, high, decay):
    """Thousands of small stones, each a short ringing tick. Most are tiny."""
    out = np.zeros(n)
    t = np.arange(int(RATE * decay * 7)) / RATE
    for _ in range(int(per_second * n / RATE)):
        f = low * (high / low) ** r.random()
        d = decay * r.uniform(0.4, 1.2)
        level = min((1 - r.random()) ** -0.45, 8) * (low / f) ** 0.3
        tick = level * np.exp(-t / d) * np.sin(2 * np.pi * f * t) * r.choice((-1, 1))
        out[(r.integers(n) + np.arange(len(t))) % n] += tick
    return out


def noise(r, n, low, high, order=2):
    return unit(shape(r.standard_normal(n), band(low, high, order)))


def roll_gravel(r):
    n = RATE * 5
    rumble = noise(r, n, 45, 170) * slow_wobble(r, n, 9, 0.3)
    crunch = unit(grains(r, n, 700, 700, 5000, 0.004))
    return 0.8 * rumble + 0.55 * crunch + 0.3 * noise(r, n, 250, 1600) * slow_wobble(r, n, 14, 0.35)


def roll_grass(r):
    n = RATE * 5
    bumps = noise(r, n, 30, 90) * slow_wobble(r, n, 5, 0.6)
    swish = noise(r, n, 900, 4500, 1) * slow_wobble(r, n, 7, 0.5)
    return bumps + 0.25 * swish


def slide_front(r):
    """Front tyres ploughing: dull and grinding."""
    n = RATE * 4
    plough = noise(r, n, 160, 750) * slow_wobble(r, n, 18, 0.35)
    return plough + 0.6 * unit(grains(r, n, 900, 350, 2200, 0.006))


def slide_rear(r):
    """Rear tyres throwing gravel: bright and rushing."""
    n = RATE * 4
    rush = noise(r, n, 700, 4500) * slow_wobble(r, n, 12, 0.3)
    dig = noise(r, n, 110, 320) * slow_wobble(r, n, 16, 0.4)
    return 0.7 * rush + 0.5 * dig + 0.8 * unit(grains(r, n, 1600, 1100, 7500, 0.003))


def stone(r):
    """A stone hitting the inside of a wheel arch."""
    f = r.uniform(350, 900)
    sheet = modes(r, 0.22, f * np.array([1, 1.58, 2.41, 3.7, 5.2]),
                  (0.035, 0.028, 0.018, 0.01, 0.006), (1, 0.7, 0.55, 0.5, 0.4))
    t = np.arange(len(sheet)) / RATE
    sheet += 0.8 * noise(r, len(sheet), 1500, 7000) * np.exp(-t / 0.003)
    return sheet * fades(len(sheet), 0.0005, 0.05)


# --- Air and forest -------------------------------------------------------------


def wind_noise(r):
    n = RATE * 5
    return noise(r, n, 120, 700, 1) * slow_wobble(r, n, 3, 0.15) + 0.15 * noise(r, n, 1500, 5000)


def forest_wind(r):
    """Spruce tops: slow gusts, different in each ear."""
    n = RATE * 14
    gust = slow_wobble(r, n, 0.2, 0.45)
    return np.stack([gust * slow_wobble(r, n, 0.6, 0.2) * noise(r, n, 220, 1500, 1)
                     + 0.2 * gust**2 * noise(r, n, 2500, 6000) for _ in range(2)])


def sing(notes, seconds):
    """notes: (start, length, from Hz, to Hz, level)"""
    out = np.zeros(int(RATE * seconds))
    for start, length, f0, f1, level in notes:
        t = np.arange(int(RATE * length)) / RATE
        phase = 2 * np.pi * (f0 * t + (f1 - f0) * t**2 / (2 * length))
        tone = (np.sin(phase) + 0.12 * np.sin(2 * phase)) * np.sin(np.pi * t / length) ** 0.7
        i = int(start * RATE)
        out[i:i + len(t)] += level * tone
    # A few echoes from the trees put the bird some way into the forest.
    dry = out.copy()
    for delay, gain in ((0.061, 0.3), (0.113, 0.22), (0.197, 0.14), (0.31, 0.08)):
        d = int(delay * RATE)
        out[d:] += gain * dry[:-d]
    return shape(out, band(200, 7000, 1)) * fades(len(out), 0.005, 0.1)


def cuckoo(r):
    return sing([(t + dt, length, f, f * 0.98, level) for t in (0, 1.25, 2.5)
                 for dt, length, f, level in ((0, 0.2, 690, 1), (0.42, 0.32, 555, 0.85))], 4.0)


def willow_warbler(r):
    """Falling, slowing verse. The most common bird in Swedish forests."""
    notes, t = [], 0.0
    for i in range(16):
        f = 5200 - 150 * i + r.uniform(-250, 250)
        length = 0.07 + 0.005 * i
        notes.append((t, length, f, f * 0.72, np.sin(np.pi * (i + 1) / 17)))
        t += length + 0.045 + 0.004 * i
    return sing(notes, t + 0.6)


def great_tit(r):
    return sing([(0.34 * i + d, 0.12, f, f, 1) for i in range(6)
                 for d, f in ((0, 4300), (0.16, 3350))], 2.6)


# --------------------------------------------------------------------------------


def make_all():
    yield from make_engines()
    single = {
        "engine/turbo_whistle": (turbo_whistle, True), "engine/turbo_release": (turbo_release, False),
        "car/gear_shift": (gear_shift, False), "car/wind": (wind_noise, True),
        "tyres/roll_gravel": (roll_gravel, True), "tyres/roll_grass": (roll_grass, True),
        "tyres/slide_front": (slide_front, True), "tyres/slide_rear": (slide_rear, True),
        "forest/wind": (forest_wind, True), "forest/cuckoo": (cuckoo, False),
        "forest/willow_warbler": (willow_warbler, False), "forest/great_tit": (great_tit, False),
    }
    single |= {f"car/impact_{i}": (impact, False) for i in (1, 2, 3)}
    single |= {f"tyres/stone_{i}": (stone, False) for i in (1, 2, 3, 4, 5)}
    for path, (make, loop) in single.items():
        yield path, lambda p=path, m=make, l=loop: dict(signal=m(rng(p)), loop=l)


if __name__ == "__main__":
    wanted = sys.argv[1] if len(sys.argv) > 1 else ""
    for path, make in make_all():
        if wanted in path:
            sound = make()
            if sound.get("peak", 0) is None:
                sound["peak"] = min(np.abs(sound["signal"]).max(), 0.99)
            write(path, **sound)
            print(path)
