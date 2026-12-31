shader_type canvas_item;
// Krossad vy: linsen spricker och blod slår på glaset. Blodet bryter bilden bakom och rinner sakta.
#include "res://shaders/blood.gdshaderinc"
uniform float amount = 0.0;
uniform float time_in = 0.0;
uniform float aspect = 1.78;
uniform float seed = 1.0;
uniform sampler2D view : filter_linear, repeat_disable;
uniform sampler2D lens : filter_linear_mipmap, repeat_disable;
uniform sampler2D lens_time : filter_linear, repeat_disable;
uniform sampler2D glass : filter_linear_mipmap, repeat_disable;

vec3 soft(vec2 uv, float r) { // oskarp bild bakom vätskan
	vec3 s = vec3(0.0);
	for (int i = 0; i < 9; i++) {
		float a = float(i) * 2.4, d = r * sqrt(float(i) / 8.0);
		s += texture(view, uv + vec2(cos(a), sin(a) * aspect) * d).rgb;
	}
	return s / 9.0;
}
void fragment() {
	float flip = step(0.5, fract(seed * 0.37));
	vec2 p = UV;
	p.x = mix(p.x, 1.0 - p.x, flip);
	float fit = 1.7778 / aspect; // fyll rutan utan att dra ut dropparna
	p = fit > 1.0 ? vec2((p.x - 0.5) / fit + 0.5, p.y) : vec2(p.x, (p.y - 0.4) * fit + 0.4);
	vec2 at = vec2(0.44, 0.4);

	// glaset: brott som lyser och en skugga bredvid, bilden hoppar lite i varje skärva
	vec2 g = (p - at) * vec2(1.7778, 1.0) / 1.5 + 0.5;
	vec3 gl = texture(glass, g).rgb * step(max(abs(g.x - 0.5), abs(g.y - 0.5)), 0.499) * step(0.02, amount);
	float sect = floor((atan(p.y - at.y, (p.x - at.x) * 1.78) + 3.1416) * 2.2);
	vec2 jump = (fract(sin(vec2(sect, sect + 7.0) * 12.9898) * 43758.5453) - 0.5) * 0.012 * smoothstep(0.75, 0.0, length(p - at));
	vec2 uv = UV + (jump + gl.b * 0.004) * amount;

	// bakgrunden: mörk, urblekt, röd i kanterna
	vec3 c = mix(texture(view, uv).rgb, soft(uv, 0.0035), 0.6 * amount);
	float lum = dot(c, vec3(0.3, 0.59, 0.11));
	float vig = smoothstep(0.2, 0.85, length((UV - 0.5) * vec2(1.1, 1.2)));
	vec3 dead = mix(vec3(lum), c, 0.45) * vec3(0.78, 0.6, 0.58) * (1.0 - 0.8 * vig);
	c = mix(c, dead, amount);
	c = c * (1.0 - gl.g * 0.5) + vec3(0.75, 0.82, 0.86) * gl.r * 0.55;

	// blodet
	float now = time_in < 0.6 ? time_in * 0.2 : 0.12 + 0.86 * (1.0 - exp(-(time_in - 0.6) * 0.3));
	float born = texture(lens_time, p).r;
	float seen = smoothstep(born, born + 0.008, now);
	vec4 b = texture(lens, p);
	float m = b.a * seen;
	if (m > 0.003) {
		vec2 n = (b.rg * 2.0 - 1.0) * vec2(1.0 - 2.0 * flip, 1.0);
		float front = born > 0.14 ? smoothstep(0.05, 0.0, now - born) : 0.0; // droppen som drar rännilen
		float t = clamp(b.b + front * 0.35, 0.0, 1.0);
		vec3 back = soft(uv - n * (0.02 + 0.05 * t), 0.006) * (1.0 - 0.6 * vig);
		vec3 bl = blood(n, clamp(t * 1.25 + 0.05, 0.0, 1.0), back, 1.0) * vec3(0.8, 0.72, 0.72) * (1.0 - 0.45 * vig);
		c = mix(c, bl, m);
		c += vec3(0.8, 0.6, 0.55) * gl.r * 0.16 * m; // sprickan anas genom blodet
	} else {
		c *= 1.0 - 0.45 * textureLod(lens, p - vec2(0.0016, 0.003), 3.0).a * smoothstep(born, born + 0.05, now); // skugga under droppkanten
	}
	COLOR = vec4(c, 1.0);
}
