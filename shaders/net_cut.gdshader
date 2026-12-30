// The podium scaffold's shade cloth (spire_site.gd podium face): see-through green net, with the
// see-through circle round the work and the section slot cut out of it like everything else in
// the building. As a plain see-through material it took no cut, and on a climb day it covered the
// whole view of the bottom dogger at the column's foot (clip review round 5, sp_mid_climb).
shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_opaque, shadows_disabled, diffuse_toon, specular_toon;

#include "res://shaders/cutaway.gdshaderinc"

uniform vec4 albedo : source_color = vec4(0.16, 0.42, 0.36, 0.35);

void fragment() {
	if (cut_hidden(VERTEX, VIEW_MATRIX, INV_VIEW_MATRIX, FRAGCOORD.xy)) {
		discard;
	}
	ALBEDO = albedo.rgb;
	ALPHA = albedo.a;
	ROUGHNESS = 0.9;
	SPECULAR = 0.1;
}
