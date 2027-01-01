shader_type spatial;
// Skrotbil. Vertexfärgen säger vad ytan är: R = yta (se tools/kartlib.py), G = hur mycket
// sprayfärg som fastnar, B = inbakad skuggning, A = utsatt kant. Allt annat räknas fram här.
uniform vec4 spray : source_color = vec4(1.0, 0.35, 0.12, 1.0);
uniform float progress = 0.0;
uniform float blood = 0.0;
uniform float wet = 0.0;
uniform float stripes = 1.0; // schablonränder i lacken
uniform sampler2D wood_col : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D wood_nor : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D wood_arm : filter_linear_mipmap_anisotropic;
uniform sampler2D iron_col : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D iron_nor : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D iron_arm : filter_linear_mipmap_anisotropic;
uniform sampler2D blood_tile : filter_linear_mipmap_anisotropic, repeat_enable;
instance uniform vec4 part_offset = vec4(0.0); // delens plats på bilen
instance uniform vec4 pose = vec4(0.0); // föraren: x = lutning i sidled, y = rattens vinkel (bara armarna), z = framåt
// samma mått som i tools/build_driver.py
const vec3 WHEEL = vec3(0.0, 0.06, -0.37);
const vec3 AXIS = vec3(0.0, 0.42288, 0.90618);

varying vec3 p;
varying vec3 ln;
varying flat float kind;

// rgb = grundfärg (linjär), a = råhet
const vec4 BASE[16] = {
	vec4(0.016, 0.016, 0.017, 0.86), // 0 gummi
	vec4(0.5, 0.36, 0.2, 0.8),       // 1 trä (textur)
	vec4(0.3, 0.31, 0.32, 0.5),      // 2 plåt (textur)
	vec4(0.27, 0.27, 0.28, 0.42),    // 3 stål (textur)
	vec4(0.72, 0.72, 0.73, 0.14),    // 4 krom
	vec4(0.055, 0.055, 0.06, 0.55),  // 5 mörkt gjutjärn
	vec4(0.05, 0.028, 0.018, 0.5),   // 6 läder
	vec4(0.075, 0.08, 0.07, 0.95),   // 7 tyg
	vec4(0.3, 0.29, 0.27, 0.93),     // 8 betong
	vec4(0.35, 0.022, 0.015, 0.36),  // 9 röd lack
	vec4(0.55, 0.36, 0.13, 0.3),     // 10 mässing
	vec4(0.42, 0.26, 0.02, 0.8),     // 11 spännband
	vec4(0.02, 0.02, 0.024, 0.16),   // 12 blank plast
	vec4(0.28, 0.2, 0.15, 0.34),     // 13 värmeblånat stål
	vec4(0.62, 0.61, 0.57, 0.6),     // 14 vit färg
	vec4(0.6, 0.38, 0.015, 0.55)     // 15 varningsränder
};
const float METAL[16] = { 0.0, 0.0, 0.8, 0.95, 1.0, 0.75, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 1.0, 0.0, 0.0 };

float h(vec3 q) { q = fract(q * 0.3183099 + 0.1); q *= 17.0; return fract(q.x * q.y * q.z * (q.x + q.y + q.z)); }
float noise(vec3 q) {
	vec3 i = floor(q); vec3 f = fract(q); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h(i), h(i + vec3(1,0,0)), f.x), mix(h(i + vec3(0,1,0)), h(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(h(i + vec3(0,0,1)), h(i + vec3(1,0,1)), f.x), mix(h(i + vec3(0,1,1)), h(i + vec3(1,1,1)), f.x), f.y), f.z);
}
// pärlande droppar: xy = lutning, z = täckning. sz = rutor per meter
vec3 beads(vec2 q, float sz, float seed) {
	q *= sz;
	vec2 i = floor(q);
	vec3 rn = vec3(h(vec3(i, seed)), h(vec3(i, seed + 3.7)), h(vec3(i, seed + 8.1)));
	vec2 d = fract(q) - 0.5 - (rn.xy - 0.5) * 0.5;
	float r = mix(0.1, 0.27, rn.z * rn.z) * step(0.38, rn.x);
	float l = length(d);
	return vec3(d / max(r, 0.02), 1.0) * (1.0 - smoothstep(r * 0.82, r + 0.001, l)) * step(0.01, r);
}
void vertex() {
	p = VERTEX + part_offset.xyz;
	ln = NORMAL;
	kind = floor(COLOR.r * 16.0);
	if (pose.y != 0.0) { // armarna följer ratten: fullt vid händerna, inte alls vid axeln
		float a = pose.y * smoothstep(0.0, 0.25, -VERTEX.z);
		vec3 q = VERTEX - WHEEL;
		VERTEX = WHEEL + q * cos(a) + cross(AXIS, q) * sin(a) + AXIS * dot(AXIS, q) * (1.0 - cos(a));
		NORMAL = NORMAL * cos(a) + cross(AXIS, NORMAL) * sin(a) + AXIS * dot(AXIS, NORMAL) * (1.0 - cos(a));
	}
	float up = max(VERTEX.y + 0.1, 0.0);
	VERTEX.xz += pose.xz * up * up;
}
void fragment() {
	int k = int(kind + 0.5);
	float take = COLOR.g;
	float ao = COLOR.b;
	float rim = COLOR.a;
	vec3 an = abs(normalize(ln));
	vec2 uv; vec3 U; vec3 V;
	if (an.x > an.y && an.x > an.z) { uv = p.zy; U = vec3(0, 0, 1); V = vec3(0, 1, 0); }
	else if (an.y > an.z) { uv = p.zx; U = vec3(0, 0, 1); V = vec3(1, 0, 0); }
	else { uv = p.xy; U = vec3(1, 0, 0); V = vec3(0, 1, 0); }
	uv += part_offset.xy * 0.37 + part_offset.zz * 0.21;
	float big = noise(p * 6.0);
	float mid = noise(p * 23.0);
	float fine = noise(p * 90.0);
	float n = big * 0.5 + mid * 0.33 + fine * 0.17;
	vec3 raw = BASE[k].rgb;
	float rough = BASE[k].a;
	float metal = METAL[k];
	vec3 nm = vec3(0.0, 0.0, 1.0);
	float bump = 0.55;
	if (k == 1) {
		vec3 t = texture(wood_col, uv * 0.8).rgb;
		// varje planka har sin ton
		float plank = h(floor(vec3(p.x * 6.7 + 40.0, p.y * 6.0 + 40.0, 3.0)));
		raw = t * mix(vec3(0.62, 0.56, 0.5), vec3(0.95, 0.88, 0.76), plank) * (0.7 + 0.4 * n);
		rough = clamp(texture(wood_arm, uv * 0.8).g + 0.1, 0.55, 1.0);
		nm = texture(wood_nor, uv * 0.8).xyz * 2.0 - 1.0;
		bump = 0.9;
	} else if (metal > 0.5 || k == 9) {
		vec3 t = texture(iron_col, uv * 1.15).rgb;
		nm = texture(iron_nor, uv * 1.15).xyz * 2.0 - 1.0;
		float r0 = smoothstep(0.12, 0.42, t.r - t.b); // rosten i skanningen
		float amount = k == 2 ? 0.75 : (k == 3 ? 0.62 : (k == 5 ? 0.45 : (k == 9 ? 0.5 : (k == 13 ? 0.5 : 0.22))));
		float rust = clamp(r0 * smoothstep(1.0 - amount, 1.25 - amount, big * 0.55 + mid * 0.25 + (1.0 - ao) * 0.55 + 0.12), 0.0, 1.0);
		if (k == 13) { // anlöpningsfärger
			float w = clamp(p.y * 1.4 + big * 0.5, 0.0, 1.0);
			raw = mix(mix(vec3(0.42, 0.27, 0.13), vec3(0.2, 0.1, 0.2), smoothstep(0.2, 0.5, w)), vec3(0.1, 0.16, 0.3), smoothstep(0.5, 0.95, w));
		}
		raw = mix(raw * (0.75 + 0.45 * n), t * vec3(0.62, 0.44, 0.34), rust);
		rough = mix(rough + 0.22 * (mid - 0.35), 0.93, rust);
		metal = mix(metal, 0.0, rust);
		bump = mix(0.16, 0.85, rust);
		// repor: fina ljusa streck
		float scr = smoothstep(0.93, 1.0, noise(vec3(uv * vec2(9.0, 260.0), 1.0))) * (1.0 - rust);
		rough += scr * 0.25;
		raw = mix(raw, raw * 1.5 + 0.03, scr * (k == 4 ? 0.0 : 0.6));
	} else if (k == 0) {
		raw = mix(raw, vec3(0.09, 0.075, 0.06), smoothstep(0.45, 0.85, n) * 0.7); // vägdamm
		rough = 0.8 + 0.15 * mid;
		nm.xy = vec2(fine - 0.5, noise(p * 90.0 + 7.0) - 0.5) * 0.35;
	} else if (k == 7) {
		vec2 w = sin(uv * 1900.0);
		nm.xy = w * 0.16 + (vec2(mid, noise(p * 23.0 + 9.0)) - 0.5) * 0.5;
		raw *= 0.7 + 0.35 * w.x * w.y * 0.4 + 0.5 * n;
		raw = mix(raw, vec3(0.1, 0.078, 0.055), smoothstep(0.5, 0.8, big * 0.7 + mid * 0.3) * 0.6);
	} else if (k == 6) {
		nm.xy = (vec2(fine, noise(p * 90.0 + 5.0)) - 0.5) * 0.55;
		raw *= 0.7 + 0.9 * n;
		rough += (mid - 0.5) * 0.35;
	} else if (k == 15) {
		raw = mix(raw, vec3(0.012), step(0.5, fract((p.x + p.y + p.z * 0.6) * 5.5)));
		float chip = smoothstep(0.55, 0.62, n + rim * 0.18);
		raw = mix(raw, vec3(0.17, 0.075, 0.035), chip);
		rough = mix(rough, 0.9, chip);
	} else if (k == 8) {
		raw *= 0.6 + 0.65 * n;
		nm.xy = (vec2(fine, noise(p * 90.0 + 5.0)) - 0.5) * 0.9;
	} else {
		raw *= 0.72 + 0.5 * n;
		rough += (n - 0.5) * (k == 12 ? 0.12 : 0.25);
	}

	// ---- sprayfärg: sveper bakifrån, schablonränder, flagnar på kanter
	float edge = smoothstep(-0.12, 0.12, (1.0 - progress * 1.25) * -4.4 + 2.2 + p.z + (n - 0.5) * 0.5);
	float band = abs(fract((p.z + p.y * 0.8) * 0.62) - 0.5);
	float stencil = max(1.0 - stripes, smoothstep(0.075, 0.08, band + (fine - 0.5) * 0.012));
	float flake = big * 0.45 + mid * 0.4 + fine * 0.15 + rim * 0.17 + (1.0 - ao) * 0.1;
	float worn = 1.0 - smoothstep(0.6, 0.635, flake);
	float cover = edge * stencil * worn * smoothstep(0.02, 0.5, take) * step(0.001, progress);
	float lum = dot(raw, vec3(0.3, 0.59, 0.11));
	vec3 lack = spray.rgb * (0.5 + 0.7 * clamp(lum * 1.4, 0.0, 0.55)) * (0.88 + 0.2 * mid);
	// riktig färg kastar inte tillbaka allt: djupare ton, solblekt ovanpå, sot och rinnmärken
	float grey = dot(lack, vec3(0.3, 0.59, 0.11));
	lack = mix(vec3(grey), lack, 1.0) * 0.88;
	lack = mix(lack, lack * 1.25 + 0.012, smoothstep(0.55, 0.95, ln.y) * (0.4 + 0.6 * mid));
	lack = mix(lack, lack * vec3(0.5, 0.42, 0.36), smoothstep(0.48, 0.8, big) * 0.6);
	float drip = noise(vec3(uv.x * 34.0, uv.y * 2.2, 5.0)) * (1.0 - smoothstep(0.5, 0.9, an.y));
	lack *= 1.0 - 0.34 * smoothstep(0.55, 0.88, drip);
	float scuff = smoothstep(0.9, 0.99, noise(vec3(uv * vec2(7.0, 190.0), 3.0)));
	lack = mix(lack, lack * 1.35 + 0.02, scuff * 0.5);
	vec3 c = mix(raw, lack, cover);
	rough = mix(rough, 0.3 + 0.28 * mid + (k == 1 ? 0.18 : 0.0), cover);
	metal *= 1.0 - cover;
	bump = mix(bump, k == 1 ? 0.55 : 0.14, cover);
	float lip = smoothstep(0.585, 0.6, flake) * worn * edge * stencil * step(0.4, take) * step(0.001, progress);
	c = mix(c, c * 0.45, lip * 0.7); // flagans kant

	// blankslitna kanter på metall
	float bare = rim * smoothstep(0.35, 0.6, mid * 0.6 + fine * 0.4) * step(0.5, METAL[k]) * (1.0 - cover);
	c = mix(c, vec3(0.5, 0.49, 0.47), bare * 0.75);
	rough = mix(rough, 0.3, bare);
	metal = mix(metal, 1.0, bare);

	// smuts i vrår och lera underifrån
	float grime = clamp((1.0 - ao) * 1.25 - 0.1 + (mid - 0.5) * 0.4, 0.0, 1.0);
	c = mix(c, vec3(0.022, 0.017, 0.013), grime * 0.72);
	rough = mix(rough, 0.92, grime * 0.8);
	metal *= 1.0 - grime * 0.8;
	float mud = 1.0 - smoothstep(-0.02, 0.36, p.y + (n - 0.5) * 0.42);
	c = mix(c, vec3(0.06, 0.046, 0.034) * (0.7 + 0.6 * mid), mud * 0.72);
	rough = mix(rough, 0.95, mud * 0.8);
	metal *= 1.0 - mud * 0.8;

	// ---- blod: stänk som rinner, tjockast framåt
	float bl = 0.0;
	if (blood > 0.01) {
		// högre upp i texturen = tidigare i loppet; mer blod framtill
		vec2 buv = (an.y > an.x && an.y > an.z ? p.xz : (an.x > an.z ? vec2(p.z, -p.y) : vec2(p.x, -p.y))) * 0.62 + part_offset.zy * 0.31;
		vec3 bt = texture(blood_tile, buv).rgb;
		vec3 b2 = texture(blood_tile, buv * 2.3 + 0.37).rgb;
		float amt = clamp(blood * (0.8 - p.z * 0.24) + (big - 0.5) * 0.35 * blood, 0.0, 1.0);
		float side = 1.0 - smoothstep(0.6, 0.9, an.y);
		float v = max(max(bt.r, b2.r * 0.93), bt.g * side);
		bl = smoothstep(1.0 - amt * 0.93, 1.04 - amt * 0.93, v);
		bl = max(bl, smoothstep(0.66, 0.74, big * 0.6 + mid * 0.25 + amt * 0.32) * 0.85); // utsmetat
		float thick = clamp(max(bt.b, b2.b * 0.6), 0.0, 1.0) * bl;
		c = mix(c, mix(vec3(0.17, 0.004, 0.003), vec3(0.014, 0.0, 0.0005), smoothstep(0.05, 0.8, thick)), bl * (0.72 + 0.26 * thick));
		rough = mix(rough, mix(0.26, 0.05, thick), bl);
		metal *= 1.0 - bl;
		bump *= 1.0 - bl * 0.6;
	}
	// ---- regn: blöt film, pärlor på släta ytor och rännilar på sidorna
	rough = mix(rough, rough * 0.45, wet * (1.0 - grime));
	c *= 1.0 - wet * 0.3 * smoothstep(0.55, 0.9, BASE[k].a) * (1.0 - cover); // trä, tyg och gummi mörknar
	float px = length(fwidth(uv)); // droppar mindre än en bildpunkt flimrar: tona bort dem
	float near = wet * (1.0 - smoothstep(0.0022, 0.0055, px));
	if (near > 0.01 && k != 7 && k != 8) {
		vec3 dr = beads(uv, 34.0, 1.0);
		vec3 d2 = beads(uv + 0.37, 71.0, 5.0);
		dr = mix(d2, dr, dr.z);
		if (an.y < 0.55) { // rännil: smal våt strimma som slingrar nedåt
			float lane = uv.x * 15.0 + sin(uv.y * 21.0 + big * 9.0) * 0.16;
			float id = h(vec3(floor(lane), 2.0, 4.0));
			float run = fract(uv.y * 0.9 + TIME * (0.12 + 0.2 * id) + id * 7.0);
			float x = fract(lane) - 0.5;
			float s = (1.0 - smoothstep(0.05, 0.085, abs(x))) * step(0.62, id) * smoothstep(0.0, 0.08, run) * (1.0 - smoothstep(0.25, 0.75, run));
			dr = mix(dr, vec3(x * 12.0, 0.0, 1.0), s);
		}
		float w = dr.z * near * (1.0 - 0.7 * mud);
		rough = mix(rough, 0.04, w);
		metal *= 1.0 - 0.6 * w;
		c *= 1.0 - 0.28 * w;
		nm.xy = mix(nm.xy * bump, dr.xy * 0.62, w);
		bump = 1.0;
	}
	ALBEDO = c;
	ROUGHNESS = clamp(rough, 0.06, 1.0);
	METALLIC = metal;
	SPECULAR = 0.5;
	AO = ao;
	AO_LIGHT_AFFECT = 0.35;
	vec3 bv = (U * nm.x + V * nm.y) * bump;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * MODEL_MATRIX * vec4(bv, 0.0)).xyz * (FRONT_FACING ? 1.0 : -1.0));
}
