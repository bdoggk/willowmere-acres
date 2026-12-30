"""The people of Willowmere, sculpted. python3 tools/sculpt/people.py OUTDIR [name ...]

Characters stand at the origin, y up, facing +z. Each is split at the joints into
nodes (body, head, arm_l, arm_r, leg_l, leg_r) that folk.gd turns; elbows and knees
bend in the shader. Slots name the materials in data/folk.json.
Vertex colour: red = soft shadow, green = second colour.
"""
import os
import sys
import numpy as np
from sdf import *

H = A([0, 1.46, 0.0])                      # middle of the head as sculpted...
DROP = A([0, .088, 0])                     # ...and how far it is then lowered onto the neck
PIV = {"body": A([0, 0, 0.]), "head": A([0, 1.19, -0.01]), "arm_l": A([-0.178, 1.045, -0.005]), "arm_r": A([0.178, 1.045, -0.005]),
       "leg_l": A([-0.085, 0.62, 0]), "leg_r": A([0.085, 0.62, 0])}
SH, EL, WR, HC = A([.178, 1.045, -.005]), A([.222, .87, -.01]), A([.246, .715, .02]), A([.254, .66, .032])
HIP, KN, AN = A([.085, .62, 0]), A([.092, .36, .004]), A([.095, .10, -.005])


class Folk:
    def __init__(self, name, belly=0.0, slim=0.0, jaw=0.0, nose=1.0, seed=1):
        self.name, self.parts, self.rng = name, [], np.random.default_rng(seed)
        self.belly, self.slim = belly, slim
        w = 1.0 - slim
        self.torso = su(.09, ell((0, .955, -.004), (.158 * w, .15, .112)), ell((0, .79, .006 + belly * .4), (.142 * w + belly, .15, .113 + belly)),
                        ell((0, .665, -.002), (.158 * w + belly * .6, .10, .125 + belly * .5)), mir(rc((.09, 1.055, -.006), (.158 * w, 1.04, -.006), .05, .052)))
        self.neck = rc((0, 1.05, -.012), (0, 1.25, -.006), .062, .056)
        self.skull = su(.10, ell(H + [0, .03, -.018], (.25, .243, .243)), mir(ell(H + [.10, -.088, .075], (.128, .112, .13))),
                        ell(H + [0, -.135, .055], (.145 + jaw, .098, .145)))
        nz = ell(H + [0, -.058, .243], (.027 * nose, .022 * nose, .026 * nose))
        self.ear = sd(.012, ell(H + [.248, -.03, -.012], (.026, .052, .040), rot(0, -.25, -.12)), ell(H + [.272, -.028, .004], (.014, .032, .022), rot(0, -.25, -.12)))
        self.head = su(.028, su(.022, self.skull, nz), mir(self.ear))

    # -------------------------------------------------- building blocks
    def add(self, name, node, slot, f, lo, hi, cell=.0125, paint=None, keep=.27):
        self.parts.append(dict(name=name, node=node, slot=slot, f=f, lo=A(lo, float), hi=A(hi, float), cell=cell, paint=paint, keep=keep))

    def pair(self, name, node, slot, f, lo, hi, cell=.0125, paint=None, keep=.27):
        """f is sculpted on the +x side; both sides get a copy."""
        lo, hi = A(lo, float), A(hi, float)
        self.add(name, node + "_r", slot, f, lo, hi, cell, paint, keep)
        self.add(name, node + "_l", slot, flipx(f), [-hi[0], lo[1], lo[2]], [-lo[0], hi[1], hi[2]], cell, None if paint is None else (lambda P: paint(P * A([-1., 1, 1]))), keep)

    def base(self, sleeve="short"):
        self.add("head", "head", "skin", self.head, (-.33, 1.17, -.3), (.33, 1.76, .33), .0115)
        self.add("neck", "body", "skin", self.neck, (-.09, .97, -.1), (.09, 1.33, .09), .0125, keep=.8)
        self.hands()
        if sleeve != "long":
            self.pair("arm", "arm", "skin", su(.03, rc(SH, EL, .046, .041), rc(EL, WR, .041, .032)), (.1, .67, -.08), (.31, 1.11, .08), .0125, keep=.6)
        self.sleeve = sleeve

    def hands(self):
        d = (HC - WR) / np.linalg.norm(HC - WR)
        palm = su(.03, rc(WR - d * -.005, HC, .031, .033), ell(HC + [0, -.004, .004], (.027, .042, .038)))
        f = palm
        for k in range(4):
            z = (k - 1.5) * .0205
            a = HC + [0, -.026, z + .006]
            L = [.036, .046, .045, .034][3 - k]
            f = su(.012, f, su(.006, rc(a, a + [-.003, -L * .6, .002], .0128, .0122), rc(a + [-.003, -L * .6, .002], a + [-.012, -L, .003], .0122, .0108)))
        th = su(.006, rc(HC + [-.004, .016, .03], HC + [-.012, -.012, .055], .0145, .0135), rc(HC + [-.012, -.012, .055], HC + [-.016, -.036, .057], .0135, .0115))
        self.pair("hand", "arm", "skin", su(.016, f, th), HC - [.07, .12, .07], HC + [.05, .09, .10], .0072)

    def sleeves(self, slot, long=False, puff=0.0, cuff=None, cuff_slot=None):
        if long:
            f = su(.045, rc(SH, EL, .064 + puff, .055 + puff * .6), rc(EL, WR + [0, .012, 0], .055 + puff * .6, .044 + puff * .5))
            # soft bunching inside the elbow
            f = disp(f, lambda P: -.0035 * np.cos((P[:, 1] - .87) * 95) * np.exp(-((P[:, 1] - .87) / .07) ** 2))
            f = si(.012, f, lambda P: (WR[1] - .004) - P[:, 1])
            self.pair("sleeve", "arm", slot, f, (.08, .69, -.12), (.35, 1.14, .12), .0125)
            if cuff:
                c = si(.008, off(rc(EL, WR, .05, .046 + puff * .4), cuff), lambda P: np.abs(P[:, 1] - (WR[1] + .014)) - .02)
                self.pair("cuff", "arm", cuff_slot or slot, c, (.16, .67, -.08), (.34, .78, .12), .009)
        else:
            f = si(.014, rc(SH, EL + (EL - SH) * .1, .066 + puff, .062 + puff), lambda P: .915 - P[:, 1])
            self.pair("sleeve", "arm", slot, f, (.08, .89, -.12), (.33, 1.15, .12), .0125)
            if cuff:
                c = si(.008, rc(SH, EL + (EL - SH) * .1, .066 + puff + cuff, .062 + puff + cuff), lambda P: np.abs(P[:, 1] - .925) - .017)
                self.pair("cuff", "arm", cuff_slot or slot, c, (.08, .89, -.12), (.33, .96, .12), .009)

    def top(self, slot, y0=.64, y1=1.115, d=.009, paint=None, neck=.075):
        f = si(.014, off(self.torso, d), lambda P: y0 - P[:, 1], lambda P: P[:, 1] - y1)
        f = sd(.012, f, ell((0, 1.125, .03), (neck, .045, .075)))
        self.add("top", "body", slot, f, (-.27, y0 - .03, -.22), (.27, 1.15, .25), .0125, paint)

    def trousers(self, slot, waist=.80, cuff=.012, cuff_slot=None, r=(.092, .078, .069), paint=None):
        pel = si(.014, su(.05, off(self.torso, .013), mir(rc((.075, .66, 0), HIP, .09, r[0]))), lambda P: P[:, 1] - waist, lambda P: .56 - P[:, 1])
        self.add("pelvis", "body", slot, pel, (-.27, .53, -.22), (.27, waist + .03, .25), .0125, paint)
        leg = si(.012, su(.05, rc(HIP, KN, r[0], r[1]), rc(KN, AN, r[1], r[2])), lambda P: .118 - P[:, 1])
        leg = disp(leg, lambda P: -.003 * np.cos((P[:, 1] - .36) * 90 + P[:, 0] * 20) * np.exp(-((P[:, 1] - .35) / .07) ** 2))
        self.pair("leg", "leg", slot, leg, (-.03, .09, -.13), (.22, .74, .13), .0135)
        if cuff:
            c = si(.008, rc(KN, AN, r[1] + cuff, r[2] + cuff), lambda P: np.abs(P[:, 1] - .138) - .026)
            self.pair("tcuff", "leg", cuff_slot or slot, c, (-.02, .09, -.12), (.22, .19, .12), .0095)

    def legs_bare(self, slot):
        self.pair("leg", "leg", slot, su(.04, rc(HIP, KN, .072, .052), rc(KN, AN + [0, -.02, 0], .052, .043)), (-.02, .02, -.1), (.2, .72, .1), .0135)

    def boots(self, h=.15, slot="shoe", sole="sole", strap=False):
        up = su(.04, rc((.095, .062, -.018), (.099, .055, .072), .056, .056), rc((.095, .07, -.012), (.095, h, -.008), .056, .061))
        up = si(.01, up, lambda P: P[:, 1] - h, lambda P: .022 - P[:, 1])
        self.pair("boot", "leg", slot, up, (.01, 0, -.1), (.19, h + .02, .16), .0105)
        s = si(.006, su(.03, rc((.095, .03, -.018), (.099, .03, .074), .063, .062)), lambda P: P[:, 1] - .03, lambda P: .001 - P[:, 1])
        self.pair("sole", "leg", sole, s, (.01, -.005, -.11), (.19, .04, .17), .0095)

    def shoes(self, slot="shoe", sole="sole"):
        up = su(.035, rc((.095, .05, -.02), (.099, .045, .068), .048, .05), rc((.095, .05, -.015), (.095, .085, -.012), .048, .046))
        up = si(.01, sd(.012, up, ell((.096, .115, .015), (.036, .035, .055))), lambda P: P[:, 1] - .095, lambda P: .016 - P[:, 1])
        self.pair("shoe", "leg", slot, up, (.01, 0, -.1), (.19, .12, .15), .0095)
        s = si(.005, rc((.095, .03, -.02), (.099, .03, .07), .053, .055), lambda P: P[:, 1] - .022, lambda P: .001 - P[:, 1])
        self.pair("sole", "leg", sole, s, (.01, -.005, -.11), (.19, .03, .16), .0095)

    def skirt(self, slot, hem=.30, r0=.255, waist=.80, folds=11, amp=.013, paint=None):
        f = su(.05, cone((0, 0, 0), hem, waist, r0, .135 + self.belly, sz=.86, folds=folds, amp=amp, r=.014), si(.012, off(self.torso, .014), lambda P: P[:, 1] - waist, lambda P: .66 - P[:, 1]))
        # hollow underneath, so the legs come out of it
        f = sd(.008, f, cone((0, 0, 0), hem - .1, waist - .14, r0 - .006, .11 + self.belly, sz=.86, folds=folds, amp=amp, r=.01))
        self.add("skirt", "body", slot, f, (-r0 - .05, hem - .03, -r0 - .03), (r0 + .05, waist + .03, r0 + .03), .0135, paint)

    def buttons(self, slot, ys, x=0.0, r=.0105, d=.012):
        fs = []
        for y in ys:
            z = np.linspace(0, .3, 1500)
            P = np.stack([np.full(1500, x), np.full(1500, y), z], 1)
            zz = z[np.argmin(np.abs(self.torso(P) - d))]
            fs.append(ell((x, y, zz), (r, r, r * .55)))
        self.add("buttons", "body", slot, un(*fs), (x - .03, min(ys) - .03, 0), (x + .03, max(ys) + .03, .28), .0052)

    def shell(self, name, slot, d, region, lo, hi, cell=.009, soft=.008, inner=None, paint=None, base=None):
        """A piece of clothing that hugs the body: the body, thickened, trimmed to a region."""
        self.add(name, "body", slot, si(soft, off(base or self.torso, d), *region), lo, hi, cell, paint)

    # -------------------------------------------------- hair
    def cap(self, d=.022, front=.125, low=-.06, strands=30, depth=.0045, crown=(0, .22, -.06), twist=2.2):
        """Hair lying on the skull, combed out from the crown, open at the face."""
        c = H + A(crown, float)

        def comb(P):
            q = P - c
            a = np.arctan2(q[:, 0], q[:, 2])
            r = np.hypot(q[:, 0], q[:, 2])
            return depth * np.cos(a * strands + twist * np.sin(r * 14 + a * 3)) * np.clip(r * 9, 0, 1)
        sk = off(su(.1, ell(H + [0, .03, -.018], (.25, .243, .243)), ell(H + [0, -.07, -.05], (.215, .17, .185))), d)
        f = sd(.03, sk, ell(H + [0, front - .27, .27], (.232, .27, .285)), lambda P: P[:, 1] - (H[1] + low) + np.clip((P[:, 2] + .03) * -.55, -.2, .16))
        return disp(f, comb)

    def fringe(self, roots, k=.007):
        return su(k, *[lock([H + A(p, float) for p in pts], a, b, m) for pts, a, m, b in roots])

    def hair(self, f, lo=(-.36, 1.02, -.42), hi=(.36, 1.86, .36), cell=.0105, slot="hair", node="head", name="hair"):
        self.add(name, node, slot, f, lo, hi, cell, lambda P: np.clip((P[:, 1] - H[1]) * 2.2 + .35, 0, 1))

    # -------------------------------------------------- finish
    def bake(self, out):
        up = un(*[p["f"] for p in self.parts if p["node"] == "head"])
        low = un(*[p["f"] for p in self.parts if p["node"] != "head"])
        w_body = lambda P: np.minimum(low(P), up(P + DROP))
        w_head = lambda P: np.minimum(up(P), low(P - DROP))
        res = []
        for p in self.parts:
            v, n, t = mesh(p["f"], p["lo"], p["hi"], p["cell"], p["keep"])
            ao = occlusion(w_head if p["node"] == "head" else w_body, v, n)
            g = p["paint"](v) if p["paint"] else np.zeros(len(v))
            c = np.stack([ao, np.clip(g, 0, 1), np.zeros(len(v)), np.ones(len(v))], 1)
            res.append(dict(name=p["name"], node=p["node"], slot=p["slot"], piv=PIV[p["node"]] - (DROP if p["node"] == "head" else 0), v=v - PIV[p["node"]], n=n, c=c, t=t))
        save(os.path.join(out, self.name + ".bin"), res)
        print(self.name, "triangles:", sum(len(r["t"]) for r in res))


# ================================================================ the cast
def straw_hat(F, y=.105, brim=.40, tilt=-.10):
    c = H + [0, y, -.015]
    R = rot(tilt, 0, 0)

    def wave(P):
        q = _l(P)
        r = np.hypot(q[:, 0], q[:, 2])
        a = np.arctan2(q[:, 0], q[:, 2])
        return np.clip((r - .24) / .16, 0, 1.3) ** 2 * (.020 * np.cos(2 * a) - .012) + .003 * np.cos(5 * a) * np.clip((r - .24) / .16, 0, 1)

    def _l(P):
        return (P - c) @ R

    def brimf(P):
        q = _l(P)
        q[:, 1] -= wave(P)
        dx = np.hypot(q[:, 0], q[:, 2]) - (brim - .008)
        dy = np.abs(q[:, 1]) - .001
        return (np.minimum(np.maximum(dx, dy), 0) + np.hypot(np.maximum(dx, 0), np.maximum(dy, 0)) - .009) * .85

    def crown(P):
        q = _l(P)
        body = cone((0, 0, 0), -.01, .205, .275, .232, r=.075)(q)
        dent = ell((0, .235, .02), (.10, .05, .15))(q)
        return -_sm(-body, dent, .05)

    def _sm(a, b, k):
        h = np.maximum(k - np.abs(a - b), 0) / k
        return np.minimum(a, b) - h * h * k * .25
    F.add("hat", "head", "straw", su(.03, brimf, crown), (-.45, 1.44, -.46), (.45, 1.84, .44), .0125)

    def band(P):
        q = _l(P)
        return np.maximum(cone((0, 0, 0), -.02, .3, .283, .216, r=.004)(q), np.abs(q[:, 1] - .048) - .024) - .004
    F.add("band", "head", "band", band, (-.31, 1.5, -.33), (.31, 1.68, .31), .0098)
    return c, R


def farmer():
    F = Folk("farmer", seed=3)
    F.base()
    F.top("shirt", y0=.775)
    F.sleeves("shirt", cuff=.007)
    F.trousers("denim", waist=.80, cuff=.013, cuff_slot="cuff")
    # overall bib and straps, wrapped round the body
    F.shell("bib", "denim", .023, [lambda P: np.abs(P[:, 0]) - (.112 - (P[:, 1] - .78) * .12), lambda P: P[:, 1] - .985, lambda P: .74 - P[:, 1], lambda P: -P[:, 2] + .02], (-.16, .71, 0), (.16, 1.02, .22), .0098, .012)
    F.shell("backbib", "denim", .021, [lambda P: np.abs(P[:, 0]) - (.115 - np.maximum(P[:, 1] - .80, 0) * .30), lambda P: P[:, 1] - .96, lambda P: .74 - P[:, 1], lambda P: P[:, 2] + .02], (-.16, .71, -.2), (.16, .99, .01), .0105, .012)
    F.shell("strap", "denim", .019, [lambda P: np.abs(np.abs(P[:, 0]) - .080) - .020, lambda P: .93 - P[:, 1]], (-.13, .90, -.17), (.13, 1.15, .19), .0085, .007)
    F.shell("pocket", "denim", .031, [lambda P: np.abs(P[:, 0]) - .056, lambda P: np.abs(P[:, 1] - .885) - .043, lambda P: -P[:, 2]], (-.08, .82, -.02), (.08, .95, .21), .0085, .01, paint=lambda P: (P[:, 1] > .912) * 1.0)
    F.buttons("brass", [.958], x=.080, d=.027, r=.0135)
    F.buttons("brass", [.958], x=-.080, d=.027, r=.0135)
    # neckerchief
    k = su(.02, tor((0, 1.088, .004), .070, .021, rot(.22, 0, 0), sx=1.08), ell((0, 1.052, .088), (.021, .019, .018)), rc((-.006, 1.045, .092), (-.034, 1.0, .122), .012, .022), rc((.006, 1.045, .092), (.036, 1.004, .120), .012, .020))
    F.add("scarf", "body", "band", k, (-.13, .95, -.12), (.13, 1.15, .17), .0085)
    F.boots(.165)
    # tousled hair under the hat: a swept fringe, side locks and a stubby tail at the nape
    cap = F.cap(front=.10, low=-.085)
    fr = F.fringe([
        ([(-.02, .125, .215), (-.085, .092, .245), (-.170, .040, .215)], .030, .036, .008),
        ([(.00, .125, .22), (-.035, .098, .258), (-.105, .056, .252)], .030, .036, .007),
        ([(.02, .125, .22), (.025, .098, .262), (-.026, .062, .274)], .030, .034, .006),
        ([(.04, .125, .215), (.090, .094, .248), (.058, .056, .267)], .030, .034, .006),
        ([(.06, .12, .205), (.15, .090, .220), (.160, .036, .222)], .030, .036, .007),
        ([(.17, .12, .12), (.232, .02, .115), (.226, -.10, .115)], .030, .034, .007),
        ([(-.17, .12, .12), (-.232, .02, .115), (-.226, -.10, .115)], .030, .034, .007),
        ([(.20, .08, .02), (.262, .035, .055), (.262, -.045, .068)], .030, .030, .007),
        ([(-.20, .08, .02), (-.262, .035, .055), (-.262, -.045, .068)], .030, .030, .007)])
    nape = F.fringe([([(x, -.02, -.19), (x * 1.15, -.13, -.225), (x * 1.3, -.215 + abs(x) * .3, -.20 + abs(x) * .25)], .046, .044, .009) for x in (-.17, -.115, -.058, 0, .058, .115, .17)])
    F.hair(su(.014, cap, fr, nape))
    straw_hat(F)
    return F


def rosa():
    F = Folk("rosa", belly=.006, seed=4)
    F.base()
    F.top("blouse", y0=.70, neck=.085)
    F.sleeves("blouse", puff=.012, cuff=.004, cuff_slot="trim")
    F.skirt("skirt", hem=.27, r0=.27, folds=12, amp=.014)
    apron(F, "apron", bib=.985, hem=.35, r=.27)
    F.legs_bare("sock")
    F.shoes()
    # a full, dark bun, curls at the temples and a knotted red headscarf
    cap = F.cap(front=.135, low=-.10, strands=26)
    bun = disp(su(.05, ell(H + [0, .235, -.13], (.125, .112, .118))), lambda P: .006 * np.sin((P[:, 0] - H[0]) * 60 + (P[:, 1] - H[1]) * 75 + (P[:, 2]) * 30))
    fr = F.fringe([
        ([(.05, .21, .16), (-.06, .165, .245), (-.175, .06, .215)], .034, .044, .008),
        ([(.05, .21, .16), (.12, .16, .225), (.198, .06, .185)], .034, .042, .008),
        ([(.19, .10, .11), (.246, -.02, .112), (.222, -.115, .125), (.238, -.175, .11)], .030, .026, .007),
        ([(-.19, .10, .11), (-.246, -.02, .112), (-.222, -.115, .125), (-.238, -.175, .11)], .030, .026, .007)])
    nape = F.fringe([([(x, .0, -.20), (x * 1.1, -.10, -.225), (x * .8, -.17, -.17)], .05, .046, .012) for x in (-.15, -.09, -.03, .03, .09, .15)])
    F.hair(su(.014, cap, bun, fr, nape))
    sk = off(su(.1, ell(H + [0, .03, -.018], (.25, .243, .243)), ell(H + [0, -.07, -.05], (.215, .17, .185))), .047)
    R = rot(.36, 0, 0)
    band = si(.008, sk, lambda P: np.abs(((P - H) @ R)[:, 2] + .005) - .032, lambda P: H[1] - .06 - P[:, 1])
    knot = su(.012, ell(H + [.07, .305, .115], (.028, .025, .027)), rc(H + [.08, .312, .115], H + [.145, .352, .10], .013, .027), rc(H + [.066, .315, .115], H + [.028, .372, .11], .013, .026))
    F.add("scarf", "head", "band", su(.012, band, knot), (-.33, 1.36, -.2), (.33, 1.90, .26), .0098)
    hoops(F)
    return F


def hoops(F, r=.022):
    F.add("hoops", "head", "brass", mir(tor(H + [.262, -.102, -.005], r, .0052, rot(np.pi / 2, 0, 0) @ rot(0, 0, .0))), H + [-.31, -.16, -.05], H + [.31, -.05, .05], .0055)


def apron(F, slot, bib=.97, hem=.36, r=.27, belt=True, sk_amp=.014, folds=12, y0=.27):
    front = lambda P: -P[:, 2] + .015 + np.abs(P[:, 0]) * .25
    sk = si(.008, off(su(.05, cone((0, 0, 0), y0, .80, r, .135 + F.belly, sz=.86, folds=folds, amp=sk_amp, r=.014), off(F.torso, .014)), .0145), lambda P: hem - P[:, 1] + (np.abs(P[:, 0]) / .2) ** 4 * .05, lambda P: P[:, 1] - .80, front)
    F.add("apron", "body", slot, sk, (-r - .04, hem - .02, -.05), (r + .04, .83, r + .06), .0115)
    if bib:
        F.shell("abib", slot, .023, [lambda P: np.abs(P[:, 0]) - (.098 - (P[:, 1] - .78) * .05), lambda P: P[:, 1] - bib, lambda P: .76 - P[:, 1], lambda P: -P[:, 2] + .02], (-.14, .73, 0), (.14, bib + .03, .24), .0098, .012)
        F.shell("astrap", slot, .017, [lambda P: np.abs(np.abs(P[:, 0]) - .078) - .013, lambda P: bib - .03 - P[:, 1]], (-.13, bib - .06, -.17), (.13, 1.15, .2), .0085, .006)
    if belt:
        F.shell("belt", "trim", .026, [lambda P: np.abs(P[:, 1] - .80) - .017], (-.26, .77, -.22), (.26, .83, .25), .0098, .008)
        bow = su(.01, ell((0, .80, -.152 - F.belly), (.02, .02, .017)), mir(su(.008, ell((.047, .815, -.158 - F.belly), (.042, .026, .016), rot(0, 0, .35)), rc((.012, .79, -.155 - F.belly), (.05, .66, -.185 - F.belly), .011, .019))))
        F.add("bow", "body", "trim", bow, (-.12, .6, -.26), (.12, .86, -.08), .0085)


def mabel():
    F = Folk("mabel", belly=.034, jaw=.012, seed=5)
    F.base("long")
    F.top("dress", y0=.70, neck=.07)
    F.sleeves("dress", long=True, puff=.010, cuff=.008, cuff_slot="trim")
    F.skirt("dress", hem=.24, r0=.29, folds=10, amp=.012)
    apron(F, "apron", bib=.96, hem=.31, r=.29, sk_amp=.012, folds=10, y0=.24)
    F.legs_bare("sock")
    F.shoes()
    peter_pan(F, "trim")
    # soft silver curls under a baker's mob cap
    r = F.rng
    curls = []
    for ring, (y, rad, n, s) in enumerate([(.06, .245, 9, .062), (-.03, .252, 10, .062), (-.12, .222, 9, .058)]):
        for k in range(n):
            a = np.pi * (.36 + 1.28 * (k + .5 * (ring % 2)) / (n - .5)) if ring else np.pi * (.27 + 1.46 * k / (n - 1))
            curls.append(ell(H + [np.sin(a) * rad, y + r.uniform(-.01, .01), np.cos(a) * rad - .02], s * r.uniform(.92, 1.08)))
    top = [ell(H + [x, .155 - abs(x) * .22, .205 - abs(x) * .32], .056) for x in (-.16, -.085, 0, .085, .16)]
    swirl = lambda P: .0045 * np.sin(P[:, 0] * 85 + 2 * np.sin(P[:, 1] * 40)) * np.sin(P[:, 1] * 80 + P[:, 2] * 45)
    F.hair(disp(su(.022, F.cap(front=.12, low=-.07, depth=.002), *curls, *top), swirl))

    def mob(P):
        q = (P - (H + A([0, .165, -.045]))) @ rot(-.22, 0, 0)
        a = np.arctan2(q[:, 0], q[:, 2])
        rr = np.hypot(q[:, 0], q[:, 2])
        return ell((0, .055, 0), (.262, .165, .255))(q) + .006 * np.cos(a * 16) * np.clip(rr * 5, 0, 1)

    def frill(P):
        q = (P - (H + A([0, .165, -.045]))) @ rot(-.22, 0, 0)
        a = np.arctan2(q[:, 0], q[:, 2])
        q[:, 1] -= .010 * np.cos(a * 18)
        return disc((0, -.012, 0), .305, .010, .009)(q) * .8
    cut = lambda P: .150 - ((P - H) @ rot(-.22, 0, 0))[:, 1]
    F.add("mob", "head", "cap", su(.02, si(.02, mob, cut), frill), (-.34, 1.5, -.4), (.34, 1.86, .32), .0112)
    F.shellband = None
    R = rot(-.22, 0, 0)
    band = lambda P: np.maximum(mob(P) - .006, np.abs(((P - H) @ R)[:, 1] - .178) - .015)
    F.add("capband", "head", "band", band, (-.32, 1.52, -.36), (.32, 1.76, .28), .0095)
    glasses(F, .058, half_moon=True)
    return F


def peter_pan(F, slot):
    c = si(.006, off(F.torso, .021), lambda P: 1.035 - P[:, 1] + np.abs(P[:, 0]) * .20, lambda P: P[:, 1] - 1.115, lambda P: .010 - np.abs(P[:, 0]) - np.clip(1.09 - P[:, 1], 0, 1) * .12 - (P[:, 2] < 0) * 1.0)
    c = sd(.008, c, ell((0, 1.13, .03), (.068, .05, .07)))
    F.add("collar", "body", slot, c, (-.2, 1.0, -.2), (.2, 1.16, .21), .0085)


def glasses(F, r=.062, half_moon=False, slot="brass"):
    y = -.032 if not half_moon else -.065
    z = .262 if not half_moon else .278
    ring = tor(H + [.098, y, z - .012], r, .0052, rot(np.pi / 2, .30, 0), sx=1.08, sz=(.92 if not half_moon else .62))
    br = lock([H + [.036, y + .004, z + .006], H + [.018, y + .016, z + .014], H + [0, y + .019, z + .016]], .005, .005)
    arm = lock([H + [.158, y + .008, z - .034], H + [.232, .0, .13], H + [.268, .010, .0]], .0045, .0045)
    F.add("glasses", "head", slot, mir(un(ring, br, arm)), H + [-.30, y - .09, -.02], H + [.30, y + .09, z + .05], .0062)


def penhallow():
    F = Folk("penhallow", slim=.05, jaw=.018, nose=1.25, seed=6)
    F.base("long")
    F.top("shirt", neck=.06)
    F.sleeves("shirt", long=True, puff=-.004, cuff=.005)
    # knitted vest with a deep V, over a shirt collar and bow tie
    v = si(.010, off(F.torso, .021), lambda P: .655 - P[:, 1], lambda P: P[:, 1] - 1.10, lambda P: np.abs(P[:, 0]) - .150)
    v = sd(.010, v, lambda P: np.maximum(np.abs(P[:, 0]) - np.clip((P[:, 1] - .935) * .62, 0, 1), -P[:, 2]), ell((0, 1.12, -.0), (.082, .05, .085)))
    F.add("vest", "body", "knit", v, (-.2, .62, -.18), (.2, 1.13, .2), .0112, lambda P: (P[:, 1] < .69) * 1.0)
    F.trousers("trousers", waist=.72, cuff=0, r=(.086, .073, .066))
    F.shoes()
    col = mir(rbox((.034, 1.092, .083), (.034, .022, .008), .006, rot(-.5, .35, -.35)))
    F.add("collar", "body", "shirt", col, (-.12, 1.02, .0), (.12, 1.16, .17), .007)
    bow = su(.008, ell((0, 1.066, .112), (.013, .013, .011)), mir(ell((.034, 1.066, .110), (.029, .020, .012), rot(0, 0, 0))))
    F.add("bowtie", "body", "band", bow, (-.09, 1.02, .07), (.09, 1.11, .15), .0062)
    # neat side parting, greying at the temples
    cap = F.cap(front=.125, low=-.055, strands=34, depth=.0035)
    fr = F.fringe([
        ([(.10, .20, .13), (.02, .20, .215), (-.10, .155, .215), (-.20, .09, .13)], .034, .050, .014),
        ([(.10, .215, .11), (.0, .235, .16), (-.12, .20, .15), (-.215, .13, .06)], .034, .050, .016),
        ([(.10, .20, .13), (.155, .165, .16), (.212, .09, .12)], .030, .040, .014),
        ([(.21, .08, .07), (.246, .01, .072), (.246, -.07, .072)], .026, .024, .010),
        ([(-.21, .08, .07), (-.246, .01, .072), (-.246, -.07, .072)], .026, .024, .010)])
    F.hair(su(.014, cap, fr))
    F.parts[-1]["paint"] = lambda P: 1 - np.clip((np.abs(P[:, 0]) - .19) * 14, 0, 1) * np.clip((H[1] + .08 - P[:, 1]) * 12, 0, 1)
    glasses(F, .064, slot="frame")
    return F


def dottie():
    F = Folk("dottie", slim=.02, seed=7)
    F.base()
    F.top("dress", y0=.70, neck=.09)
    F.sleeves("dress", puff=.022, cuff=.002, cuff_slot="trim")
    F.skirt("dress", hem=.33, r0=.285, folds=9, amp=.018)
    apron(F, "apron", bib=None, hem=.43, r=.285, sk_amp=.018, folds=9, y0=.33)
    F.legs_bare("sock")
    F.boots(.19)
    peter_pan(F, "trim")
    # big swinging copper ponytail with a bow, side-swept fringe
    cap = F.cap(front=.14, low=-.07, strands=30, crown=(0, .19, -.17))
    fr = F.fringe([
        ([(.07, .22, .14), (-.03, .185, .235), (-.12, .11, .245), (-.205, .035, .17)], .032, .046, .008),
        ([(.07, .22, .14), (.0, .16, .258), (-.07, .085, .268)], .030, .040, .007),
        ([(.08, .22, .13), (.15, .15, .205), (.205, .055, .165)], .030, .040, .008),
        ([(.19, .09, .10), (.247, -.01, .105), (.236, -.105, .12), (.212, -.17, .135)], .028, .026, .006),
        ([(-.19, .09, .10), (-.247, -.01, .105), (-.236, -.105, .12), (-.212, -.17, .135)], .028, .026, .006)])
    tail = su(.012, *[lock([H + A(p, float) for p in [(x * .3, .20, -.25), (x, .235, -.36), (x * 1.5, .08, -.43 + abs(x) * .4), (x * 1.3, -.10, -.40 + abs(x) * .3), (x * .4 + .02, -.235 + abs(x) * .5, -.44)]], .035, .012, .062) for x in (-.055, 0, .055)])
    F.hair(su(.014, cap, fr, tail), lo=(-.36, 1.12, -.56))
    b = su(.012, ell(H + [0, .225, -.275], (.030, .028, .028)), mir(su(.01, ell(H + [.072, .25, -.262], (.062, .042, .022), rot(0, .25, .30)), rc(H + [.02, .21, -.27], H + [.075, .13, -.30], .013, .022))))
    F.add("ribbon", "head", "band", b, H + [-.17, .07, -.36], H + [.17, .32, -.2], .0092)
    return F


def odessa():
    F = Folk("odessa", slim=.06, nose=1.1, seed=8)
    F.base("long")
    F.top("dress", y0=.70, neck=.06)
    F.sleeves("dress", long=True, puff=.006, cuff=.006, cuff_slot="trim")
    F.skirt("skirt", hem=.17, r0=.27, folds=13, amp=.012)
    F.shell("belt", "trim", .022, [lambda P: np.abs(P[:, 1] - .80) - .020], (-.25, .77, -.2), (.25, .83, .22), .0098, .008)
    F.legs_bare("sock")
    F.shoes()
    # handwoven shawl: a soft mantle over the shoulders, pinned at the front, with tassels
    big = su(.06, off(F.torso, .030), mir(rc((.08, 1.05, -.005), (.205, 1.005, -.005), .07, .080)))
    edge = lambda P: (.865 + np.abs(P[:, 0]) * .42 + (P[:, 2] < 0) * -.05 * np.clip(-P[:, 2] * 12, 0, 1)) - P[:, 1] + .006 * np.cos(np.arctan2(P[:, 0], P[:, 2]) * 22)
    sh = si(.012, big, edge, lambda P: P[:, 1] - 1.115)
    sh = sd(.014, sh, ell((0, 1.14, .035), (.076, .06, .085)), lambda P: np.maximum(np.maximum(np.abs(P[:, 0]) - np.clip((.955 - P[:, 1]) * .55, 0, 1) - .001, -P[:, 2]), P[:, 1] - .96))
    F.add("shawl", "body", "shawl", sh, (-.32, .78, -.2), (.32, 1.14, .23), .0112, lambda P: np.clip((edge(P) + .030) * 200, 0, 1), keep=.8)
    F.add("pin", "body", "brass", ell((0, .975, .150), (.019, .019, .010)), (-.03, .94, .12), (.03, 1.0, .18), .005)
    # centre parting and one long plait over the shoulder
    cap = F.cap(front=.15, low=-.10, strands=36, depth=.0035)
    fr = F.fringe([
        ([(0, .235, .13), (.085, .17, .225), (.185, .05, .195), (.243, -.07, .10)], .026, .044, .012),
        ([(0, .235, .13), (-.085, .17, .225), (-.185, .05, .195), (-.243, -.07, .10)], .026, .044, .012),
        ([(0, .25, .09), (.12, .20, .15), (.225, .07, .10), (.25, -.06, .03)], .026, .044, .016),
        ([(0, .25, .09), (-.12, .20, .15), (-.225, .07, .10), (-.25, -.06, .03)], .026, .044, .016)])
    nape = su(.02, *[lock([H + [x, -.02, -.20], H + [x * .8 + .05, -.14, -.20], H + [.13, -.205, -.11]], .055, .045, .055) for x in (-.13, -.04, .05, .13)])
    J = H - DROP
    pl = braid([J + [.15, -.20, -.10], J + [.215, -.27, .01], J + [.175, -.36, .125], J + [.135, -.50, .175], J + [.125, -.64, .185]], .050, 13)
    tip = lock([J + [.125, -.645, .185], J + [.128, -.68, .188], J + [.118, -.70, .186]], .020, .006, .028)
    F.hair(su(.014, cap, fr, nape))
    F.hair(su(.01, pl, tip), lo=(.0, .60, -.2), hi=(.32, 1.26, .27), cell=.0088, node="body", name="plait")
    F.add("tie", "body", "band", tor(J + [.125, -.645, .185], .018, .010, None), J + [.08, -.68, .14], J + [.17, -.61, .23], .0062)
    return F


def arlo():
    F = Folk("arlo", belly=.022, jaw=.022, nose=1.25, seed=9)
    F.base("long")
    F.top("jacket", y0=.60, d=.016, neck=.06, paint=None)
    F.shell("placket", "jacket", .023, [lambda P: np.abs(P[:, 0]) - (.074 + np.clip(P[:, 1] - .80, 0, 1) * .10), lambda P: .605 - P[:, 1], lambda P: P[:, 1] - 1.05, lambda P: -P[:, 2]], (-.13, .57, 0), (.13, 1.08, .24), .0105, .007)
    F.sleeves("jacket", long=True, puff=.004, cuff=.010, cuff_slot="jacket")
    for x in (-.052, .052):
        F.buttons("button", [.70, .78, .86, .94], x=x, d=.026, r=.0125)
    F.trousers("trousers", waist=.66, cuff=0, r=(.092, .077, .070))
    F.shoes()
    k = su(.018, tor((0, 1.094, .004), .072, .020, rot(.18, 0, 0), sx=1.08), ell((0, 1.062, .092), (.020, .018, .016)), rc((0, 1.055, .094), (-.022, 1.012, .118), .011, .017), rc((0, 1.055, .094), (.024, 1.016, .116), .011, .016))
    F.add("scarf", "body", "band", k, (-.13, .97, -.12), (.13, 1.16, .17), .0085)
    # short curls, tidy beard line, big moustache, tall pleated toque
    r = F.rng
    curls = [ell(H + [np.sin(a) * .235, y + r.uniform(-.008, .008), np.cos(a) * .235 - .02], .042) for y in (.10, .04, -.02, -.08) for a in np.linspace(np.pi * (.30 if y > .02 else .52), np.pi * (1.70 if y > .02 else 1.48), 15)]
    F.hair(su(.014, F.cap(front=.12, low=-.03, depth=0), *curls))
    beard = si(.012, off(F.skull, .010), lambda P: P[:, 1] - (H[1] - .158) - np.clip(np.abs(P[:, 0]) - .125, 0, 1) * 1.5, lambda P: -.02 - P[:, 2], lambda P: P[:, 1] - H[1] - .02)
    beard = disp(sd(.012, beard, ell(H + [0, -.132, .235], (.066, .024, .06))), lambda P: .002 * np.sin(P[:, 0] * 120) * np.sin(P[:, 1] * 110))
    mo = mir(lock([H + [.004, -.092, .252], H + [.038, -.099, .247], H + [.072, -.088, .230], H + [.090, -.068, .218]], .012, .004, .0155))
    F.add("beard", "head", "hair", su(.01, beard, mo), (-.29, 1.17, -.05), (.29, 1.52, .31), .0092)
    c = H + [0, .115, -.02]
    R = rot(-.10, 0, -.03)

    def toque(P):
        q = (P - c) @ R
        a = np.arctan2(q[:, 0], q[:, 2])
        rr = np.hypot(q[:, 0], q[:, 2])
        base = cone((0, 0, 0), .0, .16, .262, .255, r=.012)(q)
        puff = ell((0, .235, -.005), (.315, .125, .305))(q) + .011 * np.cos(a * 13) * np.clip(rr * 4, 0, 1)
        h = np.maximum(.035 - np.abs(base - puff), 0) / .035
        return np.minimum(base, puff) - h * h * .035 * .25
    F.add("toque", "head", "cap", toque, (-.36, 1.54, -.38), (.36, 1.98, .34), .0125)
    return F


CAST = dict(farmer=farmer, rosa=rosa, bakery=mabel, school=penhallow, inn=dottie, weaver=odessa, chef=arlo)

if __name__ == "__main__":
    out = sys.argv[1]
    os.makedirs(out, exist_ok=True)
    for k in sys.argv[2:] or CAST:
        F = CAST[k]()
        F.name = k
        F.bake(out)
