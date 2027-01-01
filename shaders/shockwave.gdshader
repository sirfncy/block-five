shader_type spatial;
// Tryckvågen längs marken: en tunn ring av damm och ljus. life går 0 -> 1.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform float life = 0.0;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float e = 1.0 - pow(1.0 - life, 2.5);
	float w = mix(0.12, 0.4, e);
	float ring = smoothstep(e - w, e, r) * (1.0 - smoothstep(e, e + 0.02, r));
	float n = texture(noise, UV * 2.3).r * 0.5 + texture(noise, UV * 0.8 + life * 0.1).r * 0.5;
	ring *= ring * smoothstep(0.3, 0.75, n);
	ALBEDO = vec3(0.75, 0.5, 0.33) * ring * (1.0 - life) * (1.0 - life) * 0.55 * (1.0 - smoothstep(0.93, 1.0, r));
}
