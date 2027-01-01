shader_type canvas_item;
// Kamerans lins, ett pass per spelarvy: färgton, ljusavfall, korn, regndroppar och blodstänk som bryter bilden.
#include "res://shaders/blood.gdshaderinc"
uniform sampler2D splats : filter_linear_mipmap, repeat_disable;
uniform vec4 drop[3]; // x, y, storlek (andel av höjden), ålder. storlek 0 = ingen
uniform float cell[3];
uniform float wet = 1.0;   // regn på linsen (0 = av)
uniform float speed = 0.0; // 0..1
uniform float aspect = 1.78;

vec2 h2(vec2 p) { return fract(sin(vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)))) * 43758.5453); }

// heltalsbrus: inga mönster, oavsett upplösning
float grain(uvec2 p, uint s) {
	uint n = p.x * 1973u + p.y * 9277u + s * 26699u;
	n = (n ^ (n >> 15u)) * 2246822519u;
	n = (n ^ (n >> 13u)) * 3266489917u;
	return float((n ^ (n >> 16u)) & 65535u) / 65535.0;
}

// En ruta med högst en droppe. Ger brytning i xy och täckning i z.
vec3 rain_cell(vec2 p, float n, float t, float keep) {
	vec2 id = floor(p * n);
	vec2 r = h2(id + n);
	float life = fract(t * (0.05 + 0.07 * r.y) + r.x * 7.0);
	vec2 q = fract(p * n) - 0.5 - (r - 0.5) * 0.55;
	q.y -= life * life * 0.16;
	q *= vec2(1.0, 0.82 + 0.2 * r.x);
	q += (sin(q.yx * 21.0 + r * 9.0)) * 0.012; // aldrig perfekt runda
	float rad = (0.05 + 0.15 * r.y * r.y) * smoothstep(0.0, 0.06, life) * smoothstep(1.0, 0.8, life) * step(fract(r.x * 91.7), keep);
	float d = length(q);
	float m = smoothstep(rad, rad * 0.6, d) * step(0.004, rad);
	return vec3(q / max(rad, 0.001) * m, m);
}
void fragment() {
	vec2 uv = UV;
	vec2 c0 = UV - 0.5;
	float rr = dot(c0 * vec2(1.1, 1.0), c0 * vec2(1.1, 1.0));
	vec2 p = vec2(UV.x * aspect, UV.y);
	float shine = 0.0, water = 0.0;
	if (wet > 0.01) {
		vec3 a = rain_cell(p, 5.0, TIME, 0.5 * wet);
		vec3 b = rain_cell(p + 3.7, 11.0, TIME * 1.3, 0.4 * wet);
		vec3 d = a.z > b.z ? a : b;
		water = d.z;
		uv -= d.xy * (0.25 + 0.75 * dot(d.xy, d.xy)) * 0.04 * vec2(1.0 / aspect, 1.0);
		shine = smoothstep(0.35, 0.05, length(d.xy - vec2(-0.35, -0.5))) * d.z;
	}
	// kanterna: svag färgspridning och fartoskärpa mot mitten
	vec2 ca = c0 * rr * 0.007;
	vec3 c = vec3(texture(TEXTURE, uv + ca).r, texture(TEXTURE, uv).g, texture(TEXTURE, uv - ca).b);
	if (speed > 0.05 && rr > 0.06) {
		vec2 st = c0 * (rr - 0.06) * speed * 0.028;
		vec3 s = c;
		for (int i = 1; i < 5; i++) { s += texture(TEXTURE, uv - st * float(i)).rgb; }
		c = s / 5.0;
	}
	c += shine * 0.16 + water * 0.012;

	// blod på linsen: tjockt och oskarpt i kanten eftersom det sitter för nära för att vara i fokus
	for (int i = 0; i < 3; i++) {
		if (drop[i].z <= 0.0) { continue; }
		vec2 q = (p - vec2(drop[i].x * aspect, drop[i].y)) / drop[i].z + 0.5;
		if (min(q.x, q.y) < 0.004 || max(q.x, q.y) > 0.996) { continue; }
		vec2 cl = vec2(mod(cell[i], 2.0), floor(cell[i] * 0.5));
		vec4 b = textureLod(splats, (q + cl) * 0.5, 1.6 - 0.6 * drop[i].z);
		float age = drop[i].w;
		// regnet sköljer bort det: de tunna delarna först
		float left = smoothstep(age * 0.36 - 0.35, age * 0.36, b.b + b.a * 0.25 + 0.05);
		float m = smoothstep(0.12, 0.75, b.a) * left;
		if (m > 0.004) {
			vec2 n = b.rg * 2.0 - 1.0;
			vec3 back = texture(TEXTURE, uv - n * 0.035).rgb;
			back = (back + texture(TEXTURE, uv - n * 0.035 + vec2(0.004, 0.003)).rgb + texture(TEXTURE, uv - n * 0.035 - vec2(0.004, -0.003)).rgb) / 3.0;
			float th = b.b * mix(1.0, 0.45, clamp(age * 0.3, 0.0, 1.0));
			vec3 bl = blood(n * 0.8, th, back, 0.5) * vec3(0.72, 0.62, 0.62);
			c = mix(c, bl, m * (0.72 + 0.26 * th));
		}
	}

	// färgton: kalla djupa skuggor, varma ljus, mjuk svärta
	float l = dot(c, vec3(0.25, 0.62, 0.13));
	c = mix(vec3(l), c, 1.16);
	c += mix(vec3(-0.012, 0.005, 0.022), vec3(0.03, 0.008, -0.03), smoothstep(0.08, 0.7, l)) * smoothstep(0.0, 0.2, l);
	c = mix(c, c * c * (3.0 - 2.0 * c), 0.26);
	c *= 1.0 - 0.3 * smoothstep(0.14, 0.56, rr);
	// korn: starkast i mellantonerna
	uvec2 px = uvec2(FRAGCOORD.xy);
	uint fr = uint(TIME * 24.0);
	vec2 g = vec2(grain(px, fr), grain(px + 911u, fr));
	c += (g.x + g.y - 1.0) * 0.032 * (0.35 + 0.65 * smoothstep(0.6, 0.1, l));
	COLOR = vec4(max(c, vec3(0.0)), 1.0);
}
