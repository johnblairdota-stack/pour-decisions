// Car paint, toon shaded: what car_paint and car_paint_many share.
#include "res://shaders/look.gdshaderinc"
#include "res://shaders/paint.gdshaderinc"

void fragment() {
	lk_rim = 0.0;
	// (the model's own vertex colour is its baked shading, multiplied in)
	ALBEDO = paint_over(tint.rgb * pow(COLOR.rgb, vec3(2.2)), UV);
	ROUGHNESS = 0.35;
	SPECULAR = 0.6;
	LOOK_END
}
