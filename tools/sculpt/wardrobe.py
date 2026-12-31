"""The farmer and everything they can wear. python3 tools/sculpt/wardrobe.py OUTDIR [name ...]

Each hairstyle, hat, outfit and extra is its own little model, all sculpted round the same
body, so scripts/folk.gd can mix them freely. Bake them with bake.gd like everyone else.
"""
import os
import sys
import numpy as np
import people
from people import Folk, H, straw_hat, peter_pan
from sdf import *

HAT_C, HAT_TILT = H + [0, .105, -.015], -.10


class Piece(Folk):
    """Sculpted with everything around it (for the soft shadows), but only its own parts are kept."""

    def __init__(self, name):
        super().__init__(name, seed=3)
        self.mine = 0

    def around(self, *fs):
        for f in fs:
            f(self)
        self.mine = len(self.parts)
        return self

    def bake(self, out):
        up = un(*[p["f"] for p in self.parts if p["node"] == "head"])
        low = un(*[p["f"] for p in self.parts if p["node"] != "head"])
        w_body = lambda P: np.minimum(low(P), up(P + people.DROP))
        w_head = lambda P: np.minimum(up(P), low(P - people.DROP))
        res = []
        for p in self.parts[self.mine:]:
            v, n, t = mesh(p["f"], p["lo"], p["hi"], p["cell"], p["keep"])
            hd = p["node"] == "head"
            ao = occlusion(w_head if hd else w_body, v, n)
            g = p["paint"](v) if p["paint"] else np.zeros(len(v))
            c = np.stack([ao, np.clip(g, 0, 1), np.zeros(len(v)), np.ones(len(v))], 1)
            piv = people.PIV[p["node"]]
            res.append(dict(name=p["name"], node=p["node"], slot=p["slot"], piv=piv - (people.DROP if hd else 0), v=v - piv, n=n, c=c, t=t))
        save(os.path.join(out, self.name + ".bin"), res)
        print(self.name, "triangles:", sum(len(r["t"]) for r in res), flush=True)


def skin(F):
    F.base()


def torso(F):
    F.top("top", y0=.60)


# ================================================================ hair
SIDES = [
    ([(.17, .12, .12), (.232, .02, .115), (.226, -.10, .115)], .030, .034, .007),
    ([(-.17, .12, .12), (-.232, .02, .115), (-.226, -.10, .115)], .030, .034, .007),
    ([(.20, .08, .02), (.262, .035, .055), (.262, -.045, .068)], .030, .030, .007),
    ([(-.20, .08, .02), (-.262, .035, .055), (-.262, -.045, .068)], .030, .030, .007)]
SWEPT = [
    ([(-.02, .125, .215), (-.085, .092, .245), (-.170, .040, .215)], .030, .036, .008),
    ([(.00, .125, .22), (-.035, .098, .258), (-.105, .056, .252)], .030, .036, .007),
    ([(.02, .125, .22), (.025, .098, .262), (-.026, .062, .274)], .030, .034, .006),
    ([(.04, .125, .215), (.090, .094, .248), (.058, .056, .267)], .030, .034, .006),
    ([(.06, .12, .205), (.15, .090, .220), (.160, .036, .222)], .030, .036, .007)]
PARTED = [
    ([(.07, .22, .14), (-.03, .185, .235), (-.12, .11, .245), (-.205, .035, .17)], .032, .046, .008),
    ([(.07, .22, .14), (.0, .16, .258), (-.07, .085, .268)], .030, .040, .007),
    ([(.08, .22, .13), (.15, .15, .205), (.205, .055, .165)], .030, .040, .008)]


def tousled(F):
    nape = F.fringe([([(x, -.02, -.19), (x * 1.15, -.13, -.225), (x * 1.3, -.215 + abs(x) * .3, -.20 + abs(x) * .25)], .046, .044, .009) for x in (-.17, -.115, -.058, 0, .058, .115, .17)])
    F.hair(su(.014, F.cap(front=.10, low=-.085), F.fringe(SWEPT + SIDES), nape))


def crop(F):
    """Short back and sides with a soft quiff."""
    quiff = F.fringe([
        ([(-.13, .10, .215), (-.09, .205, .205), (.03, .262, .13), (.13, .235, .02)], .034, .040, .050),
        ([(-.17, .085, .18), (-.15, .185, .16), (-.05, .262, .08), (.05, .262, -.03)], .032, .036, .050),
        ([(-.06, .125, .235), (.0, .205, .215), (.10, .235, .14), (.17, .185, .04)], .032, .036, .048),
        ([(.03, .125, .235), (.085, .175, .215), (.16, .17, .14), (.21, .11, .06)], .030, .032, .040)], .016)
    F.hair(su(.02, F.cap(front=.115, low=-.045, strands=36, depth=.0035), quiff, F.fringe([
        ([(s * .20, .08, .07), (s * .247, .01, .075), (s * .246, -.06, .075)], .028, .026, .010) for s in (-1, 1)])))


def bob(F):
    """A chin-length bob, curled under, with a full straight fringe."""
    fr = F.fringe([([(x * .8, .20, .13), (x * 1.0, .135, .262 - abs(x) * .42), (x * 1.04, .055, .266 - abs(x) * .42)], .034, .038, .016) for x in (-.18, -.125, -.075, -.025, .025, .075, .125, .18)])
    ring = []
    for a in np.linspace(.27 * np.pi, 1.73 * np.pi, 17):
        s, c = np.sin(a), np.cos(a)
        ring.append(([(s * .235, .05, c * .225 - .02), (s * .272, -.07, c * .262 - .02), (s * .268, -.17, c * .258 - .02), (s * .222, -.225, c * .215 - .02)], .046, .050, .022))
    F.hair(su(.016, F.cap(front=.12, low=-.12, strands=34, depth=.0035), fr, F.fringe(ring, .010), F.fringe(SIDES[2:] + [([(s * .16, .16, .15), (s * .225, .08, .135), (s * .238, -.04, .115)], .040, .042, .030) for s in (-1, 1)])))


def waves(F):
    """Long loose waves down the back."""
    back = []
    for k, x in enumerate((-.20, -.145, -.09, -.03, .03, .09, .145, .20)):
        w = .018 * (1 if k % 2 else -1)
        back.append(([(x, .02, -.19 + abs(x) * .35), (x * 1.18 + w, -.12, -.232 + abs(x) * .45), (x * 1.22 - w, -.25, -.225 + abs(x) * .30), (x * 1.18 + w, -.37, -.235 + abs(x) * .25), (x * 1.0, -.48 + abs(x) * .3, -.205 + abs(x) * .2)], .050, .052, .012))
    front = [([(s * .19, .10, .11), (s * .250, -.02, .108), (s * .232, -.13, .118), (s * .250, -.215, .085)], .030, .032, .009) for s in (-1, 1)]
    F.hair(su(.014, F.cap(front=.14, low=-.10, strands=28), F.fringe(PARTED + front), F.fringe(back, .010)), lo=(-.36, .90, -.42))


def ponytail(F):
    side = [([(s * .19, .09, .10), (s * .247, -.01, .105), (s * .236, -.105, .12), (s * .212, -.17, .135)], .028, .026, .006) for s in (-1, 1)]
    tail = su(.012, *[lock([H + A(p, float) for p in [(x * .3, .10, -.24), (x, .115, -.34), (x * 1.5, -.03, -.40 + abs(x) * .4), (x * 1.3, -.20, -.375 + abs(x) * .3), (x * .4 + .02, -.335 + abs(x) * .5, -.41)]], .035, .012, .062) for x in (-.055, 0, .055)])
    F.hair(su(.014, F.cap(front=.14, low=-.07, crown=(0, .19, -.17)), F.fringe(PARTED + side), tail), lo=(-.36, 1.02, -.56))
    F.add("tie", "head", "band", tor(H + [0, .108, -.283], .036, .017, rot(np.pi / 2 - .1, 0, 0)), H + [-.08, .03, -.34], H + [.08, .19, -.22], .0085)


def braids(F):
    """Two plump plaits over the shoulders."""
    part = F.fringe([
        ([(0, .235, .13), (s * .085, .17, .225), (s * .185, .05, .195), (s * .240, -.06, .10)], .026, .044, .018) for s in (-1, 1)] + [
        ([(0, .25, .09), (s * .12, .20, .15), (s * .225, .07, .10), (s * .25, -.05, .03)], .026, .044, .020) for s in (-1, 1)])
    nape = F.fringe([([(s * x, -.02, -.20), (s * (x + .05), -.13, -.19), (s * .215, -.17, -.05)], .055, .055, .045) for x in (.02, .09, .15) for s in (-1, 1)], .02)
    P = [A(p, float) for p in [(.222, -.16, -.03), (.262, -.215, .05), (.245, -.30, .115), (.215, -.42, .150)]]
    pl = mir(su(.01, braid([H + p for p in P], .050, 9, .72), lock([H + P[-1] + [0, -.012, 0], H + P[-1] + [.004, -.045, .004], H + P[-1] + [-.006, -.075, 0]], .022, .006, .032)))
    F.hair(su(.014, F.cap(front=.15, low=-.10, strands=36, depth=.0035), part, nape))
    F.hair(pl, lo=(-.36, .92, -.14), hi=(.36, 1.36, .26), cell=.0088, name="plaits")
    F.add("ties", "head", "band", mir(tor(H + P[-1] + [0, -.004, 0], .024, .012)), H + [-.27, -.46, .09], H + [.27, -.39, .21], .0072)


def curls(F):
    """A big soft cloud of curls."""
    r = np.random.default_rng(12)
    c = H + A([0, .055, -.045])
    b = []
    for k in range(150):
        y = 1 - 2 * (k + .5) / 150
        a = k * 2.39996
        d = A([np.sin(a) * np.sqrt(1 - y * y), y, np.cos(a) * np.sqrt(1 - y * y)])
        p = c + d * A([.285, .265, .265]) + r.uniform(-.008, .008, 3)
        q = p - H
        # leave the face clear
        if (q[2] > .06 and q[1] < .150 - abs(q[0]) * .35 and abs(q[0]) < .235) or q[1] < -.20:
            continue
        s = r.uniform(.052, .064)
        b.append(ell(p, (s, s, s)))
    f = su(.022, F.cap(front=.12, low=-.10, depth=0), *b)
    f = disp(f, lambda P: .0045 * np.sin(P[:, 0] * 95 + 2 * np.sin(P[:, 1] * 45)) * np.sin(P[:, 1] * 90 + P[:, 2] * 50))
    F.hair(f, lo=(-.42, 1.18, -.46), hi=(.42, 1.90, .36), cell=.0115)


def buns(F):
    """Two little space buns and wispy bits at the temples."""
    fr = F.fringe([
        ([(0, .235, .13), (s * .05, .195, .222), (s * .10, .125, .245), (s * .160, .082, .222)], .028, .036, .010) for s in (-1, 1)] + [
        ([(s * .06, .23, .12), (s * .15, .165, .190), (s * .220, .07, .14)], .030, .038, .010) for s in (-1, 1)] + [
        ([(s * .19, .10, .11), (s * .246, -.02, .112), (s * .222, -.115, .125), (s * .238, -.165, .11)], .026, .022, .006) for s in (-1, 1)])
    c = H + A([.165, .235, -.055])

    def swirl(P):
        q = np.stack([np.abs(P[:, 0]), P[:, 1], P[:, 2]], 1) - c
        return .0035 * np.sin(np.arctan2(q[:, 2], q[:, 0]) * 2 + q[:, 1] * 85)
    bun = disp(mir(ell(c, (.090, .086, .090))), swirl)
    F.hair(su(.014, F.cap(front=.15, low=-.075, strands=30), fr, bun))
    F.add("ties", "head", "band", mir(tor(H + [.133, .185, -.045], .062, .013, rot(0, 0, -.62))), H + [-.24, .08, -.15], H + [.24, .27, .06], .0082)


# ================================================================ hats
def _hat_space(c=HAT_C, tilt=HAT_TILT):
    R = rot(tilt, 0, 0)
    return lambda P: (P - c) @ R


def h_straw(F):
    straw_hat(F)
    # a daisy tucked in the ribbon
    R = rot(HAT_TILT, 0, 0)
    a = .62
    at = HAT_C + R @ A([np.sin(a) * .287, .056, np.cos(a) * .287])
    N = R @ rot(0, a, 0)
    pet = [ell(at + N @ A([np.cos(t) * .026, np.sin(t) * .026, .004]), (.019, .0125, .007), N @ rot(0, 0, t)) for t in np.arange(8) * np.pi / 4]
    F.add("daisy", "head", "petal", un(*pet), at - .06, at + .06, .0055)
    F.add("eye", "head", "yolk", ell(at + N @ A([0, 0, .009]), (.0135, .0135, .009), N), at - .035, at + .035, .0048)


def h_western(F):
    L = _hat_space()

    def wave(q):
        r = np.hypot(q[:, 0], q[:, 2])
        a = np.arctan2(q[:, 0], q[:, 2])
        return np.clip((r - .25) / .16, 0, 1.3) ** 1.7 * (.085 * np.sin(a) ** 2 - .030 * np.cos(a) ** 2)

    def brim(P):
        q = L(P)
        q[:, 1] -= wave(q)
        dx = np.hypot(q[:, 0], q[:, 2] * .94) - .392
        dy = np.abs(q[:, 1]) - .001
        return (np.minimum(np.maximum(dx, dy), 0) + np.hypot(np.maximum(dx, 0), np.maximum(dy, 0)) - .010) * .8
    crown = sd(.05, cone((0, 0, 0), -.01, .235, .277, .205, r=.075), ell((0, .262, -.01), (.050, .052, .17)), mir(ell((.165, .215, .13), (.055, .07, .09), rot(0, -.5, 0))))
    F.add("hat", "head", "felt", su(.03, brim, lambda P: crown(L(P))), (-.46, 1.44, -.48), (.46, 1.86, .46), .0125)
    F.add("band", "head", "band", lambda P: np.maximum(cone((0, 0, 0), -.02, .3, .285, .197, r=.004)(L(P)), np.abs(L(P)[:, 1] - .040) - .017) - .004, (-.31, 1.5, -.33), (.31, 1.68, .31), .0095)
    q = HAT_C + rot(HAT_TILT, 0, 0) @ A([0, .040, .283])
    F.add("buckle", "head", "brass", sd(.004, rbox(q, (.026, .021, .005), .004, rot(HAT_TILT - .2, 0, 0)), rbox(q + [0, 0, .004], (.014, .010, .012), .002, rot(HAT_TILT - .2, 0, 0))), q - .05, q + .05, .005)


def _dome(q, h=.215, r=.283):
    return np.maximum(ell((0, .0, 0), (r, h, r))(q), -q[:, 1])


def h_cap(F):
    c, tilt = H + A([0, .108, -.018]), -.12
    L = _hat_space(c, tilt)

    def dome(P):
        q = L(P)
        a = np.arctan2(q[:, 0], q[:, 2])
        seam = .0035 * np.exp(-(np.abs(np.sin(a * 3)) / .10) ** 2) * np.clip(np.hypot(q[:, 0], q[:, 2]) * 9, 0, 1)
        return _dome(q) + seam
    F.add("cap", "head", "hat", dome, (-.32, 1.5, -.34), (.32, 1.84, .32), .0112)

    def visor(P):
        q = L(P)
        y = q[:, 1] - .012 + .55 * q[:, 0] ** 2 + np.clip(q[:, 2] - .24, 0, 1) * .22
        plan = np.hypot(q[:, 0] / 1.0, (q[:, 2] - .235) / .92) - .195
        d = np.maximum(plan, np.abs(y) - .0065) - .003
        return np.maximum(d, .235 - np.hypot(q[:, 0], q[:, 2])) * .85
    F.add("visor", "head", "band", visor, (-.26, 1.46, .10), (.26, 1.64, .47), .0085)
    F.add("button", "head", "band", ell(c + rot(tilt, 0, 0) @ A([0, .216, 0]), (.022, .012, .022)), (-.05, 1.74, -.1), (.05, 1.84, .06), .007)
    # a little sprout badge on the front
    n = c + rot(tilt, 0, 0) @ A([0, .098, .252])
    R = rot(tilt - .42, 0, 0)
    F.add("badge", "head", "petal", ell(n, (.046, .046, .011), R), n - .07, n + .07, .0062)
    leaf = un(ell(n + R @ A([.017, .012, .010]), (.019, .010, .006), R @ rot(0, 0, .6)), ell(n + R @ A([-.017, .012, .010]), (.019, .010, .006), R @ rot(0, 0, -.6)), rc(n + R @ A([0, -.024, .010]), n + R @ A([0, .006, .011]), .0045, .0045))
    F.add("sprout", "head", "leaf", leaf, n - .05, n + .05, .0045)


def h_scarf(F):
    """A spotted headscarf, knotted at the nape."""
    c, tilt = H + A([0, .118, 0.]), -.42
    L = _hat_space(c, tilt)
    sk = off(su(.1, ell(H + [0, .03, -.018], (.25, .243, .243)), ell(H + [0, -.07, -.05], (.215, .17, .185))), .040)
    folds = lambda P: .003 * np.cos(L(P)[:, 0] * 60) * np.clip(-L(P)[:, 2] * 5, 0, 1)
    f = si(.012, disp(sk, folds), lambda P: -L(P)[:, 1])
    hem = lambda P: np.maximum(sk(P) - .006, np.abs(L(P)[:, 1] - .012) - .011) - .003
    R = rot(tilt, 0, 0)
    k = c + R @ A([0, .014, -.295])
    knot = su(.010, ell(k, (.030, .026, .024)), mir(rc(k + [.012, -.008, -.004], k + [.062, -.115, -.030], .012, .027)))
    F.add("scarf", "head", "hatdot", su(.008, f, hem, knot), (-.34, 1.24, -.42), (.34, 1.82, .32), .0112)


def h_beanie(F):
    c, tilt = H + A([0, .092, -.018]), -.14
    L = _hat_space(c, tilt)
    rib = lambda q, n, d: d * np.cos(np.arctan2(q[:, 0], q[:, 2]) * n) * np.clip(np.hypot(q[:, 0], q[:, 2]) * 8, 0, 1)

    def dome(P):
        q = L(P)
        return ell((0, .02, -.01), (.280, .235, .280))(q) + rib(q, 30, .0045)

    def cuff(P):
        q = L(P)
        d = np.hypot(np.maximum(np.abs(q[:, 1] - .032) - .024, 0), np.hypot(q[:, 0], q[:, 2]) - .278) - .020
        return d + rib(q, 40, .004)
    cut = lambda P: -L(P)[:, 1] + .01
    F.add("beanie", "head", "knit", si(.01, dome, cut), (-.33, 1.46, -.35), (.33, 1.86, .33), .0112)
    F.add("cuff", "head", "band", cuff, (-.33, 1.46, -.35), (.33, 1.68, .33), .0108)
    p = c + rot(tilt, 0, 0) @ A([0, .275, -.01])
    r = np.random.default_rng(4)
    tufts = []
    for k in range(60):
        y = 1 - 2 * (k + .5) / 60
        a = k * 2.39996
        d = A([np.sin(a) * np.sqrt(1 - y * y), y, np.cos(a) * np.sqrt(1 - y * y)])
        tufts.append(ell(p + d * .056, (.017, .017, .017)))
    F.add("pompom", "head", "petal", su(.006, ell(p, (.060, .060, .060)), *tufts), p - .10, p + .10, .0095)


def h_flowers(F):
    """A crown of garden flowers."""
    c, tilt = H + A([0, .150, -.02]), -.16
    R = rot(tilt, 0, 0)
    r0 = .292
    F.add("vine", "head", "leaf", disp(tor(c, r0, .012, R), lambda P: .003 * np.sin(np.arctan2(P[:, 0], P[:, 2] + .02) * 44)), (-.34, 1.5, -.36), (.34, 1.74, .32), .0098)
    slots = ["bloom_a", "petal", "bloom_b", "bloom_c"]
    blooms, eyes, leaves = {k: [] for k in slots}, [], []
    n = 13
    for k in range(n):
        a = k * 2 * np.pi / n
        big = 1.18 if k in (0, 1, n - 1) else (1.0 if k % 2 else .84)
        N = R @ rot(0, a, 0) @ rot(-.35, 0, 0)
        at = c + R @ A([np.sin(a) * (r0 + .010), .008, np.cos(a) * (r0 + .010)])
        for t in np.arange(5) * 2 * np.pi / 5 + k:
            blooms[slots[k % 4]].append(ell(at + N @ (A([np.cos(t) * .027, np.sin(t) * .027, .006]) * big), A([.023, .019, .009]) * big, N @ rot(0, 0, t)))
        eyes.append(ell(at + N @ (A([0, 0, .013]) * big), A([.0125, .0125, .010]) * big, N))
        b = a + np.pi / n
        M = R @ rot(0, b, 0)
        lt = c + R @ A([np.sin(b) * (r0 + .006), 0, np.cos(b) * (r0 + .006)])
        for s in (-1, 1):
            leaves.append(ell(lt + M @ A([0, s * .020, .004]), (.013, .026, .007), M @ rot(0, 0, s * -.5)))
    box = dict(lo=(-.37, 1.49, -.39), hi=(.37, 1.76, .36))
    for s in slots:
        F.add(s, "head", s, un(*blooms[s]), box["lo"], box["hi"], .0068, keep=.4)
    F.add("eyes", "head", "yolk", un(*eyes), box["lo"], box["hi"], .0062, keep=.5)
    F.add("leaves", "head", "leaf", un(*leaves), box["lo"], box["hi"], .0068, keep=.4)


# ================================================================ outfits

# ---------------- keepsakes from the seasonal events
def _headband(F, slot):
    """An alice band over the hair; returns (its middle, a function from angle to a point on it)."""
    c = H + A([0, .035, -.035])
    R = rot(-.10, 0, 0)
    pts = [c + R @ A([np.sin(a) * .280, np.cos(a) * .270, 0]) for a in np.linspace(-1.75, 1.75, 23)]
    F.add("band", "head", slot, un(*[rc(p, q, .0125, .0125) for p, q in zip(pts, pts[1:])]), (-.34, 1.44, -.16), (.34, 1.92, .12), .0088)
    return lambda a, r=.274: c + R @ A([np.sin(a) * r, np.cos(a) * r, 0])


def h_bunny(F):
    """Soft bunny ears, one with a flop."""
    at = _headband(F, "band")
    up = [at(-.36), at(-.40) + [-.030, .10, -.004], at(-.42) + [-.055, .21, -.014], at(-.42) + [-.062, .295, -.022]]
    fl = [at(.36), at(.40) + [.030, .10, -.004], at(.42) + [.072, .185, .010], at(.42) + [.155, .165, .045]]
    outer, inner = [], []
    for pts, fw in ((up, A([0, .02, 1])), (fl, A([.12, .30, 1]))):
        pts = spline(A(pts), 6)
        n = len(pts)
        w = [.040 + .022 * np.sin(np.pi * min(i / (n - 1) * 1.05, 1)) for i in range(n)]
        w[-1] = .034
        outer.append(su(.012, *[ell(p, (a, a, .026), rot(0, 0, 0)) for p, a in zip(pts, w)]))
        fw = fw / np.linalg.norm(fw)
        inner.append(su(.010, *[ell(p + fw * .021, (a * .58, a * .58, .017)) for p, a in list(zip(pts, w))[2:-1]]))
    F.add("ears", "head", "petal", un(*outer), (-.46, 1.70, -.18), (.60, 2.32, .20), .0105)
    F.add("inner", "head", "bloom_a", un(*inner), (-.46, 1.72, -.16), (.60, 2.30, .22), .0085)


def _star(at, r, R):
    """A plump five-pointed star."""
    tips = [at + R @ (A([np.sin(t), np.cos(t), 0]) * r) for t in np.arange(5) * 2 * np.pi / 5]
    return su(.014, ell(at, (r * .52, r * .52, r * .34), R), *[rc(at, t, r * .30, r * .12) for t in tips])


def h_stars(F):
    """Two bouncing stars on springs, and three little ones along the band."""
    at = _headband(F, "band")
    wires, stars, eyes = [], [], []
    for s in (-1, 1):
        a = at(.42 * s)
        e = a + [.085 * s, .185, .01]
        turns = [a + (e - a) * t + A([np.cos(t * 30) * .011, 0, np.sin(t * 30) * .011]) for t in np.linspace(0, 1, 34)]
        wires += [rc(p, q, .0048, .0048) for p, q in zip(turns, turns[1:])]
        stars.append(_star(e + [.012 * s, .045, 0], .082, rot(0, .12 * s, -.22 * s)))
    for k in (-1, 0, 1):
        eyes.append(_star(at(k * .20) + [0, .006, .012], .030, rot(-.5, 0, -k * .2)))
    F.add("spring", "head", "brass", un(*wires), (-.34, 1.72, -.14), (.34, 2.02, .10), .0062)
    F.add("stars", "head", "yolk", un(*stars), (-.42, 1.90, -.12), (.42, 2.16, .12), .0088)
    F.add("little", "head", "petal", un(*eyes), (-.24, 1.72, -.14), (.24, 1.98, .18), .0062)


def h_party(F):
    """A jaunty spotted paper cone with a ruffle and a pompom."""
    c = H + A([.075, .235, .0])
    R = rot(-.06, 0, -.24)
    L = lambda P: (P - c) @ R
    F.add("cone", "head", "hatdot", (lambda f: lambda P: f(L(P)))(cone((0, 0, 0), .0, .315, .138, .012, r=.008)), (-.16, 1.62, -.24), (.36, 2.06, .24), .0086)
    ruff, tufts = [], []
    for k in range(18):
        a = k * 2 * np.pi / 18
        ruff.append(ell(c + R @ A([np.sin(a) * .139, .012, np.cos(a) * .139]), (.029, .024, .029)))
    F.add("ruffle", "head", "bloom_b", su(.008, *ruff), (-.16, 1.58, -.24), (.36, 1.86, .24), .0086)
    p = c + R @ A([0, .328, 0])
    for k in range(44):
        y = 1 - 2 * (k + .5) / 44
        a = k * 2.39996
        d = A([np.sin(a) * np.sqrt(1 - y * y), y, np.cos(a) * np.sqrt(1 - y * y)])
        tufts.append(ell(p + d * .041, (.014, .014, .014)))
    F.add("pompom", "head", "petal", su(.006, ell(p, (.044, .044, .044)), *tufts), p - .08, p + .08, .0078)


def h_pumpkin(F):
    """A squashy pumpkin with the lid still on."""
    c, tilt = H + A([0, .100, -.018]), -.13
    L = _hat_space(c, tilt)

    def body(P):
        q = L(P)
        a = np.arctan2(q[:, 0], q[:, 2])
        d = ell((0, .070, -.005), (.325, .185, .325))(q)
        return d + .020 * (1 - np.abs(np.sin(a * 5))) ** 2 * np.clip(np.hypot(q[:, 0], q[:, 2]) * 6, 0, 1)
    cut = lambda P: -L(P)[:, 1] + .002
    F.add("body", "head", "pumpkin", si(.02, body, cut), (-.38, 1.44, -.40), (.38, 1.92, .37), .0118)
    R = rot(tilt, 0, 0)
    g = lambda *p: c + R @ A(p)
    st = spline(A([g(0, .235, 0), g(.004, .29, 0), g(.03, .345, .01), g(.075, .365, .02)]), 5)
    F.add("stem", "head", "leaf", su(.012, ell(g(0, .245, 0), (.060, .018, .060), R), *[rc(p, q, .028 - .0009 * i, .028 - .0009 * (i + 1)) for i, (p, q) in enumerate(zip(st, st[1:]))]), g(-.10, .19, -.10), g(.14, .42, .12), .0085)
    curl = [g(.03 + np.cos(t) * .030 + t * .012, .262 + t * .004, .06 + np.sin(t) * .030) for t in np.linspace(0, 9, 36)]
    F.add("curl", "head", "leaf", un(*[rc(p, q, .0052, .0052) for p, q in zip(curl, curl[1:])], ell(g(-.075, .250, .055), (.055, .010, .036), R @ rot(.2, .7, .25))), g(-.18, .18, -.04), g(.22, .34, .16), .0066)


def h_muffs(F):
    """Fluffy earmuffs on a bow of brass."""
    c = H + A([0, .0, -.010])
    pts = [c + A([np.sin(a) * .296, np.cos(a) * .306, -.012]) for a in np.linspace(-1.60, 1.60, 25)]
    F.add("bow", "head", "trim", un(*[rc(p, q, .0135, .0135) for p, q in zip(pts, pts[1:])]), (-.34, 1.42, -.10), (.34, 1.92, .08), .0088)
    r = np.random.default_rng(9)
    puffs = []
    for s in (-1, 1):
        p = c + A([.292 * s, -.010, .0])
        puffs.append(ell(p, (.052, .092, .092)))
        for k in range(46):
            y = 1 - 2 * (k + .5) / 46
            a = k * 2.39996
            d = A([y, np.sin(a) * np.sqrt(1 - y * y), np.cos(a) * np.sqrt(1 - y * y)])
            puffs.append(ell(p + d * A([.050, .090, .090]), (.021, .021, .021)))
    F.add("puffs", "head", "band", su(.008, *puffs), (-.50, 1.28, -.22), (.50, 1.84, .20), .0102)



def neckerchief(F, slot="band"):
    k = su(.02, tor((0, 1.088, .004), .070, .021, rot(.22, 0, 0), sx=1.08), ell((0, 1.052, .088), (.021, .019, .018)), rc((-.006, 1.045, .092), (-.034, 1.0, .122), .012, .022), rc((.006, 1.045, .092), (.036, 1.004, .120), .012, .020))
    F.add("scarf", "body", slot, k, (-.13, .95, -.12), (.13, 1.15, .17), .0085)


def collar(F, slot):
    F.add("collar", "body", slot, mir(rbox((.040, 1.090, .080), (.040, .026, .009), .007, rot(-.5, .42, -.38))), (-.13, 1.02, -.02), (.13, 1.17, .17), .0072)
    F.add("collarback", "body", slot, si(.006, tor((0, 1.092, -.002), .072, .017, None, sx=1.08), lambda P: P[:, 2] - .06), (-.12, 1.05, -.12), (.12, 1.13, .08), .008)


def bib(F, slot, strap_y=.93, pocket=True):
    F.shell("bib", slot, .023, [lambda P: np.abs(P[:, 0]) - (.112 - (P[:, 1] - .78) * .12), lambda P: P[:, 1] - .985, lambda P: .74 - P[:, 1], lambda P: -P[:, 2] + .02], (-.16, .71, 0), (.16, 1.02, .22), .0098, .012)
    F.shell("backbib", slot, .021, [lambda P: np.abs(P[:, 0]) - (.115 - np.maximum(P[:, 1] - .80, 0) * .30), lambda P: P[:, 1] - .96, lambda P: .74 - P[:, 1], lambda P: P[:, 2] + .02], (-.16, .71, -.2), (.16, .99, .01), .0105, .012)
    F.shell("strap", slot, .019, [lambda P: np.abs(np.abs(P[:, 0]) - .080) - .020, lambda P: strap_y - P[:, 1]], (-.13, .90, -.17), (.13, 1.15, .19), .0085, .007)
    if pocket:
        F.shell("pocket", slot, .031, [lambda P: np.abs(P[:, 0]) - .056, lambda P: np.abs(P[:, 1] - .885) - .043, lambda P: -P[:, 2]], (-.08, .82, -.02), (.08, .95, .21), .0085, .01, paint=lambda P: (P[:, 1] > .912) * 1.0)
    F.buttons("brass", [.958], x=.080, d=.027, r=.0135)
    F.buttons("brass", [.958], x=-.080, d=.027, r=.0135)


def overalls(F):
    F.top("top", y0=.775)
    F.sleeves("top", cuff=.007)
    F.trousers("main", waist=.80, cuff=.013, cuff_slot="cuff")
    bib(F, "main")
    neckerchief(F)
    F.boots(.165)


def flannel(F):
    """A checked shirt worn loose over jeans, sleeves rolled."""
    F.top("top", y0=.60, d=.017, neck=.062)
    F.shell("placket", "top", .023, [lambda P: np.abs(P[:, 0]) - .021, lambda P: .605 - P[:, 1], lambda P: P[:, 1] - 1.05, lambda P: -P[:, 2]], (-.05, .57, 0), (.05, 1.08, .24), .0085, .006)
    F.shell("pocket", "top", .025, [lambda P: np.abs(P[:, 0] - .082) - .032, lambda P: np.abs(P[:, 1] - .955) - .034, lambda P: -P[:, 2]], (.03, .90, -.02), (.14, 1.01, .2), .0085, .008)
    f = si(.012, su(.045, rc(people.SH, people.EL, .068, .060), rc(people.EL, people.WR, .060, .052)), lambda P: .795 - P[:, 1])
    F.pair("sleeve", "arm", "top", f, (.08, .77, -.12), (.35, 1.14, .12), .0125)
    F.pair("cuff", "arm", "top", si(.010, rc(people.EL, people.WR, .068, .062), lambda P: np.abs(P[:, 1] - .808) - .022), (.12, .76, -.1), (.35, .86, .11), .0095)
    F.buttons("button", [.66, .74, .82, .90, .98], d=.024, r=.0105)
    collar(F, "top")
    F.trousers("main", waist=.66, cuff=.013, cuff_slot="cuff")
    F.boots(.19)


def jumper(F):
    """A chunky knitted jumper with a striped yoke."""
    F.top("knit", y0=.615, d=.024, neck=.06)
    for y, w in ((.945, .013), (.905, .006)):
        F.shell("stripe", "knit", .027, [lambda P, y=y, w=w: np.abs(P[:, 1] - y) - w, lambda P: np.abs(P[:, 0]) - .19], (-.24, y - .03, -.22), (.24, y + .03, .25), .0095, .004, paint=lambda P: np.ones(len(P)))
    F.shell("welt", "knit", .027, [lambda P: np.abs(P[:, 1] - .635) - .026], (-.27, .59, -.22), (.27, .68, .25), .0112, .010, paint=lambda P: np.ones(len(P)))
    F.sleeves("knit", long=True, puff=.016, cuff=.013, cuff_slot="knit")
    F.add("roll", "body", "knit", tor((0, 1.098, .002), .068, .026, rot(.12, 0, 0), sx=1.08), (-.14, 1.03, -.13), (.14, 1.16, .13), .0095, lambda P: np.ones(len(P)))
    F.trousers("main", waist=.68, cuff=0, r=(.090, .076, .070))
    F.boots(.165)


def dress(F):
    """A pinafore dress with a full skirt, over a puff-sleeved blouse."""
    F.top("top", y0=.70, neck=.085)
    F.sleeves("top", puff=.016, cuff=.004, cuff_slot="trim")
    F.skirt("skirt", hem=.36, r0=.265, folds=11, amp=.015)
    F.shell("waist", "main", .021, [lambda P: np.abs(P[:, 1] - .80) - .024], (-.26, .76, -.22), (.26, .84, .25), .0098, .008)
    bib(F, "main", pocket=False)
    F.legs_bare("sock")
    F.boots(.19)
    peter_pan(F, "trim")
    bow = su(.008, ell((0, 1.030, .124), (.014, .014, .012)), mir(su(.006, ell((.036, 1.034, .122), (.030, .021, .012), rot(0, -.2, .25)), rc((.008, 1.022, .126), (.028, .972, .138), .008, .013))))
    F.add("bow", "body", "band", bow, (-.09, .94, .07), (.09, 1.08, .17), .0068)
    back = su(.01, ell((0, .80, -.150), (.022, .022, .018)), mir(su(.008, ell((.052, .818, -.156), (.046, .029, .017), rot(0, 0, .35)), rc((.012, .79, -.153), (.055, .64, -.200), .011, .020))))
    F.add("sash", "body", "main", back, (-.13, .59, -.27), (.13, .88, -.08), .0085)


def raincoat(F):
    """A roomy raincoat with a hood, and wellies for the puddles."""
    skirt = cone((0, 0, 0), .50, .84, .215, .150, sz=.86, folds=6, amp=.008, r=.014)
    f = su(.05, skirt, si(.014, off(F.torso, .022), lambda P: .74 - P[:, 1], lambda P: P[:, 1] - 1.115))
    f = sd(.01, f, cone((0, 0, 0), .40, .70, .203, .138, sz=.86, folds=6, amp=.008, r=.01), ell((0, 1.13, .03), (.066, .045, .07)))
    F.add("coat", "body", "main", f, (-.29, .47, -.26), (.29, 1.15, .27), .0125)
    line = off(su(.05, skirt, off(F.torso, .022)), .007)
    F.add("placket", "body", "main", si(.006, line, lambda P: np.abs(P[:, 0]) - .024, lambda P: .505 - P[:, 1], lambda P: P[:, 1] - 1.05, lambda P: -P[:, 2]), (-.05, .48, 0), (.05, 1.08, .27), .0085)
    F.add("pockets", "body", "main", si(.008, line, lambda P: np.abs(np.abs(P[:, 0]) - .105) - .040, lambda P: np.abs(P[:, 1] - .67) - .036, lambda P: -P[:, 2]), (-.17, .61, 0), (.17, .73, .27), .0085)
    z = np.linspace(0, .3, 1500)
    bs = []
    for y in (.60, .72, .84, .96):
        P = np.stack([np.zeros(1500), np.full(1500, y), z], 1)
        bs.append(ell((0, y, z[np.argmin(np.abs(line(P)))]), (.014, .014, .008)))
    F.add("toggles", "body", "button", un(*bs), (-.03, .57, .05), (.03, .99, .27), .0058)
    F.sleeves("main", long=True, puff=.014, cuff=.007, cuff_slot="main")
    hood = su(.03, tor((0, 1.082, -.022), .092, .030, rot(-.30, 0, 0), sx=1.10), ell((0, 1.03, -.135), (.095, .075, .045), rot(.25, 0, 0)))
    F.add("hood", "body", "main", hood, (-.18, .93, -.22), (.18, 1.18, .13), .0105)
    F.trousers("legs", waist=.68, cuff=0, r=(.080, .056, .044))
    F.boots(.16, slot="welly")
    shaft = si(.010, su(.035, rc((.095, .09, -.010), (.093, .30, .002), .062, .078), rc((.095, .07, -.012), (.095, .12, -.010), .058, .061)), lambda P: P[:, 1] - .300, lambda P: .05 - P[:, 1])
    shaft = sd(.006, shaft, rc((.093, .27, .002), (.093, .40, .002), .066, .070))
    F.pair("shaft", "leg", "welly", shaft, (-.02, .03, -.11), (.2, .33, .12), .0108)
    F.pair("rim", "leg", "trim", tor((.093, .298, .002), .072, .010), (-.02, .27, -.11), (.2, .33, .11), .0085)


def _shorts(F, slot, y=.40, r=(.096, .092, .092)):
    F.shell("seat", slot, .010, [lambda P: P[:, 1] - .672, lambda P: .56 - P[:, 1]], (-.27, .53, -.22), (.27, .73, .25), .0125, .012)
    HIP, KN = people.HIP, people.KN
    f = si(.010, rc(HIP, KN, r[0], r[1]), lambda P: y - P[:, 1])
    f = sd(.006, f, si(.004, rc(HIP, KN, .066, .064), lambda P: P[:, 1] - y - .05))
    F.pair("short", "leg", slot, f, (-.03, y - .03, -.13), (.22, .74, .13), .0125)
    F.pair("turnup", "leg", "cuff", si(.008, sd(.005, rc(HIP, KN, r[0] + .009, r[1] + .009), rc(HIP, KN, .068, .066)), lambda P: np.abs(P[:, 1] - y - .016) - .018), (-.04, y - .03, -.13), (.23, y + .06, .13), .0095)


def _ankle_socks(F, slot="sock"):
    F.pair("sock", "leg", slot, si(.008, rc((.095, .05, -.010), (.0945, .19, -.004), .052, .053), lambda P: P[:, 1] - .172, lambda P: .035 - P[:, 1]), (.01, .03, -.11), (.19, .22, .10), .0095)


def tee(F):
    """A stripy T-shirt, turned-up shorts and canvas shoes for hot days."""
    F.top("top", y0=.655, d=.014, neck=.070)
    F.shell("hem", "top", .017, [lambda P: np.abs(P[:, 1] - .668) - .013], (-.27, .63, -.22), (.27, .70, .25), .0105, .008)
    F.sleeves("top", puff=.004, cuff=.004)
    F.add("neckband", "body", "band", tor((0, 1.098, .008), .074, .011, rot(.30, 0, 0), sx=1.06), (-.11, 1.05, -.10), (.11, 1.14, .11), .0072)
    F.legs_bare("skin")
    _shorts(F, "main")
    _ankle_socks(F)
    F.shoes("welly", "trim")


def sundress(F):
    """A spotty sundress with ribbon straps."""
    F.shell("chest", "skin", .001, [lambda P: .90 - P[:, 1], lambda P: P[:, 1] - 1.115], (-.24, .87, -.18), (.24, 1.15, .18), .0125, .012)
    F.shell("bodice", "main", .013, [lambda P: .72 - P[:, 1], lambda P: P[:, 1] - .985 + np.clip(-P[:, 2], 0, 1) * .25 - np.abs(np.abs(P[:, 0]) - .062) * -.35], (-.25, .69, -.2), (.25, 1.05, .24), .0115, .010)
    F.skirt("skirt", hem=.345, r0=.285, folds=13, amp=.017)
    F.shell("sash", "band", .021, [lambda P: np.abs(P[:, 1] - .80) - .022], (-.26, .76, -.22), (.26, .84, .25), .0098, .008)
    F.shell("strap", "band", .010, [lambda P: np.abs(np.abs(P[:, 0]) - .074) - .013, lambda P: .955 - P[:, 1]], (-.12, .93, -.17), (.12, 1.14, .19), .0080, .005)
    knots = su(.006, ell((.074, .985, .115), (.012, .012, .011)), ell((.092, .994, .110), (.020, .014, .010), rot(0, .2, .45)), ell((.056, .994, .118), (.020, .014, .010), rot(0, -.2, -.45)))
    F.add("knots", "body", "band", mir(knots), (-.13, .95, .06), (.13, 1.03, .16), .0062)
    back = su(.01, ell((0, .80, -.150), (.022, .022, .018)), mir(su(.008, ell((.056, .82, -.156), (.050, .032, .018), rot(0, 0, .35)), rc((.012, .79, -.153), (.060, .61, -.215), .011, .021))))
    F.add("bow", "body", "band", back, (-.14, .56, -.27), (.14, .89, -.08), .0085)
    F.legs_bare("skin")
    F.shoes("band")


def cardigan(F):
    """A chunky cardigan over a blouse, with a swishy skirt and long socks."""
    F.top("top", y0=.70, d=.008, neck=.062)
    peter_pan(F, "top")
    F.skirt("skirt", hem=.40, r0=.255, folds=14, amp=.013)
    gap = lambda P: np.where(P[:, 2] > -.01, .034 + np.clip(P[:, 1] - .90, 0, 1) * .16 + np.clip(.74 - P[:, 1], 0, 1) * .22 - np.abs(P[:, 0]), -.2)
    F.top("knit", y0=.655, d=.032, neck=.075)
    F.parts[-1]["f"] = si(.010, F.parts[-1]["f"], gap)
    edge = lambda P: np.abs(gap(P) + .012) - .013
    F.shell("band", "knit", .037, [edge, lambda P: .655 - P[:, 1], lambda P: P[:, 1] - 1.07, lambda P: -P[:, 2] - .005], (-.20, .57, -.04), (.20, 1.10, .27), .0092, .007, paint=lambda P: np.ones(len(P)))
    F.shell("welt", "knit", .038, [lambda P: np.abs(P[:, 1] - .672) - .022, gap], (-.28, .57, -.23), (.28, .66, .26), .0108, .010, paint=lambda P: np.ones(len(P)))
    F.shell("pockets", "knit", .038, [lambda P: np.abs(np.abs(P[:, 0]) - .118) - .034, lambda P: np.abs(P[:, 1] - .745) - .034, lambda P: -P[:, 2]], (-.18, .69, 0), (.18, .80, .27), .0092, .009, paint=lambda P: (P[:, 1] > .762) * 1.0)
    F.sleeves("knit", long=True, puff=.016, cuff=.014, cuff_slot="knit")
    F.buttons("button", [.76, .84, .92], x=.060, d=.038, r=.0135)
    F.legs_bare("sock")
    F.boots(.13)


def pyjamas(F):
    """Spotty pyjamas and fluffy slippers. Nobody minds."""
    F.top("main", y0=.60, d=.018, neck=.066)
    F.shell("placket", "main", .024, [lambda P: np.abs(P[:, 0]) - .019, lambda P: .605 - P[:, 1], lambda P: P[:, 1] - 1.05, lambda P: -P[:, 2]], (-.05, .57, 0), (.05, 1.08, .24), .0085, .006)
    F.shell("piping", "trim", .027, [lambda P: np.abs(np.abs(P[:, 0]) - .021) - .0045, lambda P: .605 - P[:, 1], lambda P: P[:, 1] - 1.04, lambda P: -P[:, 2]], (-.05, .57, 0), (.05, 1.07, .25), .0062, .004)
    F.shell("pocket", "main", .026, [lambda P: np.abs(P[:, 0] - .088) - .034, lambda P: np.abs(P[:, 1] - .94) - .036, lambda P: -P[:, 2]], (.03, .88, -.02), (.15, 1.0, .2), .0085, .008)
    F.shell("pocketpipe", "trim", .029, [lambda P: np.abs(P[:, 0] - .088) - .034, lambda P: np.abs(P[:, 1] - .972) - .005, lambda P: -P[:, 2]], (.03, .94, -.02), (.15, 1.0, .2), .0062, .004)
    F.buttons("trim", [.68, .78, .88, .97], d=.027, r=.0125)
    F.sleeves("main", long=True, puff=.014, cuff=.012, cuff_slot="trim")
    collar(F, "trim")
    F.trousers("main", waist=.66, cuff=.012, cuff_slot="trim", r=(.094, .086, .080))
    fluff = lambda P: .0035 * np.sin(P[:, 0] * 190) * np.sin(P[:, 1] * 170 + 1) * np.sin(P[:, 2] * 180)
    slip = su(.03, rc((.095, .058, -.03), (.100, .056, .085), .058, .062), ell((.098, .10, .05), (.055, .035, .05)))
    F.pair("slipper", "leg", "band", disp(si(.012, slip, lambda P: .010 - P[:, 1], lambda P: P[:, 1] - .125), fluff), (.01, 0, -.12), (.19, .15, .18), .0085)
    F.pair("pom", "leg", "trim", disp(ell((.100, .125, .095), (.028, .026, .028)), fluff), (.06, .08, .05), (.14, .17, .14), .0068)


def duffle(F):
    """A warm woolly duffle coat with horn toggles and a great big scarf."""
    skirt = cone((0, 0, 0), .455, .84, .218, .150, sz=.86, folds=0, amp=0, r=.016)
    f = su(.05, skirt, si(.014, off(F.torso, .028), lambda P: .74 - P[:, 1], lambda P: P[:, 1] - 1.115))
    f = sd(.01, f, cone((0, 0, 0), .36, .70, .205, .138, sz=.86, folds=0, amp=0, r=.01), ell((0, 1.13, .03), (.066, .045, .07)))
    F.add("coat", "body", "main", f, (-.30, .42, -.27), (.30, 1.16, .28), .0125)
    line = off(su(.05, skirt, off(F.torso, .028)), .007)
    F.add("placket", "body", "main", si(.006, line, lambda P: np.abs(P[:, 0]) - .034, lambda P: .46 - P[:, 1], lambda P: P[:, 1] - 1.05, lambda P: -P[:, 2]), (-.06, .43, 0), (.06, 1.08, .28), .0088)
    F.add("pockets", "body", "main", si(.008, line, lambda P: np.abs(np.abs(P[:, 0]) - .115) - .046, lambda P: np.abs(P[:, 1] - .64) - .046, lambda P: -P[:, 2]), (-.19, .56, 0), (.19, .72, .28), .0088)
    F.add("flaps", "body", "main", si(.006, off(line, .007), lambda P: np.abs(np.abs(P[:, 0]) - .115) - .052, lambda P: np.abs(P[:, 1] - .682) - .017, lambda P: -P[:, 2]), (-.19, .64, 0), (.19, .72, .29), .0088)
    z = np.linspace(0, .3, 1500)
    tog, cord = [], []
    for y in (.63, .75, .87):
        P = np.stack([np.zeros(1500), np.full(1500, y), z], 1)
        d = z[np.argmin(np.abs(line(P)))]
        tog.append(rc((-.026, y, d + .010), (.026, y, d + .010), .0105, .0105))
        cord.append(mir(lock([A([.018, y, d + .006]), A([.050, y + .012, d + .001]), A([.076, y, d - .008]), A([.050, y - .012, d + .001]), A([.018, y, d + .006])], .0052, .0052)))
    F.add("toggles", "body", "shoe", un(*tog), (-.05, .60, .05), (.05, .90, .29), .0062)
    F.add("cords", "body", "trim", un(*cord), (-.10, .60, .05), (.10, .90, .29), .0056)
    F.sleeves("main", long=True, puff=.020, cuff=.010, cuff_slot="main")
    hood = su(.03, tor((0, 1.075, -.030), .100, .032, rot(-.32, 0, 0), sx=1.12), ell((0, 1.015, -.150), (.105, .085, .050), rot(.25, 0, 0)))
    F.add("hood", "body", "main", hood, (-.19, .90, -.24), (.19, 1.17, .12), .0108)
    sc = su(.012, tor((0, 1.092, .004), .086, .034, rot(.16, 0, 0), sx=1.10), tor((0, 1.128, .002), .080, .026, rot(.05, 0, .10), sx=1.10))
    F.add("scarf", "body", "knit", sc, (-.17, 1.02, -.15), (.17, 1.19, .16), .0098)
    tail = su(.008, rbox((.052, .945, .183), (.036, .115, .013), .012, rot(-.10, .10, .07)), ell((.040, 1.060, .125), (.040, .034, .030)))
    F.add("tail", "body", "knit", tail, (-.02, .81, .06), (.12, 1.11, .23), .0088, lambda P: ((P[:, 1] < .875) & (P[:, 1] > .850)) * 1.0)
    F.trousers("legs", waist=.68, cuff=0, r=(.080, .054, .042))
    F.boots(.21)
    F.pair("fur", "leg", "trim", disp(tor((.095, .208, -.008), .056, .018), lambda P: .003 * np.sin(P[:, 0] * 170) * np.sin(P[:, 2] * 170)), (.0, .17, -.10), (.19, .24, .09), .0085)


def waistcoat(F):
    """Shirt sleeves, a waistcoat and a bow tie: market-day best."""
    F.top("top", y0=.64, d=.008, neck=.058)
    f = si(.012, su(.045, rc(people.SH, people.EL, .064, .058), rc(people.EL, people.WR, .058, .050)), lambda P: .800 - P[:, 1])
    F.pair("sleeve", "arm", "top", f, (.08, .77, -.12), (.35, 1.14, .12), .0125)
    F.pair("cuff", "arm", "top", si(.010, rc(people.EL, people.WR, .066, .060), lambda P: np.abs(P[:, 1] - .812) - .021), (.12, .76, -.1), (.35, .86, .11), .0095)
    vee = lambda P: np.where(P[:, 2] > 0, np.clip(P[:, 1] - .90, 0, 1) * .42 - np.abs(P[:, 0]), -.2)
    points = lambda P: .640 - P[:, 1] + np.where(P[:, 2] > 0, np.abs(np.abs(P[:, 0]) - .045) * .55, 0)
    F.shell("vest", "main", .021, [points, lambda P: P[:, 1] - 1.085, vee, lambda P: np.abs(P[:, 0]) - .165 + np.clip(P[:, 1] - .93, 0, 1) * .28], (-.27, .59, -.22), (.27, 1.12, .25), .0105, .009)
    F.shell("lapel", "main", .028, [lambda P: np.abs(vee(P) + .016) - .017, lambda P: .90 - P[:, 1], lambda P: P[:, 1] - 1.06, lambda P: -P[:, 2]], (-.13, .87, 0), (.13, 1.09, .24), .0088, .006)
    F.shell("welts", "main", .027, [lambda P: np.abs(np.abs(P[:, 0]) - .098) - .033, lambda P: np.abs(P[:, 1] - .745 - np.abs(P[:, 0]) * .12) - .009, lambda P: -P[:, 2]], (-.15, .72, 0), (.15, .79, .24), .0072, .006)
    F.buttons("brass", [.69, .755, .82, .885], d=.023, r=.0115)
    collar(F, "top")
    bow = su(.006, ell((0, 1.062, .108), (.014, .015, .012)), mir(sd(.006, ell((.036, 1.064, .106), (.032, .024, .013), rot(0, -.25, 0)), ell((.082, 1.064, .10), (.016, .010, .03)))))
    F.add("bowtie", "body", "band", bow, (-.09, 1.02, .07), (.09, 1.11, .14), .0060)
    F.trousers("legs", waist=.67, cuff=.008)
    F.shoes()


def smock(F):
    """Mabel's apple-picking smock, with a pocket full of apples."""
    body = su(.05, cone((0, 0, 0), .42, .90, .232, .150, sz=.88, folds=16, amp=.007, r=.014), si(.014, off(F.torso, .018), lambda P: .86 - P[:, 1], lambda P: P[:, 1] - 1.115))
    f = sd(.01, body, cone((0, 0, 0), .32, .72, .222, .130, sz=.88, folds=0, amp=0, r=.01), ell((0, 1.125, .03), (.070, .045, .072)))
    F.add("smock", "body", "main", f, (-.30, .39, -.27), (.30, 1.15, .28), .0125)
    F.sleeves("main", long=True, puff=.020, cuff=.010, cuff_slot="trim")
    peter_pan(F, "trim")
    pz = off(body, .012)
    F.add("pocket", "body", "main", si(.012, pz, lambda P: np.abs(P[:, 0]) - .128, lambda P: np.abs(P[:, 1] - .600) - .072, lambda P: -P[:, 2]), (-.17, .50, 0), (.17, .70, .31), .0098)
    F.add("pockethem", "body", "trim", si(.006, off(body, .017), lambda P: np.abs(P[:, 0]) - .130, lambda P: np.abs(P[:, 1] - .668) - .010, lambda P: -P[:, 2]), (-.17, .64, 0), (.17, .70, .31), .0082)
    ap = [((-.075, .682, .192), .038), ((.005, .690, .208), .042), ((.080, .680, .193), .037)]
    F.add("apples", "body", "apple", un(*[sd(.01, ell(c, (r, r * .92, r)), ell(A(c) + [0, r * 1.05, 0], (.010, .012, .010))) for c, r in ap]), (-.13, .63, .13), (.13, .76, .28), .0076)
    F.add("stalks", "body", "leaf", un(*[su(.004, rc(A(c) + [0, r * .8, 0], A(c) + [.006, r * 1.35, 0], .004, .004), ell(A(c) + [.018, r * 1.2, 0], (.016, .005, .009), rot(0, .4, .4))) for c, r in ap]), (-.13, .68, .13), (.15, .78, .28), .0052)
    F.trousers("legs", waist=.68, cuff=.010, r=(.082, .070, .062))
    neckerchief(F)
    F.boots(.165)


def poncho(F):
    """A poncho off Odessa's own loom."""
    shape = su(.06, cone((0, 0, 0), .53, 1.09, .372, .10, sz=.76, folds=9, amp=.011, r=.014), ell((0, .985, -.004), (.285, .125, .150)))
    drop = lambda P: .635 - P[:, 1] + np.abs(P[:, 0]) * .30 - .07
    f = si(.012, sd(.008, shape, cone((0, 0, 0), .40, .92, .410, .165, sz=.75, folds=9, amp=.011, r=.01)), drop, lambda P: P[:, 1] - 1.12)
    f = sd(.01, f, ell((0, 1.13, .02), (.075, .07, .078)))

    F.add("poncho", "body", "knit", f, (-.42, .50, -.34), (.42, 1.16, .34), .0125)
    r = []
    for k in range(52):
        a = k * 2 * np.pi / 52
        q = .345
        for _ in range(6):
            y = .565 + abs(np.sin(a) * q) * .30 + .010
            q = .372 - (y - .53) * .486 - .004
        x, z = np.sin(a) * q, np.cos(a) * q * .76
        r.append(rc((x, y, z), (x * 1.04, y - .055, z * 1.04), .0078, .0100))
    F.add("fringe", "body", "trim", un(*r), (-.42, .47, -.34), (.42, .74, .34), .0080)
    F.add("roll", "body", "knit", tor((0, 1.102, .004), .078, .023, rot(.14, 0, 0), sx=1.08), (-.15, 1.04, -.13), (.15, 1.16, .14), .0095, lambda P: np.ones(len(P)))
    F.top("top", y0=.60)
    F.sleeves("top", long=True, puff=.004, cuff=.008)
    F.trousers("main", waist=.68, cuff=.012, cuff_slot="cuff")
    F.boots(.20)


def whites(F):
    """Cook's whites from Arlo's own kitchen, with a proper apron."""
    F.top("trim", y0=.60, d=.017, neck=.060)
    F.shell("flap", "trim", .024, [lambda P: np.abs(P[:, 0] + .010) - .088 - (P[:, 1] - .80) * .12, lambda P: .72 - P[:, 1], lambda P: P[:, 1] - 1.055, lambda P: -P[:, 2]], (-.16, .69, 0), (.16, 1.09, .25), .0098, .007)
    F.buttons("button", [.88, .95, 1.01], x=.060, d=.026, r=.0125)
    F.buttons("button", [.88, .95, 1.01], x=-.075, d=.026, r=.0125)
    F.sleeves("trim", long=True, puff=.010, cuff=.013, cuff_slot="trim")
    F.add("stand", "body", "trim", si(.006, tor((0, 1.098, .000), .074, .020, rot(.14, 0, 0), sx=1.06), lambda P: P[:, 1] - 1.13), (-.13, 1.05, -.12), (.13, 1.15, .13), .0085)
    neckerchief(F)
    people.apron(F, "main", bib=None, hem=.34, r=.262, folds=9, y0=.30)
    F.add("towel", "body", "top", rbox((.165, .69, .135), (.040, .095, .012), .010, rot(-.10, .75, .05)), (.08, .57, .05), (.25, .81, .22), .0085, lambda P: ((P[:, 1] < .645) & (P[:, 1] > .625)) * 1.0)
    F.trousers("legs", waist=.68, cuff=0, r=(.088, .076, .068))
    F.shoes()


# ================================================================ extras
def x_glasses(F):
    people.glasses(F, .064, slot="frame")


def x_halfmoon(F):
    people.glasses(F, .058, half_moon=True, slot="brass")


def _moustache():
    return mir(lock([H + [.004, -.094, .252], H + [.036, -.101, .247], H + [.068, -.092, .232], H + [.088, -.074, .220]], .011, .004, .0145))


def x_moustache(F):
    F.add("moustache", "head", "hair", _moustache(), (-.13, 1.32, .15), (.13, 1.42, .30), .0068, lambda P: np.ones(len(P)) * .8)


def x_beard(F):
    b = si(.012, off(F.skull, .012), lambda P: P[:, 1] - (H[1] - .158) - np.clip(np.abs(P[:, 0]) - .125, 0, 1) * 1.5, lambda P: -.02 - P[:, 2], lambda P: P[:, 1] - H[1] - .02)
    b = disp(sd(.012, b, ell(H + [0, -.132, .235], (.066, .024, .06))), lambda P: .002 * np.sin(P[:, 0] * 120) * np.sin(P[:, 1] * 110))
    F.add("beard", "head", "hair", su(.01, b, _moustache()), (-.29, 1.17, -.05), (.29, 1.52, .31), .0092, lambda P: np.ones(len(P)) * .7)


HAIR = dict(tousled=tousled, crop=crop, bob=bob, waves=waves, ponytail=ponytail, braids=braids, curls=curls, buns=buns)
HATS = dict(straw=h_straw, western=h_western, cap=h_cap, scarf=h_scarf, beanie=h_beanie, flowers=h_flowers,
            bunny=h_bunny, stars=h_stars, pumpkin=h_pumpkin, muffs=h_muffs, party=h_party)
OUTFITS = dict(overalls=overalls, flannel=flannel, jumper=jumper, dress=dress, raincoat=raincoat,
               tee=tee, sundress=sundress, cardigan=cardigan, pyjamas=pyjamas, duffle=duffle, waistcoat=waistcoat, smock=smock, poncho=poncho, whites=whites)
EXTRAS = dict(glasses=x_glasses, halfmoon=x_halfmoon, moustache=x_moustache, beard=x_beard)

if __name__ == "__main__":
    out = sys.argv[1]
    os.makedirs(out, exist_ok=True)
    
    def _farmer():
        F = Piece("farmer")
        F.base()
        own = len(F.parts)
        tousled(F)
        torso(F)
        F.sleeves("top")
        F.own = own
        return F
    todo = {"farmer": _farmer}
    for k, fn in HAIR.items():
        todo["hair_" + k] = lambda fn=fn: _with(fn, skin, torso)
    for k, fn in HATS.items():
        todo["hat_" + k] = lambda fn=fn: _with(fn, skin, tousled)
    for k, fn in OUTFITS.items():
        todo["outfit_" + k] = lambda fn=fn: _with(fn, skin)
    for k, fn in EXTRAS.items():
        todo["extra_" + k] = lambda fn=fn: _with(fn, skin)

    def _with(fn, *before):
        F = Piece("").around(*before)
        fn(F)
        return F
    for k in sys.argv[2:] or todo:
        F = todo[k]()
        F.name = k
        if k == "farmer":
            # keep only the skin, shaded by everything
            F.mine = len(F.parts) - F.own
            F.parts = F.parts[F.own:] + F.parts[:F.own]
        F.bake(out)
