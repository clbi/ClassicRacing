"""Builds every sound in assets/audio from the recordings in tools/audio/sources.

    pip install numpy scipy   (ffmpeg must be installed too)
    python3 tools/audio/generate.py            # everything
    python3 tools/audio/generate.py volvo_240  # files whose path contains the text

Who recorded what, and under which licence, is in CREDITS.md.
The output is deterministic: the same code gives the same files.
"""

import subprocess
import sys
import wave
import zlib
from concurrent.futures import ProcessPoolExecutor
from functools import cache
from pathlib import Path

import numpy as np
from scipy import signal as dsp

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets" / "audio"
SOURCES = Path(__file__).resolve().parent / "sources"
RATE = 44100

# Every engine loop has the same number of samples per engine cycle (two
# crankshaft turns). All loops can then play at one shared pitch and stay in
# phase, whatever the engine speed. car_audio.gd relies on both constants.
SAMPLES_PER_CYCLE = 2048
BANDS = {800: 16, 1400: 24, 2200: 36, 3300: 52, 4700: 72, 6500: 96}  # rpm: cycles

# Stretches of recording where the engine can be followed, per car.
# (source, from s, to s, lowest and highest firing frequency in Hz)
# At idle an overtone can be the clearest line to follow. Then those are its
# limits, and a sixth value says how many ignitions there are per period of it.
# "on" is under power or revving up, "off" is coasting or revs falling.
# "low_on" and "low_off" replace them in the loops below the given rpm.
ENGINES = {
    # An MGB driven hard with the microphone at the exhaust: a simple, coarse
    # four cylinder like Volvo's. Idle is a real Volvo four, from a PV544.
    "volvo_240": dict(
        on=[("mgb_exhaust", 3.9, 6.4, 50, 130), ("mgb_exhaust", 7.6, 10.8, 50, 130),
            ("mgb_exhaust", 15.8, 20.7, 50, 140), ("mgb_exhaust", 28.6, 32.5, 50, 140),
            ("mgb_exhaust_2", 1.2, 4.6, 45, 130)],
        off=[("mgb_exhaust", 20.85, 21.95, 70, 140), ("mgb_exhaust", 26.1, 27.6, 55, 140),
             ("mgb_exhaust_2", 4.8, 6.0, 60, 120)],
        idle=[("volvo_pv544_idle", 0.5, 19, 25, 40)]),
    "volvo_740_turbo": dict(
        on=[("sports_car_exhaust", 12.4, 14.2, 55, 200), ("sports_car_exhaust", 15.65, 16.35, 80, 200),
            ("sports_car_exhaust", 17.8, 18.75, 80, 200), ("sports_car_exhaust", 21.3, 22.9, 45, 200)],
        off=[("sports_car_exhaust", 14.35, 15.5, 80, 200), ("sports_car_exhaust", 16.5, 17.5, 80, 200),
             ("sports_car_exhaust", 18.95, 21.0, 45, 170), ("sports_car_exhaust", 23.05, 25.3, 35, 180)],
        idle=[("sports_car_exhaust", 25.7, 26.9, 22, 36)]),
    # A Saab 9000 Turbo, whose engine is a close relative of the one in the 900.
    "saab_900_turbo": dict(
        drive=1.6,
        on=[("saab_9000_turbo_a", 5.2, 9.5, 60, 130), ("saab_9000_turbo_a", 10.4, 12.9, 55, 160),
            ("saab_9000_turbo_b", 5.8, 8.4, 60, 130), ("saab_9000_turbo_b", 9.8, 11.7, 45, 140),
            ("saab_9000_turbo_b", 14.6, 15.8, 70, 170)],
        off=[("saab_9000_turbo_a", 13.0, 14.2, 45, 150), ("saab_9000_turbo_b", 11.9, 14.0, 60, 140),
             ("saab_9000_turbo_b", 8.5, 9.4, 40, 125), ("saab_9000_turbo_b", 15.95, 17.2, 55, 160)],
        idle=[("saab_9000_turbo_a", 2.0, 4.5, 28, 50), ("saab_9000_turbo_b", 2.5, 4.1, 28, 50)]),
    # An Alfa Romeo twin cam accelerating hard with the microphone on the road
    # under the exhaust, up to 6,600 rpm. It never runs slowly under power, so
    # idle and low revs come from an Audi two-litre turbo four.
    "toyota_celica": dict(
        on=[("alfa_under_exhaust", 0.9, 2.35, 75, 130), ("alfa_under_exhaust", 2.7, 3.92, 95, 235),
            ("alfa_under_exhaust", 6.3, 9.95, 100, 170)],
        off=[("alfa_under_exhaust", 4.12, 5.0, 100, 235), ("alfa_under_exhaust", 10.12, 10.8, 110, 170)],
        idle=[("audi_turbo_ramp", 0.3, 4.6, 45, 62, 0.5)],
        low_on=(2000, [("audi_turbo_ramp", 7.6, 13.0, 25, 150)]),
        low_off=(3000, [("audi_turbo_ramp", 24.4, 28.6, 25, 130)])),
}

# Loudness (dB) by frequency (Hz) of an engine recorded near the exhaust.
CLOSE = ((30, -10), (60, -4), (120, 0), (250, -3), (500, -9), (1000, -16), (2000, -24), (4000, -34), (9000, -50))


def rng(name):
    return np.random.default_rng(zlib.crc32(name.encode()))


@cache
def source(name):
    raw = subprocess.run(
        ["ffmpeg", "-v", "error", "-i", str(SOURCES / f"{name}.flac"), "-ac", "1", "-ar", str(RATE),
         "-f", "f32le", "-"], capture_output=True, check=True).stdout
    return np.frombuffer(raw, np.float32).astype(float)


def write(name, signal, loop, peak=None):
    """Saves 16 bit WAV. Loops get a 'smpl' chunk, which Godot's importer reads."""
    signal = np.atleast_2d(signal)
    top = np.abs(signal).max()
    signal = signal * (peak / top if peak else min(1, 0.98 / top))
    path = OUT / f"{name}.wav"
    path.parent.mkdir(parents=True, exist_ok=True)
    with wave.open(str(path), "wb") as f:
        f.setnchannels(signal.shape[0])
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes(np.round(signal.T * 32767).astype("<i2").tobytes())
    if loop:
        fields = [0, 0, 1_000_000_000 // RATE, 60, 0, 0, 0, 1, 0, 0, 0, 0, signal.shape[1] - 1, 0, 0]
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


def unit(signal):
    return signal / np.sqrt(np.mean(signal**2))


def fades(n, attack, release):
    t = np.arange(n) / RATE
    return np.clip(t / attack, 0, 1) * np.clip((t[-1] - t) / release, 0, 1)


# --- Following the engine in a recording ----------------------------------------


def firing_ridge(x, low, high, hop=0.01, window=0.12):
    """The firing frequency over time: the smoothest strong line with overtones."""
    rate = RATE / 16
    y = np.pad(dsp.resample_poly(x, 1, 16), int(window * rate) // 2)
    size, bins = int(window * rate), 16384
    times = np.arange(0, len(x) / RATE - hop, hop)
    spectra = np.abs(np.fft.rfft([
        y[int(t * rate):int(t * rate) + size] * np.hanning(size) for t in times], bins))
    grid = np.exp(np.arange(np.log(low), np.log(high), 0.004))
    score = np.zeros((len(times), len(grid)))
    for harmonic, weight in ((1, 1), (2, 0.5), (3, 0.3)):
        index = np.round(grid * harmonic * bins / rate).astype(int)
        score += weight * np.log(spectra[:, index] / spectra.max(1, keepdims=True) + 0.02)
    reach = 6
    total, back = score[0].copy(), []
    for row in score[1:]:
        options = np.full((2 * reach + 1, len(grid)), -1e9)
        for step in range(-reach, reach + 1):
            to = slice(max(0, step), len(grid) + min(0, step))
            come = slice(max(0, -step), len(grid) + min(0, -step))
            options[step + reach, to] = total[come] - 0.02 * abs(step)
        best = options.argmax(0)
        back.append(best)
        total = options.max(0) + row
    path = [total.argmax()]
    for best in reversed(back):
        path.append(path[-1] - (best[path[-1]] - reach))
    return times, dsp.savgol_filter(grid[path[::-1]], 9, 2)


def firing_phase(x, low, high):
    """Number of ignitions since the start, for every sample."""
    times, ridge = firing_ridge(x, low, high)
    phase = np.cumsum(np.interp(np.arange(len(x)) / RATE, times, ridge)) / RATE
    for window in (0.10, 0.10, 0.06, 0.06):  # lock on to the actual pulses
        w = np.hanning(int(RATE * window))
        w /= w.sum()
        beat = dsp.fftconvolve(x * np.exp(-2j * np.pi * phase), w, mode="same")
        drift = np.unwrap(np.angle(beat)) / (2 * np.pi)
        pad = len(w) // 2
        phase = phase + dsp.fftconvolve(np.pad(drift, pad, mode="edge"), w, mode="same")[pad:pad + len(x)]
    return phase


def loudness(x, window):
    w = np.hanning(int(window))
    return np.sqrt(np.maximum(dsp.fftconvolve(np.pad(x**2, len(w) // 2, mode="reflect"), w / w.sum(),
                                              mode="same"), 1e-12))[len(w) // 2:][:len(x)]


@cache
def cycles_of(clip):
    """The clip stretched so that every engine cycle is SAMPLES_PER_CYCLE long.

    Returns the sound and the engine speed (rpm) of each cycle.
    """
    name, start, end, low, high, *ignitions = clip
    margin = 0.1
    whole = source(name)
    first = max(0, int((start - margin) * RATE))
    x = whole[first:int((end + margin) * RATE)]
    phase = firing_phase(x, low, high) * (ignitions[0] if ignitions else 1) / 4  # four ignitions per cycle
    inside = (np.arange(len(x)) >= start * RATE - first) & (np.arange(len(x)) <= end * RATE - first)
    c0, c1 = np.ceil(phase[inside][0]), np.floor(phase[inside][-1])
    n = int(c1 - c0)
    at = np.interp(c0 + np.arange(n * SAMPLES_PER_CYCLE) / SAMPLES_PER_CYCLE, phase, np.arange(len(x)))
    # Cycles at high revs are squeezed into fewer samples, never the reverse
    # at the loud end, so a cubic is enough.
    k = np.clip(at.astype(int), 1, len(x) - 3)
    t = at - k
    a, b, c, d = x[k - 1], x[k], x[k + 1], x[k + 2]
    y = b + 0.5 * t * (c - a + t * (2 * a - 5 * b + 4 * c - d + t * (3 * (b - c) + d - a)))
    rpm = 120 / (np.diff(at[::SAMPLES_PER_CYCLE], append=at[-1] + 1) / RATE)
    rpm[-1] = rpm[-2]
    return y / loudness(y, 5 * SAMPLES_PER_CYCLE), rpm


def envelope(x, rate, f):
    """Smooth spectrum (about a third of an octave), read at the frequencies f."""
    freq, power = dsp.welch(x, rate, nperseg=8192)
    centres = np.geomspace(30, rate / 2.2, 60)
    level = [np.log(np.average(power, weights=np.exp(-0.5 * (np.log2(np.maximum(freq, 1) / c) / 0.18) ** 2)) + 1e-15)
             for c in centres]
    return np.exp(0.5 * np.interp(np.log(np.maximum(f, 1)), np.log(centres), level))


def engine_loop(car, rpm, on):
    """Strings together real stretches of engine near this speed into a loop."""
    e = ENGINES[car]
    r = rng(f"{car}{rpm}{on}")
    count = BANDS[rpm]
    clips = e["on" if on else "off"]
    limit, low_clips = e.get("low_on" if on else "low_off", (0, None))
    if rpm == 800:
        clips = e["idle"]
    elif rpm < limit:
        clips = low_clips
    bank = [cycles_of(c) for c in clips]
    S, Q = SAMPLES_PER_CYCLE, SAMPLES_PER_CYCLE // 4

    # Every run of 6 cycles, and how far (in octaves) it is from this band.
    length = 6
    runs = [(abs(np.log2(speeds[i:i + length + 1].mean() / rpm)), b, i)
            for b, (_, speeds) in enumerate(bank) for i in range(len(speeds) - length - 1)]
    near = sorted(runs)[:max(14, sum(1 for d, _, _ in runs if d < 0.18))]

    out = np.zeros(count * S)
    fade = np.sin(np.linspace(0, np.pi / 2, Q, endpoint=False)) ** 2
    weight = np.concatenate([fade, np.ones(length * S - Q), 1 - fade])
    recent, ratios = [], []
    for start in range(0, count, length):
        size = min(length, count - start)
        fresh = [n for n in near if all(n[1] != b or abs(n[2] - i) >= 4 for b, i in recent)] or near
        _, b, i = fresh[r.integers(len(fresh))]
        recent = (recent + [(b, i)])[-4:]
        ratios.append(rpm / bank[b][1][i:i + size].mean())
        # A run may start on any of the four cylinders. Take the one that fits
        # best with what is already there.
        where = (start * S + np.arange(size * S + Q)) % len(out)
        candidates = [bank[b][0][i * S + q * Q:][:size * S + Q] for q in range(4)]
        candidates = [c for c in candidates if len(c) == len(where)]
        piece = max(candidates, key=lambda c: np.dot(c[:Q], out[where[:Q]]))
        w = weight if size == length else np.concatenate([fade, np.ones(size * S - Q), 1 - fade])
        out[where] += piece * w
    out = out / np.roll(loudness(np.tile(out, 3), 4 * S), 0)[len(out):2 * len(out)]

    # Playing a slow engine faster also raises the pitch of the exhaust and
    # body, which gives a toy-like sound. Move those resonances most of the way
    # back, but leave the engine a little brighter, as it is at higher revs.
    ratio = np.exp(np.mean(np.log(ratios)))
    rate = rpm / 120 * S
    if abs(np.log2(ratio)) > 0.05:
        f = np.fft.rfftfreq(len(out), 1 / rate)
        tilt = envelope(out, rate, f * ratio**0.65) / envelope(out, rate, f)
        out = np.fft.irfft(np.fft.rfft(out) * np.clip(tilt, 0.15, 6), len(out))

    # The microphones stood at different distances, and far away little but the
    # hum of the ignitions is left. Bring every recording most of the way to
    # the balance of a close one, then push it like a loud exhaust would, which
    # gives the hum its overtones back.
    f = np.fft.rfftfreq(len(out), 1 / rate)
    wanted = np.interp(np.log2(np.maximum(f, 1)), np.log2([p[0] for p in CLOSE]), [p[1] for p in CLOSE])
    now = 20 * np.log10(envelope(unit(out), rate, f))
    lift = (wanted - now) - np.average(wanted - now, weights=(f > 60) & (f < 1000))
    out = np.fft.irfft(np.fft.rfft(out) * 10 ** (np.clip(lift * 0.6, -12, 12) / 20), len(out))
    out = np.tanh(unit(out) * e.get("drive", 0.9) * (1 if on else 0.65) + 0.35)
    out = shape(out, band(28, 9000), rate)
    return unit(out) * 0.17


# --- Textures from short recordings ---------------------------------------------


def texture(r, clips, seconds, grain, layers):
    """A long, even loop from short clips: many overlapping pieces at random.

    clips: (source, from s, to s, low Hz, high Hz, level)
    """
    n = int(RATE * seconds)
    size = int(RATE * grain)
    out = np.zeros(n)
    window = np.hanning(size)
    material = [unit(shape(source(s)[int(a * RATE):int(b * RATE)], band(lo, hi))) * level
                for s, a, b, lo, hi, level in clips]
    for x in material:
        steady = x / np.maximum(loudness(x, 0.25 * RATE), 0.05)
        steps = int(n / size * layers * 2)
        for k in range(steps):
            i = r.integers(len(steady) - size)
            at = int((k + r.uniform(-0.4, 0.4)) * n / steps)
            out[(at + np.arange(size)) % n] += (
                window * steady[i:i + size] * np.sqrt(np.mean(x**2)) * r.uniform(0.7, 1.2) / np.sqrt(layers))
    return out


def roll_gravel(r):
    return texture(r, [("tyre_on_gravel", 0.1, 5.1, 60, 9000, 1.0), ("gravel_road", 0.1, 7.2, 250, 9000, 0.7)],
                   8, 0.5, 2)


def roll_grass(r):
    """The same tyre, but soft ground takes the stones and leaves the thuds."""
    return texture(r, [("tyre_on_gravel", 0.1, 5.1, 45, 330, 1.0), ("gravel_pour", 0.2, 1.0, 900, 5000, 0.12)],
                   8, 0.45, 2)


def slide_front(r):
    """Front tyres ploughing: the dull, grinding part of a gravel slide."""
    return texture(r, [("gravel_slide", 0.28, 1.25, 110, 1500, 1.0), ("tyre_on_gravel", 0.1, 5.1, 150, 1800, 0.6)],
                   6, 0.32, 2)


def slide_rear(r):
    """Rear tyres throwing gravel: a rally car braking on gravel."""
    return texture(r, [("rally_brake_gravel", 0.15, 1.25, 250, 9500, 1.0), ("gravel_slide", 0.28, 1.25, 150, 7000, 0.8)],
                   6, 0.32, 2)


def onsets(x, gap):
    """Where separate hits start, loudest first."""
    level = loudness(x, 0.008 * RATE)
    peaks, _ = dsp.find_peaks(level, distance=int(gap * RATE), height=level.max() * 0.08)
    return sorted(peaks, key=lambda p: -level[p])


def stone(i):
    """A real stone, heard through the sheet metal of a wheel arch."""
    x = source("rocks")
    at = max(0, onsets(x, 0.35)[i * 2] - int(0.012 * RATE))
    x = x[at:at + int(0.16 * RATE)]
    metal = sum(g * dsp.lfilter(*dsp.iirpeak(f * (1 + 0.06 * i), 9, RATE), x)
                for f, g in ((310, 1.0), (520, 0.8), (870, 0.6), (1540, 0.4)))
    return (0.6 * unit(metal) + 0.35 * unit(x)) * fades(len(x), 0.001, 0.08)


def gear_shift(r):
    """A lever through its gate, recorded from under an old Triumph."""
    x = source("gear_lever")
    at = int(3.55 * RATE)
    return shape(x[at:at + int(0.4 * RATE)], band(60, 5000)) * fades(int(0.4 * RATE), 0.005, 0.15)


def impact(i):
    """Bump stops and bodywork: a dull blow with a car bonnet and stones on top."""
    r = rng(f"impact{i}")
    n = int(RATE * 0.6)
    t = np.arange(n) / RATE
    low = shape(r.standard_normal(n), band(35, 95)) * np.exp(-t / 0.07)
    hood = source("car_hood")
    at = int((0.08, 0.44, 0.74)[i] * RATE)
    slow = np.interp(at + np.arange(n) * 0.6, np.arange(len(hood)), hood, right=0) * np.exp(-t / 0.12)
    spray = source("gravel_slide")[int(0.3 * RATE):][:n] * np.exp(-t / 0.16)
    return (unit(low) + 0.8 * unit(slow) + 0.25 * unit(spray)) * fades(n, 0.002, 0.2)


# --- Air ----------------------------------------------------------------------


def turbo_whistle(r):
    """Mostly rushing air. Production turbos of the time were not loud."""
    n = RATE * 4
    air = unit(shape(r.standard_normal(n), band(2300, 4600, 1)))
    narrow = unit(shape(r.standard_normal(n), band(2920, 3080, 4)))
    return air + 0.5 * narrow


def turbo_release(r):
    n = int(RATE * 0.45)
    x = source("air_valve")[int(0.15 * RATE):][:n]
    return shape(x, band(250, 3200, 1)) * np.exp(-np.arange(n) / RATE / 0.1) * fades(n, 0.015, 0.1)


def wind_noise(r):
    n = RATE * 6
    gust = np.exp(0.15 * unit(shape(r.standard_normal(n), band(0.01, 3))))
    return gust * unit(shape(r.standard_normal(n), lambda f: band(90, 380, 1)(f)))


def forest_wind(r):
    """A real forest with wind and birds. Left and right are different moments
    of the same recording, which gives width without a stereo original."""
    day, finland = source("forest_day"), source("forest_finland")
    n, fade = 30 * RATE, 3 * RATE
    sides = []
    for start, birds in ((1, 0), (36, 7)):
        x = day[start * RATE:][:n + fade].copy()
        ramp = np.sqrt(np.linspace(0, 1, fade))
        x[:fade] = x[:fade] * ramp + x[n:n + fade] * ramp[::-1]
        x = unit(shape(x[:n], band(130, 9000)))
        near = unit(shape(finland, band(900, 9000))) * fades(len(finland), 1, 1)
        at = (birds * RATE + np.arange(len(near))) % n
        x[at] += 0.35 * near
        sides.append(x)
    return np.stack(sides)


# --------------------------------------------------------------------------------


def jobs():
    for car in ENGINES:
        for rpm in BANDS:
            for on in (True, False):
                yield f"engine/{car}_{rpm}_{'on' if on else 'off'}", engine_loop, (car, rpm, on), True, None
    for path, make, loop in (
        ("engine/turbo_whistle", turbo_whistle, True), ("engine/turbo_release", turbo_release, False),
        ("car/gear_shift", gear_shift, False), ("car/wind", wind_noise, True),
        ("tyres/roll_gravel", roll_gravel, True), ("tyres/roll_grass", roll_grass, True),
        ("tyres/slide_front", slide_front, True), ("tyres/slide_rear", slide_rear, True),
        ("forest/ambience", forest_wind, True)):
        yield path, make, (rng(path),), loop, 0.8
    for i in range(3):
        yield f"car/impact_{i + 1}", impact, (i,), False, 0.8
    for i in range(5):
        yield f"tyres/stone_{i + 1}", stone, (i,), False, 0.8


def run(job):
    path, make, args, loop, peak = job
    write(path, make(*args), loop, peak)
    return path


if __name__ == "__main__":
    wanted = sys.argv[1] if len(sys.argv) > 1 else ""
    # One process per car, so that each recording is followed only once.
    chosen = [job for job in jobs() if wanted in job[0]]
    with ProcessPoolExecutor(4) as pool:
        for path in pool.map(run, chosen, chunksize=12):
            print(path)
