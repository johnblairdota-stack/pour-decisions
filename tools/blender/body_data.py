"""Makes tools/blender/data/bodies.npz: the five bodies the crew are dressed
from (crew.py), out of the MakeHuman base mesh and its sliders. Both are CC0
(makehumancommunity.org). Only needed again to change a body:

  python tools/blender/body_data.py <makehuman data dir> <targets.npz>

The dir holds base.obj, default.mhskel and default_weights.mhw; targets.npz
comes with the MakeHuman source. Out come, in Godot's axes (y up, facing +z,
metres, soles at y 0): the vertices of each body stood with its arms hung
straight down, the shared faces, and which part each vertex belongs to.
"""
import json
import os
import sys

import numpy as np

HEIGHT = 1.78
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "data", "bodies.npz")
M = "targets/macrodetails/"
# sex, young, {muscle: k}, {weight: k}, extras
BUILDS = {
	"avg": ("male", 0.6, {"averagemuscle": 0.65, "maxmuscle": 0.35}, {"averageweight": 1.0}, {}),
	"lean": ("male", 0.95, {"averagemuscle": 0.75, "minmuscle": 0.25}, {"averageweight": 0.45, "minweight": 0.55}, {}),
	"gym": ("male", 0.9, {"maxmuscle": 1.0}, {"averageweight": 0.45, "maxweight": 0.55}, {"targets/stomach/stomach-tone-incr": 0.6}),
	"belly": ("male", 0.25, {"averagemuscle": 1.0}, {"averageweight": 0.25, "maxweight": 0.75}, {"targets/stomach/stomach-pregnant-incr": 0.62}),
	"fem": ("female", 0.85, {"averagemuscle": 0.55, "maxmuscle": 0.45}, {"averageweight": 1.0}, {}),
}
PUSH = {"gym": 0.55, "belly": 0.7, "lean": 0.5}
PARTS = ["torso", "head", "upperL", "foreL", "handL", "thighL", "shinL", "footL", "upperR", "foreR", "handR", "thighR", "shinR", "footR"]


def rot_between(a, b):
	a, b = a / np.linalg.norm(a), b / np.linalg.norm(b)
	v, c = np.cross(a, b), float(a @ b)
	k = np.array([[0, -v[2], v[1]], [v[2], 0, -v[0]], [-v[1], v[0], 0]])
	return np.eye(3) + k + k @ k / (1.0 + c)


def axis_rot(ax, ang):
	ax = ax / np.linalg.norm(ax)
	k = np.array([[0, -ax[2], ax[1]], [ax[2], 0, -ax[0]], [-ax[1], ax[0], 0]])
	return np.eye(3) + np.sin(ang) * k + (1 - np.cos(ang)) * k @ k


def main(mh, targets):
	V, F, G, grp = [], [], [], None
	for l in open(os.path.join(mh, "base.obj")):
		if l.startswith("v "):
			V.append([float(x) for x in l.split()[1:4]])
		elif l.startswith("g "):
			grp = l[2:].strip()
		elif l.startswith("f "):
			F.append([int(t.split("/")[0]) - 1 for t in l.split()[1:]])
			G.append(grp)
	base = np.array(V)
	Z = np.load(targets)
	sk = json.load(open(os.path.join(mh, "default.mhskel")))
	wt = json.load(open(os.path.join(mh, "default_weights.mhw")))["weights"]
	bones = sk["bones"]
	names = list(bones)
	W = np.zeros((len(base), len(names)))
	for b, l in wt.items():
		for i, x in l:
			W[i, names.index(b)] = x
	faces = [f for f, g in zip(F, G) if g == "body"]
	nb = max(max(f) for f in faces) + 1

	def group(b):
		s = "R" if b.endswith(".R") else "L"
		for keys, p in ((("upperarm",), "upper"), (("lowerarm",), "fore"), (("wrist", "finger", "metacarpal"), "hand"),
				(("upperleg",), "thigh"), (("lowerleg",), "shin"), (("foot", "toe"), "foot")):
			if b.startswith(keys):
				return p + s
		if b.startswith(("neck", "head", "jaw", "oris", "levator", "eye", "special", "tongue", "temporalis", "orbicularis", "oculi", "risorius")):
			return "head"
		return "torso"
	gi = np.array([PARTS.index(group(b)) for b in names])
	part_w = np.stack([W[:, gi == k].sum(1) for k in range(len(PARTS))], 1)[:nb]
	out = {"part": part_w.argmax(1).astype(np.uint8), "part_w": (part_w * 255).astype(np.uint8)}
	quad = np.array([f if len(f) == 4 else f + [-1] for f in faces], np.int32)
	out["faces"] = quad

	first = None
	for name, (sex, young, muscle, weight, extra) in BUILDS.items():
		v = base.copy()

		def add(t, w):
			if t + ".index" in Z.files and w:
				v[Z[t + ".index"]] += w * Z[t + ".vector"].astype(float) * 1e-3
			elif w and (t + ".index") not in Z.files:
				raise SystemExit("no target " + t)
		for age, a in (("young", young), ("old", 1.0 - young)):
			add(M + "caucasian-%s-%s" % (sex, age), a)
			for m, mk in muscle.items():
				for q, qk in weight.items():
					add(M + "universal-%s-%s-%s-%s" % (sex, age, m, q), a * mk * qk)
		for t, w in extra.items():
			add(t, w)
		lo, hi = v[:nb, 1].min(), v[:nb, 1].max()
		v = (v - [0, lo, 0]) * (HEIGHT / (hi - lo))
		J = {n: v[i].mean(0) for n, i in sk["joints"].items()}
		H = {b: J[d["head"]] for b, d in bones.items()}
		# Stand the arms down by their sides, a little bend at the elbow
		spec = {}
		for s, sg in (("L", 1.0), ("R", -1.0)):
			ua = H["lowerarm01." + s] - H["upperarm01." + s]
			fa = H["wrist." + s] - H["lowerarm01." + s]
			q1 = rot_between(ua, np.array([sg * 0.10, -1.0, -0.13]))
			q2 = rot_between(q1 @ fa, np.array([-sg * 0.02, -1.0, 0.16])) @ q1
			spec["upperarm01." + s] = spec["upperarm02." + s] = q1
			spec["lowerarm01." + s] = q2
			down = np.array([0.0, -1.0, 0.16])
			tw = axis_rot(down, -sg * np.radians(18))
			spec["lowerarm02." + s] = axis_rot(down, -sg * np.radians(9)) @ q2
			spec["wrist." + s] = tw @ q2
			for leg, tgt in (("upperleg01.", np.array([sg * 0.015, -1.0, 0.0])),):
				a = H["foot." + s] - H["upperleg01." + s]
				spec[leg + s] = spec["upperleg02." + s] = rot_between(a, tgt)
			for f in range(1, 6):
				for g, d in ((1, 30), (2, 42), (3, 26)):
					ax = spec["wrist." + s] @ (H["finger2-1." + s] - H["finger5-1." + s])
					spec["finger%d-%d.%s" % (f, g, s)] = ("loc", axis_rot(ax, -sg * np.radians(d if f > 1 else 8)))
		R, P = {}, {}

		def solve(b):
			if b in R:
				return
			p = bones[b]["parent"]
			if p is None:
				R[b], P[b] = np.eye(3), H[b]
				return
			solve(p)
			P[b] = P[p] + R[p] @ (H[b] - H[p])
			s = spec.get(b)
			R[b] = R[p] if s is None else (s[1] @ R[p] if isinstance(s, tuple) else s)
		o = np.zeros((nb, 3))
		tot = W[:nb].sum(1, keepdims=True)
		tot[tot == 0] = 1
		for j, b in enumerate(names):
			solve(b)
			w = W[:nb, j]
			ix = np.nonzero(w)[0]
			if len(ix):
				o[ix] += w[ix, None] * ((v[ix] - H[b]) @ R[b].T + P[b])
		o /= tot
		o[:, 1] -= o[:, 1].min()
		if first is None:
			first = o.copy()
		# (from the high camera the builds have to read at a glance: pushed on past the slider's end,
		# the body only, not the hands, feet and face)
		if name in PUSH:
			k = part_w[:, [PARTS.index(p) for p in ("torso", "upperL", "upperR", "foreL", "foreR", "thighL", "thighR", "shinL", "shinR")]].sum(1, keepdims=True)
			o = o + (o - first) * PUSH[name] * k
		out["v_" + name] = o.astype(np.float32)
		joints = np.array([P[b] for b in ("upperarm01.L", "lowerarm01.L", "wrist.L", "upperleg01.L", "lowerleg01.L", "foot.L", "neck01", "head", "eye.L", "finger3-1.L")])
		out["j_" + name] = joints.astype(np.float32)
		print(name, np.round(joints, 3).tolist())
	os.makedirs(os.path.dirname(OUT), exist_ok=True)
	np.savez_compressed(OUT, **out)
	print(OUT, os.path.getsize(OUT) // 1024, "KB", nb, "verts")


if __name__ == "__main__":
	main(sys.argv[1], sys.argv[2])
