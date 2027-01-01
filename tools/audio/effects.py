"""Every sound effect and the weather, made from scratch.  python3 tools/audio/effects.py OUTDIR [name ...]

Names ending in _1, _2 ... are takes of the same sound; the game picks one each time.
Names starting with loop_ go round and round.
"""
import os
import sys
import zlib
import numpy as np
import synth as S
from synth import SR, TAU, T, band, noise, norm, pink

SOUNDS = {}


def sound(*names):
    def reg(f):
        for i, n in enumerate(names):
            SOUNDS[n] = (f, i)
        return f
    return reg


def takes(name, n):
    return sound(*["%s_%d" % (name, i + 1) for i in range(n)])


def curve(pts, n):
    """Smooth line through [(position 0..1, value)]."""
    x, y = zip(*pts)
    k = np.linspace(0, 1, n)
    v = np.interp(k, x, y)
    w = max(n // 40, 3)
    return np.convolve(np.pad(v, w, "edge"), np.ones(w) / w, "same")[w:-w]


def place(parts, d):
    x = np.zeros(int(SR * d))
    for t, y in parts:
        i = int(t * SR)
        y = y[:max(len(x) - i, 0)]
        x[i:i + len(y)] += y
    return x


def air(x, secs=.5, mix=.18, dark=5000):
    return S.reverb(np.stack([x, x], 1), secs, mix, dark, .006)[:, 0]


def puff(d, lo, hi, a=.003, life=None, v=1.0):
    t = T(d)
    return band(noise(len(t)), lo, hi) * np.clip(t / a, 0, 1) * np.exp(-t / (life or d / 4)) * v


def tone(f0, f1, d, life=None, a=.002, harm=(1,), v=1.0):
    t = T(d)
    f = f1 + (f0 - f1) * np.exp(-t / (d * .25))
    ph = TAU * np.cumsum(f) / SR
    return sum(h * np.sin((i + 1) * ph) for i, h in enumerate(harm)) * np.clip(t / a, 0, 1) * np.exp(-t / (life or d / 4)) * v


def throat(f0, formants, d, amp, breath=.03, rough=0.0, tilt=1.1, seed=1):
    """An animal's (or a person's) voice: a buzz at pitch f0, shaped by the mouth.
    f0, amp: curves; formants: [(curve or Hz, width, gain)]."""
    n = int(SR * d)
    r = np.random.default_rng(seed)
    f = curve(f0, n) if not callable(f0) else f0(np.arange(n) / SR)
    if rough:
        f = f * (1 + rough * band(r.standard_normal(n), 15, 70) / .06 * .02)
    ph = TAU * np.cumsum(f) / SR
    fs = [(curve(c, n) if isinstance(c, list) else np.full(n, float(c)), w, g) for c, w, g in formants]
    y = np.zeros(n)
    k = 1
    while k * f.min() < 7500 and k < 110:
        fk = k * f
        g = sum(a / (1 + ((fk - c) / w) ** 2) for c, w, a in fs) + .01
        y += g * k ** -tilt * np.sin(k * ph) * (fk < 9000)
        k += 1
    b = sum(a * band(r.standard_normal(n), max(c.mean() - w * 1.5, 60), c.mean() + w * 1.5) for c, w, a in fs)
    y = y / np.max(np.abs(y)) + breath * b / np.max(np.abs(b)) * 3
    return y * curve(amp, n)


# ================================================================ underfoot
@takes("step_grass", 4)
def step_grass(i):
    r = np.random.default_rng(i)
    return place([(0, puff(.16, 900, 5200, .018, .035, .7)), (.045 + .01 * r.random(), puff(.12, 1600, 7000, .012, .025, .5)), (0, tone(110, 70, .1, .025, v=.35))], .22)


@takes("step_dirt", 4)
def step_dirt(i):
    r = np.random.default_rng(10 + i)
    grit = [(.01 + .07 * r.random(), puff(.02, 1500, 6000, .001, .003, .25 + .3 * r.random())) for _ in range(9)]
    return place([(0, tone(140, 70, .12, .028, v=.7)), (0, puff(.13, 250, 1800, .006, .03, .8))] + grit, .2)


@takes("step_wood", 4)
def step_wood(i):
    f = (175, 196, 160, 185)[i]
    return air(place([(0, tone(f * 1.15, f, .2, .035, harm=(1, .35, .2), v=.9)), (0, puff(.05, 500, 2600, .001, .008, .5)), (.055, tone(f * 1.4, f * 1.3, .12, .02, v=.3))], .26), .3, .15)


@takes("step_snow", 4)
def step_snow(i):
    r = np.random.default_rng(20 + i)
    x = [(.012 * k + .004 * r.random(), puff(.03, 900, 4200, .002, .008, .4 + .4 * np.sin(np.pi * k / 11))) for k in range(12)]
    return place(x + [(0, tone(120, 80, .1, .03, v=.3))], .24)


# ================================================================ work
@takes("hoe", 3)
def hoe(i):
    r = np.random.default_rng(30 + i)
    crumbs = [(.09 + .22 * r.random() ** 1.5, puff(.03, 700, 4500, .001, .006, .1 + .35 * r.random())) for _ in range(26)]
    return place([(0, tone(170 - 12 * i, 62, .22, .05, v=1)), (0, puff(.09, 300, 3200, .002, .018, .9)), (.07, puff(.26, 350, 2600, .05, .06, .55))] + crumbs, .45)


@takes("seeds", 2)
def seeds(i):
    r = np.random.default_rng(40 + i)
    return place([(.02 + .34 * r.random() ** .8, puff(.03, 1800, 8000, .001, .0035, .2 + .6 * r.random())) for _ in range(46)], .45)


@takes("water", 2)
def water(i):
    r = np.random.default_rng(50 + i)
    n = int(SR * .95)
    hiss = band(noise(n), 1500, 8000) * curve([(0, 0), (.08, .5), (.6, .45), (1, 0)], n)
    drops = [(.05 + .75 * r.random(), tone(f := r.uniform(700, 2200), f * 1.5, .05, .010, v=.10 + .25 * r.random())) for _ in range(60)]
    return norm(place([(0, hiss * .55)] + drops, 1.0), .8)


@takes("harvest", 3)
def harvest(i):
    f = (520, 585, 660)[i]
    return place([(0, puff(.10, 900, 6000, .010, .022, .55)), (.05, puff(.05, 500, 3000, .001, .008, .7)), (.055, tone(f * .7, f * 1.25, .16, .035, v=.8)), (.06, S.marimba(f * 2, .1, .18))], .4)


@sound("fert")
def fert(i):
    return place([(0, seeds(3) * .7), (0, puff(.3, 400, 2500, .06, .08, .5))], .5)


@takes("chop", 3)
def chop(i):
    f = (240, 215, 262)[i]
    return air(place([(0, puff(.05, 900, 6500, .0008, .007, 1)), (0, tone(f * 1.4, f, .2, .035, harm=(1, .5, .3, .2), v=1)), (.004, tone(f * 2.7, f * 2.6, .1, .012, v=.4))], .3), .6, .25)


@sound("tree_fall")
def tree_fall(i):
    r = np.random.default_rng(60)
    cr = [(.9 * r.random() ** .6, puff(.05, 500, 4500, .0008, .007, .3 + .6 * r.random())) for _ in range(26)]
    return air(place(cr + [(.25, puff(1.0, 700, 5000, .7, .3, .55)), (1.12, tone(85, 38, .9, .22, v=1.5)), (1.12, puff(.7, 120, 1800, .004, .14, 1.2)), (1.2, puff(.9, 1200, 6000, .05, .22, .35))], 2.3), 1.2, .25)


@takes("thud", 1)
def thud(i):
    return place([(0, tone(95, 45, .4, .09, v=1)), (0, puff(.2, 120, 1200, .002, .035, .7))], .5)


# ================================================================ water and fishing
@sound("cast")
def cast(i):
    n = int(SR * .55)
    w = sum(band(noise(n), c * .8, c * 1.25) * curve([(0, 0), (p, 1), (min(p + .22, 1), 0), (1, 0)], n) for c, p in ((900, .15), (1700, .28), (1100, .42)))
    tick = [(.18 + k * .022, puff(.01, 2500, 7000, .0004, .002, .3)) for k in range(12)]
    return norm(place([(0, w * .5)] + tick, .6), .7)


@takes("splash", 2)
def splash(i):
    r = np.random.default_rng(70 + i)
    drops = [(.04 + .5 * r.random() ** 1.3, tone(f := r.uniform(450, 1500), f * 1.7, .07, .016, v=.15 + .35 * r.random())) for _ in range(20)]
    return air(place([(0, tone(260, 620, .16, .045, v=.9)), (0, puff(.4, 600, 5000, .006, .07, .7))] + drops, .8), .6, .12)


@sound("nibble")
def nibble(i):
    return air(place([(0, tone(420, 800, .08, .02)), (.13, tone(480, 950, .08, .02))], .3), .5, .15)


@sound("catch")
def catch(i):
    x = [(.02 * k, splash(1) * .5) for k in (0, 6)]
    for k, f in enumerate((587.3, 740, 880)):
        x.append((.18 + .09 * k, S.marimba(f, .3, .5)))
    return air(place(x, 1.3), .8, .15)


# ================================================================ things and doors
@sound("door_open")
def door_open(i):
    n = int(SR * .5)
    t = np.arange(n) / SR
    f = curve([(0, 260), (.5, 330), (1, 290)], n)
    creak = np.sign(np.sin(TAU * np.cumsum(f * (1 + .05 * np.sin(TAU * 17 * t))) / SR)) * curve([(0, 0), (.2, .5), (.6, .3), (1, 0)], n)
    return air(place([(0, puff(.03, 1200, 5000, .0005, .004, .6)), (.035, tone(420, 380, .05, .01, v=.5)), (.10, band(creak, 500, 2600) * .22), (.12, puff(.4, 150, 900, .12, .12, .3))], .75), .5, .2)


@sound("door_close")
def door_close(i):
    return air(place([(0, puff(.16, 150, 900, .1, .08, .35)), (.14, tone(150, 88, .25, .05, harm=(1, .4, .2), v=1)), (.14, puff(.06, 300, 2500, .001, .012, .7)), (.20, puff(.02, 1800, 6000, .0005, .004, .45))], .5), .5, .22)


@sound("coin")
def coin(i):
    x = [(k * .055, S._partials(f, .3, .5, [(1, 1, .22), (2.41, .5, .12), (4.1, .25, .05)], .0008, .1)) for k, f in enumerate((1568, 1976, 2349))]
    r = np.random.default_rng(81)
    x += [(.02 + .22 * r.random(), S._partials(r.uniform(3500, 5200), .05, .16, [(1, 1, .03), (1.7, .5, .02)], .0005, .02)) for _ in range(9)]
    return norm(place(x, .75), .7)


@sound("buy")
def buy(i):
    return norm(place([(0, puff(.05, 400, 2500, .001, .010, .5)), (.0, tone(300, 240, .1, .02, v=.5)), (.07, S.marimba(784, .2, .5)), (.15, S.marimba(1047, .25, .5))], .7), .7)


@sound("open")
def ui_open(i):
    return norm(place([(0, puff(.20, 1500, 7000, .06, .05, .22)), (.03, S.kalimba(587.3, .1, .35)), (.09, S.kalimba(880, .1, .35))], .6), .6)


@sound("close")
def ui_close(i):
    return norm(place([(0, puff(.16, 1200, 6000, .03, .04, .2)), (.01, S.kalimba(784, .1, .32)), (.07, S.kalimba(523.3, .1, .32))], .55), .55)


@takes("tap", 3)
def tap(i):
    f = (740, 784, 698)[i]
    return norm(place([(0, tone(f, f * .97, .09, .016)), (0, puff(.02, 1500, 5000, .0005, .003, .25))], .12), .6)


@sound("tool")
def tool(i):
    return norm(place([(0, puff(.09, 900, 5000, .02, .02, .35)), (.03, tone(392, 430, .12, .025, harm=(1, .3)))], .2), .6)


@sound("toast")
def toast(i):
    return norm(place([(0, S.kalimba(880, .1, .4)), (.075, S.kalimba(1174.7, .1, .32))], .6), .5)


@sound("nope")
def nope(i):
    return norm(place([(0, tone(262, 247, .12, .03, harm=(1, .3, .15))), (.10, tone(208, 196, .16, .04, harm=(1, .3, .15)))], .32), .6)


@sound("pickup")
def pickup(i):
    return norm(place([(0, puff(.08, 1200, 7000, .012, .018, .4)), (.04, S.kalimba(659.3, .1, .4)), (.10, S.kalimba(987.8, .1, .4))], .6), .6)


@sound("hearts")
def hearts(i):
    return norm(place([(k * .085, S.musicbox(f, .1, .4)) for k, f in enumerate((784, 988, 1175, 1568))], 1.4), .5)


@sound("eat")
def eat(i):
    c = lambda s: place([(.012 * k, puff(.02, 700, 5000, .0008, .004, .5 + .3 * ((k * s) % 3))) for k in range(6)], .12)
    return norm(place([(0, c(1)), (.20, c(2) * .8), (.38, c(5) * .7)], .55), .6)


@sound("cook")
def cook(i):
    r = np.random.default_rng(90)
    n = int(SR * 1.5)
    fizz = band(noise(n), 2500, 10000) * curve([(0, 0), (.08, .5), (.6, .3), (1, 0)], n) * (.7 + .3 * band(noise(n), 5, 30) / .03 * .3)
    pops = [(1.2 * r.random(), puff(.02, 1500, 7000, .0004, .003, .5 * r.random())) for _ in range(40)]
    return norm(place([(0, fizz * .4)] + pops + [(1.15, S.marimba(784, .2, .4)), (1.25, S.marimba(1175, .3, .4))], 1.9), .7)


@sound("shears")
def shears(i):
    snip = place([(0, puff(.05, 2500, 9000, .01, .012, .5)), (.045, S._partials(3300, .04, .3, [(1, 1, .02), (1.62, .6, .015)], .0005, .02))], .12)
    return place([(0, snip), (.17, snip), (.34, snip)], .5)


@sound("hammer")
def hammer(i):
    k = lambda f: place([(0, puff(.03, 800, 6000, .0005, .004, .8)), (0, tone(f, f * .95, .12, .022, harm=(1, .4, .3)))], .15)
    return air(place([(0, k(410)), (.20, k(430)), (.40, k(455))], .7), .5, .2)


@sound("paper")
def paper(i):
    r = np.random.default_rng(92)
    return norm(place([(.32 * r.random(), puff(.04, 2000, 9000, .006, .009, .2 + .5 * r.random())) for _ in range(30)], .45), .5)


# ================================================================ the tractor
@sound("engine_start")
def engine_start(i):
    x = [(k * .115, place([(0, puff(.09, 120, 1400, .01, .03, .6)), (0, tone(92, 70, .1, .04, harm=(1, .6, .3), v=.6))], .12)) for k in range(5)]
    x += [(.62 + k * .075 - .002 * k * k * .4, tone(80, 52, .13, .035, harm=(1, .7, .4, .2), v=.9 - .03 * k)) for k in range(10)]
    return air(norm(place(x, 1.5), .8), .4, .1)


@sound("loop_engine")
def engine(i):
    """A plump little single-cylinder chug: 12 even beats, so it loops exactly."""
    d, n = 1.5, 12
    N = int(SR * d)
    x = np.zeros(N)
    r = np.random.default_rng(95)
    for k in range(n):
        y = tone(98, 50, .2, .034, harm=(1, .75, .42, .25, .1), v=1 - .22 * (k % 2)) + puff(.2, 90, 900, .004, .03, .5)[:int(SR * .2)]
        i0 = int(k * N / n)
        idx = (i0 + np.arange(len(y))) % N
        x[idx] += y * r.uniform(.94, 1.06)
    t = np.arange(N) / SR
    x += .10 * np.sin(TAU * 64 * t) + .05 * np.sin(TAU * 128 * t)
    return norm(x, .75)


@sound("lever")
def lever(i):
    n = int(SR * .5)
    whirr = band(np.sin(TAU * np.cumsum(curve([(0, 130), (1, 210)], n)) / SR) ** 3 + .3 * noise(n), 100, 1500) * curve([(0, 0), (.15, .3), (.85, .3), (1, 0)], n)
    return place([(0, whirr), (.46, tone(160, 90, .15, .035, harm=(1, .5, .3), v=.8)), (.46, puff(.05, 700, 4000, .0008, .009, .5))], .7)


# ================================================================ animals
@takes("bark", 3)
def bark(i):
    f = (1.0, 1.1, .93)[i]
    one = lambda s: throat([(0, 300 * f), (.25, 520 * f), (1, 270 * f)], [([(0, 500), (.3, 1000), (1, 600)], 260, 1), (1900, 500, .4), (3200, 700, .15)], .15, [(0, 0), (.07, 1), (.5, .7), (1, 0)], .16, .5, .8, s)
    return air(place([(0, one(i)), (.21, one(i + 5) * .85)] if i != 2 else [(0, one(i))], .42), .5, .12)


@sound("pant")
def pant(i):
    return norm(place([(k * .24, puff(.16, 900 + 500 * (k % 2), 3600, .05, .04, .6)) for k in range(5)], 1.3), .5)


@takes("moo", 3)
def moo(i):
    p = (1.0, 1.12, .9)[i]
    d = (1.5, 1.25, 1.8)[i]
    y = throat([(0, 118 * p), (.25, 158 * p), (.7, 150 * p), (1, 104 * p)], [([(0, 230), (.25, 430), (.75, 460), (1, 280)], 110, 1), ([(0, 700), (.3, 980), (1, 760)], 170, .45), (2300, 400, .10)], d, [(0, 0), (.12, .55), (.35, 1), (.75, .85), (1, 0)], .03, .35, .9, i)
    return air(band(y, 80, 3500), .9, .16)


@takes("neigh", 2)
def neigh(i):
    """A whinny: it leaps up, then shakes its way down through the nose."""
    p, d = (1.0, 1.14)[i], (1.7, 1.35)[i]

    def f(t):
        k = t / d
        shake = 1 + .085 * np.sin(TAU * (8.5 + 2.5 * k) * t) * np.clip((k - .12) / .15, 0, 1)
        return p * np.interp(k, [0, .10, .30, .75, 1], [330, 640, 720, 430, 250]) * shake
    y = throat(f, [([(0, 700), (.2, 1150), (1, 720)], 260, 1), ([(0, 1700), (.2, 2300), (1, 1700)], 380, .7), (3400, 600, .3)], d, [(0, 0), (.08, .8), (.35, 1), (.8, .55), (1, 0)], .10, .5, .8, 40 + i)
    t = np.arange(len(y)) / SR
    y = y * (1 - .42 * (.5 + .5 * np.sin(TAU * 10 * t)) * np.clip(t / .3, 0, 1))
    return air(y, .8, .16)


@sound("whistle")
def whistle(i):
    """Two fingers and a deep breath: up, then a long call that dips at the end."""
    out, t = [], 0
    for f0, f1, d in ((1500, 2350, .16), (2350, 2300, .10), (1750, 2700, .22), (2700, 1900, .34)):
        n = int(SR * d)
        k = np.linspace(0, 1, n)
        ph = TAU * np.cumsum(f0 + (f1 - f0) * k ** .7 + 14 * np.sin(TAU * 6 * k * d)) / SR
        out.append((t, (np.sin(ph) + .05 * np.sin(2 * ph) + .10 * band(noise(n), 1500, 5000)) * np.sin(np.pi * np.clip(k * 1.0, 0, 1)) ** .5))
        t += d + (.02 if d != .10 else .06)
    return air(place(out, t + .1), 1.0, .22)


@takes("snort", 2)
def snort(i):
    """A soft blow through loose lips."""
    d = (.62, .48)[i]
    t = T(d)
    flap = .45 + .55 * np.maximum(0, np.sin(TAU * (19 + 9 * t / d) * t)) ** 1.5
    y = band(noise(len(t)), 220, 2600) * flap * curve([(0, 0), (.12, 1), (.5, .7), (1, 0)], len(t))
    y += .5 * band(noise(len(t)), 90, 420) * flap * curve([(0, 0), (.15, 1), (1, 0)], len(t))
    return air(y, .4, .1)


@takes("hoof", 4)
def hoof(i):
    """One hoof coming down: a hollow clop over a soft thud."""
    p = (1.0, 1.10, .92, 1.05)[i]
    clop = place([(0, tone(620 * p, 410 * p, .11, .022, harm=(1, .35, .12))), (0, .6 * tone(1180 * p, 900 * p, .06, .010))], .12)
    return air(place([(0, .8 * clop), (0, .9 * tone(120 * p, 62, .14, .035)), (.002, puff(.09, 300, 2400, .001, .016, .35))], .2), .25, .06)


@takes("oink", 3)
def oink(i):
    r = np.random.default_rng(100 + i)
    out = []
    t = 0
    for k in range((2, 3, 1)[i]):
        d = r.uniform(.13, .22)
        y = throat([(0, 95), (.4, r.uniform(120, 160)), (1, 85)], [([(0, 380), (.5, 620), (1, 420)], 160, 1), (1350, 260, .7), (2600, 500, .25)], d, [(0, 0), (.15, 1), (.6, .8), (1, 0)], .28, 1.6, .55, i * 7 + k)
        out.append((t, y))
        t += d + r.uniform(.05, .10)
    return air(place(out, t + .1), .4, .1)


@takes("baa", 3)
def baa(i):
    p = (1.0, 1.18, .88)[i]
    d = (.95, .8, 1.15)[i]
    f = lambda t: 245 * p * (1 - .16 * (t / d) ** 2) * (1 + .055 * np.sin(TAU * 7.6 * t) * np.clip(t / .15, 0, 1))
    y = throat(f, [([(0, 420), (.12, 760), (1, 700)], 190, 1), ([(0, 1400), (.15, 1750), (1, 1600)], 260, .75), (2900, 500, .3)], d, [(0, 0), (.08, .9), (.6, 1), (1, 0)], .06, .3, .7, i)
    t = np.arange(len(y)) / SR
    return air(y * (1 - .30 * (.5 + .5 * np.sin(TAU * 7.6 * t + 1))), .6, .12)


@takes("cluck", 4)
def cluck(i):
    r = np.random.default_rng(120 + i)
    out, t = [], 0
    for k in range((3, 4, 2, 3)[i]):
        last = k == (3, 4, 2, 3)[i] - 1 and i != 2
        d = .24 if last else .07
        p = r.uniform(.92, 1.08)
        y = throat([(0, 420 * p), (.3, (760 if last else 560) * p), (1, 400 * p)], [(1050, 260, 1), (2300, 480, .5), (3700, 700, .2)], d, [(0, 0), (.12, 1), (.5, .6), (1, 0)], .10, .7, .7, i * 9 + k)
        out.append((t, y * (1 if last else .7)))
        t += d + r.uniform(.07, .14)
    return air(place(out, t + .05), .4, .1)


@sound("rooster")
def rooster(i):
    seg = lambda a, b, c, d, s: throat([(0, a), (.3, b), (1, c)], [(1250, 330, 1), (2500, 500, .7), (3800, 700, .25)], d, [(0, 0), (.08, 1), (.75, .9), (1, 0)], .07, .7, .6, s)
    return air(place([(0, seg(420, 640, 600, .20, 1) * .8), (.24, seg(560, 760, 700, .16, 2) * .8), (.44, seg(700, 900, 820, .30, 3)), (.78, seg(860, 930, 470, 1.0, 4))], 1.9), 1.6, .35, 3500)


@takes("quack", 2)
def quack(i):
    q = lambda s, p: throat([(0, 250 * p), (.2, 300 * p), (1, 215 * p)], [(1150, 230, 1), (2100, 350, .75), (3300, 600, .3)], .17, [(0, 0), (.06, 1), (.6, .7), (1, 0)], .10, 1.0, .5, s)
    n = (3, 2)[i]
    return air(place([(k * .25, q(k + i, 1 - .04 * k) * (1 - .18 * k)) for k in range(n)], n * .25 + .1), .6, .15)


@takes("peep", 3)
def peep(i):
    f = (3100, 3400, 2900)[i]
    return place([(k * .13, tone(f * 1.15, f * .92, .08, .03, .008, v=.6)) for k in range((2, 3, 1)[i])], .45)


# ================================================================ people: a soft, wordless murmur
@takes("talk", 8)
def talk(i):
    a, b = [((700, 1200), (320, 2200)), ((420, 900), (650, 1150)), ((300, 2250), (480, 1900)), ((520, 1850), (350, 800)), ((650, 1100), (500, 1800)), ((340, 780), (680, 1250)), ((480, 1850), (310, 2200)), ((600, 1050), (380, 850))][i]
    p = (1.0, 1.06, .96, 1.1, 1.02, .94, 1.08, .98)[i]
    y = throat([(0, 215 * p), (.4, 238 * p), (1, 208 * p)], [([(0, a[0]), (.35, a[0]), (1, b[0])], 110, 1), ([(0, a[1]), (.35, a[1]), (1, b[1])], 170, .5), (2900, 350, .12)], .135, [(0, 0), (.14, 1), (.6, .8), (1, 0)], .02, 0, 1.15, i)
    if i % 2 == 0:
        y = place([(0, puff(.02, 300, 1500, .001, .005, .25)), (.004, y)], .16)
    return y


# ================================================================ the valley
def bird(notes, gap):
    """notes: (from Hz, to Hz, seconds, wobble, loudness)"""
    out, t = [], 0
    for f0, f1, d, w, v in notes:
        n = int(SR * d)
        tt = np.arange(n) / SR
        k = np.linspace(0, 1, n)
        f = f0 + (f1 - f0) * k ** .8 + w * np.sin(TAU * 28 * tt)
        ph = TAU * np.cumsum(f) / SR
        out.append((t, (np.sin(ph) + .12 * np.sin(2 * ph)) * np.sin(np.pi * k) ** .7 * v))
        t += d + gap
    return S.reverb(np.stack([place(out, t + .05)] * 2, 1), 1.6, .45, 6500, .03)[:, 0]


@takes("bird", 7)
def birds(i):
    r = np.random.default_rng(140 + i)
    return norm([
        lambda: bird([(3900, 3300, .14, 0, .8), (3050, 3000, .26, 0, .9)], .07),                                             # two notes, falling
        lambda: bird([(4200 + 300 * (k % 2), 3500 + 300 * (k % 2), .075, 0, .5 + .06 * k) for k in range(7)], .035),         # a quick rattle
        lambda: bird([(2500, 2650, .20, 40, .8), (3150, 3050, .16, 0, .8), (2700, 2300, .30, 60, .9)], .09),                 # a robin's phrase
        lambda: bird([(2200, 4300, .10, 0, .6), (4500, 3000, .12, 0, .8), (2900, 3500, .10, 160, .8), (3900, 2600, .22, 200, .7)], .05),
        lambda: bird([(5200, 4700, .05, 0, .5)] * 5 + [(4100, 3600, .30, 220, .7)], .06),
        lambda: bird([(r.uniform(2400, 3600), r.uniform(2400, 3800), r.uniform(.07, .18), r.uniform(0, 120), .7) for _ in range(8)], .06),
        lambda: bird([(3300, 3350, .11, 0, .7), (3300, 3350, .11, 0, .7), (3900, 3950, .11, 0, .7), (3300, 2900, .20, 0, .8)], .08),
    ][i](), .7)


@sound("cuckoo")
def cuckoo(i):
    h = lambda f, d: S.flute(f, d, .7)
    return norm(S.reverb(np.stack([place([(0, h(659, .16)), (.36, h(523, .28)), (1.6, h(659, .16)), (1.96, h(523, .28))], 2.6)] * 2, 1), 2.4, .6, 2500, .04)[:, 0], .6)


@takes("owl", 2)
def owl(i):
    h = lambda f, d, v: S.flute(f, d, v)
    x = [(0, h(370, .22, .6)), (.42, h(370, .12, .45)), (.62, h(370, .12, .45)), (.86, h(360, .55, .7))] if i == 0 else [(0, h(392, .8, .6))]
    return norm(S.reverb(np.stack([band(place(x, 1.8), 200, 1100)] * 2, 1), 2.6, .7, 1800, .05)[:, 0], .6)


@takes("frog", 2)
def frog(i):
    p = (1, 1.25)[i]
    n = int(SR * .26)
    t = np.arange(n) / SR
    rib = throat([(0, 300 * p), (1, 420 * p)], [(900 * p, 200, 1), (2100, 300, .4)], .26, [(0, 0), (.1, .7), (.7, 1), (1, 0)], .02, 0, .8, i) * (.5 + .5 * np.sign(np.sin(TAU * 42 * t)))
    return air(band(place([(0, rib), (.34, rib * .8)], .7), 200, 4000), .9, .2)


@sound("bee")
def bee(i):
    n = int(SR * 1.4)
    t = np.arange(n) / SR
    f = 205 + 14 * np.sin(TAU * .9 * t) + 5 * np.sin(TAU * 3.1 * t)
    y = sum(np.sin(k * TAU * np.cumsum(f) / SR) / k for k in range(1, 9))
    return norm(band(y, 180, 2200) * curve([(0, 0), (.4, 1), (.65, .7), (1, 0)], n), .5)


@sound("thunder")
def thunder(i):
    n = int(SR * 4.5)
    r = np.random.default_rng(150)
    x = band(r.standard_normal(n), 28, 190) * curve([(0, 0), (.04, .7), (.12, .35), (.2, .9), (.35, .4), (.45, .55), (1, 0)], n)
    return norm(x, .8)


def seamless(x, fade=1.5):
    """Laps the end over the beginning, so a loop has no join."""
    n = int(SR * fade)
    k = np.linspace(0, np.pi / 2, n)
    k = k if x.ndim == 1 else k[:, None]
    y = x[:-n].copy()
    y[:n] = x[:n] * np.sin(k) + x[-n:] * np.cos(k)
    return y


def wide(f, d):
    return np.stack([f(1), f(2)], 1)


@sound("loop_rain")
def rain(i):
    d = 13.5
    n = int(SR * d)

    def side(s):
        r = np.random.default_rng(160 + s)
        x = band(r.standard_normal(n), 900, 9000) * .045 + band(r.standard_normal(n), 250, 900) * .05
        for _ in range(900):
            f = r.uniform(900, 4200)
            y = tone(f, f * 1.25, .03, .006, v=r.uniform(.02, .13))
            j = r.integers(0, n - len(y))
            x[j:j + len(y)] += y
        return x
    return norm(seamless(wide(side, d)), .6)


@sound("loop_wind")
def wind(i):
    d = 19.5
    n = int(SR * d)

    def side(s):
        r = np.random.default_rng(170 + s)
        x = np.zeros(n)
        for c, w in ((210, 1.0), (430, .55), (900, .20), (2600, .05)):
            slow = np.convolve(np.pad(r.uniform(0, 1, 16), 2, "wrap"), [.25, .5, .25], "same")[2:-2]
            g = np.interp(np.linspace(0, 15, n), np.arange(16), slow) ** 1.6
            b = band(r.standard_normal(n), c * .6, c * 1.5)
            x += b / np.std(b) * w * g
        return x
    return norm(seamless(wide(side, d), 2.5), .55)


@sound("loop_crickets")
def crickets(i):
    d = 13.0
    n = int(SR * d)

    def side(s):
        r = np.random.default_rng(180 + s)
        x = np.zeros(n)
        for f, every, v in ((4300 + 90 * s, .62, .16), (3850 - 60 * s, .93, .09), (4900 + 50 * s, 1.31, .05)):
            t = r.random() * every
            while t < d - .3:
                for k in range(4):
                    y = tone(f, f, .022, .5, .006, v=v * (.6 + .13 * k)) * np.sin(np.pi * np.linspace(0, 1, int(SR * .022))) ** 1
                    j = int((t + k * .034) * SR)
                    x[j:j + len(y)] += y
                t += every * r.uniform(.94, 1.08)
        return x
    return norm(seamless(S.reverb(wide(side, d), .8, .25, 7000)[:n]), .35)


@sound("loop_lake")
def lake(i):
    d = 10.5
    n = int(SR * d)
    r = np.random.default_rng(190)
    x = band(r.standard_normal(n), 250, 1600) / .2 * .03 * (.4 + .6 * np.sin(TAU * np.arange(n) / SR * .19) ** 2)
    for _ in range(46):
        f = r.uniform(260, 800)
        y = tone(f, f * r.uniform(1.3, 2.0), .13, .032, .006, v=r.uniform(.05, .28))
        j = r.integers(0, n - len(y))
        x[j:j + len(y)] += y
    return norm(seamless(x), .5)


@sound("loop_sea")
def sea(i):
    """Waves: a long hush that gathers, breaks and draws back over the sand."""
    d = 21.5
    n = int(SR * d)
    t = np.arange(n) / SR
    r = np.random.default_rng(310)
    low, mid, hiss = band(r.standard_normal(n), 60, 420), band(r.standard_normal(n), 400, 2200), band(r.standard_normal(n), 2200, 8000)
    x = low / low.std() * .05
    for at, v in ((1.0, .8), (6.2, 1.0), (11.0, .7), (15.6, .95)):
        q = t - at
        up = 1 / (1 + np.exp(-q * 2.6 + 2.5))
        brk = up * np.exp(-np.clip(q - 1.5, 0, None) / 1.1)
        back = up * np.exp(-np.clip(q - 2.2, 0, None) / 1.9)
        x += v * (low / low.std() * .10 * brk + mid / mid.std() * .11 * brk + hiss / hiss.std() * .045 * back)
    return norm(seamless(x), .5)


@sound("loop_cave")
def cave(i):
    """Deep quiet: a breath of air, and drops falling into water a long way off."""
    d = 17.5
    n = int(SR * d)
    r = np.random.default_rng(320)
    x = np.zeros(n)
    for _ in range(11):
        f = r.uniform(700, 1500)
        y = tone(f, f * r.uniform(1.25, 1.6), .22, .05, .003, v=r.uniform(.25, .8))
        j = r.integers(0, n - len(y) - SR)
        x[j:j + len(y)] += y
    x = S.reverb(np.stack([x, x], 1), 2.6, .5, 4200, .03)[:n, 0]
    b = band(r.standard_normal(len(x)), 70, 260)
    return norm(seamless(x + b / b.std() * .012), .5)


@takes("gull", 3)
def gull(i):
    r = np.random.default_rng(330 + i)
    out = []
    at = 0.0
    for k in range((3, 2, 4)[i]):
        ln = r.uniform(.26, .36) if k else .46
        f = r.uniform(1000, 1120)
        out.append((at, throat([(0, f * .80), (.22, f * 1.22), (.6, f), (1, f * .72)], [(1900, 420, 1), (3300, 600, .5)], ln, [(0, 0), (.08, 1), (.7, .8), (1, 0)], .05, .4, .7, 331 + i + k) * (.9 if k else 1.0)))
        at += ln + r.uniform(.03, .09)
    return air(place(out, at + .6), 1.2, .26)


@takes("pick", 3)
def pick(i):
    """Steel on stone: a bright ring, a knock and a few crumbs."""
    r = np.random.default_rng(340 + i)
    f = (2350, 2600, 2480)[i]
    ring = S._partials(f, .05, .28, [(1, 1, .07), (1.51, .5, .05), (2.37, .3, .03)], .0008, .05) * .32
    x = [(0, puff(.10, 900, 5200, .001, .018, 1.3)), (0, tone(310, 150, .14, .035, .001, (1, .4), .8)), (0, ring)]
    x += [(.05 + r.uniform(0, .22), puff(.04, 1500, 6000, .001, .008, r.uniform(.1, .3))) for _ in range(6)]
    return air(place(x, .8), 1.0, .2)


@takes("rock_break", 2)
def rock_break(i):
    r = np.random.default_rng(350 + i)
    x = [(0, puff(.3, 120, 1600, .001, .06, 1.5)), (0, tone(170, 70, .3, .08, .001, (1, .5), 1.0))]
    x += [(.02 + abs(r.normal(0, .17)), puff(.08, r.uniform(300, 900), r.uniform(2200, 5200), .001, .014, r.uniform(.2, .7))) for _ in range(20)]
    return air(place(x, 1.1), 1.1, .2)


@sound("crystal")
def crystal(i):
    notes = (1318.5, 1568, 1975.5, 2637, 3136)
    x = [(k * .075, S._partials(f, .05, .9, [(1, 1, .35), (2.0, .35, .2), (3.01, .18, .1)], .001, .05) * .5) for k, f in enumerate(notes)]
    return air(place(x, 1.9), 1.6, .3)


@sound("loop_fire")
def fire(i):
    d = 10.5
    n = int(SR * d)
    r = np.random.default_rng(200)
    x = band(r.standard_normal(n), 60, 420) * .30 * (.7 + .3 * np.interp(np.arange(n), np.linspace(0, n, 60), r.random(60)))
    for _ in range(130):
        y = puff(.03, 900, 7000, .0004, r.uniform(.001, .006), r.uniform(.05, .8) ** 2)
        j = r.integers(0, n - len(y))
        x[j:j + len(y)] += y
    return norm(seamless(x), .6)


# ================================================================ the seasonal events
@sound("rocket")
def rocket(i):
    n = int(SR * 1.3)
    t = np.arange(n) / SR
    f = curve([(0, 700), (.3, 1300), (1, 2300)], n)
    wh = (np.sin(TAU * np.cumsum(f * (1 + .02 * np.sin(TAU * 23 * t))) / SR) * .35 + band(noise(n), 900, 6000) * .9) * curve([(0, 0), (.06, .8), (.6, .45), (1, 0)], n)
    return air(place([(0, puff(.10, 500, 5000, .002, .02, .7)), (.03, wh)], 1.4), 1.0, .2)


@takes("boom", 3)
def boom(i):
    f = (58, 50, 66)[i]
    return S.reverb(np.stack([place([(0, tone(f * 2.2, f * .7, .8, .16, harm=(1, .4, .2), v=1.2)), (0, puff(.5, 90, 1500, .002, .07, 1.0)), (.02, puff(.9, 300, 3000, .03, .20, .22))], 1.6)] * 2, 1), 2.6, .42, 2600, .03)[:, 0]


@takes("crackle", 2)
def crackle(i):
    r = np.random.default_rng(210 + i)
    x = [(.08 + 1.3 * r.random() ** .8, puff(.03, 1500, 9000, .0004, r.uniform(.002, .006), r.uniform(.15, .8))) for _ in range(110)]
    return air(place(x, 1.7), 1.6, .3)


@takes("carve", 2)
def carve(i):
    r = np.random.default_rng(220 + i)
    saw = [(k * .16 + .01 * r.random(), puff(.14, 350 + 90 * (k % 2), 2600, .03, .045, .6 + .3 * (k % 2))) for k in range(5)]
    return place(saw + [(.86, tone(260, 150, .16, .03, harm=(1, .4), v=.8)), (.86, puff(.08, 300, 2000, .002, .02, .6))], 1.1)


@takes("roll", 2)
def roll(i):
    r = np.random.default_rng(230 + i)
    x = [(.045 * k + .012 * r.random(), puff(.06, 700, 3600, .006, .014, .3 + .6 * np.sin(np.pi * k / 19))) for k in range(20)]
    return place(x + [(.92, tone(130, 70, .2, .05, v=.9)), (.92, puff(.14, 400, 2500, .004, .03, .7))], 1.2)


@sound("bong")
def bong(i):
    b = lambda v: S._partials(262, 1.6, v, [(1, 1, .9), (2.0, .55, .6), (2.76, .35, .35), (5.4, .2, .12)], .002, .5)
    return air(place([(0, b(.8)), (.95, b(.65))], 2.8), 1.6, .25)


@sound("piano")
def piano(i):
    # sixteen bars' worth of cheer in seven seconds: a little waltz
    hz = lambda n: 440 * 2 ** ((n - 69) / 12)
    b = .27
    out = []
    for k, (lo, ch) in enumerate([(48, (64, 67)), (45, (60, 64)), (50, (62, 65)), (43, (59, 65)), (48, (64, 67)), (53, (57, 60)), (43, (59, 65)), (48, (60, 64))]):
        out.append((k * 3 * b, S.piano(hz(lo), 1.0, .42)))
        for j in (1, 2):
            for n in ch:
                out.append(((k * 3 + j) * b, S.piano(hz(n), .45, .22)))
    for t, n, d in [(0, 76, 2), (2, 79, 1), (3, 84, 3), (6, 81, 1), (7, 79, 1), (8, 77, 1), (9, 74, 3), (12, 76, 2), (14, 79, 1), (15, 77, 1), (16, 76, 1), (17, 74, 1), (18, 71, 2), (20, 74, 1), (21, 72, 3)]:
        out.append((t * b, S.piano(hz(n), d * b + .4, .6)))
    return air(place(out, 24 * b + 1.2), 1.4, .18)


@sound("bells")
def bells(i):
    r = np.random.default_rng(240)
    x = [(k * .16 + (.05 if k % 2 else 0), S._partials(r.uniform(2900, 3300), .05, .30, [(1, 1, .06), (1.48, .6, .04), (2.3, .3, .02)], .0008, .05) * (.9 if k % 2 == 0 else .55)) for k in range(9)]
    return air(place(x, 1.9), 1.0, .2)


# how loud each family sits, before the game's own mixing
LEVEL = {"whistle": -26, "neigh": -25, "snort": -28, "hoof": -29, "rocket": -27, "boom": -20, "crackle": -27, "carve": -24, "roll": -25, "bells": -27, "step": -30, "tap": -27, "tool": -26, "open": -27, "close": -28, "toast": -27, "nope": -25, "paper": -28, "peep": -26, "pant": -28, "loop_wind": -30, "loop_crickets": -32, "loop_rain": -27, "loop_lake": -30, "loop_sea": -27, "loop_cave": -33, "gull": -30, "pick": -24, "rock": -22, "crystal": -25, "loop_fire": -31,
         "bird": -26, "cuckoo": -30, "bong": -27, "piano": -22, "owl": -28, "frog": -27, "bee": -29, "talk": -25, "loop_engine": -26, "thunder": -30, "hearts": -25, "seeds": -27}

if __name__ == "__main__":
    out = sys.argv[1]
    os.makedirs(out, exist_ok=True)
    for name in sys.argv[2:] or SOUNDS:
        f, i = SOUNDS[name]
        S.rng = np.random.default_rng(zlib.crc32(name.encode()))   # the same sound every time it is made
        x = f(i)
        if not name.startswith("loop_"):
            m = min(len(x) // 4, int(SR * .02))
            x[-m:] *= np.linspace(1, 0, m)
        fam = name if name in LEVEL else name.split("_")[0]
        x = x * 10 ** ((LEVEL.get(fam, -22) - S.loud(x)) / 20)
        pk = np.abs(x).max()
        if pk > .92:
            x *= .92 / pk
        S.write(os.path.join(out, name + ".ogg"), x, q=4 if not name.startswith("loop_") else 3)
        print("%-14s %5.2fs loud %.1f peak %.2f%s" % (name, len(x) / SR, S.loud(x), np.abs(x).max(), " NAN" if np.isnan(x).any() else ""), flush=True)
