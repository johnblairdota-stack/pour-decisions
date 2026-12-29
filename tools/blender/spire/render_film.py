"""The Spire fly-in as a film: one camera flight through the Brisbane model, frame by frame, from high
in the cloud in the cloud down to the floor pick's own view, where the game takes over standing still.

    python tools/blender/spire/render_film.py <out_dir> [tower=spire] [from=0] [to=N] [w=1280] [fps=24] [tiles=<dir>] [--cams]

The camera swings round the tower as it comes down (so the city really moves past: near things faster
than far ones), always looking at the tower, and closes on it at a steady rate: every second takes
the same share off the distance left. Frames already in <out_dir> are skipped, so a run can be done
in pieces. <out_dir>/cams.json holds every frame's camera (the model's metres, z AHD): the game flies
its own camera down the same line while the film hands over. --cams writes only that.
Rendered in strips (the whole frame with denoising runs the cloud machine out of memory)."""
import json
import math
import os
import sys

S = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, S)

T = (0.0, 0.0, 80.0)              # what it looks at on the way in: the tower's middle
HDIR = (-0.682, 0.731)            # from the tower towards where it ends up (over Ann St: the game's own side)
S0, S1 = 2800.0, 270.0            # m from the tower, start and end of the long run in
DUR = 5.6                         # s: the long run in
AZ0, EL0, EL1 = 32.0, 36.0, 24.0  # degrees: round from the end line at the start, up at the start and end
SWING = 0.8                       # of the time: the swing round and down is over by then
LENS = 21.7                       # the game's own 50 degree lens
# The last leg: on down to the floor pick's own view, so the game takes over standing still.
# END is the game's floor pick camera for the first deck (L06) and what it looks at, in the model's
# metres (the game prints them: --pickplay=spire --pickfloor=0 --arrivedbg, "FILMDBG", turned back
# through SpireSite.g). It stays over the towers across Ann St (they reach 127 m AHD) until it is
# OVER_OUT m off the face, and comes down the face from there.
END = ((-21.673, 23.822, 43.978), (-7.386, 8.502, 42.51))
OVER_OUT, OVER_Z = 28.0, 154.0
LEG = (2.1, 1.9)                  # s: to the point over the street, and down the face
TOTAL = DUR + LEG[0] + LEG[1]
STREET_UNDER = 150.0              # m AHD: below this the street layer is also built under the camera, not only at what it looks at
# A tower with decks to pick (FLOORS: how many, m apart, film frames a deck) ends another way: END is
# the first deck's view, and every deck above it has the same view FLOORS[1] m higher. The film comes
# in to the TOP deck's view and then runs straight down the face at a steady rate, standing on each
# deck's own view for exactly one frame, down to the first. The game stops the film on the frame of
# the deck the crew is up to (cams.json "floors": deck -> frame), so it never flies past them.
FLOORS = None
FPS = 24
# From the end of the run in, those frames are WIDE: a fisheye picture (the angle off its middle is
# the distance from the picture's middle, WIDE_PPD pixels a degree), looking the floor pick's way but
# WIDE_PITCH degrees down, that takes in everything from the floor pick's level view to nearly
# straight down. The game cuts its own view out of it (shaders/fly_wide.gdshader), so its camera can
# look down onto whichever deck it is going to stop at and level out as it gets there.
WIDE_PITCH, WIDE_PPD, WIDE_SIZE = -33.0, 14.0, (1280, 1568)
WIDE_FAR = 5000.0                 # m: a wide frame's tiles, where they are picked (a tower with a `clear`)
WIDE_FOV = 140.0                  # degrees across the whole fisheye: its corners are needed, so it is rendered bigger and cut down to WIDE_SIZE
IN_T = 2.0                        # s, about: from the run in to the top deck's view (rounded so that lands on a frame)
CUT_Z = float(os.environ.get("CUT_Z", "42.35"))   # AHD: the tower's cut off here (the game's first deck: it isn't built yet)


# Every tower's flight is this one, with its own numbers. `end` is the game's floor pick camera where
# the tower has one. The others are PROVISIONAL (a view of the tower's lower floors from `hdir`, set
# only so the flight can be judged): they get the game's real view, the cut at the first deck and a
# full render once their level exists. None of this says anything about equipment or how a tower's
# poured. Places are in the model's metres (x east, y north of Spire, z AHD).
TOWERS = {
    "spire": {"t": T, "hdir": HDIR, "end": END, "over": (OVER_OUT, OVER_Z), "cut": CUT_Z, "floors": (34, 2.9, 2)},
    # Howard Smith Wharves: low, on the river bank under the Story Bridge (deck about 80 m AHD overhead):
    # in from over the river, well over the bridge until it's close.
    "hsw": {"t": (621.0, 25.0, 12.0), "hdir": (0.26, -0.966), "s": (2800.0, 320.0), "el": (36.0, 26.0),
            "end_at": (95.0, 22.0, 10.0), "over": (140.0, 118.0)},
    # 1 William St: 267 m, the river and the expressway on its south-west side: in from over the river.
    "william1": {"t": (-494.0, -1345.0, 120.0), "hdir": (-0.707, -0.707), "s": (3000.0, 420.0), "el": (36.0, 22.0),
                 "end_at": (150.0, 60.0, 55.0), "over": (190.0, 200.0)},
    # Queen's Wharf: beside it, the same bank: in from over the river and the Neville Bonner Bridge.
    "queenswharf": {"t": (-533.0, -1168.0, 70.0), "hdir": (-0.80, -0.60), "s": (3000.0, 380.0), "el": (36.0, 22.0),
                    "end_at": (240.0, 75.0, 60.0), "over": (200.0, 170.0)},
    # Brisbane Skytower: 277 m, the City Botanic Gardens to its south-east: in from over the gardens.
    "skytower": {"t": (-207.0, -978.0, 125.0), "hdir": (0.50, -0.866), "s": (3000.0, 430.0), "el": (36.0, 22.0),
                 "end_at": (160.0, 65.0, 60.0), "over": (200.0, 215.0)},
    # The Tannery (West End, mid-build, tannery.py): 48 m when done, in among 8 to 12 storey blocks on the river
    # bend. In from over the Hill End reach, the way the developer's drone photo looks at it (south-west).
    "tannery": {"t": (-3065.5, -2648.7, 22.0), "hdir": (-0.81, -0.58), "s": (2800.0, 300.0), "el": (36.0, 22.0),
                "end_at": (110.0, 45.0, 22.0), "over": (120.0, 90.0)},
    # Riverlight (Hamilton Reach): the game's own tower, 11 decks. `end` is its floor pick camera for the first
    # deck (game 1.6, 4.7, 16.9 looking at 1.6, 3.2, -4.0: the game's map frame is turned 14.4 degrees, x west,
    # z north, its origin 15.8 m east and 9.5 m north of Riverlight's centroid, y = AHD - 3.5). In from the
    # east-north-east, so the reach runs away up the frame to the city. The finished building in the model is
    # cleared off the site (`clear`: surrounds.gd SITE_CLEAR, the game's map frame): the game draws its own.
    "riverlight": {"t": (5426.3, 2135.5, 20.0), "hdir": (0.249, 0.969), "s": (2800.0, 230.0), "el": (36.0, 24.0), "az": -48.0,
                   "end": ((5424.42, 2162.65, 8.2), (5419.22, 2142.41, 6.7)), "over": (28.0, 60.0), "floors": (11, 3.0, 4),
                   "clear": {"origin": (5404.10, 2140.61), "turn": 14.4,
                             "rects": [(-45, -14, 95, 38), (-50, 10, 88, 22), (-26, -32, 46, 19)], "pad": 8.0},
                   "far": 8000.0,
                   # (the golf course east of the site runs on into the next tile: with the street layer on one half
                   # only, it showed as a bright green wedge with a straight edge)
                   "street_at": [(6150.0, 2250.0)]},     # (one tile more: four ran a 22-frame run out of memory)
    # Bowen Hills (the boom truck tutorial, scripts/bowen.gd, bowen_film.gd): John's pour of 1 Dec 2026 was in the dig
    # where the west half of the Showgrounds stables stood, south-east of the oval (he marked it, 29 Dec 2026). The site
    # as it is now is in tools/city/parks/bowen_hills_site.json. The ground is at about 7.8 m AHD. The tutorial has no
    # floor pick, so the film ends 90 m east-north-east of the dig, 54 m up over the stables' east half, looking down
    # the line of the sheds into the dig with the oval beside it (from the north the bigger sheds there hide it), and
    # the game fades from there onto its own dig.
    "bowen": {"t": (329.8, 1426.0, 7.8), "hdir": (0.87, 0.49), "s": (2800.0, 300.0), "el": (36.0, 24.0),
              "end_at": (90.0, 62.0, 7.8), "over": (160.0, 100.0)},
}
TOWER = "spire"


def use(tower):
    """Fly this tower's flight from here on."""
    global TOWER, T, HDIR, S0, S1, EL0, EL1, END, OVER_OUT, OVER_Z, CUT_Z, FLOORS, TOTAL, AZ0
    c = TOWERS[tower]
    TOWER, T, HDIR = tower, c["t"], c["hdir"]
    S0, S1 = c.get("s", (2800.0, 270.0))
    EL0, EL1 = c.get("el", (36.0, 24.0))
    AZ0 = c.get("az", 32.0)
    OVER_OUT, OVER_Z = c["over"]
    CUT_Z = c.get("cut")
    if "end" in c:
        END = c["end"]
    else:
        out, z, look_z = c["end_at"]         # (m out along hdir, the camera's height, the height it looks at)
        END = ((T[0] + HDIR[0] * out, T[1] + HDIR[1] * out, z), (T[0], T[1], look_z))
    FLOORS = c.get("floors")
    TOTAL = floor_frame(0) / FPS if FLOORS else DUR + LEG[0] + LEG[1]


def top_frame():
    """The frame that stands on the top deck's view."""
    return int(math.ceil((DUR + IN_T) * FPS))


def floor_frame(i):
    """The frame that stands on deck i's view (0 = the first deck, the film's last frame)."""
    return top_frame() + (FLOORS[0] - 1 - i) * FLOORS[2]


def wide_from():
    """The first wide frame (none: -1)."""
    return int(math.floor(DUR * FPS)) + 1 if FLOORS else -1


def wide_dir():
    """Where the middle of a wide frame looks (a unit vector, the model's metres)."""
    e, f = END
    n = math.hypot(f[0] - e[0], f[1] - e[1])
    c, s_ = math.cos(math.radians(WIDE_PITCH)), math.sin(math.radians(WIDE_PITCH))
    return ((f[0] - e[0]) / n * c, (f[1] - e[1]) / n * c, s_)


def shoot_wide(i, dst, y0=0.0, y1=1.0):
    """Frame i as a wide frame (y0..y1 of its height, from the bottom)."""
    import bpy
    import preview as P
    from mathutils import Vector
    cam = P.camera("cam_cbd")
    cam.data.type = "PANO"
    cam.data.panorama_type = "FISHEYE_EQUIDISTANT"
    w, h = WIDE_SIZE
    cam.data.fisheye_fov = math.radians(WIDE_FOV)
    full = int(round(WIDE_FOV * WIDE_PPD))            # (the whole square fisheye, of which WIDE_SIZE is the middle)
    cam.data.sensor_fit = "AUTO"
    cam.data.clip_start, cam.data.clip_end = 1.0, 8000
    cam.location = Vector(cam_at(i / FPS)[0])
    cam.rotation_euler = Vector(wide_dir()).to_track_quat("-Z", "Y").to_euler()
    sc = bpy.context.scene
    sc.render.border_min_x, sc.render.border_max_x = (full - w) / 2.0 / full, (full + w) / 2.0 / full
    sc.render.border_min_y, sc.render.border_max_y = ((full - h) / 2.0 + y0 * h) / full, ((full - h) / 2.0 + y1 * h) / full
    P.hide(["logistics"], True)
    P.render(dst, full, full)


def _down(t):
    """In to the top deck's view, then straight down the face."""
    e, f = END
    n, dz, per = FLOORS
    rise = (n - 1) * dz
    t_top = top_frame() / FPS
    v = dz * FPS / per                                   # (m/s down the face)
    top = (e[0], e[1], e[2] + rise)
    if t >= t_top:
        z = max(e[2], top[2] - v * (t - t_top))
        return (e[0], e[1], z), (f[0], f[1], f[2] + z - e[2])
    p0, a = run_in(DUR), run_in(DUR - 0.01)
    v0 = tuple((p0[i] - a[i]) / 0.01 for i in range(3))
    d = t_top - DUR
    p = _herm(p0, v0, top, (0.0, 0.0, -v), (t - DUR) / d, d)   # (already going down at the face's rate as it gets there)
    k = smooth(0.0, 0.9, (t - DUR) / d)
    look = (f[0], f[1], f[2] + rise)
    return p, tuple(T[i] + (look[i] - T[i]) * k for i in range(3))


def smooth(a, b, x):
    u = min(1.0, max(0.0, (x - a) / (b - a)))
    return u * u * (3.0 - 2.0 * u)


def run_in(t):
    s = S0 * math.exp(-math.log(S0 / S1) * t / DUR)
    f = smooth(0.0, SWING * DUR, t)
    az = math.radians(AZ0 * (1.0 - f))
    el = math.radians(EL0 + (EL1 - EL0) * f)
    hx = HDIR[0] * math.cos(az) - HDIR[1] * math.sin(az)
    hy = HDIR[0] * math.sin(az) + HDIR[1] * math.cos(az)
    return (T[0] + hx * s * math.cos(el), T[1] + hy * s * math.cos(el), T[2] + s * math.sin(el))


def _herm(p0, m0, p1, m1, u, d):
    h00, h10 = 2 * u ** 3 - 3 * u ** 2 + 1, u ** 3 - 2 * u ** 2 + u
    h01, h11 = -2 * u ** 3 + 3 * u ** 2, u ** 3 - u ** 2
    return tuple(h00 * p0[i] + h10 * d * m0[i] + h01 * p1[i] + h11 * d * m1[i] for i in range(3))


def _over():
    e, f = END
    n = (e[0] - f[0], e[1] - f[1])
    k = OVER_OUT / math.hypot(*n)
    return (f[0] + n[0] * k, f[1] + n[1] * k, OVER_Z)


def cam_at(t):
    """The camera t s in: (place, what it looks at)."""
    if t <= DUR:
        return run_in(t), T
    if FLOORS:
        return _down(t)
    p0, k, e = run_in(DUR), _over(), END[0]
    a = run_in(DUR - 0.01)
    v0 = tuple((p0[i] - a[i]) / 0.01 for i in range(3))             # (it leaves the run in at the run in's own speed)
    vk = tuple((e[i] - k[i]) / LEG[1] * (1.4 if i == 2 else 1.0) + (0.0 if i == 2 else (k[i] - p0[i]) * 0.12) for i in range(3))   # (turning down at the point over the street)
    x = t - DUR
    if x <= LEG[0]:
        p = _herm(p0, v0, k, vk, x / LEG[0], LEG[0])
    else:
        p = _herm(k, vk, e, (0.0, 0.0, 0.0), min(1.0, (x - LEG[0]) / LEG[1]), LEG[1])
    f = smooth(0.0, 0.85, x / (LEG[0] + LEG[1]))
    return p, tuple(T[i] + (END[1][i] - T[i]) * f for i in range(3))


def cut_tower(_meta):
    if CUT_Z is None:          # (a provisional flight: the finished tower)
        return
    """The tower's not built yet in the game: cut it (and its core) off level at the first deck."""
    import bmesh
    import bpy
    from mathutils import Vector
    for ob in bpy.data.objects:
        if ob.type != "MESH" or not ob.name.startswith(("SPIRE_", "CORE_", "SLAB_")):
            continue
        inv = ob.matrix_world.inverted()
        bm = bmesh.new()
        bm.from_mesh(ob.data)
        if not bm.verts or max((ob.matrix_world @ v.co).z for v in bm.verts) <= CUT_Z:
            bm.free()
            continue
        bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=inv @ Vector((0, 0, CUT_Z)),
                                   plane_no=inv.to_3x3() @ Vector((0, 0, 1)),
                                   clear_outer=True)
        bm.to_mesh(ob.data)
        bm.free()
        if not ob.data.polygons:
            ob.hide_render = True
    # (what the cut lays bare: the first deck is formwork ply, as the game shows it, and the plate under
    # the tower's foot is plain concrete, not the black it has when the tower hides it)
    for pre, nm, col in (("SLAB_L06", "film_deck_ply", (0.72, 0.36, 0.13)), (("SPIRE_base_fill", "SPIRE_storeys"), "film_base", (0.9, 0.88, 0.84))):
        m = bpy.data.materials.new(nm)
        m.diffuse_color = col + (1.0,)
        m.use_nodes = True
        b = m.node_tree.nodes.get("Principled BSDF")
        b.inputs["Base Color"].default_value = col + (1.0,)
        b.inputs["Roughness"].default_value = 0.85
        for ob in bpy.data.objects:
            if ob.type == "MESH" and ob.name.startswith(pre):
                ob.data.materials.clear()
                ob.data.materials.append(m)


def site_contains(c, x, y, pad=0.0):
    """Is the model's spot x, y on the cleared site c (TOWERS[..]["clear"], rects in the game's map frame)?"""
    a = math.radians(c["turn"])
    e, n = x - c["origin"][0], y - c["origin"][1]
    mx, mz = -(e * math.cos(a) - n * math.sin(a)), e * math.sin(a) + n * math.cos(a)
    return any(r[0] - pad <= mx <= r[0] + r[2] + pad and r[1] - pad <= mz <= r[1] + r[3] + pad for r in c["rects"])


def clear_site():
    """A tower the game builds itself: what the model has standing on its site (the finished building, its
    trees and paths) is taken off, and the site is bare ground, a little above the model's own."""
    c = TOWERS[TOWER].get("clear")
    if not c:
        return
    import bmesh
    import bpy
    from mathutils import Vector
    a = math.radians(c["turn"])
    ox, oy = c["origin"]

    def to_map(x, y):                       # (the model's metres -> the game's map frame: x west, z north)
        e, n = x - ox, y - oy
        return -(e * math.cos(a) - n * math.sin(a)), e * math.sin(a) + n * math.cos(a)

    def to_model(mx, mz):
        e2, n2 = -mx, mz
        return ox + e2 * math.cos(a) + n2 * math.sin(a), oy - e2 * math.sin(a) + n2 * math.cos(a)

    def inside(x, y, pad=0.0):
        mx, mz = to_map(x, y)
        return any(r[0] - pad <= mx <= r[0] + r[2] + pad and r[1] - pad <= mz <= r[1] + r[3] + pad for r in c["rects"])

    sd = sys.modules.get("street_detail")

    def on_road(x, y):                      # the bare ground stops at the kerb of a street the street layer has laid
        for R in (sd.ROADS if sd else ()):  # ("big white boxes on the ground that extend onto the roads": John, 8 Dec)
            d, _h, _s, half = R.near(x, y)[:4]
            if d < half + 1.2:
                return True
        return False

    cx, cy = to_model(0.0, 0.0)
    grounds = []
    cells = set()                           # where a building came down, in 2 m cells: its rule-built balconies go too
    for ob in sorted(bpy.data.objects, key=lambda o: o.name.startswith("street_auto")):
        if ob.type != "MESH" or ob.hide_render:            # (the street layer hides the coarse ground it replaces: a hidden object has no mesh to read)
            continue
        mw = ob.matrix_world
        if not any(math.hypot((mw @ Vector(k)).x - cx, (mw @ Vector(k)).y - cy) < 900.0 for k in ob.bound_box):
            continue
        if "ground" in ob.name:
            grounds.append(ob)
            print("site ground:", ob.name, flush=True)
            continue
        if "river" in ob.name or "water" in ob.name:
            continue
        bm = bmesh.new()
        bm.from_mesh(ob.data)
        tree = "tree" in ob.name
        if ob.name.startswith("street_auto"):
            def by_wall(f):
                p = mw @ f.calc_center_median()
                i, j = int(p.x // 2), int(p.y // 2)
                return any((i + a_, j + b_) in cells for a_ in (-1, 0, 1) for b_ in (-1, 0, 1))
            hit = [f for f in bm.faces if by_wall(f)]
        else:
            hit = [f for f in bm.faces if inside(*(mw @ f.calc_center_median()).xy, pad=c.get("pad", 0.0) * (2.5 if tree else 1.0))]
        gone = set(hit)
        if hit and ob.name.startswith(("bldg_", "city_detail_")):
            # (a building that stands on the site at all goes whole, piece by connected piece: no wall left half standing)
            todo = list(hit)
            while todo:
                f = todo.pop()
                for e in f.edges:
                    for g in e.link_faces:
                        if g not in gone:
                            gone.add(g)
                            todo.append(g)
        gone = list(gone)
        if ob.name.startswith("bldg_"):
            for f in gone:
                for e in f.edges:           # (along each wall, not only at its corners)
                    p, q = mw @ e.verts[0].co, mw @ e.verts[1].co
                    n_ = int(math.hypot(q.x - p.x, q.y - p.y) / 1.5) + 1
                    for k in range(n_ + 1):
                        cells.add((int((p.x + (q.x - p.x) * k / n_) // 2), int((p.y + (q.y - p.y) * k / n_) // 2)))
        if gone:
            bmesh.ops.delete(bm, geom=gone, context="FACES")
            bm.to_mesh(ob.data)
        bm.free()
    m = bpy.data.materials.new("film_site_ground")
    col = (0.42, 0.40, 0.37)
    m.diffuse_color = col + (1.0,)
    m.use_nodes = True
    b = m.node_tree.nodes.get("Principled BSDF")
    b.inputs["Base Color"].default_value = col + (1.0,)
    b.inputs["Roughness"].default_value = 0.95
    dg = bpy.context.evaluated_depsgraph_get()
    import numpy as np
    # (one height grid over all the rects together: a grid per rect left overlapping sheets at slightly different heights, which showed as a black slot)
    step = 2.0
    in_map = lambda mx, mz: any(r[0] <= mx <= r[0] + r[2] and r[1] <= mz <= r[1] + r[3] for r in c["rects"])
    x0, z0 = min(r[0] for r in c["rects"]), min(r[1] for r in c["rects"])
    nx = int(math.ceil((max(r[0] + r[2] for r in c["rects"]) - x0) / step))
    nz = int(math.ceil((max(r[1] + r[3] for r in c["rects"]) - z0) / step))
    zs = np.full((nz + 1, nx + 1), np.nan)
    xy = {}
    for j in range(nz + 1):
        for i in range(nx + 1):
            x, y = to_model(x0 + i * step, z0 + j * step)
            xy[j, i] = (x, y)
            for g in grounds:
                inv = g.matrix_world.inverted()
                ok, loc, _n, _i = g.evaluated_get(dg).ray_cast(inv @ Vector((x, y, 200.0)), inv.to_3x3() @ Vector((0, 0, -1)))
                if ok:
                    z = (g.matrix_world @ loc).z
                    zs[j, i] = z if np.isnan(zs[j, i]) else max(zs[j, i], z)
    zs[np.isnan(zs)] = np.nanmedian(zs)
    # (the highest ground within 6 m, so no bump of the model's ground comes up through it, then smoothed)
    pad = np.pad(zs, 3, mode="edge")
    hi = np.max([pad[a_:a_ + nz + 1, b_:b_ + nx + 1] for a_ in range(7) for b_ in range(7)], axis=0)
    pad = np.pad(hi, 3, mode="edge")
    hi = np.mean([pad[a_:a_ + nz + 1, b_:b_ + nx + 1] for a_ in range(7) for b_ in range(7)], axis=0)
    verts = [(xy[j, i][0], xy[j, i][1], float(hi[j, i]) + 0.25) for j in range(nz + 1) for i in range(nx + 1)]
    faces = []
    for j in range(nz):
        for i in range(nx):
            mx_, mz_ = x0 + (i + 0.5) * step, z0 + (j + 0.5) * step
            if not in_map(mx_, mz_):
                continue
            cx_, cy_ = to_model(mx_, mz_)
            deep = all(in_map(mx_ + dx, mz_ + dz) for dx in (-8.0, 0.0, 8.0) for dz in (-8.0, 0.0, 8.0))
            if not deep and on_road(cx_, cy_):      # (the bare ground stops at a street only near the site's edge)
                continue
            k = j * (nx + 1) + i
            faces.append((k, k + nx + 1, k + nx + 2, k + 1))        # (the map frame is mirrored: wound to face up)
    me = bpy.data.meshes.new("film_site_ground")
    me.from_pydata(verts, [], faces)
    me.materials.append(m)
    for poly in me.polygons:
        poly.use_smooth = True
    bpy.context.scene.collection.objects.link(bpy.data.objects.new("film_site_ground", me))


def main():
    argv = sys.argv[1:]
    out = os.path.abspath(argv[0])
    os.makedirs(out, exist_ok=True)
    num = lambda k, d: type(d)(next((a[len(k) + 1:] for a in argv if a.startswith(k + "=")), d))
    global FPS
    fps, w = num("fps", 24), num("w", 1280)
    FPS = fps
    use(next((a[6:] for a in argv if a.startswith("tower=")), "spire"))
    n = int(round(TOTAL * fps)) + 1
    f0, f1 = num("from", 0), min(n, num("to", n))
    h = w * 9 // 16
    json.dump({"tower": TOWER, "provisional": "end" not in TOWERS[TOWER], "fps": fps, "frames": n, "dur": TOTAL, "run_in": DUR, "target": T, "lens": LENS,
               "floors": [floor_frame(i) for i in range(FLOORS[0])] if FLOORS else [],
               "wide": {"from": wide_from(), "dir": [round(v, 5) for v in wide_dir()], "ppd": WIDE_PPD, "size": list(WIDE_SIZE)} if FLOORS else {},
               "cams": [[round(v, 2) for v in cam_at(i / fps)[0]] for i in range(n)],
               "looks": [[round(v, 2) for v in cam_at(i / fps)[1]] for i in range(n)]}, open(os.path.join(out, "cams.json"), "w"))
    if "--cams" in argv:
        return
    import bpy
    import build_all
    import preview as P
    import render_cbd as R
    from PIL import Image
    tiles_dir = next((a[6:] for a in argv if a.startswith("tiles=")), None)
    blend = next((a[6:] for a in argv if a.startswith("blend=")), None)
    if blend:                                               # (the scene built by the run before this one, in a fresh process)
        bpy.ops.wm.open_mainfile(filepath=blend)
    elif tiles_dir:
        # (the whole city no longer builds in one go: load only the 1 km tiles these frames can see,
        # from tools/city/tiles.py bake. Run a few dozen frames a process (from= to=) so the high
        # frames' many tiles are not held for the low ones.)
        sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "city"))
        import tiles as TL
        index = json.load(open(os.path.join(tiles_dir, "index.json")))
        only_i = next(([int(v) for v in x[5:].split(",")] for x in argv if x.startswith("only=")), None)
        frames = only_i or range(f0, f1)                   # (only= picks frames: judge wide/ordinary by those, not by to=)
        half = math.pi if 0 <= wide_from() <= max(frames) else math.atan(18.0 / LENS)
        cams = []
        for i in (only_i or range(f0, f1)):
            (x, y, _z), look = cam_at(i / fps)
            cams.append((x, y, math.atan2(look[1] - y, look[0] - x), half))
        want = TL.tiles_for(index, cams)
        if half == math.pi and ("clear" in TOWERS[TOWER] or FLOORS):   # (Spire's wide frames too: all 334 tiles crawl in)
            # (the wide frames are low over the site and look one way: only the tiles within WIDE_FAR m on that
            # side, and the ones right round the site. All 334 took 1 h 44 min to load.)
            wd = wide_dir()

            def seen(name):
                e, n_ = (int(v) for v in name.split("_"))
                x0, y0, x1, y1 = TL.tile_box(e, n_)
                dx, dy = (x0 + x1) / 2 - END[0][0], (y0 + y1) / 2 - END[0][1]
                d = math.hypot(dx, dy)
                return d < 1500.0 or (d < WIDE_FAR and (dx * wd[0] + dy * wd[1]) / d > math.cos(math.radians(105.0)))
            want = {k: v for k, v in want.items() if seen(k)}
        far = TOWERS[TOWER].get("far")
        if far and half != math.pi:
            # (a flight that looks a long way over the city: only the tiles within `far` m of a camera)
            def near(name):
                e, n_ = (int(v) for v in name.split("_"))
                x0, y0, x1, y1 = TL.tile_box(e, n_)
                return any(math.hypot((x0 + x1) / 2 - c_[0], (y0 + y1) / 2 - c_[1]) < far for c_ in cams)
            want = {k: v for k, v in want.items() if near(k)}
        st = TL.load(tiles_dir, want)
        st.pop("ground")
        print("tiles loaded:", json.dumps(st), flush=True)
        extra = next((a[6:] for a in argv if a.startswith("extra=")), None)
        if extra:
            # extra=street_detail street=<m>: the street layer (real tree shapes, kerbs, road paint, building fronts) for
            # the street tiles within <m> of where these frames fly and of what they look at (John, 7 Dec: "I want the
            # front to exist on the fly over"). Without it a film shows the plain city tiles only.
            pts = []
            for i in (only_i or range(f0, f1)):
                pos, look = cam_at(i / fps)
                pts.append(look[:2])
                if pos[2] < STREET_UNDER:                   # high up, the streets under the camera are too small to
                    pts.append(pos[:2])                     # see and their tiles ran a 45-frame run out of memory
            pts += [tuple(p) for p in TOWERS[TOWER].get("street_at", [])]
            mod = __import__(extra)
            c = TOWERS[TOWER].get("clear")
            if c:                                           # a noted tower on the game's own site (the finished Riverlight)
                import street_park                          # is not built at all, nor a noted thing there (its pool):
                import street_towers                        # clear_site() left pieces of them standing
                street_towers.OFF_SITE = street_park.OFF_SITE = lambda x, y: site_contains(c, x, y)
            if c and hasattr(mod, "NO_TREES"):              # the cleared site stays bare: no street trees grow on it
                a = math.radians(c["turn"])
                for rx, rz, rw, rd in c["rects"]:
                    cs = [(c["origin"][0] - mx * math.cos(a) + mz * math.sin(a), c["origin"][1] + mx * math.sin(a) + mz * math.cos(a))
                          for mx, mz in ((rx - 8, rz - 8), (rx + rw + 8, rz - 8), (rx + rw + 8, rz + rd + 8), (rx - 8, rz + rd + 8))]
                    mod.NO_TREES.append([min(p[0] for p in cs), min(p[1] for p in cs), max(p[0] for p in cs), max(p[1] for p in cs)])
            print("extra:", json.dumps(mod.after_load(argv, points=pts)), flush=True)
        cut_tower(None)
        clear_site()
    else:
        cut_tower(build_all.build_all(None, write_meta=False))
    if os.environ.get("RELOAD") == "1" and not blend:
        # RELOAD=1: build, purge, save the scene, then render it from a fresh process. Building the street layer leaves
        # memory behind, and the Spire's wide frames with the CBD's 540 noted buildings ran out at 15 GB.
        bpy.data.orphans_purge(do_local_ids=True, do_linked_ids=True, do_recursive=True)
        path = os.path.join(out, "_scene.blend")
        bpy.ops.wm.save_as_mainfile(filepath=path, compress=False)
        print("RELOAD: saved", path, flush=True)
        sys.stdout.flush()
        os.execv(sys.executable, [sys.executable, os.path.abspath(__file__)] + argv + ["blend=" + path])
    P.setup_morning()
    P.apply_light(78.0, 12.0)
    R.setup_cycles(int(os.environ.get("CYC_SAMPLES", "40")))
    sc = bpy.context.scene
    if os.environ.get("TEX_LIMIT"):                        # e.g. 4096: the street layer's 8000 px ground photos ran a CBD film out of memory
        sc.cycles.texture_limit_render = os.environ["TEX_LIMIT"]
    if os.environ.get("CYC_COMPACT") == "1":               # smaller Embree BVH: the CBD run-in frames (99 tiles + street layer) sat at the 15 GB limit
        sc.cycles.debug_use_compact_bvh = True
    alpha = os.environ.get("ALPHA") == "1"                 # ALPHA=1: no sky, see-through past the loaded land, so a frame
    if alpha:                                               # with the street layer (fewer tiles fit) can be laid over the
        sc.render.film_transparent = True                   # same frame rendered with every tile (film_over.py). The
        os.environ.setdefault("CLIP_END", os.environ.get("TILES_MAX_R", "8000"))   # camera sees no farther than the land loaded
        sc.render.image_settings.color_mode = "RGBA"
    sc.render.use_border, sc.render.use_crop_to_border = True, True
    sc.render.use_persistent_data = os.environ.get("PERSIST", "1") == "1"
    strips = num("strips", 3)
    only = next((x[5:] for x in argv if x.startswith("only=")), "")      # (a few frames by number, to look at a flight)
    for i in ([int(v) for v in only.split(",")] if only else range(f0, f1)):
        dst = os.path.join(out, "film_%04d.png" % i)
        if os.path.exists(dst):
            continue
        parts = []
        if 0 <= wide_from() <= i:
            for k in range(strips):
                shoot_wide(i, os.path.join(out, "f%04d_s%d.png" % (i, k)), k / strips, (k + 1) / strips)
                parts.append(os.path.join(out, "f%04d_s%d.png" % (i, k)))
            w, h = WIDE_SIZE
        for k in range(0 if parts else strips):
            sc.render.border_min_x, sc.render.border_max_x = 0.0, 1.0
            sc.render.border_min_y, sc.render.border_max_y = k / strips, (k + 1) / strips
            R.shoot({"id": "f%04d_s%d" % (i, k), "pos": cam_at(i / fps)[0], "look_at": cam_at(i / fps)[1], "lens": LENS, "size": (w, h)}, out, 1.0)
            parts.append(os.path.join(out, "f%04d_s%d.png" % (i, k)))
        mode = "RGBA" if alpha else "RGB"
        im = Image.new(mode, (w, h))
        y = h
        for p in parts:
            st = Image.open(p).convert(mode)
            y -= st.height
            im.paste(st, (0, y))
            os.remove(p)
        im.save(dst)
        print("FRAME", i, flush=True)
    print("ALLDONE", flush=True)


if __name__ == "__main__":
    main()
