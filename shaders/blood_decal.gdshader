shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled;
varying vec2 seed;
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float n2(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
void vertex() { seed = INSTANCE_CUSTOM.xy * 40.0; }
void fragment() {
	vec2 q = UV - 0.5;
	float n = n2(q * 7.0 + seed) * 0.6 + n2(q * 19.0 + seed) * 0.4;
	float a = smoothstep(0.5, 0.44, length(q) * (0.62 + n * 0.95));
	a *= smoothstep(0.5, 0.42, max(abs(q.x), abs(q.y)));
	ALBEDO = vec3(0.13, 0.004, 0.006) * (0.6 + n * 0.6);
	ROUGHNESS = 0.12;
	SPECULAR = 0.6;
	ALPHA = a * 0.93;
}
