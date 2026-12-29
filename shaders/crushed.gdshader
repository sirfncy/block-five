shader_type canvas_item;
// Krossad vy: blod som rinner in från kanterna, sprucket glas, urblekt rött mörker.
uniform float amount = 0.0;
uniform float time_in = 0.0;
uniform vec2 center = vec2(0.42, 0.46);
uniform float aspect = 1.78;
uniform float seed = 1.0;
uniform sampler2D splats : filter_linear_mipmap;
uniform sampler2D drips : filter_linear_mipmap, repeat_enable;
vec4 splat(vec2 uv, vec2 at, float size, float rot, vec2 cell) {
	vec2 d = (uv - at) / size;
	d = mat2(vec2(cos(rot), sin(rot)), vec2(-sin(rot), cos(rot))) * d + 0.5;
	vec4 t = textureLod(splats, (clamp(d, 0.004, 0.996) + cell) * 0.5, 0.0);
	return t * step(max(abs(d.x - 0.5), abs(d.y - 0.5)), 0.495);
}
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7)) + seed) * 43758.5453); }
float n2(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
void fragment() {
	vec2 q = (UV - center) * vec2(aspect, 1.0);
	float r = length(q);
	float a = atan(q.y, q.x);
	// radiella sprickor med knyck + ringar
	float k = a / 6.28318 * 15.0 + (n2(vec2(r * 5.0, a * 2.0)) - 0.5) * 0.9;
	float id = floor(k);
	float d = abs(fract(k) - 0.5) * r * 0.42;
	float ray = smoothstep(0.0028, 0.0, abs(d - 0.0)) * step(r, 0.35 + h(vec2(id, 3.0)) * 1.3);
	float rr = r * 7.0 + h(vec2(id, 1.0)) * 0.9;
	float ring = smoothstep(0.035, 0.0, abs(fract(rr) - 0.5) - 0.0) * step(h(vec2(id, floor(rr))), 0.55) * step(r, 0.6);
	float glass = clamp(ray + ring * 0.7, 0.0, 1.0) * step(0.02, amount);
	float facet = (h(vec2(id, floor(rr))) - 0.5) * 0.16 * step(r, 0.75);
	// blod: tre stora stänk som slår på rutan, sedan rinner det uppifrån
	float vig = smoothstep(0.25, 0.95, length((UV - 0.5) * vec2(1.15, 1.25)));
	vec2 p = UV * vec2(aspect, 1.0);
	vec4 s1 = splat(p, vec2(center.x * aspect, center.y - 0.04), 1.55, seed, vec2(0.0, 0.0));
	vec4 s2 = splat(p, vec2(aspect * 0.86, 0.2), 1.05, seed * 2.0, vec2(1.0, 1.0)) * step(0.12, time_in);
	vec4 s3 = splat(p, vec2(aspect * 0.12, 0.84), 1.2, seed * 3.0, vec2(1.0, 0.0)) * step(0.22, time_in);
	vec4 dr = texture(drips, vec2(UV.x * aspect * 0.5 + seed, UV.y * 0.9 + 1.02 * max(0.0, 1.0 - smoothstep(0.3, 4.0, time_in))));
	dr.a *= step(UV.y * 0.9 + 1.02 * max(0.0, 1.0 - smoothstep(0.3, 4.0, time_in)), 0.99);
	vec3 c = vec3(0.045, 0.0, 0.004);
	float dark = (0.36 + vig * 0.5) * amount;
	float blood = 0.0;
	for (int i = 0; i < 4; i++) {
		vec4 t = i == 0 ? s1 : (i == 1 ? s2 : (i == 2 ? s3 : dr));
		c = mix(c, t.rgb, t.a);
		blood = max(blood, t.a);
	}
	blood *= amount;
	float al = max(blood * 0.95, dark);
	c += facet * (1.0 - blood);
	c = mix(c, vec3(0.86, 0.92, 0.95), glass * 0.85);
	COLOR = vec4(c, max(al, glass * 0.85));
}
