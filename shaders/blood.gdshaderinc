// Gemensamt för allt blod i gränssnittet. Samma formler som lit() i tools/make_blood.py.
float bx(float v, float c, float w, float s) { return 1.0 - smoothstep(w - s, w + s, abs(v - c)); }
// Rummet som speglas: högt fönster med spröjs, en lampa, svagt tak.
vec3 room(vec3 r) {
	vec2 p = r.xy / max(r.z + 1.05, 0.05);
	float win = bx(p.x, -0.36, 0.13, 0.012) * bx(p.y, -0.42, 0.2, 0.012) * (1.0 - 0.92 * bx(p.x, -0.36, 0.014, 0.006)) * (1.0 - 0.92 * bx(p.y, -0.46, 0.014, 0.006));
	float lamp = 1.0 - smoothstep(0.03, 0.07, length(p - vec2(0.5, -0.2)));
	return win * vec3(26.0, 25.0, 24.0) + lamp * vec3(13.0, 8.5, 5.0) + (1.0 - smoothstep(-1.0, 0.1, r.y)) * vec3(1.3, 1.3, 1.4) + 0.1;
}
// n = lutning i skärmens plan, t = tjocklek 0..1, back = det som syns genom hinnan
vec3 blood(vec2 n, float t, vec3 back, float gloss) {
	float nz = sqrt(clamp(1.0 - dot(n, n), 0.02, 1.0));
	float b = smoothstep(0.26, 0.85, t);
	vec3 thin = vec3(0.56, 0.022, 0.02);
	vec3 c = mix(mix(thin, vec3(0.35, 0.007, 0.01), smoothstep(0.0, 0.34, t)), vec3(0.13, 0.001, 0.006), b);
	c *= 0.42 + 0.72 * clamp(dot(vec3(n, nz), vec3(-0.42, -0.5, 0.76)), 0.0, 1.0);
	c += pow(clamp(dot(n, vec2(0.55, 0.65)), 0.0, 1.0), 1.5) * (1.0 - b * 0.7) * thin * 0.85;
	c = mix(back * vec3(0.85, 0.1, 0.08) + c * 0.25, c, 1.0 - exp(-(t * 7.5 + 0.55)));
	vec3 rf = room(vec3(2.0 * nz * n, 2.0 * nz * nz - 1.0)) * (0.03 + 0.53 * pow(1.0 - nz, 5.0)) * gloss;
	return c + rf / (1.0 + rf * 0.55);
}
