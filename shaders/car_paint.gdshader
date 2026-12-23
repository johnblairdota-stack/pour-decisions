// Car paint for a car on its own (scripts/cars.gd, utes.gd): its colour is the
// `tint` instance uniform. Parked cars wear car_paint_many.gdshader.
shader_type spatial;
render_mode diffuse_toon, specular_toon;
instance uniform vec4 tint : source_color = vec4(1.0);
#include "res://shaders/car_paint.gdshaderinc"
