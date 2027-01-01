// Gatans spegelbild av husen. scripts/world/mirror.gd fotograferar alla åtta fasader när loppet laddas;
// här räknas det ut vilken vägg strålen studsar mot, även om väggen ligger utanför bild.
uniform sampler2D mirror_tex : filter_linear_mipmap, repeat_disable; // åtta rader: inre z+ z- x+ x-, yttre z+ z- x+ x-
uniform float mirror_on = 0.0;
uniform int mirror_taps = 6; // färre prov på svagare datorer
uniform float mirror_gain = 1.9; // lite starkare än verkligheten, så att gatan lever
uniform vec4 mirror_box = vec4(75.2, 40.2, 94.8, 59.8); // inre och yttre väggarnas halva mått
const float MIRROR_W = 190.0, MIRROR_H = 19.3, MIRROR_PX = 10.78;

// p, v, n i världen (v = från ögat mot punkten). rgb = ljus, a = täckning (0 = himmel)
vec4 mirror(vec3 p, vec3 v, vec3 n, float rough, float dither) {
	vec3 r = reflect(v, n);
	r.y = max(r.y, 0.012);
	vec2 s = vec2(r.x < 0.0 ? -1.0 : 1.0, r.z < 0.0 ? -1.0 : 1.0);
	vec2 inv = 1.0 / max(abs(r.xz), vec2(1e-4)) * s;
	vec2 o = (s * mirror_box.zw - p.xz) * inv; // ut genom yttre väggarna
	vec2 a = (-s * mirror_box.xy - p.xz) * inv; // in i kvarteret i mitten
	vec2 b = (s * mirror_box.xy - p.xz) * inv;
	float t = min(o.x, o.y);
	float row = o.x < o.y ? (s.x > 0.0 ? 6.0 : 7.0) : (s.y > 0.0 ? 4.0 : 5.0);
	bool side = o.x < o.y;
	float enter = max(a.x, a.y);
	if (enter > 0.0 && enter < min(b.x, b.y)) {
		t = enter;
		side = a.x > a.y;
		row = side ? (s.x > 0.0 ? 3.0 : 2.0) : (s.y > 0.0 ? 1.0 : 0.0);
	}
	float along = (side ? p.z + r.z * t : p.x + r.x * t) / MIRROR_W + 0.5;
	// skrovlig yta drar ut ljuset på höjden till långa stråk, mycket mindre i sidled
	float al = rough * rough;
	dither = 0.5 + (dither - 0.5) * 0.45;
	float flat_ = length(r.xz);
	float pitch = atan(r.y, flat_);
	float run = t * flat_;
	float lod = log2(1.0 + run * al * (0.35 + 1.2 * r.y) * MIRROR_PX);
	vec4 sum = vec4(0.0);
	float w = 0.0;
	for (int i = 0; i < mirror_taps; i++) {
		float k = (float(i) + dither) / float(mirror_taps) * 2.0 - 1.0;
		float q = exp(-2.2 * k * k);
		float y = run * tan(clamp(pitch + k * al * 1.5, 0.004, 1.5)) / MIRROR_H;
		float px = 1.0 - smoothstep(0.96, 1.0, y);
		y = clamp(y, 0.03, 0.97);
		sum += textureLod(mirror_tex, vec2(along, (row + 1.0 - y) / 8.0), min(lod, 3.6)) * q * px;
		w += q;
	}
	sum /= w;
	float cover = clamp(sum.a, 0.0, 1.0);
	return vec4(sum.rgb / max(cover, 0.01) * mirror_gain, cover * mirror_on);
}
