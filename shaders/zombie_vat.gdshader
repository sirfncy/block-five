shader_type spatial;
render_mode cull_disabled;
// Läser förbakade animationsbilder ur en textur. INSTANCE_CUSTOM:
//   x = bildruta (0..rader), y = individens slumptal, z = blodighet
uniform sampler2D pos_tex : filter_nearest, repeat_disable;
uniform sampler2D nrm_tex : filter_nearest, repeat_disable;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_tex : hint_default_white, filter_linear_mipmap_anisotropic;
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap;
uniform sampler2D blood_tile : filter_linear_mipmap, repeat_enable;
uniform int frames = 16;
varying float tint;
varying float gore;
varying vec3 lp;
void vertex() {
	int v = int(UV2.x + 0.5);
	float fr = INSTANCE_CUSTOM.x;
	int clip = int(fr) / frames;
	int a = int(fr) % frames;
	int b = (a + 1) % frames;
	float t = fract(fr);
	lp = VERTEX; // mönster i viloläge, så att smuts och blod sitter fast på kroppen
	VERTEX = mix(texelFetch(pos_tex, ivec2(v, clip * frames + a), 0).xyz, texelFetch(pos_tex, ivec2(v, clip * frames + b), 0).xyz, t);
	NORMAL = normalize(mix(texelFetch(nrm_tex, ivec2(v, clip * frames + a), 0).xyz, texelFetch(nrm_tex, ivec2(v, clip * frames + b), 0).xyz, t) * 2.0 - 1.0);
	tint = INSTANCE_CUSTOM.y;
	gore = INSTANCE_CUSTOM.z;
}
float h(vec3 q) { return fract(sin(dot(q, vec3(12.98, 78.23, 37.71))) * 43758.5); }
float noise(vec3 q) {
	vec3 i = floor(q); vec3 f = fract(q); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h(i), h(i + vec3(1,0,0)), f.x), mix(h(i + vec3(0,1,0)), h(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(h(i + vec3(0,0,1)), h(i + vec3(1,0,1)), f.x), mix(h(i + vec3(0,1,1)), h(i + vec3(1,1,1)), f.x), f.y), f.z);
}
void fragment() {
	vec3 n0 = normalize(FRONT_FACING ? NORMAL : -NORMAL);
	// tangentrymd ur skärmderivator: animationstexturen har inga tangenter
	vec3 dpx = dFdx(VERTEX), dpy = dFdy(VERTEX);
	vec2 dux = dFdx(UV), duy = dFdy(UV);
	vec3 px = cross(dpy, n0), py = cross(n0, dpx);
	vec3 T = px * dux.x + py * duy.x;
	vec3 B = px * dux.y + py * duy.y;
	float inv = inversesqrt(max(max(dot(T, T), dot(B, B)), 1e-20));
	vec3 m = texture(normal_tex, UV).xyz * 2.0 - 1.0;
	NORMAL = normalize(-T * inv * m.x + B * inv * m.y + n0 * max(m.z, 0.2));

	vec3 c = texture(albedo_tex, UV).rgb;
	float rough = texture(orm_tex, UV).g;
	// varje individ får egen klädton, så att fyra modeller ser ut som en folkmassa
	float g = dot(c, vec3(0.3, 0.59, 0.11));
	vec3 dye = mix(vec3(0.72, 0.8, 0.95), vec3(1.05, 0.88, 0.7), fract(tint * 7.31));
	c = mix(vec3(g), c, 0.55 + 0.45 * fract(tint * 3.7)) * dye * (0.5 + 0.55 * fract(tint * 5.13));
	float n = noise(lp * 7.0 + tint * 40.0);
	float dirt = smoothstep(0.35, 0.8, n) * 0.55 + smoothstep(0.75, 0.0, lp.y) * 0.4;
	c = mix(c, vec3(0.045, 0.036, 0.028), clamp(dirt, 0.0, 0.7));
	float wet = smoothstep(0.98 - gore * 0.55, 1.05 - gore * 0.5, noise(lp * 4.0 + tint * 90.0) * 0.7 + noise(lp * 19.0) * 0.2 + 0.13);
	// stänk och rännilar ovanpå de genomblöta fläckarna
	vec3 bt = texture(blood_tile, vec2(lp.x + lp.z * 0.7, -lp.y) * 0.75 + tint * vec2(7.3, 3.1)).rgb;
	float drip = smoothstep(0.0, 0.08, max(bt.r, bt.g) - (1.0 - gore * 0.95));
	float thick = clamp(max(wet * (0.35 + 0.75 * n), drip * bt.b), 0.0, 1.0);
	wet = max(wet * 0.95, drip * 0.9);
	ALBEDO = mix(c, mix(vec3(0.13, 0.004, 0.003), vec3(0.018, 0.0002, 0.0006), smoothstep(0.1, 0.85, thick)), wet);
	ROUGHNESS = mix(clamp(rough + 0.2 + dirt * 0.3, 0.45, 1.0), mix(0.42, mix(0.34, 0.13, drip), thick), wet);
	SPECULAR = 0.45;
}
