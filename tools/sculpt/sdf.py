"""Tiny sculpting kit: smooth-blended solid shapes turned into clean meshes.

A shape is a function taking an (N,3) array of points and returning the signed
distance to its surface (negative inside). Shapes are blended like clay with
su() (smooth union), carved with sd() and trimmed with si(), then meshed with
surface nets and thinned (pip install numpy fast-simplification). Normals come from the shape itself, so even light meshes shade smoothly.
"""
import json
import struct
import fast_simplification
import numpy as np

A = np.array


def rot(rx=0.0, ry=0.0, rz=0.0):
    cx, sx, cy, sy, cz, sz = np.cos(rx), np.sin(rx), np.cos(ry), np.sin(ry), np.cos(rz), np.sin(rz)
    X = A([[1, 0, 0], [0, cx, -sx], [0, sx, cx]])
    Y = A([[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]])
    Z = A([[cz, -sz, 0], [sz, cz, 0], [0, 0, 1]])
    return Y @ X @ Z


def _loc(P, c, R):
    q = P - A(c, float)
    return q if R is None else q @ R      # rows times R = inverse rotation


# ---------------------------------------------------------------- shapes
def ell(c, r, R=None):
    r = A(r, float) if np.ndim(r) else A([r, r, r], float)

    def f(P):
        q = _loc(P, c, R)
        k0 = np.linalg.norm(q / r, axis=1)
        k1 = np.linalg.norm(q / (r * r), axis=1)
        return np.where(k1 < 1e-9, -r.min(), k0 * (k0 - 1.0) / np.maximum(k1, 1e-9))
    return f


def rc(a, b, ra, rb):
    """A cone with round ends from a to b."""
    a, b = A(a, float), A(b, float)
    ab = b - a
    L2 = max(ab @ ab, 1e-12)

    def f(P):
        q = P - a
        t = np.clip((q @ ab) / L2, 0, 1)
        return np.linalg.norm(q - t[:, None] * ab, axis=1) - (ra + (rb - ra) * t)
    return f


def rbox(c, h, r=0.01, R=None):
    h = A(h, float) - r

    def f(P):
        q = np.abs(_loc(P, c, R)) - h
        return np.linalg.norm(np.maximum(q, 0), axis=1) + np.minimum(q.max(axis=1), 0) - r
    return f


def disc(c, rad, half, r=0.004, R=None):
    """Rounded flat cylinder, axis y."""
    def f(P):
        q = _loc(P, c, R)
        dx = np.hypot(q[:, 0], q[:, 2]) - (rad - r)
        dy = np.abs(q[:, 1]) - (half - r)
        return np.minimum(np.maximum(dx, dy), 0) + np.hypot(np.maximum(dx, 0), np.maximum(dy, 0)) - r
    return f


def tor(c, rad, r, R=None, sx=1.0, sz=1.0):
    def f(P):
        q = _loc(P, c, R)
        return np.hypot(np.hypot(q[:, 0] / sx, q[:, 2] / sz) - rad, q[:, 1]) - r
    return f


def cone(c, y0, y1, r0, r1, sz=1.0, r=0.012, folds=0, amp=0.0, phase=0.0):
    """Upright cone frustum (skirts, hats) with soft folds that deepen towards y0."""
    slope = np.hypot(1.0, (r1 - r0) / (y1 - y0))

    def f(P):
        q = P - A(c, float)
        t = np.clip((q[:, 1] - y0) / (y1 - y0), 0, 1)
        rad = r0 + (r1 - r0) * t
        if folds:
            rad = rad + amp * (1 - t) ** 1.3 * np.cos(np.arctan2(q[:, 0], q[:, 2]) * folds + phase)
        dx = (np.hypot(q[:, 0], q[:, 2] / sz) - rad + r) / slope
        dy = np.maximum(y0 - q[:, 1], q[:, 1] - y1) + r
        return np.minimum(np.maximum(dx, dy), 0) + np.hypot(np.maximum(dx, 0), np.maximum(dy, 0)) - r
    return f


def half(axis, at, sign=1):
    """Keeps points where sign*(p[axis]-at) < 0."""
    return lambda P: sign * (P[:, axis] - at)


# ---------------------------------------------------------------- operations
def _smin(a, b, k):
    h = np.maximum(k - np.abs(a - b), 0) / k
    return np.minimum(a, b) - h * h * k * 0.25


def su(k, *fs):
    def f(P):
        d = fs[0](P)
        for g in fs[1:]:
            d = _smin(d, g(P), k)
        return d
    return f


def sd(k, a, *bs):
    def f(P):
        d = a(P)
        for b in bs:
            d = -_smin(-d, b(P), k)
        return d
    return f


def si(k, a, *bs):
    def f(P):
        d = a(P)
        for b in bs:
            d = -_smin(-d, -b(P), k)
        return d
    return f


def un(*fs):
    return lambda P: np.min([g(P) for g in fs], axis=0)


def off(f, d):
    return lambda P: f(P) - d


def disp(f, g):
    return lambda P: f(P) + g(P)


def mir(f):
    """Mirrors the +x side onto -x."""
    def g(P):
        Q = P.copy()
        Q[:, 0] = np.abs(Q[:, 0])
        return f(Q)
    return g


def flipx(f):
    return lambda P: f(P * A([-1.0, 1, 1]))


def moved(f, t, R=None):
    return lambda P: f(_loc(P, t, R))


def spline(pts, n=5):
    pts = [A(p, float) for p in pts]
    if len(pts) == 2:
        return [pts[0] + (pts[1] - pts[0]) * t for t in np.linspace(0, 1, n + 1)]
    out = []
    for i in range(len(pts) - 1):
        p0, p1, p2, p3 = pts[max(i - 1, 0)], pts[i], pts[i + 1], pts[min(i + 2, len(pts) - 1)]
        for t in np.linspace(0, 1, n, endpoint=False):
            out.append(0.5 * (2 * p1 + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (3 * p1 - p0 - 3 * p2 + p3) * t ** 3))
    out.append(pts[-1])
    return out


def lock(pts, r0, r1, mid=None, n=4):
    """A tapering strand along a curve: hair locks, tails, straps."""
    c = spline(pts, n)
    m = len(c) - 1
    mid = (r0 + r1) / 2 if mid is None else mid

    def rad(t):
        return (1 - t) * (1 - 2 * t) * r0 + 4 * t * (1 - t) * mid + t * (2 * t - 1) * r1
    segs = [rc(c[i], c[i + 1], max(rad(i / m), 0.002), max(rad((i + 1) / m), 0.002)) for i in range(m)]
    return un(*segs)


def braid(pts, r, turns, taper=0.6):
    """Plump plaited rope: a chain of overlapping beads, leaning left and right."""
    c = spline(pts, 12)
    fs = []
    for k in range(turns):
        t = (k + 0.5) / turns
        p = c[int(t * (len(c) - 1))]
        q = c[min(int(t * (len(c) - 1)) + 2, len(c) - 1)]
        s = r * (1 - (1 - taper) * t)
        for sg in (-1, 1):
            fs.append(ell(p + A([sg * s * 0.42, 0, 0]), (s * 0.68, s * 0.95, s * 0.8), rot(0, 0, sg * 0.55)))
    return su(r * 0.22, *fs)


# ---------------------------------------------------------------- meshing
def grad(f, P, e=0.0015):
    g = np.zeros_like(P)
    for a in range(3):
        d = np.zeros(3)
        d[a] = e
        g[:, a] = f(P + d) - f(P - d)
    return g / np.maximum(np.linalg.norm(g, axis=1, keepdims=True), 1e-12)


def mesh(f, lo, hi, cell, keep=.27, aim=None):
    """Surface nets. Returns (vertices, normals, triangles) wound for Godot (clockwise).
    keep: share of triangles to keep; aim: or how many to aim for."""
    lo, hi = A(lo, float) - cell * 1.5, A(hi, float) + cell * 1.5
    n = np.ceil((hi - lo) / cell).astype(int) + 1
    ax = [lo[i] + cell * np.arange(n[i]) for i in range(3)]
    G = np.stack(np.meshgrid(*ax, indexing="ij"), axis=-1).reshape(-1, 3)
    V = np.concatenate([f(G[i:i + 200000]) for i in range(0, len(G), 200000)]).reshape(n)
    IN = V < 0
    edge = np.concatenate([IN[0].ravel(), IN[-1].ravel(), IN[:, 0].ravel(), IN[:, -1].ravel(), IN[:, :, 0].ravel(), IN[:, :, -1].ravel()])
    if edge.any():
        print("  WARNING: shape touches its bounds", lo, hi)
    c = n - 1
    acc = np.zeros(tuple(c) + (3,))
    cnt = np.zeros(tuple(c))
    corner = [(i, j, k) for i in (0, 1) for j in (0, 1) for k in (0, 1)]

    def sub(a, o):
        return a[o[0]:o[0] + c[0], o[1]:o[1] + c[1], o[2]:o[2] + c[2]]
    for o in corner:
        for a in range(3):
            if o[a]:
                continue
            o2 = list(o)
            o2[a] = 1
            va, vb = sub(V, o), sub(V, o2)
            x = (va < 0) != (vb < 0)
            t = np.where(x, va / np.where(x, va - vb, 1), 0)
            for b in range(3):
                acc[..., b] += np.where(x, t if b == a else o[b], 0)
            cnt += x
    act = cnt > 0
    idx = -np.ones(tuple(c), int)
    idx[act] = np.arange(act.sum())
    cells = np.argwhere(act)
    P = lo + cell * (cells + acc[act] / cnt[act][:, None])
    tris = []
    for a in range(3):
        b, d = (a + 1) % 3, (a + 2) % 3
        s0 = [slice(None)] * 3
        s1 = [slice(None)] * 3
        s0[a], s1[a] = slice(0, -1), slice(1, None)
        A0, A1 = IN[tuple(s0)], IN[tuple(s1)]
        e = np.argwhere(A0 != A1)
        e = e[(e[:, b] > 0) & (e[:, d] > 0) & (e[:, b] < c[b]) & (e[:, d] < c[d])]
        inside_first = A0[tuple(e.T)]

        def at(db, dd):
            q = e.copy()
            q[:, b] -= db
            q[:, d] -= dd
            return idx[tuple(q.T)]
        v00, v10, v11, v01 = at(1, 1), at(0, 1), at(0, 0), at(1, 0)
        q = np.stack([v00, v10, v11, v01], 1)
        q[inside_first] = q[inside_first][:, ::-1]
        # split each quad along its shorter diagonal
        d1 = np.linalg.norm(P[q[:, 0]] - P[q[:, 2]], axis=1)
        d2 = np.linalg.norm(P[q[:, 1]] - P[q[:, 3]], axis=1)
        s = d1 <= d2
        tris += [q[s][:, [0, 1, 2]], q[s][:, [0, 2, 3]], q[~s][:, [0, 1, 3]], q[~s][:, [1, 2, 3]]]
    T = np.concatenate(tris)
    if aim:
        keep = min(1, aim / len(T))
    if keep < 1 and len(T) > 400:
        # spend triangles where the shape curves, not on flat areas
        P, T = fast_simplification.simplify(P.astype("f4"), T.astype("i4"), 1 - keep, agg=3)
        P, T = P.astype(float), T[(T[:, 0] != T[:, 1]) & (T[:, 1] != T[:, 2]) & (T[:, 0] != T[:, 2])]
    # settle the vertices exactly onto the surface
    for _ in range(3):
        g = grad(f, P)
        step = np.clip(f(P), -cell * 0.4, cell * 0.4)
        P = P - g * step[:, None]
    return P, grad(f, P, max(0.0015, cell * 0.2)), T


def occlusion(world, P, N, reach=(0.015, 0.04, 0.09, 0.16)):
    """How open each vertex is to the sky around it, 0 (tucked away) to 1."""
    acc = np.zeros(len(P))
    w = 0.0
    for i, h in enumerate(reach):
        k = 1.0 / (1 + i * 0.4)
        acc += k * np.clip(world(P + N * h) / h, 0, 1)
        w += k
    return acc / w


# ---------------------------------------------------------------- output
def save(path, parts):
    """parts: list of dicts {name, node, slot, piv, v, n, c, t}. Read by bake.gd."""
    head = []
    blob = b""
    for p in parts:
        v = p["v"].astype("<f4").tobytes()
        n = p["n"].astype("<f4").tobytes()
        c = p["c"].astype("<f4").tobytes()
        t = p["t"].astype("<i4").tobytes()
        head.append({"name": p["name"], "node": p["node"], "slot": p["slot"], "piv": [float(x) for x in p.get("piv", (0, 0, 0))], "nv": len(p["v"]), "nt": len(p["t"]), "at": len(blob)})
        blob += v + n + c + t
    h = json.dumps(head).encode()
    with open(path, "wb") as fh:
        fh.write(struct.pack("<I", len(h)) + h + blob)
