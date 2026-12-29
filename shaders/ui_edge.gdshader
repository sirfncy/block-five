shader_type canvas_item;
// Skadeblod längs kanterna av en spelares ruta.
uniform sampler2D blood_tile : repeat_enable, filter_linear_mipmap;
uniform float flash = 0.0; // smäll just nu
uniform float hurt = 0.0;  // kylaren nästan slut
void fragment() {
	if (flash < 0.01 && hurt < 0.01) { discard; }
	vec2 asp = vec2(SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, 1.0);
	float e = smoothstep(0.3, 0.98, length((UV - 0.5) * vec2(1.35, 1.45)));
	vec3 b = texture(blood_tile, UV * asp * 0.8).rgb;
	float pulse = 0.85 + 0.15 * sin(TIME * 5.0);
	float amt = max(flash * 0.9, hurt * 0.8 * pulse);
	float v = max(b.r, b.g) * 0.6 + e * 0.8;
	float a = smoothstep(1.28 - amt * 0.62, 1.36 - amt * 0.62, v);
	vec3 c = mix(vec3(0.5, 0.008, 0.014), vec3(0.14, 0.0, 0.005), b.b);
	float glow = e * e * amt * 0.55;
	COLOR = vec4(mix(vec3(0.35, 0.0, 0.0), c, a), max(a * 0.9, glow));
}
