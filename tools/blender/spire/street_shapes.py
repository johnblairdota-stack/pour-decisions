"""Shapes a plain box with windows cannot show: open shelters and parking decks, arches, portholes, domes, screens.

A building in the frontage notes (tools/city/frontage/*.json, built by street_frontage.one) may carry "shapes": a list
of pieces added to it. With "open": true the box itself is not drawn, only its shapes (a shelter, a car park, a stand);
with "stilts": true the ground floor is left out and the storeys above stand on the posts its shapes draw.

Every piece hangs on a line: "line": [ax, ay, bx, by], the wall as somebody standing in front of it sees it, a on their
left and b on their right. u is metres from a, "out" is metres towards that person (minus = into the building) and z is
metres above the building's floor. Colours are 6-digit hex.

  win     at [u..], z, w, h, col, frame, fw, rows, cols, out      a flat window or panel with a frame and glazing bars
  arch    at [u..], z, w, h, rise, col, frame, trim, tw, cols     the same with an arched head (rise = w/2 unless given)
  round   at [[u, z, r]..], col, rim, out                           portholes and clock faces
  plate   pts [[u, z]..], col, out, t                             any flat outline lying on the wall
  box     at [u..], out, z, w, d, h, col                          a box whose back is "out" metres in front of the line
  slats   from, to, z, h, every, w, d, out, col, dir "v"|"h"      a screen of battens
  ramp    from, to, o0, o1, z [4 corners], t, col                 a sloping sheet: z at (from,o0) (to,o0) (to,o1) (from,o1)
  posts   at [u..], outs [..], z, h, w, col                       posts, one at every u and out
  beam    p [u, out, z], q [u, out, z], w, col                    one bar
  truss   from, to, z, h, bay, out, w, col                        a frame of posts and rails with a diagonal in each bay
  dots    circles [[u, z, r]..], waves [[u0, u1, z, swing, length]..], every, size, out, col     strings of small lights
  green   from, to, z, h, out, d                                  a planted wall
  rail    from, to, z, h, out, every, col                         a balustrade
  stair   from, to, z0, z1, out, w, col                           a straight flight climbing from "from" to "to"
  fan     at, w, out, z, t, col                                   a half-round canopy
  patch   from, to, z, h, w, ph, cols [hex..], out, seed, fade    a patchwork of panels w x ph; fade: the last colour is commoner low down
  mural   from, to, z, h, cols [hex..], n, seed, out             a painted wall: n overlapping blocks, triangles, discs and arches
  stamp   pts [[u, z]..], at [[u, z, size, degrees]..], col, out  one small outline painted many times over
  text    at, z, size, text, fg, out, down                        words on the wall ("down": one letter under another)
Without a line:
  deck    in, z, t, col                                           a floor plate of the plan, set in by "in"
  drum    xy, r, r1, z, h, n, col, turn                           a round, eight-sided or square shaft (r1 = radius at the top)
  dome    xy, r, h, z, n, col, rib                                half an ellipsoid, with ribs when "rib" has a colour
"""
import math

GREENS = ("2c4420", "37542a", "243a1c", "456333")


class Line:
    def __init__(self, ab):
        ax, ay, bx, by = ab
        self.len = math.dist((ax, ay), (bx, by))
        self.o, self.u = (ax, ay), ((bx - ax) / self.len, (by - ay) / self.len)
        self.n = (self.u[1], -self.u[0])                       # towards the person looking at the wall
        self.h, self.a = math.atan2(self.u[1], self.u[0]), math.atan2(self.n[1], self.n[0])

    def p(self, u, out=0.0):
        return (self.o[0] + self.u[0] * u + self.n[0] * out, self.o[1] + self.u[1] * u + self.n[1] * out)

    def box(self, buf, u, out, z, w, d, h):
        x, y = self.p(u, out + d / 2)
        buf.box(x, y, z, w, d, h, self.h)

    def plate(self, buf, pts, o0, o1):
        """The outline pts [(u, z)] made solid from o0 to o1 in front of the line."""
        if sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(pts, pts[1:] + pts[:1])) < 0:
            pts = pts[::-1]
        n = len(pts)
        vs = [(*self.p(u, o1), z) for u, z in pts] + [(*self.p(u, o0), z) for u, z in pts]
        buf.add(vs, [list(range(n)), list(range(2 * n - 1, n - 1, -1))] + [[(i + 1) % n, i, n + i, n + (i + 1) % n] for i in range(n)])


def _head(u, z, w, h, rise, n=10):
    """The outline of an arched opening, from the foot on the right, over the head, to the foot on the left."""
    sp = z + h - rise
    return [(u + w / 2, z)] + [(u + w / 2 * math.cos(math.pi * k / n), sp + rise * math.sin(math.pi * k / n)) for k in range(n + 1)] + [(u - w / 2, z)]


def _circle(u, z, r, n=16):
    return [(u + r * math.cos(2 * math.pi * k / n), z + r * math.sin(2 * math.pi * k / n)) for k in range(n)]


def _ring(L, buf, a, b, o0, o1, closed=False):
    """A band between two outlines with the same number of points."""
    n = len(a)
    for i in range(n if closed else n - 1):
        j = (i + 1) % n
        L.plate(buf, [a[i], b[i], b[j], a[j]], o0, o1)


def _hash(i, j):
    return ((i * 7349 + j * 9151 + 13) * 2654435761 % 4294967296) / 4294967296.0


def _mix(i, j):
    """Like _hash, without its stripes when both numbers step by one."""
    n = (i * 374761393 + j * 668265263 + 1013904223) & 0xffffffff
    n = ((n ^ (n >> 13)) * 1274126177) & 0xffffffff
    return ((n ^ (n >> 16)) & 0xffffffff) / 4294967296.0


def _pane(K, col):
    return K(col) if col else K.glass


def win(K, L, s, zb):
    w, h, z, fw, out = s["w"], s["h"], zb + s["z"], s.get("fw", 0.08), s.get("out", 0.0)
    fr = K(s.get("frame", "1c1d1f"))
    for u in s["at"]:
        L.box(_pane(K, s.get("col")), u, out, z, w, 0.03, h)
        if fw:
            for zz in (z - fw, z + h):
                L.box(fr, u, out, zz, w + 2 * fw, 0.12, fw)
            for d in (-1, 1):
                L.box(fr, u + d * (w + fw) / 2, out, z, fw, 0.12, h)
        for k in range(1, s.get("cols", 1)):
            L.box(fr, u - w / 2 + w * k / s["cols"], out + 0.03, z, 0.05, 0.03, h)
        for k in range(1, s.get("rows", 1)):
            L.box(fr, u, out + 0.03, z + h * k / s["rows"] - 0.025, w, 0.03, 0.05)


def arch(K, L, s, zb):
    w, h, z, tw, out = s["w"], s["h"], zb + s["z"], s.get("tw", 0.2), s.get("out", 0.0)
    rise = s.get("rise", w / 2)
    for u in s["at"]:
        inner = _head(u, z, w, h, rise)
        L.plate(_pane(K, s.get("col")), inner, out - 0.05, out + 0.03)
        if tw:
            _ring(L, K(s.get("trim", "c9b48c")), inner, _head(u, z, w + 2 * tw, h + tw, rise + tw), out, out + 0.14)
        fr = K(s.get("frame", "1c1d1f"))
        n = s.get("cols", 2)
        for k in range(1, n):
            x = -w / 2 + w * k / n
            L.box(fr, u + x, out + 0.03, z, 0.05, 0.03, h - rise + rise * math.sqrt(max(0.0, 1 - (2 * x / w) ** 2)))
        for zz in ([z + h - rise] if h > rise + 0.3 else []) + ([z + (h - rise) / 2] if h - rise > 1.4 else []):
            L.box(fr, u, out + 0.03, zz, w, 0.03, 0.06)


def patch(K, L, s, zb):
    a, b, cols, seed, out = s.get("from", 0.0), s.get("to", L.len), s["cols"], s.get("seed", 0), s.get("out", 0.0)
    nu, nz = max(1, round((b - a) / s["w"])), max(1, round(s["h"] / s["ph"]))
    w, h = (b - a) / nu, s["h"] / nz
    for i in range(nu):
        lift = h * (0.5 if i % 2 else 0.0)                     # every second column starts half a panel up
        for j in range(nz + (1 if lift else 0)):
            r, z0, z1 = _mix(i + seed, j), max(0.0, j * h - lift), min(s["h"], (j + 1) * h - lift)
            if "fade" in s and r < s["fade"] * (1 - j / nz) ** 2 + 0.12:
                c = cols[-1]
            else:
                c = cols[int(_mix(j + seed, i + 31) * (len(cols) - ("fade" in s)))]
            L.box(K(c), a + (i + 0.5) * w, out, zb + s["z"] + z0, w - 0.03, 0.05, z1 - z0 - 0.03)


def mural(K, L, s, zb):
    a, b, z, h, cols, seed = s.get("from", 0.0), s.get("to", L.len), s["z"], s["h"], s["cols"], s.get("seed", 0)
    for k in range(s.get("n", 24)):
        r = [_mix(k + seed, q) for q in range(5)]
        size = h * (0.16 + 0.32 * r[1])
        u = a + size + (b - a - 2 * size) * (k + r[0]) / s.get("n", 24)
        c = z + size + max(0.0, h - 2 * size) * r[2] ** 1.6
        if r[3] < 0.25:
            pts = _circle(u, c, size)
        elif r[3] < 0.5:
            pts = _head(u, z, size * 1.3, min(h, c - z + size), size * 0.65)
        elif r[3] < 0.75:
            pts = [(u - size, z), (u + size, z), (u + size * (2 * r[4] - 1), min(z + h, c + size))]
        else:
            d = size * 0.5 * (2 * r[4] - 1)
            pts = [(u - size, c - size * 0.6 + d), (u + size, c - size * 0.6 - d), (u + size, c + size * 0.5 - d), (u - size, c + size * 0.5 + d)]
        pts = [(max(a, min(b, x)), zb + max(z, min(z + h, y))) for x, y in pts]
        o = s.get("out", 0.0) + 0.02 + 0.002 * k               # each painted over the last, a hair in front
        L.plate(K(cols[int(_mix(k + seed, 9) * len(cols))]), pts, o - 0.02, o)


def dots(K, L, s, zb):
    buf, every, size, out = K(s.get("col", "e9dfae")), s.get("every", 0.3), s.get("size", 0.09), s.get("out", 0.0)
    for u, z, r in s.get("circles", []):
        n = max(8, int(2 * math.pi * r / every))
        for k in range(n):
            L.box(buf, u + r * math.cos(2 * math.pi * k / n), out, zb + z + r * math.sin(2 * math.pi * k / n), size, size, size)
    for u0, u1, z, swing, length in s.get("waves", []):
        for k in range(int((u1 - u0) / every) + 1):
            u = u0 + k * every
            L.box(buf, u, out, zb + z + swing * math.sin(2 * math.pi * (u - u0) / length), size, size, size)


def truss(K, L, s, zb):
    buf, w, out, z, h = K(s.get("col", "c6ced3")), s.get("w", 0.16), s.get("out", 0.0), zb + s["z"], s["h"]
    a, b = s.get("from", 0.0), s.get("to", L.len)
    n = max(1, round((b - a) / s.get("bay", 4.2)))
    for k in range(n + 1):
        u = a + (b - a) * k / n
        buf.beam((*L.p(u, out), z), (*L.p(u, out), z + h), w)
        if k < n:
            v = a + (b - a) * (k + 1) / n
            buf.beam((*L.p(u, out), z + (0 if k % 2 else h)), (*L.p(v, out), z + (h if k % 2 else 0)), w * 0.6)
    for zz in (z, z + h):
        buf.beam((*L.p(a, out), zz), (*L.p(b, out), zz), w)


def ramp(K, L, s, zb):
    a, b, o0, o1, t, zz = s.get("from", 0.0), s.get("to", L.len), s["o0"], s["o1"], s.get("t", 0.12), s["z"]
    c = [(a, o0), (b, o0), (b, o1), (a, o1)]
    top = [(*L.p(u, o), zb + z) for (u, o), z in zip(c, zz)]
    if o1 < o0:                                                # keep the faces turned outwards whichever way it is noted
        top = top[::-1]
    low = [(x, y, z - t) for x, y, z in top]
    K(s["col"]).add(top + low, [[3, 2, 1, 0], [4, 5, 6, 7]] + [[i, (i + 1) % 4, 4 + (i + 1) % 4, 4 + i] for i in range(4)])


def on_line(K, T, s, zb, G):
    L, do = Line(s["line"]), s["do"]
    a, b = s.get("from", 0.0), s.get("to", L.len)
    if do in ("win", "arch", "dots", "truss", "ramp", "patch", "mural"):
        {"win": win, "arch": arch, "dots": dots, "truss": truss, "ramp": ramp, "patch": patch, "mural": mural}[do](K, L, s, zb)
    elif do == "stamp":
        for u, z, r, deg in s["at"]:
            c, n = math.cos(math.radians(deg)) * r, math.sin(math.radians(deg)) * r
            L.plate(K(s["col"]), [(u + x * c - y * n, zb + z + x * n + y * c) for x, y in s["pts"]], s.get("out", 0.0), s.get("out", 0.0) + 0.03)
    elif do == "round":
        for u, z, r in s["at"]:
            o = s.get("out", 0.0)
            L.plate(_pane(K, s.get("col")), _circle(u, zb + z, r), o - 0.05, o + 0.03)
            _ring(L, K(s.get("rim", "c9cdce")), _circle(u, zb + z, r), _circle(u, zb + z, r + s.get("rw", 0.12)), o, o + 0.1, True)
    elif do == "plate":
        out = s.get("out", 0.0)
        L.plate(K(s["col"]), [(u, zb + z) for u, z in s["pts"]], out, out + s.get("t", 0.06))
    elif do == "box":
        for u in s["at"]:
            L.box(K(s["col"]), u, s.get("out", 0.0), zb + s["z"], s["w"], s["d"], s["h"])
    elif do == "slats":
        buf, ev, w, d, out = K(s["col"]), s.get("every", 0.5), s.get("w", 0.12), s.get("d", 0.15), s.get("out", 0.05)
        if s.get("dir", "v") == "v":
            for k in range(int((b - a) / ev) + 1):
                L.box(buf, a + k * ev, out, zb + s["z"], w, d, s["h"])
        else:
            for k in range(int(s["h"] / ev) + 1):
                L.box(buf, (a + b) / 2, out, zb + s["z"] + k * ev, b - a, d, w)
    elif do == "posts":
        for u in s["at"]:
            for o in s.get("outs", [0.0]):
                x, y = L.p(u, o)
                foot = min(zb + s.get("z", 0.0), G.z(x, y) - 0.2) if not s.get("z") else zb + s["z"]
                K(s["col"]).box(x, y, foot, s.get("w", 0.3), s.get("w", 0.3), zb + s.get("z", 0.0) + s["h"] - foot, L.h)
    elif do == "beam":
        p, q = s["p"], s["q"]
        K(s["col"]).beam((*L.p(p[0], p[1]), zb + p[2]), (*L.p(q[0], q[1]), zb + q[2]), s.get("w", 0.2), s.get("wh"))
    elif do == "green":
        nu, nz = max(1, int((b - a) / 0.3)), max(1, int(s["h"] / 0.3))
        for i in range(nu):
            for j in range(nz):
                r = _hash(i, j)
                L.box(K(GREENS[int(r * 4)]), a + (i + 0.5) * (b - a) / nu, s.get("out", 0.0), zb + s["z"] + j * s["h"] / nz, (b - a) / nu * 1.4,
                      s.get("d", 0.3) * (0.4 + 0.8 * r), s["h"] / nz * 1.4)
    elif do == "rail":
        buf, h, out = K(s["col"]), s.get("h", 1.0), s.get("out", 0.0)
        for z in (0.1, h):
            L.box(buf, (a + b) / 2, out, zb + s["z"] + z - 0.05, b - a, 0.06, 0.06)
        for k in range(int((b - a) / s.get("every", 0.14)) + 1):
            L.box(buf, a + k * s.get("every", 0.14), out + 0.02, zb + s["z"], s.get("w", 0.03), 0.03, h)
    elif do == "stair":
        n = max(2, round(abs(s["z1"] - s["z0"]) / 0.18))
        w, out, buf = s.get("w", 1.4), s.get("out", 0.0), K(s["col"])
        for k in range(n):
            L.box(buf, a + (b - a) * (k + 0.5) / n, out, zb + s["z0"] + (s["z1"] - s["z0"]) * (k + 1) / n - 0.06, abs(b - a) / n, w, 0.06)
        for o in (out, out + w):
            for lift, t in ((-0.1, 0.25), (0.9, 0.07)):
                buf.beam((*L.p(a, o), zb + s["z0"] + lift), (*L.p(b, o), zb + s["z1"] + lift), 0.07, t)
    elif do == "fan":
        n, w, out, t = 14, s["w"], s["out"], s.get("t", 0.35)
        ring = [L.p(s["at"] - w / 2 * math.cos(math.pi * k / n), out * math.sin(math.pi * k / n)) for k in range(n + 1)]
        K(s["col"]).prism(ring, zb + s["z"], zb + s["z"] + t)
    elif do == "text":
        rgb = tuple((int(s.get("fg", "202020")[i:i + 2], 16) / 255.0) ** 2.2 for i in (0, 2, 4))
        for k, word in enumerate(s["text"] if s.get("down") else [s["text"]]):
            x, y = L.p(s["at"], s.get("out", 0.1))
            T.append((word, (x, y, zb + s["z"] - k * s["size"] * 1.25), L.a, s["size"], rgb))
    else:
        raise ValueError("street_shapes: no shape called %r" % do)


def build(K, T, b, ring, zb, G):
    import street_frontage as SF
    for s in b["shapes"]:
        do = s["do"]
        if do == "deck":
            K(s["col"]).prism(SF.inset(ring, s["in"]) if s.get("in") else ring, zb + s["z"], zb + s["z"] + s.get("t", 0.3))
        elif do in ("drum", "dome"):
            (x, y), n, r = s["xy"], s.get("n", 16), s["r"]
            turn = math.radians(s.get("turn", 0.0))
            loop = lambda q: [(x + q * math.cos(turn + 2 * math.pi * k / n), y + q * math.sin(turn + 2 * math.pi * k / n)) for k in range(n)]  # noqa: E731
            if do == "drum":
                K(s["col"]).loft(loop(r), zb + s["z"], loop(max(0.02, s.get("r1", r))), zb + s["z"] + s["h"])
                continue
            rows = [(max(0.02, r * math.cos(math.pi / 2 * k / 6)), zb + s["z"] + s["h"] * math.sin(math.pi / 2 * k / 6)) for k in range(7)]
            for (r0, z0), (r1, z1) in zip(rows, rows[1:]):
                _pane(K, s.get("col")).loft(loop(r0), z0, loop(r1), z1)
                if s.get("rib"):
                    for p, q in zip(loop(r0), loop(r1)):
                        K(s["rib"]).beam((*p, z0), (*q, z1), 0.1)
                    lo = loop(r0)
                    for p, q in zip(lo, lo[1:] + lo[:1]):
                        K(s["rib"]).beam((*p, z0), (*q, z0), 0.08)
        else:
            on_line(K, T, s, zb, G)
