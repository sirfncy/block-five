shader_type canvas_item;
uniform float left = 0.85;
uniform float bottom = 0.8;
float h(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	float a = left * smoothstep(0.62, 0.0, UV.x);
	a = max(a, bottom * smoothstep(0.55, 1.0, UV.y));
	a = max(a, 0.7 * smoothstep(0.35, 0.95, length((UV - 0.5) * vec2(1.2, 1.3))));
	a = max(a, left * 0.7 * smoothstep(0.74, 0.98, UV.x));
	float g = h(floor(UV / SCREEN_PIXEL_SIZE) + fract(TIME) * 71.0) - 0.5;
	COLOR = vec4(vec3(0.012, 0.01, 0.012) + g * 0.05, clamp(a + abs(g) * 0.05, 0.0, 1.0));
}
