// (crowns: lumps under a coat of leaf cards)
shader_type spatial;
render_mode diffuse_toon, specular_toon, cull_disabled;
#define LEAF_CARDS
#include "res://shaders/look.gdshaderinc"
#include "res://shaders/foliage.gdshaderinc"
