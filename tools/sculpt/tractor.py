"""Sculpts the tractor: python3 tractor.py OUT_DIR tractor"""
import os
import sys
from sdf import *

PARTS = []


def add(node, slot, f, lo, hi, cell, tris, piv=(0, 0, 0)):
    PARTS.append(dict(node=node, slot=slot, f=f, lo=lo, hi=hi, cell=cell, tris=tris, piv=piv))


def wheel(node, piv, R, W, lugs, tris):
    """Fat, soft tyre with chunky chevron lugs and a dished hub. Axis along x, centred on 0."""
    ax = rot(0, 0, np.pi / 2)
    tyre = sd(.05, disc((0, 0, 0), R - .045, W / 2, W * .36, ax), disc((0, 0, 0), R * .60, W, .02, ax))

    def tread(P):
        a = np.arctan2(P[:, 1], P[:, 2])
        r = np.hypot(P[:, 1], P[:, 2])
        s = np.abs(P[:, 0]) / (W / 2)
        # lugs slant back from the middle, staggered left to right
        ph = a * lugs + s * 1.7 + np.where(P[:, 0] > 0, np.pi, 0)
        bump = 1 / (1 + np.exp(-(np.cos(ph) - .05) * 7))
        grow = np.clip((r - R * .82) / (R * .12), 0, 1) * np.clip((1.06 - s) * 5, 0, 1)
        return tyre(P) - .052 * bump * grow
    b = [W / 2 + .06, R + .05, R + .05]
    add(node, "tyre", tread, -A(b), b, R / 36, tris, piv)
    hub = sd(.03, disc((0, 0, 0), R * .62, W * .40, .05, ax), mir(ell((W * .52, 0, 0), (W * .30, R * .46, R * .46))))
    boss = su(.03, disc((0, 0, 0), R * .20, W * .46, .04, ax),
              *[disc((0, np.cos(k * 2 * np.pi / 5) * R * .36, np.sin(k * 2 * np.pi / 5) * R * .36), R * .065, W * .33, .015, ax) for k in range(5)])
    b = [W / 2 + .04, R * .68, R * .68]
    add(node, "hub", hub, -A(b), b, R / 34, tris // 3, piv)
    add(node, "accent", boss, -A(b), b, R / 40, tris // 4, piv)


def tractor():
    # bonnet: a plump loaf, fuller at the nose
    hood = su(.18, rbox((0, 1.56, .92), (.52, .42, .92), .30), ell((0, 1.58, 1.42), (.60, .50, .56)))
    hood = su(.10, hood, rbox((0, 1.42, -.72), (.62, .20, .78), .14))
    nose = ell((0, 1.40, 2.02), (.36, .27, .20))
    lampw = mir(ell((.37, 1.77, 1.80), (.20, .20, .20)))
    body = sd(.05, su(.05, hood, lampw), nose, mir(ell((.37, 1.77, 2.01), (.155, .155, .07))))
    add("body", "paint", body, (-.75, 1.0, -1.6), (.75, 2.15, 2.15), .034, 5200)
    # grille: dark mouth of the radiator with soft cream bars
    add("body", "dark", ell((0, 1.40, 1.86), (.35, .26, .09)), (-.4, 1.1, 1.7), (.4, 1.7, 2.0), .02, 500)
    bars = un(*[rc((-w, 1.40 + y, 1.955), (w, 1.40 + y, 1.955), .024, .024) for y, w in ((-.15, .20), (-.05, .29), (.05, .29), (.15, .20))])
    add("body", "cream", bars, (-.35, 1.2, 1.9), (.35, 1.6, 2.0), .012, 900)
    # headlamps: glass domes in cream rims
    add("body", "lamp", mir(ell((.37, 1.77, 1.965), (.135, .135, .07))), (-.55, 1.6, 1.87), (.55, 1.95, 2.06), .016, 700)
    add("body", "cream", mir(tor((.37, 1.77, 1.975), .152, .026, rot(np.pi / 2, 0, 0))), (-.58, 1.56, 1.93), (.58, 1.98, 2.03), .012, 1300)
    # a cream swoosh along each side, following the bonnet
    band = si(.01, off(hood, .016), lambda P: np.abs(P[:, 1] - (1.62 + .05 * np.sin(P[:, 2] * 1.6))) - .055, half(2, 1.62), half(2, -.02, -1))
    add("body", "cream", band, (-.72, 1.45, -.1), (.72, 1.8, 1.7), .021, 1300)
    # chassis, step plates, front axle and drawbar
    ch = su(.08, rbox((0, 1.02, .2), (.40, .26, 1.55), .14), rc((-.72, .56, 1.5), (.72, .56, 1.5), .085, .085), rbox((0, .74, 1.5), (.16, .24, .20), .08),
            rc((-.86, .95, -.8), (.86, .95, -.8), .13, .13), rc((0, .9, -1.4), (0, .9, -2.42), .10, .075), rc((0, .9, 1.7), (0, .9, 2.55), .10, .075),
            mir(rbox((.66, .72, .12), (.20, .035, .24), .03)), mir(rc((.60, .74, .12), (.42, 1.1, .12), .035, .035)))
    add("body", "dark", ch, (-1.05, .4, -2.6), (1.05, 1.4, 2.7), .038, 3000)
    # rear mudguards: thick rounded arches over the wheels
    wz, wy, ax = -.8, .95, rot(0, 0, np.pi / 2)
    g = si(.05, sd(.05, disc((1.0, wy, wz), 1.19, .36, .10, ax), disc((1.0, wy, wz), 1.07, .60, .02, ax)), lambda P: 1.30 + .10 * (P[:, 2] - wz) - P[:, 1])
    add("body", "accent", mir(g), (-1.45, 1.1, -2.1), (1.45, 2.25, .5), .032, 3400)
    # cab: four soft posts and a pillow roof
    posts = mir(un(rc((.60, 1.5, -.02), (.66, 3.25, -.16), .045, .045), rc((.60, 1.5, -1.48), (.66, 3.25, -1.44), .045, .045)))
    add("body", "dark", posts, (-.8, 1.4, -1.6), (.8, 3.35, .1), .024, 1300)
    roof = disp(rbox((0, 3.36, -.78), (.88, .13, .95), .12), lambda P: .10 * ((P[:, 0] / .88) ** 2 + ((P[:, 2] + .78) / .95) ** 2) * (P[:, 1] > 3.2))
    add("body", "cream", roof, (-1.0, 3.1, -1.9), (1.0, 3.6, .3), .032, 1500)
    add("body", "paint", rbox((0, 3.25, -.78), (.92, .055, .99), .05), (-1.0, 3.15, -1.85), (1.0, 3.35, .28), .026, 700)
    # seat, wheel, stack
    seat = su(.06, rbox((0, 1.58, -1.0), (.30, .08, .28), .07), rbox((0, 1.88, -1.29), (.28, .28, .075), .07, rot(-.12, 0, 0)))
    add("body", "seat", seat, (-.38, 1.45, -1.45), (.38, 2.25, -.65), .024, 900)
    st = rot(-.9, 0, 0)
    ring = un(tor((0, 2.12, -.40), .19, .024, st), *[rc(A([0, 2.12, -.40]), A([0, 2.12, -.40]) + st @ A([np.sin(a) * .19, 0, np.cos(a) * .19]), .016, .014) for a in (0, 2.1, 4.2)], rc((0, 2.11, -.39), (0, 1.62, -.02), .035, .045))
    add("body", "dark", ring, (-.25, 1.55, -.65), (.25, 2.35, .05), .015, 1300)
    pipe = su(.02, rc((.30, 1.9, .62), (.30, 2.75, .62), .062, .062), rc((.30, 2.12, .62), (.30, 2.46, .62), .095, .095), rc((.30, 2.75, .62), (.30, 2.88, .54), .066, .075))
    add("body", "chrome", pipe, (.15, 1.85, .4), (.45, 3.0, .75), .018, 1100)
    for s, sx in (("l", -1), ("r", 1)):
        wheel("rear_" + s, (sx * 1.0, wy, wz), .95, .56, 13, 4200)
        wheel("front_" + s, (sx * .85, .55, 1.5), .55, .36, 11, 2600)


def bake(out):
    res = []
    for i, p in enumerate(PARTS):
        v, n, t = mesh(p["f"], p["lo"], p["hi"], p["cell"], aim=p["tris"])
        world = un(*[q["f"] for q in PARTS if q["node"] == p["node"]])
        o = .5 + .5 * np.clip(occlusion(world, v, n, (.04, .10, .22, .4)) * 1.1, 0, 1)
        res.append(dict(name=str(i), node=p["node"], slot=p["slot"], piv=p["piv"], v=v, n=n, c=np.stack([o, o, o, o], 1), t=t))
    save(os.path.join(out, "tractor.bin"), res)


if __name__ == "__main__":
    os.makedirs(sys.argv[1], exist_ok=True)
    tractor()
    bake(sys.argv[1])
