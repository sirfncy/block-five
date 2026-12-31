shader_type canvas_item;
uniform sampler2D wall : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D wall_nor : repeat_enable, filter_linear_mipmap;
uniform sampler2D blood_tile : repeat_enable, filter_linear_mipmap;
uniform float dark = 1.0;
float h(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	vec2 px = UV / SCREEN_PIXEL_SIZE;
	vec2 asp = vec2(SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, 1.0);
	vec2 p = UV * asp;
	vec3 c = texture(wall, p * 0.85).rgb;
	vec3 n = texture(wall_nor, p * 0.85).xyz * 2.0 - 1.0;
	// svajande lampa uppe till höger
	vec2 lp = vec2(asp.x * 0.62 + sin(TIME * 0.8) * 0.05, -0.15);
	vec2 d = lp - p;
	float flick = 1.0 - 0.35 * step(0.96, h(vec2(floor(TIME * 17.0), 3.0)));
	float li = flick * exp(-dot(d, d) * 1.25) * (0.55 + 0.6 * dot(n, normalize(vec3(d.x, -d.y, 0.55))));
	c = c * vec3(1.0, 0.8, 0.62) * li * 0.55 * dark + c * vec3(0.045, 0.05, 0.065) * dark;
	vec3 b = texture(blood_tile, p * 0.62 + 0.1).rgb;
	float bl = smoothstep(0.5, 0.56, max(b.r, b.g)) * smoothstep(0.35, 1.0, length((UV - 0.5) * vec2(1.7, 1.5)));
	c = mix(c, mix(vec3(0.42, 0.016, 0.014), vec3(0.15, 0.002, 0.005), smoothstep(0.15, 0.9, b.b)) * (0.34 + li * 1.7), bl * (0.7 + 0.28 * b.b));
	vec2 bn = vec2(b.b - texture(blood_tile, p * 0.62 + vec2(0.1018, 0.1)).b, b.b - texture(blood_tile, p * 0.62 + vec2(0.1, 0.1018)).b);
	c += vec3(0.9, 0.75, 0.65) * bl * li * smoothstep(0.1, 0.32, dot(bn, normalize(vec2(-d.x, -d.y))) * 2.2) * 0.8; // våt kant mot lampan
	c *= 1.0 - 0.75 * smoothstep(0.35, 1.05, length((UV - 0.5) * vec2(1.25, 1.35)));
	c += (h(px + fract(TIME) * 91.0) - 0.5) * 0.025;
	COLOR = vec4(max(c, vec3(0.0)), 1.0);
}
