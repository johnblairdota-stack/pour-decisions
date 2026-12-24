// A ute's windows and brightwork (scripts/utes.gd), with the sky and the ground lying in them. What a face
// looks at decides what shows: pale sky where it leans up, dark ground where it leans down, a soft skyline
// between, and more of it the flatter you look across the face.
shader_type spatial;
render_mode diffuse_toon, specular_toon;
uniform vec4 tint : source_color = vec4(0.15, 0.2, 0.24, 1.0);
uniform vec4 above : source_color = vec4(0.62, 0.71, 0.78, 1.0);
uniform vec4 below : source_color = vec4(0.15, 0.2, 0.24, 1.0);
// how much shows looking straight at it
uniform float amount = 0.16;
#define LOOK_BRUSH_K 0.35
#include "res://shaders/look.gdshaderinc"

void fragment() {
	lk_rim = 0.0;
	vec3 r = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz;
	vec3 seen = mix(below.rgb, above.rgb, smoothstep(-0.04, 0.12, r.y) * mix(1.0, 0.6, smoothstep(0.15, 0.9, r.y)));
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = mix(tint.rgb, seen, min(1.0, amount + 0.55 * f)) * pow(COLOR.rgb, vec3(2.2));
	ROUGHNESS = 0.15;
	SPECULAR = 0.7;
	LOOK_END
}
