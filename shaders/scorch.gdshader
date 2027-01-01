shader_type spatial;
// Bränd asfalt med glöd som falnar.
render_mode blend_mix, depth_draw_never;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform float fade = 1.0;
uniform float glow = 1.0;
void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float r = length(q);
	float n = texture(noise, UV * 0.9).r;
	float rays = texture(noise, vec2(atan(q.y, q.x) * 0.9, 0.3)).r;
	float a = smoothstep(1.0, 0.25, r + (n - 0.5) * 0.7 + (rays - 0.5) * 0.9);
	ALBEDO = vec3(0.006, 0.005, 0.005);
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
	float veins = smoothstep(0.1, 0.0, abs(n - 0.5)) * smoothstep(0.75, 0.1, r);
	EMISSION = vec3(1.0, 0.2, 0.02) * veins * glow * glow * 2.2;
	ALPHA = a * 0.88 * fade;
}
