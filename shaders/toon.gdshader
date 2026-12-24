// Stylized cel shading: hard light bands from Godot's toon diffuse, plus a soft rim.
shader_type spatial;
render_mode diffuse_toon, specular_toon;
// (0 for stone and concrete, which take flat daubs)
uniform float bristle = 1.0;
#define LOOK_BRISTLE bristle
#define LOOK_FLOOR 1.0
#include "res://shaders/look.gdshaderinc"
#include "res://shaders/paint.gdshaderinc"

uniform vec4 albedo : source_color = vec4(1.0);
uniform vec4 emission_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float rim_amount : hint_range(0.0, 1.0) = 0.35;
// The modelled assets' baked ambient occlusion (vertex colour), how much of
// it shows: 0 for everything built in code (factory.gd sets it for models).
uniform float vc_ao = 0.0;
// Tattooed skin (factory.gd _ink_mat): which drawing on the ink sheet, counted from 1; 0 for none.
uniform sampler2D ink_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float ink = 0.0;
const float INK_DRAWINGS = 8.0;
// After rain (main.gd _update_weather_fx): what faces the sky goes darker
// and glossy, and dries off again.
global uniform float wetness;

void fragment() {
	float wet = wetness * smoothstep(0.55, 0.85, (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y);
	ALBEDO = albedo.rgb * (1.0 - 0.3 * wet);
	ROUGHNESS = mix(0.85, 0.3, wet);
	SPECULAR = mix(0.2, 0.55, wet);
	lk_rim = rim_amount;
	ALBEDO = paint_over(ALBEDO, UV);
	if (ink > 0.0) {
		// (u wraps round the limb; the slopes are taken before the wrap, so there's no seam)
		vec2 iuv = vec2((ink - 1.0 + clamp(fract(UV.x), 0.004, 0.996)) / INK_DRAWINGS, clamp(UV.y, 0.0, 1.0));
		vec2 k = vec2(1.0 / INK_DRAWINGS, 1.0);
		vec4 t = textureGrad(ink_tex, iuv, dFdx(UV) * k, dFdy(UV) * k);
		ALBEDO = mix(ALBEDO, t.rgb, t.a * 0.88);
	}
	if (vc_ao > 0.0) {
		ALBEDO *= mix(vec3(1.0), sqrt(COLOR.rgb), vc_ao);
	}
	EMISSION = emission_color.rgb;
	LOOK_END
}
