shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled;
// Vägmålning: sliten i sprickor och hjulspår så att asfalten syns igenom, blöt där det är blött.
uniform sampler2D ground : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D surf_arm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 color : source_color = vec4(0.62, 0.62, 0.6, 1.0);
uniform float wear = 0.5;
varying vec3 wp;
#include "res://shaders/mirror.gdshaderinc"
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec4 g = texture(ground, wp.xz / 12.0);
	vec4 g2 = texture(ground, wp.zx / 3.1 + 0.3);
	float grain = texture(surf_arm, wp.xz / 2.2).r;
	float n = g2.b * 0.55 + g.b * 0.25 + (1.0 - grain) * 0.5;
	ALBEDO = color.rgb * (0.5 + 0.55 * g2.b);
	ALPHA = clamp(smoothstep(0.72 - wear * 0.25, 0.5 - wear * 0.25, n) * 0.85 + 0.12, 0.0, 1.0) * (1.0 - g.r * 0.9) * (1.0 - g.g * 0.8);
	ROUGHNESS = 0.4;
	if (mirror_on > 0.0) { RADIANCE = mirror(wp, -(INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz, vec3(0.0, 1.0, 0.0), 0.4, 0.5); }
}
