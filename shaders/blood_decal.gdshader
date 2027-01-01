shader_type spatial;
// Blodstänk på asfalten. Fyra olika stänk ur assets/blood/splats.png, slumpade per fläck.
render_mode blend_mix, depth_draw_never, cull_disabled;
uniform sampler2D splats : filter_linear_mipmap_anisotropic;
uniform vec2 cells = vec2(2.0); // hur många bilder texturen är delad i
uniform vec2 cell = vec2(0.0);  // vilken, när ytan inte är en MultiMesh
varying flat vec2 pick;
varying vec3 wp;
#include "res://shaders/mirror.gdshaderinc"
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; pick = vec2(floor(INSTANCE_CUSTOM.x * 2.0), floor(INSTANCE_CUSTOM.y * 2.0)) + cell; }
void fragment() {
	vec4 t = texture(splats, (UV * 0.992 + 0.004 + pick) / cells);
	vec2 n = t.rg * 2.0 - 1.0;
	// ljuset sugs upp efter tjockleken: tunn hinna klarröd och genomskinlig, tjock pöl nästan svart
	ALBEDO = mix(mix(vec3(0.1, 0.003, 0.0025), vec3(0.045, 0.0006, 0.0008), smoothstep(0.0, 0.34, t.b)), vec3(0.011, 0.0, 0.0004), smoothstep(0.26, 0.85, t.b));
	vec3 up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	if (mirror_on > 0.0 && abs(up.y) > 0.7) { // på vägen: husen och neonet speglas i pölen
		vec3 wn = normalize(vec3(0.0, 1.0, 0.0) + (INV_VIEW_MATRIX * vec4(TANGENT * n.x + BINORMAL * n.y, 0.0)).xyz * 0.5);
		float wet = smoothstep(0.03, 0.3, t.b);
		ALBEDO *= 0.66;
		RADIANCE = mirror(wp, -(INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz, wn, mix(0.45, 0.16, wet), 0.5);
		RADIANCE.rgb *= 1.0 + wet;
	}
	ROUGHNESS = mix(0.46, 0.2, smoothstep(0.08, 0.5, t.b));
	SPECULAR = mix(0.2, 0.24, smoothstep(0.08, 0.5, t.b));
	NORMAL = normalize(NORMAL + (TANGENT * n.x + BINORMAL * n.y) * 1.1);
	ALPHA = t.a * (1.0 - exp(-(t.b * 9.0 + 0.8)));
}
