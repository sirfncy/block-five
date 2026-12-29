shader_type canvas_item;
// Loggans schablonbokstäver: smutsig, flagnad färg med repor och blodstänk ovanpå.
uniform sampler2D grunge : repeat_enable, filter_linear_mipmap;
uniform sampler2D blood_tile : repeat_enable, filter_linear_mipmap;
uniform float blood = 0.5;
varying vec2 pos;
void vertex() { pos = VERTEX; }
void fragment() {
	vec3 a = texture(grunge, pos / 620.0).rgb;
	vec3 d = texture(grunge, pos.yx / 260.0 + 0.4).rgb;
	float hi = max(max(COLOR.r, COLOR.g), COLOR.b);
	float white = 1.0 - smoothstep(0.08, 0.3, hi - min(min(COLOR.r, COLOR.g), COLOR.b));
	float tone = smoothstep(0.2, 0.9, a.r * 0.65 + d.r * 0.35);
	vec3 c = COLOR.rgb * mix(vec3(1.0), mix(vec3(0.62, 0.52, 0.4), vec3(0.93, 0.88, 0.79), tone), white) * (0.58 + 0.46 * tone);
	c *= 1.0 - 0.6 * max(a.b, d.b * 0.6);
	float chip = max(a.g, d.g * 0.8);
	vec3 b = texture(blood_tile, pos * 0.0017 + 0.42).rgb;
	float bl = smoothstep(1.0 - blood, 1.05 - blood, b.r);
	c = mix(c, mix(vec3(0.55, 0.01, 0.015), vec3(0.24, 0.0, 0.008), b.b), bl);
	COLOR = vec4(c, COLOR.a * (1.0 - chip * 0.85 * (1.0 - bl)));
}
