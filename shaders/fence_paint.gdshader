// Fence paint (scripts/fences.gd): each run its own colour, from the
// multimesh instance colour; both faces drawn (Colorbond is one sheet).
shader_type spatial;
render_mode diffuse_toon, specular_toon, cull_disabled;
#include "res://shaders/look.gdshaderinc"
#include "res://shaders/paint.gdshaderinc"

void fragment() {
	lk_rim = 0.0;
	// (the model's own vertex colour is its baked shading, multiplied in)
	ALBEDO = paint_over(pow(COLOR.rgb, vec3(2.2)), UV);
	ROUGHNESS = 0.55;
	SPECULAR = 0.4;
	LOOK_END
}
