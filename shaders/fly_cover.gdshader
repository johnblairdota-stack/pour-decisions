// The fly-in's film (scripts/fly_film.gd): the city's buildings as the site's camera sees them. Where one
// stands in front of the site, the site isn't drawn, and the film's own picture of that building shows there.
// It takes the site picture's alpha away (blend_sub on ALPHA 1) rather than drawing black for
// shaders/fly_site.gdshader to key out: the day's light (fog, colour grading, glow) lifted the black, so the
// stand-ins showed over the film as dark buildings and black specks (John 30 Dec, the dark diamond in the
// Spire fly-in). Still black, so a lifted edge reads as shadow, not colour.
shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled, cull_disabled, blend_sub, depth_draw_never;

void fragment() {
	ALBEDO = vec3(0.0);
	ALPHA = 1.0;
}
