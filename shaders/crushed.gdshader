shader_type canvas_item;
// Krossad vy: blod som rinner in från kanterna, sprucket glas, urblekt rött mörker.
uniform float amount = 0.0;
uniform float time_in = 0.0;
uniform vec2 center = vec2(0.42, 0.46);
uniform float aspect = 1.78;
uniform float seed = 1.0;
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
	// blod: stänk + rinnande strimmor
	float run = n2(vec2(UV.x * 26.0, 1.0)) * clamp(time_in * 0.16, 0.0, 0.75);
	float streak = smoothstep(0.62, 0.8, n2(vec2(UV.x * 30.0, UV.y * 1.6 - time_in * 0.05))) * step(UV.y, 0.25 + run);
	float bl = n2(UV * vec2(aspect, 1.0) * 5.0) * 0.55 + n2(UV * vec2(aspect, 1.0) * 17.0) * 0.45;
	float vig = smoothstep(0.25, 0.95, length((UV - 0.5) * vec2(1.15, 1.25)));
	float blood = smoothstep(0.62, 0.7, bl * 0.62 + vig * 0.52 + streak * 0.4) * amount;
	vec3 c = vec3(0.19, 0.004, 0.008) * (0.55 + bl * 0.8);
	float al = blood * 0.94;
	float dark = (0.34 + vig * 0.45) * amount;
	c = mix(vec3(0.045, 0.0, 0.004), c, al);
	al = max(al, dark);
	c += facet * (1.0 - blood);
	c = mix(c, vec3(0.86, 0.92, 0.95), glass * 0.85);
	COLOR = vec4(c, max(al, glass * 0.85));
}
