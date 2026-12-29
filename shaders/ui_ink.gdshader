shader_type canvas_item;
// Text och HUD: sliten tryckfärg i stället för rent vitt. Fläckar, flagor och repor ur grunge.png.
uniform sampler2D grunge : repeat_enable, filter_linear_mipmap;
uniform float amount = 0.8;
void fragment() {
	vec2 px = FRAGCOORD.xy;
	vec3 a = texture(grunge, px / 1024.0).rgb;
	vec3 b = texture(grunge, px.yx / 430.0 + 0.31).rgb;
	float hi = max(max(COLOR.r, COLOR.g), COLOR.b);
	float white = 1.0 - smoothstep(0.08, 0.3, hi - min(min(COLOR.r, COLOR.g), COLOR.b));
	float k = smoothstep(0.15, 0.6, hi); // mörk text och skuggor lämnas i fred
	float tone = smoothstep(0.2, 0.85, a.r * 0.6 + b.r * 0.4);
	vec3 c = COLOR.rgb * mix(vec3(1.0), vec3(0.92, 0.87, 0.78), white) * mix(0.94, 0.52 + 0.5 * tone, amount);
	c *= 1.0 - 0.4 * amount * max(a.b, b.b * 0.7);
	COLOR.rgb = mix(COLOR.rgb, c, k);
	COLOR.a *= 1.0 - 0.6 * k * amount * amount * max(a.g, b.g * 0.7);
}
