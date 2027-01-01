shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled; // dimman skulle annars lysa upp hela rutan
uniform float power = 3.2;
// Eld i oljefat: brus som stiger, vänds mot kameran runt lodaxeln.
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float n2(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	vec3 f = CAMERA_POSITION_WORLD - o;
	f.y = 0.0;
	f = normalize(f + vec3(0.0001, 0.0, 0.0));
	vec3 r = normalize(cross(vec3(0.0, 1.0, 0.0), f));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(r * length(MODEL_MATRIX[0].xyz), 0.0), vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(f, 0.0), vec4(o, 1.0));
}
void fragment() {
	vec2 p = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y);
	float t = TIME;
	float w = n2(vec2(p.x * 2.2, p.y * 2.0 - t * 2.6)) * 0.6 + n2(vec2(p.x * 5.0 + 3.0, p.y * 4.5 - t * 4.4)) * 0.3 + n2(vec2(p.x * 11.0, p.y * 9.0 - t * 7.0)) * 0.12;
	float x = abs(p.x + (w - 0.5) * 1.1 * p.y + 0.12 * sin(t * 3.1 + MODEL_MATRIX[3].x * 7.0) * p.y);
	float body = (1.0 - x / mix(0.66, 0.3, p.y)) * smoothstep(0.0, 0.1, p.y);
	float f = clamp(body * 1.15 + w * 1.75 - p.y * 1.3 - 0.72, 0.0, 1.0) * smoothstep(1.0, 0.7, max(abs(p.x), p.y));
	vec3 c = mix(vec3(0.9, 0.12, 0.01), vec3(1.0, 0.55, 0.12), smoothstep(0.1, 0.55, f));
	ALBEDO = mix(c, vec3(1.0, 0.85, 0.5), smoothstep(0.55, 1.0, f)) * power * f;
}
