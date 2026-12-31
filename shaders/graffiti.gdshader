shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back;
// En rad ur graffiti.png på väggen. Färgen har torkat, flagnat och sköljts av regnet.
uniform sampler2D tags : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D ground : filter_linear_mipmap, repeat_enable;
uniform vec4 color : source_color = vec4(1.0);
uniform float row = 0.0;
uniform float seed = 0.0;
void fragment() {
	float a = texture(tags, vec2(UV.x, (row + clamp(UV.y, 0.01, 0.99)) / 8.0)).r;
	vec2 m = UV * vec2(8.0, 1.333);
	float n = texture(ground, m * 0.17 + seed).b * 0.6 + texture(ground, m * 0.71 + seed).b * 0.4;
	ALBEDO = color.rgb * (0.55 + 0.6 * n) * mix(0.75, 1.0, a);
	ALPHA = smoothstep(0.06, 0.75, a) * mix(0.94, 0.4, smoothstep(0.52, 0.68, n));
	ROUGHNESS = 0.45;
	SPECULAR = 0.4;
}
