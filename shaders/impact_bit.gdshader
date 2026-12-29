// Impact bits (scripts/impact.gd): every little piece an action throws, one quad each.
// INSTANCE_CUSTOM.r = 0..1 through its life, .g = kind, .b = extra.
//   kind 0  a drop of concrete or slurry: a lit wet ball with a glint
//   kind 1  a spark: white-hot core, the instance colour round it, glowing
//   kind 2  dust or steam: a soft puff that thins as it grows
//   kind 3  a ring on the ground: a band that spreads and fades (.b = band width)
//   kind 4  a splat: a flattened drop lying on the ground, dulling as it soaks in
//   kind 5  a stain: a soft ragged patch on the ground that fades out over its life
//   kind 6  a boot print: sole, waist and heel with tread across, filling back in
// COLOR is the instance colour (alpha = how strong).
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, specular_schlick_ggx;

varying vec4 cd;
varying vec4 col;

void vertex() {
	cd = INSTANCE_CUSTOM;
	col = COLOR;
}

void fragment() {
	vec2 uv = UV * 2.0 - 1.0;
	float r = length(uv);
	int kind = int(cd.g + 0.5);
	vec3 c = col.rgb;
	float a = 1.0;
	ROUGHNESS = 0.9;
	SPECULAR = 0.2;
	if (kind == 0) {
		a = 1.0 - smoothstep(0.78, 1.0, r);
		// (a ball: lighter up and to the left, a wet glint)
		float z = sqrt(max(0.0, 1.0 - r * r));
		float lit = 0.72 + 0.4 * dot(normalize(vec3(uv.x, -uv.y, z)), normalize(vec3(-0.45, 0.6, 0.65)));
		c *= lit;
		float g = 1.0 - smoothstep(0.0, 0.32, length(uv - vec2(-0.32, -0.34)));
		c += vec3(g * g * 0.45);
		ROUGHNESS = 0.35;
	} else if (kind == 1) {
		a = 1.0 - smoothstep(0.25, 1.0, r);
		float core = 1.0 - smoothstep(0.0, 0.55, r);
		c = mix(c, vec3(1.0, 0.98, 0.9), core);
		EMISSION = c * (2.5 * (1.0 - cd.r * 0.6));
	} else if (kind == 2) {
		a = 1.0 - smoothstep(0.0, 1.0, r);
		a = a * a * (1.0 - cd.r) * (1.0 - cd.r * 0.3);
		// (a bit lumpy, so it reads as a puff not a disc)
		a *= 0.75 + 0.25 * sin(atan(uv.y, uv.x) * 5.0 + cd.b * 6.0);
	} else if (kind == 3) {
		float w = max(cd.b, 0.04);
		a = 1.0 - smoothstep(w * 0.5, w, abs(r - (1.0 - w)));
		a *= (1.0 - cd.r) * (1.0 - cd.r);
	} else if (kind == 5) {
		float ang = atan(uv.y, uv.x);
		float edge = 0.85 + 0.06 * sin(ang * 3.0 + cd.b * 11.0) + 0.04 * sin(ang * 7.0 + cd.b * 3.0);
		a = 1.0 - smoothstep(edge * 0.35, edge, r);
		a *= 1.0 - cd.r * cd.r;
	} else if (kind == 6) {
		// (uv.y runs heel (-1) to toe (+1))
		float v = uv.y;
		float half_w = v > 0.1 ? 0.8 : (v > -0.25 ? 0.5 : 0.65);
		float inside = step(abs(uv.x), half_w) * step(-0.95, v) * step(v, 0.93) * (1.0 - step(-0.32, v) * step(v, -0.12));
		float tread = 0.7 + 0.3 * step(0.5, fract(v * 7.0));
		a = inside * tread * (1.0 - smoothstep(0.5, 1.0, cd.r));
	} else {
		// (an uneven blob: fat in the middle, a ragged edge, darker where it's wet)
		float edge = 0.84 + 0.07 * sin(atan(uv.y, uv.x) * 5.0 + cd.b * 9.0);
		a = 1.0 - smoothstep(edge - 0.12, edge, r);
		c *= mix(0.78, 1.0, cd.r);
		ROUGHNESS = mix(0.3, 0.85, cd.r);
		a *= 1.0 - smoothstep(0.7, 1.0, cd.r);
	}
	ALBEDO = c;
	ALPHA = clamp(a * col.a, 0.0, 1.0);
}
