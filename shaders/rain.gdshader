shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, skip_vertex_transform, shadows_disabled, fog_disabled;
// Regn: en låda med droppar som följer varje kamera men faller i världen. Ett enda ritanrop per vy.
const vec3 BOX = vec3(22.0, 12.0, 22.0);
const vec3 FALL = vec3(1.1, -12.5, 0.6);
varying float a;
void vertex() {
	vec3 cam = CAMERA_POSITION_WORLD;
	float sp = 0.85 + 0.3 * INSTANCE_CUSTOM.w;
	vec3 q = INSTANCE_CUSTOM.xyz * BOX + FALL * sp * TIME;
	// vindbyar: hela regnet driver i sidled och strecken lutar med
	float g = TIME * 0.55;
	q.xz += vec2(sin(g) * 5.0 + sin(g * 2.3) * 1.2, cos(g * 0.8) * 2.5);
	vec3 blow = 0.55 * vec3(cos(g) * 5.0 + cos(g * 2.3) * 2.76, 0.0, -sin(g * 0.8) * 2.0);
	vec3 w = mod(q - cam + BOX * 0.5, BOX) - BOX * 0.5 + cam;
	vec3 to = w - cam;
	float d = length(to);
	vec3 dir = normalize(FALL * sp + blow);
	vec3 side = normalize(cross(dir, to / max(d, 0.001)));
	// aldrig smalare än två bildpunkter, annars bryts strecken upp
	float px = 2.0 * d / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y);
	float wide = max(0.009, px * 2.2);
	w += side * VERTEX.x * wide + dir * VERTEX.y * 0.55 * sp;
	a = smoothstep(0.8, 2.5, d) * (1.0 - smoothstep(6.0, 11.0, d)) * step(0.0, w.y) * mix(0.45, 1.0, 0.009 / wide);
	VERTEX = (VIEW_MATRIX * vec4(w, 1.0)).xyz;
	NORMAL = vec3(0.0, 0.0, 1.0);
}
void fragment() {
	// kantutjämningen kan ge UV utanför 0..1. Utan max() blir ljuset negativt och strecket svart
	float e = max(0.0, 1.0 - abs(UV.x * 2.0 - 1.0)) * smoothstep(0.0, 0.3, UV.y) * (1.0 - smoothstep(0.7, 1.0, UV.y));
	ALBEDO = vec3(0.42, 0.47, 0.55);
	ALPHA = clamp(e * a * 0.2, 0.0, 1.0);
}
