shader_type spatial;
// Lågor ur avgasrören. Varje rör är en skiva som står längs röret och vrids mot kameran.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform float fire = 0.0;
varying float id;
float h(vec2 q) { return fract(sin(dot(q, vec2(41.3, 289.1))) * 43758.5); }
float noise(vec2 q) {
	vec2 i = floor(q); vec2 f = fract(q); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y);
}
void vertex() {
	id = float(INSTANCE_ID);
	float own = 0.65 + 0.35 * h(vec2(id, floor(TIME * 24.0)));
	float len = (0.05 + 0.5 * fire) * own;
	vec3 o = (MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 up = normalize((MODELVIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	vec3 side = normalize(cross(up, o));
	POSITION = PROJECTION_MATRIX * vec4(o + up * UV.y * len + side * (UV.x - 0.5) * (0.07 + 0.13 * fire), 1.0);
}
void fragment() {
	float y = UV.y;
	float n = noise(vec2(UV.x * 5.0 + id * 7.0, y * 4.0 - TIME * 16.0));
	float x = abs(UV.x - 0.5) * 2.0 + (n - 0.5) * 0.7 * y;
	float w = mix(0.55, 0.9, smoothstep(0.0, 0.3, y)) * (1.0 - y * y);
	float a = smoothstep(w, w * 0.25, x) * (1.0 - smoothstep(0.55, 1.0, y + (n - 0.5) * 0.5));
	vec3 c = mix(vec3(0.12, 0.3, 1.0), vec3(1.0, 0.36, 0.06), smoothstep(0.05, 0.35, y));
	c = mix(c, vec3(1.0, 0.85, 0.55), a * a * smoothstep(0.05, 0.25, y) * 0.7);
	ALBEDO = c * a * (0.9 + 1.5 * fire) * smoothstep(0.0, 0.08, fire);
}
