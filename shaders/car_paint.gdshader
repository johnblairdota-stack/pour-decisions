// Car paint (scripts/cars.gd): toon shaded, each car its own colour, from the
// multimesh instance colour (parked cars) or the `tint` instance uniform (cars
// driving about).
shader_type spatial;
render_mode diffuse_toon, specular_toon;
#include "res://shaders/look.gdshaderinc"
#include "res://shaders/paint.gdshaderinc"

instance uniform vec4 tint : source_color = vec4(1.0);

void fragment() {
	lk_rim = 0.0;
	// (the model's own vertex colour is its baked shading, multiplied in)
	ALBEDO = paint_over(tint.rgb * pow(COLOR.rgb, vec3(2.2)), UV);
	ROUGHNESS = 0.35;
	SPECULAR = 0.6;
	LOOK_END
}
