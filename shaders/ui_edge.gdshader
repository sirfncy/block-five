shader_type canvas_item;
// Skadeblod längs kanterna av en spelares ruta.
#include "res://shaders/blood.gdshaderinc"
uniform sampler2D blood_tile : repeat_enable, filter_linear_mipmap;
uniform float flash = 0.0; // smäll just nu
uniform float hurt = 0.0;  // kylaren nästan slut
void fragment() {
	if (flash < 0.01 && hurt < 0.01) { discard; }
	vec2 asp = vec2(SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, 1.0);
	float e = smoothstep(0.3, 0.98, length((UV - 0.5) * vec2(1.35, 1.45)));
	vec2 p = UV * asp * 0.8;
	vec3 b = texture(blood_tile, p).rgb;
	float pulse = 0.85 + 0.15 * sin(TIME * 5.0);
	float amt = max(flash * 0.9, hurt * 0.8 * pulse);
	float v = max(b.r, b.g) * 0.6 + e * 0.8;
	float a = smoothstep(1.28 - amt * 0.62, 1.36 - amt * 0.62, v) * smoothstep(0.02, 0.1, max(b.r, b.g));
	vec2 n = vec2(b.b - texture(blood_tile, p + vec2(0.0025, 0.0)).b, b.b - texture(blood_tile, p + vec2(0.0, 0.0025)).b) * 3.5;
	vec3 c = blood(clamp(n, vec2(-0.68), vec2(0.68)), b.b * 0.8, vec3(0.12), 0.8);
	float glow = e * e * amt * 0.45;
	COLOR = vec4(mix(vec3(0.16, 0.0, 0.0), c, a), max(a * (0.62 + 0.36 * b.b), glow));
}
