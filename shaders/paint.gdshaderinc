// The painted surface baked for each model file (tools/blender/paint.py): one
// texture beside the glb, laid over whatever colour the game gives the part.
//   r  daubs, and dark in the hollows     g  grime     b  paint worn off the edges
// Included after look.gdshaderinc. Only the Painted look shows it (look_brush).

uniform sampler2D paint_tex : filter_linear_mipmap_anisotropic, repeat_disable;
// How much of it shows: 0 for everything with no baked paint
uniform float paint = 0.0;

vec3 paint_over(vec3 c, vec2 uv) {
	float k = paint * look_brush;
	if (k <= 0.0) {
		return c;
	}
	vec3 p = texture(paint_tex, uv).rgb;
	float g = dot(c, vec3(0.30, 0.59, 0.11));
	// The daubs only just show (any stronger and white steel looks like
	// camouflage: the critic, 24 Dec 2026); the hollows stay dark. The strokes
	// you see are the bristle marks in look.gdshaderinc.
	float soft = textureLod(paint_tex, uv, 4.0).r;
	float b = clamp((soft - 0.47) * 0.5 - smoothstep(0.2, 0.0, p.r) * 0.8, -1.0, 1.0);
	// The strokes: the dark ones cooler and richer, the light ones warm. Gentler on white
	vec3 cool = mix(vec3(g), c, 1.18) * vec3(0.92, 0.97, 1.06);
	vec3 warm = mix(vec3(g), c, 0.94) * vec3(1.05, 1.01, 0.92);
	vec3 o = mix(c, b < 0.0 ? cool : warm, abs(b)) * (1.0 + b * mix(0.34, 0.2, smoothstep(0.25, 0.8, g)));
	// Worn edges show the primer, then the dust lies over the lot
	o = mix(o, mix(vec3(0.42, 0.41, 0.39), vec3(0.2), smoothstep(0.45, 0.8, g)), p.b * 0.95);
	o = mix(o, mix(vec3(0.27, 0.22, 0.16), c, 0.22), p.g * mix(0.6, 0.85, smoothstep(0.3, 0.8, g)));
	return mix(c, o, k);
}
