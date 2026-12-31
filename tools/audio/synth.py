"""A little band and a sound workshop, made of nothing but numpy.

Instruments are functions (frequency, seconds, loudness 0..1) -> mono samples.
"""
import subprocess
import numpy as np

SR = 44100
TAU = 2 * np.pi
rng = np.random.default_rng(7)


def T(d):
    return np.arange(int(SR * d)) / SR


def env(t, a, d, r=.05):
    """Attack, then hold to d seconds, then let go over r."""
    return np.clip(t / a, 0, 1) * np.clip((d - t) / r + 1, 0, 1)


def noise(n):
    return rng.standard_normal(n)


def band(x, lo, hi, soft=.35):
    """Keep lo..hi Hz, with gentle edges (soft = octaves of slope)."""
    F = np.fft.rfft(x)
    f = np.maximum(np.fft.rfftfreq(len(x), 1 / SR), 1e-3)
    l = np.log2(f)
    g = 1 / (1 + np.exp(-(l - np.log2(max(lo, 1))) / soft * 3)) / (1 + np.exp((l - np.log2(hi)) / soft * 3))
    return np.fft.irfft(F * g, len(x))


def pink(n, slope=.5):
    F = np.fft.rfft(noise(n))
    f = np.maximum(np.fft.rfftfreq(n, 1 / SR), 20)
    x = np.fft.irfft(F / f ** slope, n)
    return x / np.max(np.abs(x))


def norm(x, peak=.9):
    return x * peak / max(np.max(np.abs(x)), 1e-9)


# ---------------------------------------------------------------- instruments
_plucks = {}


def pluck(f, d, v=.7, bright=.45, damp=.5, ring=1.0, pos=.18):
    """A plucked string: a burst of noise going round and round, losing its edge."""
    key = (round(f, 2), bright, damp, ring)
    if key not in _plucks:
        N = max(int(round(SR / f)), 8)
        b = np.random.default_rng(int(f * 10)).uniform(-1, 1, N)
        k = np.fft.rfftfreq(N, 1 / N)
        B = np.fft.rfft(b)
        B *= np.exp(-k / (2 + 26 * bright)) * np.abs(np.sin(np.pi * np.maximum(k, .3) * pos))
        B[0] = 0
        turns = int(f * 3.2)
        decay = np.exp(-6.9 / (f * (2.6 + 180 / f) * ring))
        filt = decay * np.sqrt(1 - damp * .5 * (1 - np.cos(TAU * k / N)) * (1 - damp * .25))
        P = B[None, :] * filt[None, :] ** np.arange(turns)[:, None]
        y = np.fft.irfft(P, N, axis=1).ravel()
        # the loop was a whole number of samples long; nudge it into tune
        y = np.interp(np.arange(0, len(y) - 1, f * N / SR), np.arange(len(y)), y)
        _plucks[key] = y / np.max(np.abs(y))
    y = _plucks[key]
    n = min(int(SR * (d + .35)), len(y))
    t = np.arange(n) / SR
    return y[:n] * np.clip((d + .3 - t) / .3, 0, 1) * np.clip(t / .0015, 0, 1) * v


def guitar(f, d, v=.7):
    y = pluck(f, max(d, .6), v, .34 + .22 * v, .55, 1.0)
    return y


def uke(f, d, v=.7):
    return pluck(f, max(d, .3), v, .55, .72, .45, .28)


def _partials(f, d, v, parts, a=.002, tail=.3):
    t = T(d + tail)
    y = np.zeros(len(t))
    for ratio, amp, life in parts:
        if f * ratio < 15000:
            y += amp * np.sin(TAU * f * ratio * t) * np.exp(-t / life)
    return y * env(t, a, d, tail) * v


def piano(f, d, v=.6):
    """A felt-damped upright: soft hammers, not much sparkle."""
    t = T(min(d + .35, 5))
    y = np.zeros(len(t))
    stiff = 2.2e-4 * (f / 260) ** 1.2
    life = 2.6 * (260 / f) ** .55
    for det, side in ((-.35, .55), (.4, .45)):
        for n in range(1, 13):
            fn = f * n * np.sqrt(1 + stiff * n * n) * 2 ** (det / 1200)
            if fn > 9000:
                break
            amp = np.exp(-n * (.62 - .22 * v)) * (1 if n % 7 else .3)
            y += side * amp * np.sin(TAU * fn * t + n) * (.75 * np.exp(-t * n ** .7 / life * 2.2) + .25 * np.exp(-t * n ** .5 / life * .7))
    thump = band(noise(len(t)), 90, 420) * np.exp(-t / .02) * .10
    return (y * 1.35 + thump) * env(t, .004, d, .3) * v


def marimba(f, d, v=.7):
    k = (300 / f) ** .5
    y = _partials(f, .9, v, [(1, 1, .42 * k), (3.93, .28, .10 * k), (9.6, .07, .03)], .0015, .5)
    t = T(.03)
    y[:len(t)] += band(noise(len(t)), 400, 2500) * np.exp(-t / .004) * .12 * v
    return y


def kalimba(f, d, v=.7):
    return _partials(f, 1.4, v, [(1, 1, .75), (2.0, .10, .3), (5.42, .16, .09), (8.9, .05, .04)], .001, .5)


def musicbox(f, d, v=.6):
    return _partials(f, 1.9, v, [(1, 1, .95), (2.003, .22, .5), (3.01, .10, .35), (5.4, .12, .16), (8.93, .05, .07)], .001, .8) * .9


def bell(f, d, v=.6):
    return _partials(f, 2.2, v, [(1, 1, 1.1), (2.76, .35, .5), (5.40, .2, .25), (8.93, .08, .1)], .001, .8) * .8


def rhodes(f, d, v=.6):
    t = T(d + .4)
    mod = np.sin(TAU * f * 1.0 * t) * (.9 * v) * np.exp(-t / .9) + np.sin(TAU * f * 14 * t) * .10 * v * np.exp(-t / .05)
    y = np.sin(TAU * f * t + mod) * np.exp(-t / (2.4 * (260 / f) ** .4))
    return y * env(t, .004, d, .35) * v * .8


def _vib(t, rate, depth, wait=.25):
    return depth * np.clip((t - wait) / .35, 0, 1) * np.sin(TAU * rate * t)


def flute(f, d, v=.6):
    t = T(d + .14)
    ph = TAU * np.cumsum(f * (1 + _vib(t, 5.1, .0045) - .012 * np.exp(-t / .025))) / SR
    y = np.sin(ph) + .30 * np.sin(2 * ph) + .10 * np.sin(3 * ph) + .035 * np.sin(4 * ph)
    breath = band(noise(len(t)), f * .9, min(f * 5, 9000)) * (.045 + .10 * np.exp(-t / .05))
    return (y * (1 + _vib(t, 5.1, .10)) + breath) * env(t, .055, d, .12) ** 1.2 * v * .62


def whistle(f, d, v=.6):
    t = T(d + .1)
    ph = TAU * np.cumsum(f * (1 + _vib(t, 5.8, .008, .15) - .03 * np.exp(-t / .03))) / SR
    return (np.sin(ph) + .05 * np.sin(2 * ph) + band(noise(len(t)), f * .8, f * 1.6) * .10) * env(t, .04, d, .09) * v * .6


def clarinet(f, d, v=.6):
    t = T(d + .12)
    ph = TAU * np.cumsum(f * (1 + _vib(t, 4.6, .0022))) / SR
    y = sum(a * np.sin(n * ph) for n, a in ((1, 1), (2, .05), (3, .42), (4, .05), (5, .20), (7, .09), (9, .04)) if f * n < 12000)
    y += band(noise(len(t)), 800, 4000) * .012
    return y * env(t, .045, d, .10) * v * .55


def accordion(f, d, v=.6):
    t = T(d + .10)
    y = np.zeros(len(t))
    for cents, g in ((-6, .5), (5, .5), (1200, .16)):
        fr = f * 2 ** (cents / 1200)
        for n in range(1, 15):
            if fr * n < 7500:
                y += g / n ** 1.45 * np.sin(TAU * fr * n * t + n * n)
    return y * env(t, .05, d, .09) * (1 + .04 * np.sin(TAU * 4.7 * t)) * v * .55


def strings(f, d, v=.5):
    """A small, mellow string section for soft chords."""
    t = T(d + .9)
    y = np.zeros(len(t))
    r = np.random.default_rng(int(f * 7))
    for k in range(4):
        fr = f * 2 ** (r.uniform(-7, 7) / 1200)
        ph = TAU * np.cumsum(fr * (1 + .0025 * np.sin(TAU * r.uniform(4.2, 5.6) * t + r.uniform(0, 6)))) / SR + r.uniform(0, 6)
        for n in range(1, 9):
            if f * n < 4200:
                y += np.sin(n * ph) / n * np.exp(-(n * f / 1500) ** 1.2)
    a = min(.6, d * .4)
    return y * np.clip(t / a, 0, 1) ** 1.4 * np.clip((d + .9 - t) / .9, 0, 1) ** 1.3 * v * .22


def bass(f, d, v=.7):
    """An upright bass, plucked."""
    t = T(min(d, 1.6) + .12)
    y = sum(a * np.sin(TAU * f * n * t + n) * np.exp(-t * (1.3 + .9 * n)) for n, a in ((1, 1), (2, .55), (3, .28), (4, .12), (5, .06)))
    y += band(noise(len(t)), 300, 1400) * np.exp(-t / .009) * .10
    return y * env(t, .006, min(d, 1.6), .1) * v * .8


def shaker(v=.5, d=.07):
    t = T(d * 2)
    return band(noise(len(t)), 5200, 12000) * np.clip(t / (d * .35), 0, 1) * np.exp(-np.maximum(t - d * .35, 0) / (d * .3)) * v * .25


def brush(v=.5):
    t = T(.22)
    return band(noise(len(t)), 1800, 8000) * np.clip(t / .012, 0, 1) * np.exp(-t / .06) * v * .28


def kick(v=.6):
    t = T(.28)
    return np.sin(TAU * np.cumsum(48 + 60 * np.exp(-t / .022)) / SR) * np.exp(-t / .085) * np.clip(t / .003, 0, 1) * v


def block(v=.5, f=880):
    t = T(.12)
    return (np.sin(TAU * f * t) + .4 * np.sin(TAU * f * 1.51 * t)) * np.exp(-t / .018) * v * .5


def triangle(v=.4):
    return _partials(3100, 1.0, v, [(1, .5, .5), (1.73, .5, .4), (2.61, .3, .3)], .001, .3) * .35


# ---------------------------------------------------------------- the room
def reverb(x, secs=1.8, mix=.2, dark=4200, pre=.018):
    """x: (n, 2). A soft wooden hall."""
    n = int(SR * secs)
    t = np.arange(n) / SR
    r = np.random.default_rng(3)
    out = np.zeros((len(x) + n, 2))
    size = 1 << int(np.ceil(np.log2(len(x) + n)))
    for c in range(2):
        ir = r.standard_normal(n) * np.exp(-6.9 * t / secs) * np.clip(t / .012, 0, 1)
        ir = band(ir, 180, dark)
        ir = np.roll(ir, int(pre * SR))
        ir[:int(pre * SR)] = 0
        ir /= np.sqrt(np.sum(ir ** 2))
        out[:, c] = np.fft.irfft(np.fft.rfft(x[:, c], size) * np.fft.rfft(ir, size), size)[:len(out)]
    dry = np.zeros_like(out)
    dry[:len(x)] = x
    return dry + out * mix


def loud(x):
    """Rough loudness (dB) of the parts that aren't silent, heard the way ears do."""
    m = band(x.mean(1) if x.ndim > 1 else x, 180, 9000)
    k = SR // 5
    p = np.array([np.mean(m[i:i + k] ** 2) for i in range(0, max(len(m) - k, 1), k)])
    p = p[p > p.max() * .01]
    return 10 * np.log10(np.mean(p) + 1e-12)


def write(path, x, rate=44100, q=3):
    x = np.asarray(x, dtype=np.float32)
    ch = 1 if x.ndim == 1 else 2
    p = subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", str(ch), "-i", "-", "-ar", str(rate), "-map_metadata", "-1", "-c:a", "libvorbis", "-q:a", str(q), path], input=x.tobytes())
    assert p.returncode == 0, path
