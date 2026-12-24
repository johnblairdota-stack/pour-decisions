// The game's look (scripts/look.gd): how every toon-lit thing takes the light.
// Included by toon, toon_cut, ground, foliage and the rest in place of
// Godot's own diffuse_toon, so a Look can swap the shading for the whole
// world by setting a few shader globals: no new materials, no extra passes.
//
// Each shader that includes this sets `lk_rim` in fragment() (its rim
// strength; 0 for none), as it used to set RIM.
//
//   look_shade  0 Site Toon: Godot's own toon (a soft band set by roughness)
//               1 smooth: wrapped Lambert, soft like clay or paint
//               2 banded: hard cel bands (look_bands of them) with crisp edges
//   look_wrap   how far light wraps round the dark side (smooth and banded)
//   look_bands  bands for banded shading (1 = lit/shadow two-tone)
//   look_edge   softness of a band's edge
//   look_tint   rgb: the colour the sun's dark side and shadows lean to,
//               a: how much (cool blue shadows, warm bounce, ...)
//   look_rim    the rim light, times each shader's own
//   look_spec   the shine, times the usual
//   look_clouds how dark the cloud shadows drifting over the site get (0 none)
//   look_wind   the cloud shadows' drift, m/s (x, z)
//   look_base   how much the bottom half-metre of walls, posts and wheels
//               darkens where they meet the ground or the deck
//   look_deck   the deck's top (m), the second "ground" things stand on
//   look_brush  how much brushwork shows (0 none): the Painted look. Every
//               surface breaks into flat strokes a little warmer or cooler,
//               and the edge of the shade is broken up the same way. A
//               shader can turn its own down with LOOK_BRUSH_K before the
//               include (leaves, glass).
//
// Each shader also ends its fragment() with LOOK_END, which sets lk_w (the
// world position) and darkens the base of things.

global uniform float look_shade;
global uniform float look_wrap;
global uniform float look_bands;
global uniform float look_edge;
global uniform vec4 look_tint;
global uniform float look_rim;
global uniform float look_spec;
global uniform float look_clouds;
global uniform vec2 look_wind;
global uniform float look_base;
global uniform float look_deck;
global uniform float look_brush;
// assets/looks/brush.png (tools/looks/brush.py): r broad strokes, g short ones, b bristle
global uniform sampler2D look_brush_tex : filter_linear_mipmap_anisotropic, repeat_enable;

#ifndef LOOK_BRUSH_K
#define LOOK_BRUSH_K 1.0
#endif
// How far a shader swaps the flat daubs for long bristle marks: 1 for made
// things (steel, plastic, car panels), where daubs read as camouflage; 0 for
// ground and leaves, which really are patchy.
#ifndef LOOK_BRISTLE
#define LOOK_BRISTLE 0.0
#endif
// 1 where the level tops may be ground (slabs, roads, footpaths): they keep
// soft daubs, as long bristle marks turn concrete into decking.
#ifndef LOOK_FLOOR
#define LOOK_FLOOR 0.0
#endif

varying float lk_rim;
varying vec3 lk_w;
varying float lk_b;   // this spot's stroke, -1 to 1 (0 with no brushwork)

#define LOOK_END lk_w = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz; lk_b = 0.0; if (look_brush > 0.0) { lk_b = look_stroke(lk_w, (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz, MODEL_MATRIX); ALBEDO = look_paint(ALBEDO, lk_b * LOOK_BRUSH_K, (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz.y); } ALBEDO *= look_base_k(lk_w, (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);

// The brushstroke at a spot. The strokes belong to the thing they're on (its
// own axes, in metres), so they ride with a swinging boom or a walking
// person; each face takes its strokes from the axis it faces most.
float look_stroke(vec3 w, vec3 wn, mat4 mm) {
	vec3 d = w - mm[3].xyz;
	vec3 ax = normalize(mm[0].xyz);
	vec3 ay = normalize(mm[1].xyz);
	vec3 az = normalize(mm[2].xyz);
	vec3 o = vec3(dot(d, ax), dot(d, ay), dot(d, az));
	vec3 n = abs(vec3(dot(wn, ax), dot(wn, ay), dot(wn, az)));
	vec2 u = n.y > max(n.x, n.z) ? o.xz : (n.x > n.z ? o.zy : o.xy);
	// (the slopes come from all three axes, so the seam between two faces
	// doesn't show as a line of blurred texture)
	vec3 fx = dFdx(o);
	vec3 fy = dFdy(o);
	vec2 gx = vec2(length(fx) * 0.6, 0.0);
	vec2 gy = vec2(0.0, length(fy) * 0.6);
	float near = textureGrad(look_brush_tex, u * 0.36, gx * 0.36, gy * 0.36).g;
	float mid = textureGrad(look_brush_tex, u * 0.21 + 0.3, gx * 0.21, gy * 0.21).r;
	float far = textureGrad(look_brush_tex, u.yx * 0.055 + 0.6, gx * 0.055, gy * 0.055).r;
	// (from across the site the small strokes would only be speckle: they
	// give way to the broad ones)
	float k = smoothstep(0.012, 0.05, max(gx.x, gy.y));
	float daub = (near * 0.3 * (1.0 - k) + mid * mix(0.4, 0.35, k) + far * mix(0.3, 0.65, k) - 0.5) * 2.2;
	if (LOOK_BRISTLE <= 0.0) {
		return daub;
	}
	// The bristles: a wide brush drawn along the thing, marks about 1 cm across
	// and half a metre long, pressed harder here and there
	float line = textureGrad(look_brush_tex, u * vec2(0.12, 0.35), gx * 0.12, gy * 0.35).b;
	float wide = textureGrad(look_brush_tex, u * vec2(0.03, 0.09) + 0.4, gx * 0.03, gy * 0.09).b;
	// (kept light: any stronger and steel looks like stained timber)
	float drawn = (line - 0.5) * 0.6 * (1.0 - 0.7 * k) + (wide - 0.5) * 0.9;
	drawn = mix(drawn, daub * 0.45, LOOK_FLOOR * smoothstep(0.93, 0.99, wn.y));
	return mix(daub, drawn, LOOK_BRISTLE);
}

// A stroke's colour: the dark ones a touch cooler and richer, the light ones
// warmer; what faces down goes to a soft violet, as in shade outdoors.
vec3 look_paint(vec3 c, float b, float up) {
	float g = dot(c, vec3(0.30, 0.59, 0.11));
	// (pale things show every stroke, so theirs are gentler)
	float k = b * look_brush * mix(1.0, 0.55, smoothstep(0.25, 0.8, g));
	vec3 cool = mix(vec3(g), c, 1.12) * vec3(0.95, 0.98, 1.05);
	vec3 warm = c * vec3(1.04, 1.01, 0.94);
	c = mix(c, k < 0.0 ? cool : warm, min(abs(k), 1.0)) * (1.0 + 0.2 * k);
	c = mix(c, c * vec3(0.66, 0.66, 0.92), smoothstep(-0.3, -1.0, up) * 0.45 * look_brush);
	// (white paint keeps a little back from pure white, so its strokes and its
	// shape still show in full sun)
	c *= 1.0 - 0.14 * smoothstep(0.55, 0.95, g) * look_brush;
	return max(c, vec3(0.0));
}

float lk_hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float lk_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(lk_hash(i), lk_hash(i + vec2(1.0, 0.0)), f.x),
		mix(lk_hash(i + vec2(0.0, 1.0)), lk_hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

// 1 in sun, down to 1 - look_clouds under a cloud's shadow
float look_cloud(vec3 w) {
	if (look_clouds <= 0.0) {
		return 1.0;
	}
	vec2 p = (w.xz - look_wind * TIME) / 70.0;
	float n = lk_noise(p) * 0.65 + lk_noise(p * 2.3 + 17.0) * 0.35;
	return 1.0 - look_clouds * smoothstep(0.5, 0.68, n);
}

// The bottom half-metre of anything standing (not the ground itself) a
// touch darker, where it meets the ground (y 0) or the deck
float look_base_k(vec3 w, vec3 n) {
	if (look_base <= 0.0) {
		return 1.0;
	}
	float side = 1.0 - abs(normalize(n).y);
	float lev = w.y >= look_deck - 0.05 ? look_deck : 0.0;
	float h = w.y - lev;
	if (h < 0.0) {
		return 1.0;
	}
	return 1.0 - look_base * side * (1.0 - smoothstep(0.0, 0.6, h));
}

void light() {
	float r = ROUGHNESS;
	float ndl = dot(NORMAL, LIGHT);
	float lit;
	if (look_shade < 0.5) {
		// Godot's diffuse_toon, as it was
		lit = smoothstep(-r, max(r, 0.01), ndl) * ATTENUATION;
	} else {
		// (the brush breaks up where the light turns to shade)
		ndl = dot(NORMAL, LIGHT) + lk_b * look_brush * 0.10 * (1.0 - abs(ndl));
		float w = clamp((ndl + look_wrap) / (1.0 + look_wrap), 0.0, 1.0) * ATTENUATION;
		if (look_shade > 1.5) {
			float b = max(look_bands, 1.0);
			float q = w * b;
			w = (floor(q) + smoothstep(0.5 - look_edge, 0.5 + look_edge, fract(q))) / b;
		}
		lit = w;
	}
	// (cloud shadows drift over the site in the sun)
	float sky = LIGHT_IS_DIRECTIONAL ? look_cloud(lk_w) : 1.0;
	lit *= sky;
	DIFFUSE_LIGHT += LIGHT_COLOR * lit / PI;
	// The sun's dark side and its shadows lean to the look's tint
	if (LIGHT_IS_DIRECTIONAL && look_tint.a > 0.0) {
		DIFFUSE_LIGHT += LIGHT_COLOR / PI * (1.0 - lit) * look_tint.rgb * look_tint.a;
	}
	// Rim (as Godot's: not shadowed)
	if (lk_rim > 0.0 && look_rim > 0.0) {
		float nv = max(dot(NORMAL, VIEW), 1e-4);
		float rim = pow(max(1e-4, 1.0 - nv), max(0.0, (1.0 - r) * 16.0));
		DIFFUSE_LIGHT += rim * lk_rim * look_rim * mix(vec3(1.0), ALBEDO, 0.6) * LIGHT_COLOR;
	}
	// Shine
	if (look_spec > 0.0) {
		if (look_shade < 0.5 || look_shade > 1.5) {
			// Godot's specular_toon: a hard-edged highlight, in the diffuse
			vec3 rr = normalize(-reflect(LIGHT, NORMAL));
			float mid = (1.0 - r) * (1.0 - r);
			float k = smoothstep(mid - r * 0.5, mid + r * 0.5, dot(rr, VIEW)) * mid;
			DIFFUSE_LIGHT += LIGHT_COLOR * k * ATTENUATION * sky * SPECULAR_AMOUNT * look_spec;
		} else {
			// soft Blinn-Phong
			vec3 h = normalize(VIEW + LIGHT);
			float p = exp2(10.0 * (1.0 - r) + 1.0);
			float k = pow(max(dot(NORMAL, h), 0.0), p) * (p + 8.0) / (8.0 * PI) * 0.04;
			SPECULAR_LIGHT += LIGHT_COLOR * k * max(ndl, 0.0) * ATTENUATION * sky * SPECULAR_AMOUNT * look_spec;
		}
	}
}
