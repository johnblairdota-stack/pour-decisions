// Car paint, toon shaded: what car_paint and car_paint_many share.
// (a panel is smooth: half the brushwork of a rough thing)
#define LOOK_BRUSH_K 0.5
#define LOOK_BRISTLE 1.0
#include "res://shaders/look.gdshaderinc"
#include "res://shaders/paint.gdshaderinc"

void fragment() {
	lk_rim = 0.0;
	// (the model's own vertex colour is its baked shading, multiplied in)
	ALBEDO = paint_over(tint.rgb * pow(COLOR.rgb, vec3(2.2)), UV);
	// The clear coat: the sky in what leans up, the ground in what leans down, more at a glancing look
	vec3 r = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz;
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	float up = smoothstep(-0.05, 0.15, r.y);
	ALBEDO = mix(ALBEDO, mix(ALBEDO * 0.55, vec3(0.42, 0.52, 0.62), up), 0.05 + 0.40 * f);
	ROUGHNESS = 0.35;
	SPECULAR = 0.6;
	LOOK_END
}
