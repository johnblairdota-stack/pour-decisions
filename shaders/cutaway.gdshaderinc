// The see-through circle round the work (main._update_cutaway): parts of the
// hoist and the boom tower between the camera and someone at work are cut
// away in a soft-edged circle round them on screen, clear in the middle and
// dithered out to solid at the rim. Only what's in front of the work is cut.
uniform int cut_n = 0;
uniform vec4 cut_p[6];   // the work points: world position, circle radius (m)
// The section slot (Spire's boom column and line, up inside the building): everything in a
// vertical slot from the street face in to the column is cut away, floor by floor, so the
// column, its ladder and the line read like a section drawing. x0, x1, the z it stops at
// (world), and whether it's on; then the heights it runs between.
uniform vec4 cut_slot = vec4(0.0);
uniform vec3 cut_slot_y = vec3(0.0);   // from this height, to this one; and the z of the street face it starts at
// The deck's section cut (Spire, John's pick C, 28 Nov): on the parts that take it (near_on: the
// perimeter scaffold, its screens and the floors), the camera side is cut away like a section drawing.
// Over the deck, everything past a line through the deck's middle goes, down to the toe board; under
// the deck, the outside few metres of the storey below go, so you see into it. The cut's edges are
// hatched (cut_section). cut_near: towards the camera on the ground (x, z), the deck's middle (x, z).
// cut_near2: the deck's top (y), the line over the deck, the line under it (m from the middle,
// towards the camera), the storey's height (0: off).
uniform bool near_on = false;
uniform vec4 cut_near = vec4(0.0);
uniform vec4 cut_near2 = vec4(0.0);
// cut_shared: the see-through's own parts (see_through.gd) all show the same circles, slot and
// section cut, so they read them from these globals, set once a frame, instead of each material
// being written to (hundreds of them on Spire, every frame someone moves). Parts with circles of
// their own (the barriers, the boom, the buildings across Ann St) leave it off and use the above.
uniform bool cut_shared = false;
global uniform int g_cut_n;
global uniform vec4 g_cut_p0;
global uniform vec4 g_cut_p1;
global uniform vec4 g_cut_p2;
global uniform vec4 g_cut_p3;
global uniform vec4 g_cut_p4;
global uniform vec4 g_cut_p5;
global uniform vec4 g_cut_slot;
global uniform vec3 g_cut_slot_y;
global uniform vec4 g_cut_near;
global uniform vec4 g_cut_near2;

int cut_count() { return cut_shared ? g_cut_n : cut_n; }
vec4 cut_point(int i) {
	if (!cut_shared) {
		return cut_p[i];
	}
	return i == 0 ? g_cut_p0 : i == 1 ? g_cut_p1 : i == 2 ? g_cut_p2 : i == 3 ? g_cut_p3 : i == 4 ? g_cut_p4 : g_cut_p5;
}
vec4 cut_slot_v() { return cut_shared ? g_cut_slot : cut_slot; }
vec3 cut_slot_y_v() { return cut_shared ? g_cut_slot_y : cut_slot_y; }
vec4 cut_near_v() { return cut_shared ? g_cut_near : cut_near; }
vec4 cut_near2_v() { return cut_shared ? g_cut_near2 : cut_near2; }
const float NEAR_TOE = 0.17;   // m over the deck the toe boards keep to
const float NEAR_EDGE = 0.25;  // m, the hatched band along the cut

// 0 kept, 1 cut away, 2 the hatched edge of the cut (world position `wp`).
int cut_near_zone(vec3 wp) {
	vec4 cn = cut_near_v();
	vec4 cn2 = cut_near2_v();
	if (!near_on || cn2.w <= 0.0) {
		return 0;
	}
	float s = dot(wp.xz - cn.zw, cn.xy);
	float dy = wp.y - cn2.x;
	float line = 1e6;
	if (dy > NEAR_TOE && dy < 4.0) {
		line = cn2.y;
	} else if (dy < -0.35 && dy > 0.25 - cn2.w) {
		line = cn2.z;
	}
	if (s > line) {
		return 1;
	}
	if (s > line - NEAR_EDGE) {
		return 2;
	}
	return 0;
}

// The section slot's band (clip review, 30 Dec: its old 0.9 m dithered fade read as a white
// mush): a crisp cut with a thin hatched edge, like the deck's section cut.
const float SLOT_EDGE = 0.22;  // m, the hatched band along the slot's sides, top and bottom
// How far into the slot `wp` is (m from its nearest side), or -1 outside it.
float cut_slot_e(vec3 wp) {
	vec4 sl = cut_slot_v();
	if (sl.w < 0.5) {
		return -1.0;
	}
	vec3 sy = cut_slot_y_v();
	if (wp.z > sl.z && wp.z < sy.z && wp.y > sy.x && wp.y < sy.y) {
		return min(min(wp.x - sl.x, sl.y - wp.x), min(wp.y - sy.x, sy.y - wp.y));
	}
	return -1.0;
}

// The colour a part shows: hatched where the section cut or the slot runs through it.
vec3 cut_section(vec3 albedo, vec3 v, mat4 inv_view, vec2 frag) {
	vec3 wp = (inv_view * vec4(v, 1.0)).xyz;
	float se = cut_slot_e(wp);
	bool edge = se >= 0.0 && se < SLOT_EDGE;
	if (!edge && (!near_on || cut_near_zone(wp) != 2)) {
		return albedo;
	}
	return fract((frag.x + frag.y) / 9.0) < 0.45 ? vec3(0.17, 0.18, 0.21) : vec3(0.56, 0.55, 0.51);
}

float cut_bayer(vec2 p) {
	int x = int(mod(p.x, 4.0));
	int y = int(mod(p.y, 4.0));
	const float m[16] = float[](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	return (m[y * 4 + x] + 0.5) / 16.0;
}

// True when this fragment (view-space `v`) falls inside a cut.
bool cut_hidden(vec3 v, mat4 view, mat4 inv_view, vec2 frag) {
	float a = 1.0;
	float fd = -v.z;
	if (near_on && cut_near_zone((inv_view * vec4(v, 1.0)).xyz) == 1) {
		return true;
	}
	// (the slot: cut clean past its hatched edge, cut_section)
	if (cut_slot_e((inv_view * vec4(v, 1.0)).xyz) >= SLOT_EDGE) {
		return true;
	}
	int cn = cut_count();
	for (int i = 0; i < 6; i++) {
		if (i >= cn) {
			break;
		}
		vec4 cp = cut_point(i);
		vec3 w = (view * vec4(cp.xyz, 1.0)).xyz;
		float wd = -w.z;
		if (wd <= 0.5) {
			continue;
		}
		// (on screen: the angle off the work, against the circle's angle)
		float r = length(v.xy / fd - w.xy / wd) / (cp.w / wd);
		float ring = smoothstep(0.45, 1.0, r);
		// (only in front of the work, fading in over the last couple of metres)
		float front = 1.0 - smoothstep(wd - cp.w * 0.6, wd - cp.w * 0.2, fd);
		a = min(a, mix(1.0, ring, front));
	}
	return a < cut_bayer(frag);
}
