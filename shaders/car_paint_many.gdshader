// Car paint for the parked cars (scripts/cars.gd): each one's colour is its
// multimesh instance colour. No instance uniform here, because a GPU only has
// room for a few hundred things that carry one and the parked cars used it up
// (every car past that came out black).
shader_type spatial;
render_mode diffuse_toon, specular_toon;
const vec4 tint = vec4(1.0);
#include "res://shaders/car_paint.gdshaderinc"
