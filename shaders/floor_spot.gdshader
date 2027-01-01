shader_type spatial;
// Betonggolv som tonar ut i mörkret, med översprej i bilens färg
uniform sampler2D col : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D arm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nor : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 paint : source_color = vec3(1.0);
uniform float amount = 0.0;
varying vec3 p;
void vertex() { p = VERTEX; }
void fragment() {
	vec2 uv = p.xz * 0.4;
	float r = length(p.xz * vec2(1.15, 0.85));
	float n = texture(noise_tex, p.xz * 0.35).b;
	vec3 c = texture(col, uv).rgb * 0.3;
	float over = smoothstep(2.0, 1.0, r + (n - 0.4) * 0.5) * amount;
	ALBEDO = mix(c, paint * paint * 0.5, over * 0.6);
	ROUGHNESS = mix(texture(arm, uv).g * 0.8, 0.45, over);
	NORMAL_MAP = texture(nor, uv).rgb;
	ALPHA = smoothstep(2.25, 1.0, r);
}
