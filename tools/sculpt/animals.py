"""The animals of Willowmere, sculpted. python3 tools/sculpt/animals.py OUTDIR [name ...]

Same idea as people.py: nodes are the parts animal.gd moves (body, head, tail, fleece,
leg0-3 = front left, front right, back left, back right), slots are colours chosen in
folk.gd. Vertex green = second coat colour.
"""
import os
import sys
import numpy as np
from sdf import *


class Beast:
    def __init__(self, name, piv):
        self.name, self.parts, self.drop, self.foot = name, [], 0.0, .13
        self.piv = {k: A(v, float) for k, v in piv.items()}
        self.piv.setdefault("body", A([0, 0, 0.]))

    def add(self, node, slot, f, lo, hi, cell=.014, paint=None, keep=.3):
        self.parts.append(dict(node=node, slot=slot, f=f, lo=A(lo, float), hi=A(hi, float), cell=cell, paint=paint, keep=keep))

    def legs(self, slot, front, back, lo, hi, cell=.013, paint=None):
        """front/back are the right-hand (+x) legs; the other side is mirrored."""
        for i, f in enumerate((front, front, back, back)):
            left = i % 2 == 0
            l, h = A(lo[i // 2], float), A(hi[i // 2], float)
            if left:
                l, h = A([-h[0], l[1], l[2]]), A([-l[0], h[1], h[2]])
            self.add("leg%d" % i, slot, flipx(f) if left else f, l, h, cell, paint)

    def eyes(self, node, x, y, r, squash=.55):
        """Big dark glossy eyes set into the surface at (x, y), each with two catchlights."""
        f = un(*[p["f"] for p in self.parts if p["node"] == node and p["slot"] in ("coat", "face", "headc")])
        z = np.linspace(1.3, -.2, 3001)
        P = np.stack([np.full(3001, x), np.full(3001, y), z], 1)
        c = P[np.argmax(f(P) < 0)]
        o = grad(f, c[None])[0] + A([0, 0, .35])
        o /= np.linalg.norm(o)
        yaw, pitch = np.arctan2(o[0], o[2]), -np.arcsin(o[1])
        c = c - o * r * .12
        b = r * 1.6
        self.add(node, "eye", mir(ell(c, (r, r * 1.16, r * squash), rot(pitch, yaw, 0))), c * A([-1, 1, 1]) - b, c + b, r * .2, keep=.6)
        for sx in (-1, 1):
            R = rot(pitch, yaw * sx, 0)
            for (dx, dy, s) in ((-.30, .42, .32), (.32, -.38, .16)):
                k = c * A([sx, 1, 1]) + R @ A([dx * r, dy * r, r * squash * .84])
                self.add(node, "glint", ell(k, (r * s, r * s * 1.1, r * .16), R), k - r * .5, k + r * .5, r * .09, keep=.5)

    def shorten(self, d, foot=.13):
        """Lowers the body by d and shortens the legs above the foot to match."""
        self.drop, self.foot = d, foot

    def bake(self, out):
        world = un(*[p["f"] for p in self.parts])
        res = []
        for i, p in enumerate(self.parts):
            v, n, t = mesh(p["f"], p["lo"], p["hi"], p["cell"], p["keep"])
            ao = occlusion(world, v, n, (.03, .08, .16)) if p["slot"] not in ("eye", "glint") else np.ones(len(v))
            g = p["paint"](v) if p["paint"] else np.zeros(len(v))
            piv = self.piv[p["node"]].copy()
            if p["node"].startswith("leg"):
                k = (piv[1] - self.drop - self.foot) / (piv[1] - self.foot)
                squeeze = lambda y: np.where(y > self.foot, self.foot + (y - self.foot) * k, y)
                v[:, 1] = squeeze(v[:, 1])
            else:
                v[:, 1] -= self.drop
            piv[1] -= self.drop if p["node"] != "body" else 0
            res.append(dict(name=str(i), node=p["node"], slot=p["slot"], piv=piv, v=v - piv, n=n, c=np.stack([ao, np.clip(g, 0, 1), np.zeros(len(v)), np.ones(len(v))], 1), t=t))
        save(os.path.join(out, self.name + ".bin"), res)
        print(self.name, "triangles:", sum(len(r["t"]) for r in res))


def near(f, w):
    """1 inside a shape, fading to 0 over w outside it: for painting coats."""
    return lambda P: np.clip(.5 - f(P) / w, 0, 1)


def tuftiness(a, k):
    return lambda P: a * np.sin(P[:, 0] * k + 2 * np.sin(P[:, 2] * k * .4)) * np.sin(P[:, 1] * k * .9 + P[:, 2] * k * .7)


def dog():
    H = A([0, .80, .36])
    B = Beast("dog", {"head": [0, .66, .30], "tail": [0, .56, -.34], **{"leg%d" % i: [(-1, 1)[i % 2] * .105, .36, (.21, -.23)[i // 2]] for i in range(4)}})
    body = su(.10, ell((0, .47, .16), (.165, .175, .19)), ell((0, .46, -.06), (.150, .150, .22)), ell((0, .47, -.24), (.155, .160, .155)), rc((0, .54, .22), (0, .70, .29), .125, .118))
    cream = near(un(ell((0, .40, .30), (.115, .22, .13)), ell((0, .30, 0), (.13, .085, .36))), .05)
    B.add("body", "coat", disp(body, tuftiness(.0025, 60)), (-.24, .24, -.44), (.24, .88, .44), .0145, cream)
    skull = su(.09, ell(H + [0, .035, 0], (.185, .165, .165)), mir(ell(H + [.075, -.05, .06], (.10, .085, .10))))
    muz = su(.05, ell(H + [0, -.055, .165], (.082, .062, .095)), mir(ell(H + [.036, -.070, .185], (.050, .046, .062))))
    head = sd(.008, su(.035, skull, muz), mir(lock([H + [0, -.065, .262], H + [.012, -.098, .245], H + [.055, -.098, .215]], .003, .003)))
    blaze = near(un(ell(H + [0, .09, .14], (.030, .13, .10)), ell(H + [0, -.06, .19], (.105, .062, .12))), .035)
    B.add("head", "coat", head, H + [-.24, -.2, -.22], H + [.24, .25, .31], .0115, blaze)
    ear = su(.04, ell(H + [.178, .075, -.005], (.045, .055, .060), rot(0, 0, .5)), ell(H + [.212, -.03, .012], (.030, .105, .070), rot(.10, 0, .16)))
    B.add("head", "ear", mir(ear), H + [-.27, -.17, -.12], H + [.27, .16, .12], .0125)
    B.add("head", "nose", su(.012, mir(ell(H + [.012, -.022, .262], (.023, .020, .016))), ell(H + [0, -.036, .262], (.014, .016, .012))), H + [-.05, -.07, .23], H + [.05, .01, .29], .006)
    B.eyes("head", .084, H[1] + .036, .040)
    leg = lambda z, r: su(.05, rc((.105, .40, z), (.105, .10, z + .004), r, .048), ell((.105, .042, z + .022), (.055, .040, .070)))
    B.legs("coat", leg(.21, .070), leg(-.23, .078), [(.0, -.005, .08), (.0, -.005, -.36)], [(.21, .52, .33), (.21, .52, -.08)], .0125, lambda P: np.clip((.15 - P[:, 1]) * 22, 0, 1))
    tail = lock([(0, .53, -.33), (0, .60, -.44), (0, .74, -.475), (0, .83, -.42)], .044, .018, .046)
    B.add("tail", "coat", tail, (-.08, .46, -.55), (.08, .90, -.27), .0115, lambda P: np.clip((P[:, 1] - .73) * 18, 0, 1))
    B.add("body", "band", tor((0, .665, .285), .118, .017, rot(.45, 0, 0)), (-.16, .56, .12), (.16, .76, .45), .009)
    B.add("body", "brass", ell((0, .585, .408), (.026, .028, .010), rot(-.3, 0, 0)), (-.05, .54, .37), (.05, .63, .45), .006)
    B.shorten(0.075)
    return B


def chicken():
    H = A([0, .60, .15])
    B = Beast("chicken", {"head": [0, .66, .22]})
    tail = [lock([(x * .3, .40, -.16), (x * .8, .53, -.26), (x * 1.6, .62 - abs(x) * .8, -.285)], .050, .022, .044) for x in (-.09, -.045, 0, .045, .09)]
    body = su(.07, ell((0, .32, .0), (.190, .185, .215)), ell((0, .36, -.10), (.13, .13, .14)), rc((0, .42, .08), (0, .58, .14), .125, .092))
    ruff = lambda P: .006 * np.cos(np.arctan2(P[:, 0], P[:, 2] - .11) * 9 + 1.5 * np.sin(P[:, 1] * 55)) * np.exp(-((P[:, 1] - .48) / .09) ** 2)
    B.add("body", "coat", disp(su(.02, body, *tail), ruff), (-.24, .09, -.40), (.24, .70, .29), .0125, lambda P: np.clip((-.17 - P[:, 2]) * 14, 0, 1))
    w = [ell((.180 - k * .004, .36 - k * .035, -.03 - k * .035), (.032, .062, .115 - k * .012), rot(-.25, 0, .14)) for k in range(3)]
    B.add("body", "wing", mir(su(.008, *w)), (-.24, .20, -.24), (.24, .46, .12), .0105)
    B.add("head", "coat", su(.05, ell(H + [0, .035, 0], (.105, .105, .105)), ell(H + [0, -.03, .0], (.092, .085, .090))), H + [-.14, -.15, -.14], H + [.14, .17, .14], .0105)
    B.add("head", "red", su(.018, *[ell(H + [0, .148 + (.012 if k == 1 else 0), .055 - k * .048], (.020, .036, .032)) for k in range(3)], ell(H + [0, .118, .0], (.016, .025, .07))), H + [-.04, .07, -.1], H + [.04, .22, .12], .0075)
    B.add("head", "red", mir(ell(H + [.020, -.052, .096], (.018, .030, .018))), H + [-.05, -.10, .06], H + [.05, -.005, .13], .006)
    B.add("head", "beak", su(.01, rc(H + [0, .012, .095], H + [0, -.004, .158], .028, .008), rc(H + [0, -.010, .095], H + [0, -.016, .135], .020, .007)), H + [-.04, -.05, .05], H + [.04, .06, .18], .006)
    B.eyes("head", .066, H[1] + .040, .0235)
    foot = su(.012, rc((.075, .16, .01), (.078, .03, .015), .017, .014), *[rc((.078, .016, .015), (.078 + np.sin(a) * .07, .012, .015 + np.cos(a) * .075), .015, .010) for a in (-.6, 0, .6, np.pi)])
    B.add("body", "beak", mir(foot), (-.16, -.005, -.09), (.16, .19, .12), .008)
    return B


def cow():
    H = A([0, 1.36, 1.02])
    B = Beast("cow", {"head": [0, 1.42, .80], **{"leg%d" % i: [(-1, 1)[i % 2] * .29, .66, (.56, -.62)[i // 2]] for i in range(4)}})
    body = su(.22, ell((0, 1.02, .42), (.44, .46, .46)), ell((0, .98, -.10), (.47, .47, .60)), ell((0, 1.04, -.60), (.43, .44, .40)), rc((0, 1.18, .55), (0, 1.34, .84), .30, .24))
    sp = [((.40, 1.12, .30), (.28, .30, .24)), ((-.42, 1.05, -.05), (.30, .27, .33)), ((.35, 1.25, -.50), (.36, .28, .27)), ((-.33, 1.28, .62), (.28, .22, .20)), ((-.36, .95, -.78), (.26, .30, .20)), ((.45, .82, -.10), (.16, .18, .20))]
    patch = lambda P: near(su(.05, *[ell(c, r) for c, r in sp]), .035)(P + .03 * np.sin(P[:, [1, 2, 0]] * 11))
    B.add("body", "coat", body, (-.56, .46, -1.10), (.56, 1.66, 1.15), .030, patch, .55)
    skull = su(.12, ell(H + [0, .06, .0], (.215, .215, .215)), ell(H + [0, -.10, .15], (.175, .165, .190)))
    hp = near(su(.04, ell(H + [.19, .06, .05], (.14, .20, .20)), ell(H + [-.19, .06, .05], (.14, .20, .20))), .035)
    B.add("head", "coat", skull, H + [-.30, -.33, -.27], H + [.30, .34, .42], .020, hp, .5)
    mz = sd(.01, su(.06, ell(H + [0, -.155, .275], (.190, .125, .130)), ell(H + [0, -.215, .235], (.150, .085, .120))), mir(ell(H + [.075, -.115, .395], (.026, .020, .03), rot(0, 0, .4))), mir(lock([H + [0, -.20, .400], H + [.06, -.212, .385], H + [.125, -.185, .330]], .005, .004)))
    B.add("head", "pink", mz, H + [-.23, -.34, .08], H + [.23, .0, .45], .016)
    ears = su(.02, rc(H + [.17, .10, -.02], H + [.24, .10, -.02], .035, .045), ell(H + [.315, .075, -.015], (.115, .032, .070), rot(.35, 0, -.28)))
    B.add("head", "coat2", mir(ears), H + [-.46, -.03, -.13], H + [.46, .20, .10], .015)
    B.add("head", "horn", mir(lock([H + [.105, .20, -.02], H + [.165, .275, -.01], H + [.150, .350, .015]], .040, .012, .030)), H + [-.24, .12, -.1], H + [.24, .40, .08], .013)
    tuft = su(.012, *[lock([H + [x * .5, .25, -.03], H + [x, .265, .11], H + [x * 1.5, .15, .205]], .045, .010, .040) for x in (-.075, -.025, .03, .08)])
    B.add("head", "coat2", tuft, H + [-.18, .08, -.1], H + [.18, .34, .26], .013)
    B.eyes("head", .135, H[1] + .040, .058)
    leg = lambda z, r: su(.10, rc((.29, .72, z), (.27, .30, z), r, .098), rc((.27, .30, z), (.27, .13, z), .098, .100))
    hoof = lambda z: si(.02, rc((.27, .10, z + .005), (.27, .06, z + .022), .108, .118), lambda P: .002 - P[:, 1], lambda P: P[:, 1] - .125)
    B.legs("coat", leg(.56, .165), leg(-.62, .19), [(.06, .06, .34), (.06, .06, -.86)], [(.52, .94, .78), (.52, .94, -.38)], .024, lambda P: patch(P) * (P[:, 1] > .45))
    B.legs("hoof", hoof(.56), hoof(-.62), [(.10, -.02, .38), (.10, -.02, -.80)], [(.44, .16, .76), (.44, .16, -.42)], .016)
    B.add("body", "pink", su(.03, ell((0, .56, -.38), (.17, .12, .18)), *[rc((x, .50, z), (x, .42, z), .034, .026) for x in (-.07, .07) for z in (-.32, -.46)]), (-.22, .36, -.60), (.22, .72, -.16), .018)
    B.add("body", "coat", lock([(0, 1.24, -.93), (0, 1.16, -1.06), (0, .86, -1.10), (.02, .70, -1.10)], .045, .026, .030), (-.08, .64, -1.18), (.10, 1.33, -.84), .016)
    B.add("body", "coat2", lock([(.02, .74, -1.10), (.025, .62, -1.11), (.02, .48, -1.09)], .032, .010, .062), (-.08, .44, -1.2), (.12, .80, -1.0), .014)
    # a cowbell on a leather collar
    B.add("body", "band", tor((0, 1.24, .74), .278, .030, rot(.95, 0, 0)), (-.34, .94, .40), (.34, 1.56, 1.02), .018)
    B.add("body", "brass", su(.02, cone((0, .905, .945), -.05, .07, .070, .048, r=.02), ell((0, .85, .945), (.022, .022, .022))), (-.1, .80, .84), (.1, 1.0, 1.05), .012)
    B.shorten(0.15)
    return B


def pig():
    H = A([0, .66, .52])
    B = Beast("pig", {"head": [0, .62, .40], "tail": [0, .62, -.50], **{"leg%d" % i: [(-1, 1)[i % 2] * .17, .30, (.24, -.28)[i // 2]] for i in range(4)}})
    body = su(.14, ell((0, .50, .10), (.325, .315, .34)), ell((0, .49, -.20), (.33, .32, .33)))
    sp = near(un(ell((.26, .62, -.22), (.17, .16, .17)), ell((-.24, .66, .10), (.15, .14, .15)), ell((-.18, .60, -.42), (.14, .14, .12))), .035)
    B.add("body", "coat", body, (-.42, .12, -.62), (.42, .90, .53), .024, sp, .4)
    head = su(.08, ell(H + [0, .0, 0], (.245, .225, .205)), mir(ell(H + [.12, -.085, .075], (.105, .095, .105))), ell(H + [0, -.045, .17], (.115, .098, .10)))
    head = sd(.008, head, mir(lock([H + [0, -.150, .205], H + [.05, -.152, .200], H + [.095, -.120, .175]], .005, .004)))
    B.add("head", "coat", head, H + [-.30, -.28, -.25], H + [.30, .28, .32], .0165)
    B.add("head", "pink", sd(.008, si(.02, rc(H + [0, -.040, .18], H + [0, -.032, .30], .096, .092), lambda P: P[:, 2] - (H[2] + .285)), mir(ell(H + [.032, -.034, .285], (.017, .026, .022)))), H + [-.13, -.16, .06], H + [.13, .09, .33], .0105)
    ear = si(.012, ell(H + [.168, .215, .055], (.088, .115, .055), rot(.85, .25, -.25)), lambda P: -(P[:, 1] - (H[1] + .06)))
    B.add("head", "coat2", mir(ear), H + [-.32, .02, -.12], H + [.32, .36, .22], .0125)
    B.eyes("head", .112, H[1] + .050, .035)
    leg = lambda z: su(.05, rc((.17, .34, z), (.17, .12, z), .105, .074), rc((.17, .12, z), (.17, .08, z + .004), .074, .074))
    trot = lambda z: sd(.008, si(.012, rc((.17, .07, z + .004), (.17, .05, z + .014), .076, .082), lambda P: .002 - P[:, 1], lambda P: P[:, 1] - .085), rbox((.17, .03, z + .1), (.006, .05, .04), .004))
    B.legs("coat", leg(.24), leg(-.28), [(.02, .03, .10), (.02, .03, -.42)], [(.32, .47, .40), (.32, .47, -.14)], .0165)
    B.legs("hoof", trot(.24), trot(-.28), [(.06, -.02, .12), (.06, -.02, -.40)], [(.28, .11, .36), (.28, .11, -.16)], .011)
    curl = [(np.cos(a) * .045, .64 + np.sin(a) * .045 + a * .004, -.50 - a * .016) for a in np.linspace(-1.5, 6.0, 13)]
    B.add("tail", "coat", lock([(0, .60, -.46)] + curl, .026, .010, .020, n=3), (-.09, .54, -.65), (.09, .76, -.42), .0085)
    B.shorten(0.03)
    return B


def sheep():
    H = A([0, .94, .56])
    B = Beast("sheep", {"head": [0, .92, .42], "fleece": [0, .74, 0], **{"leg%d" % i: [(-1, 1)[i % 2] * .17, .44, (.24, -.26)[i // 2]] for i in range(4)}})
    rng = np.random.default_rng(12)

    def puffs(c, r, n, s, zlim=9.0):
        """Rounded tufts spread evenly over an ellipsoid."""
        out = []
        for i in range(n):
            y = 1 - 2 * (i + .5) / n
            a = i * 2.39996
            d = A([np.cos(a) * np.sqrt(1 - y * y), y, np.sin(a) * np.sqrt(1 - y * y)])
            if abs(d[2] * r[2]) < zlim:
                out.append(ell(A(c) + d * A(r), s * rng.uniform(.88, 1.12)))
        return out
    curl = lambda P: .004 * np.sin(P[:, 0] * 70 + 3 * np.sin(P[:, 1] * 30)) * np.sin(P[:, 1] * 65 + 3 * np.sin(P[:, 2] * 32))
    wool = disp(su(.035, ell((0, .74, -.02), (.33, .31, .46)), *puffs((0, .74, -.02), (.315, .295, .45), 62, .098)), curl)
    B.add("fleece", "coat", wool, (-.48, .30, -.62), (.48, 1.18, .60), .0195, None, .45)
    B.add("body", "coat", disp(su(.03, ell((0, .92, -.50), (.075, .085, .07)), ell((0, .85, -.52), (.06, .07, .06))), curl), (-.11, .75, -.62), (.11, 1.04, -.40), .013)
    face = su(.07, ell(H + [0, .01, .0], (.135, .150, .140)), ell(H + [0, -.075, .10], (.098, .092, .105)))
    face = sd(.007, face, mir(lock([H + [0, -.095, .206], H + [.022, -.112, .198], H + [.055, -.108, .175]], .004, .003)))
    B.add("head", "face", face, H + [-.19, -.21, -.18], H + [.19, .2, .25], .0125)
    B.add("head", "nose", mir(ell(H + [.014, -.058, .200], (.017, .012, .010))), H + [-.04, -.08, .17], H + [.04, -.03, .22], .005)
    B.add("head", "face", mir(su(.02, rc(H + [.115, .035, -.01], H + [.15, .03, -.01], .024, .03), ell(H + [.205, .008, -.005], (.080, .028, .048), rot(.25, 0, -.35)))), H + [-.31, -.08, -.08], H + [.31, .10, .08], .0115)
    cap = disp(su(.03, ell(H + [0, .135, -.02], (.115, .075, .105)), *puffs(H + A([0, .135, -.02]), (.10, .06, .095), 15, .052)), curl)
    B.add("head", "coat", cap, H + [-.19, .01, -.19], H + [.19, .28, .16], .0125)
    B.eyes("head", .078, H[1] + .020, .034)
    leg = lambda z: su(.03, rc((.17, .50, z), (.165, .10, z), .064, .048), rc((.165, .10, z), (.165, .06, z + .008), .048, .056))
    lg = lambda z: si(.01, leg(z), lambda P: .003 - P[:, 1])
    B.legs("face", lg(.24), lg(-.26), [(.07, -.01, .13), (.07, -.01, -.37)], [(.27, .60, .35), (.27, .60, -.15)], .0135)
    B.shorten(0.13)
    return B


def duck():
    B = Beast("duck", {})
    H = A([0, .335, .20])
    body = su(.07, ell((0, .08, 0), (.165, .125, .235)), ell((0, .13, -.17), (.085, .070, .11)), rc((0, .15, .14), (0, .29, .19), .080, .062))
    B.add("body", "coat", su(.012, body, lock([(0, .17, -.22), (0, .215, -.285), (0, .255, -.262)], .035, .010)), (-.2, -.08, -.34), (.2, .37, .29), .0125, lambda P: np.clip((P[:, 2] - .06) * 11, 0, 1) * np.clip((.27 - P[:, 1]) * 40, 0, 1))
    B.add("body", "wing", mir(su(.008, *[ell((.150, .125 - k * .022, -.03 - k * .03), (.030, .050, .115)) for k in range(3)])), (-.2, .0, -.24), (.2, .20, .11), .0105)
    B.add("body", "headc", su(.03, ell(H, (.083, .083, .088)), rc(H + [0, -.06, -.01], H, .058, .07)), H + [-.12, -.15, -.12], H + [.12, .12, .13], .0105)
    B.add("body", "beak", su(.018, ell(H + [0, -.014, .092], (.036, .018, .040)), ell(H + [0, -.020, .128], (.040, .012, .030))), H + [-.06, -.06, .03], H + [.06, .03, .18], .0068)
    B.eyes("body", .055, H[1] + .024, .0195)
    return B


def rabbit():
    B = Beast("rabbit", {})
    H = A([0, .225, .125])
    body = su(.06, ell((0, .115, -.05), (.105, .108, .130)), mir(ell((.070, .085, -.08), (.055, .075, .085))), ell((0, .12, .05), (.075, .085, .075)))
    B.add("body", "coat", body, (-.16, -.01, -.22), (.16, .26, .16), .010, near(ell((0, .07, .11), (.06, .075, .06)), .03))
    B.add("body", "coat", su(.03, ell(H, (.076, .072, .076)), mir(ell(H + [.030, -.026, .042], (.036, .030, .036)))), H + [-.11, -.09, -.1], H + [.11, .1, .11], .0085, near(ell(H + [0, -.036, .062], (.036, .026, .032)), .02))
    B.add("body", "ear", mir(ell(H + [.033, .125, -.032], (.024, .080, .016), rot(-.22, 0, -.14))), H + [-.09, .02, -.1], H + [.09, .23, .05], .0075, lambda P: (P[:, 2] - (H[2] - .022) + (P[:, 1] - H[1] - .125) * .22 > .006) * 1.0)
    B.add("body", "tailc", ell((0, .115, -.185), .042), (-.06, .05, -.25), (.06, .18, -.12), .009)
    B.add("body", "coat", mir(su(.02, rc((.036, .05, .075), (.038, .018, .115), .024, .020), rc((.075, .025, -.09), (.075, .020, .0), .026, .024))), (-.12, -.01, -.13), (.12, .09, .15), .008)
    B.add("body", "nose", ell(H + [0, -.010, .081], (.010, .007, .006)), H + [-.02, -.03, .06], H + [.02, .01, .1], .003)
    B.eyes("body", .050, H[1] + .014, .0195)
    return B


def horse():
    """A sturdy little cob: big soft head, thick arched neck, feathered feet. The neck belongs to the
    head, so the whole of it dips down to graze. Saddle, girth and bridle are slots of their own."""
    H = A([0, 1.93, 1.02])
    B = Beast("horse", {"head": [0, 1.30, .60], "tail": [0, 1.40, -.86], **{"leg%d" % i: [(-1, 1)[i % 2] * .20, .80, (.50, -.56)[i // 2]] for i in range(4)}})
    body = su(.20, ell((0, 1.14, .38), (.335, .390, .400)), ell((0, 1.12, -.08), (.360, .365, .520)), ell((0, 1.18, -.56), (.365, .385, .370)), rc((0, 1.26, .50), (0, 1.40, .66), .250, .225))
    white = near(un(ell((.32, 1.30, -.62), (.24, .26, .28)), ell((-.32, 1.15, -.02), (.22, .28, .26)), ell((.30, .98, .34), (.20, .22, .22)), ell((-.26, 1.42, -.60), (.20, .20, .20))), .035)
    pin = lambda P: white(P + .03 * np.sin(P[:, [1, 2, 0]] * 11))
    B.add("body", "hide", body, (-.48, .60, -1.02), (.48, 1.76, 1.00), .026, pin, .5)
    neck = rc((0, 1.32, .58), (0, 1.80, .88), .245, .165)
    skull = su(.09, ell(H + [0, .02, -.02], (.180, .190, .195)), rc(H + [0, -.04, .08], H + [0, -.16, .30], .150, .118), mir(ell(H + [.085, -.045, .015], (.095, .115, .125))))
    muz = su(.05, ell(H + [0, -.185, .345], (.130, .115, .125)), ell(H + [0, -.235, .305], (.098, .072, .100)))
    head = su(.13, neck, su(.06, skull, muz))
    smile = lambda P: np.maximum(np.hypot(head(P), P[:, 1] - (H[1] - .243 + 3.0 * P[:, 0] ** 2)) - .0068, np.maximum(np.abs(P[:, 0]) - .088, H[2] + .30 - P[:, 2]))
    blaze = near(un(ell(H + [0, .10, .16], (.045, .13, .12)), ell(H + [0, -.05, .30], (.040, .13, .16)), ell(H + [0, -.18, .45], (.075, .06, .06))), .03)
    B.add("head", "coat", head, (-.32, 1.02, .30), (.32, H[1] + .27, H[2] + .54), .0185, blaze, .5)
    B.add("head", "nose", mir(ell(H + [.062, -.150, .447], (.022, .017, .017), rot(0, 0, .5))), H + [-.12, -.20, .40], H + [.12, -.10, .49], .007)
    B.add("head", "nose", smile, H + [-.10, -.27, .28], H + [.10, -.19, .50], .0052)
    ear = si(.012, ell(H + [.098, .245, -.045], (.052, .125, .040), rot(-.12, .0, -.22)), lambda P: -(P[:, 1] - (H[1] + .10)))
    B.add("head", "coat", mir(ear), H + [-.20, .08, -.14], H + [.20, .40, .05], .011)
    # mane: fat overlapping locks falling to one side, and a fringe between the ears
    mane = []
    for k in range(8):
        t = k / 7
        top = A([0, 1.50, .46]) * (1 - t) + A([0, 2.13, .86]) * t
        x = .150 - .025 * t
        mane.append(lock([top + [-.02, .0, .02], top + [x * .85, .0, -.03], top + [x + .075, -.15, -.02], top + [x + .080, -.29 + .04 * (k % 2), .035]], .078, .020, .050))
    mane.append(rc((0, 1.50, .45), (0, 2.12, .88), .070, .055))
    B.add("head", "mane", su(.022, *mane), (-.14, 1.02, .30), (.36, 2.28, 1.06), .0155, None, .5)
    fr = su(.014, *[lock([H + [x * .4, .185, -.05], H + [x, .215, .085], H + [x * 1.6, .055 + abs(x) * .6, .215]], .052, .012, .040) for x in (-.075, -.025, .030, .080)])
    B.add("head", "mane", fr, H + [-.18, -.02, -.14], H + [.18, .30, .27], .012)
    B.eyes("head", .118, H[1] + .020, .054)
    leg = lambda z, r: su(.09, rc((.200, .86, z), (.190, .44, z), r, .088), ell((.190, .43, z + .005), (.092, .085, .092)), rc((.190, .43, z), (.190, .16, z), .082, .088))
    sock = lambda P: np.clip((.36 - P[:, 1]) * 26, 0, 1)
    B.legs("coat", leg(.50, .150), leg(-.56, .175), [(.0, .07, .28), (.0, .07, -.80)], [(.40, 1.02, .72), (.40, 1.02, -.33)], .020, sock)
    feather = lambda z: su(.018, *[lock([(.19 + np.sin(a) * .070, .23, z + np.cos(a) * .070), (.19 + np.sin(a) * .115, .15, z + np.cos(a) * .115), (.19 + np.sin(a) * .135, .065, z + np.cos(a) * .135)], .046, .014, .042) for a in np.linspace(0, 2 * np.pi, 9)[:-1]])
    B.legs("feather", feather(.50), feather(-.56), [(.02, .02, .30), (.02, .02, -.76)], [(.36, .32, .70), (.36, .32, -.36)], .013)
    hoof = lambda z: si(.02, rc((.19, .12, z + .004), (.19, .06, z + .028), .098, .118), lambda P: .002 - P[:, 1], lambda P: P[:, 1] - .13)
    B.legs("hoof", hoof(.50), hoof(-.56), [(.03, -.02, .30), (.03, -.02, -.76)], [(.36, .16, .70), (.36, .16, -.36)], .014)
    tail = [lock([(x * .3, 1.40, -.84), (x, 1.40, -1.00), (x * 2.1, 1.10, -1.14 - abs(x) * .2), (x * 1.7, .60 + abs(x) * .9, -1.02)], .070, .022, .105) for x in (-.075, -.035, .0, .035, .075)]
    B.add("tail", "mane", su(.03, *tail), (-.30, .60, -1.26), (.30, 1.52, -.72), .0165, None, .5)
    # tack: quilted cloth, saddle, girth, stirrups; collar band, noseband and cheek straps
    slab = lambda g, *cuts: si(.016, off(body, g), lambda P: -(body(P) + .012), *cuts)
    B.add("body", "cloth", slab(.026, lambda P: np.abs(P[:, 2] + .06) - .33, lambda P: .98 - P[:, 1]), (-.46, .93, -.45), (.46, 1.62, .33), .0145)
    hem = lambda P: np.hypot(body(P) - .018, np.minimum(np.abs(np.abs(P[:, 2] + .06) - .315) + 9 * np.maximum(0, .985 - P[:, 1]), np.abs(P[:, 1] - .995) + 9 * np.maximum(0, np.abs(P[:, 2] + .06) - .325))) - .017
    B.add("body", "hem", hem, (-.47, .93, -.46), (.47, 1.63, .34), .0125)
    seat = su(.05, ell((0, 1.535, -.06), (.200, .060, .270)), ell((0, 1.585, -.285), (.185, .080, .075)), ell((0, 1.600, .160), (.095, .085, .070)))
    B.add("body", "saddle", su(.03, seat, slab(.052, ell((0, 1.24, .0), (.6, .28, .195)), lambda P: 1.02 - P[:, 1])), (-.48, .98, -.42), (.48, 1.74, .30), .0145)
    B.add("body", "strap", slab(.030, lambda P: np.abs(P[:, 2] - .02) - .055, lambda P: P[:, 1] - 1.10), (-.46, .68, -.10), (.46, 1.16, .14), .012)
    B.add("body", "strap", mir(rc((.408, 1.20, .02), (.420, .93, .03), .017, .017)), (-.46, .88, -.03), (.46, 1.25, .08), .010)
    B.add("body", "brass", mir(sd(.004, su(.01, tor((.425, .862, .035), .062, .013, rot(np.pi / 2, 0, 0)), rbox((.425, .800, .035), (.030, .012, .062), .008)))), (-.50, .76, -.05), (.50, .96, .13), .0075)
    hd = su(.13, neck, su(.06, skull, muz))
    # the bridle is cord lying on the skin along flat cuts through the head
    cord = lambda c, n, r: (lambda P: np.hypot(hd(P) - .004, (P - (H + c)) @ (A(n) / np.linalg.norm(n))) - r)
    B.add("head", "bridle", cord(A([0, -.12, .25]), (0, -.40, .92), .019), H + [-.22, -.36, .04], H + [.22, .12, .46], .009)
    B.add("head", "bridle", cord(A([0, .06, -.075]), (0, .42, .91), .016), H + [-.24, -.28, -.26], H + [.24, .26, .14], .009)
    B.add("head", "brass", mir(tor(H + [.150, -.118, .245], .024, .008, rot(0, 0, np.pi / 2))), H + [-.20, -.17, .19], H + [.20, -.07, .30], .005)
    B.shorten(0.16)
    return B


ALL = dict(dog=dog, chicken=chicken, cow=cow, pig=pig, sheep=sheep, duck=duck, rabbit=rabbit, horse=horse)
if __name__ == "__main__":
    out = sys.argv[1]
    os.makedirs(out, exist_ok=True)
    for k in sys.argv[2:] or ALL:
        ALL[k]().bake(out)
