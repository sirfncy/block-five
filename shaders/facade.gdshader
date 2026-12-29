shader_type spatial;
// Platshållarfasad i skannat material, med indragna fönster och rum bakom glaset.
// Finns ett foto i refs/ används det istället (use_photo).
uniform sampler2D wall_col : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D wall_nor : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D wall_arm : filter_linear_mipmap_anisotropic;
uniform sampler2D iron_col : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D iron_nor : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D iron_arm : filter_linear_mipmap_anisotropic;
uniform vec4 tint : source_color = vec4(1.0);
uniform float tile_m = 2.0;
uniform vec2 size_m = vec2(20.0, 14.0);
uniform float seed = 1.0;
uniform bool use_photo = false;
uniform sampler2D photo : source_color, filter_linear_mipmap_anisotropic;
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7)) + seed * 7.13) * 43758.5453); }
float n2(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }

// Låtsasrum: strålen följs in i en låda bakom rutan.
vec3 room(vec2 w, vec3 d, vec2 id, vec2 wsize) {
	vec3 pos = vec3(w * 2.0 - 1.0, 0.0);
	vec3 dir = vec3(d.xy / wsize * 2.0, max(d.z, 0.05) / 1.7);
	vec3 tm = (sign(dir) - pos) / (dir + vec3(1e-5));
	float tz = 1.0 / dir.z;
	float t = min(min(tm.x, tm.y), tz);
	vec3 hit = pos + dir * t;
	float depth = clamp(hit.z, 0.0, 1.0);
	vec3 base = mix(vec3(0.55, 0.5, 0.42), vec3(0.4, 0.45, 0.42), h(id + 3.0));
	if (tm.y < min(tm.x, tz)) base *= dir.y > 0.0 ? 1.15 : 0.4;       // tak / golv
	else if (tz <= tm.x) base *= 0.8 - 0.55 * step(abs(hit.x - (h(id + 5.0) - 0.5)), 0.35) * step(hit.y, 0.1); // möbel
	else base *= 0.65;
	return base * mix(1.0, 0.45, depth);
}

void fragment() {
	if (use_photo) {
		ALBEDO = texture(photo, UV).rgb;
		ROUGHNESS = 0.85;
	} else {
		vec2 m = vec2(UV.x, 1.0 - UV.y) * size_m;
		vec2 gx = dFdx(m), gy = dFdy(m); // måste räknas före grenarna, annars flimrar portarna
		// siktlinjen i väggens eget rum: x höger, y upp, z in i väggen
		vec3 v = -VIEW;
		vec3 d = normalize(vec3(dot(v, TANGENT), dot(v, BINORMAL), max(dot(v, -NORMAL), 0.02)));
		vec2 el = vec2(size_m.x / floor(size_m.x / 3.2), 2.9);
		vec2 id = floor(m / el);
		vec2 f = fract(m / el);
		bool ground = id.y < 0.5;
		float r = h(id);
		vec2 lo = ground ? vec2(0.1, 0.02) : vec2(0.26, 0.28);
		vec2 hi = ground ? vec2(0.9, 0.78) : vec2(0.74, 0.84);
		bool open = m.y < el.y * floor(size_m.y / el.y) && f.x > lo.x && f.x < hi.x && f.y > lo.y && f.y < hi.y;

		vec2 uv = m / tile_m;
		vec3 c = texture(wall_col, uv).rgb * tint.rgb;
		vec3 arm = texture(wall_arm, uv).rgb;
		vec3 nor = mix(vec3(0.5, 0.5, 1.0), texture(wall_nor, uv).rgb, smoothstep(0.07, 0.012, length(gx) + length(gy)));
		float rough = arm.g;
		float ao = arm.r;
		float spec = 0.4;
		float metal = 0.0;
		vec3 em = vec3(0.0);
		// smuts: rinnmärken under fönster, mörkt nederst, fläckar
		float streak = n2(vec2(m.x * 3.1, m.y * 0.22)) * n2(vec2(m.x * 9.0, m.y * 0.35 + 4.0));
		float grime = n2(m * 0.3) * 0.5 + n2(m * 1.3) * 0.25 + streak * 0.6;
		c *= mix(1.12, 0.42, clamp(grime, 0.0, 1.0));
		c = mix(c, c * vec3(0.45, 0.43, 0.4), smoothstep(1.4, 0.0, m.y + n2(m * 2.0) * 0.5));
		// betongband mellan våningarna
		float band = smoothstep(0.02, 0.012, abs(f.y - 0.985) - 0.012) * step(0.5, id.y + f.y);
		c = mix(c, vec3(0.2, 0.2, 0.19) * (0.6 + grime * 0.4), band);

		if (open) {
			const float DEEP = 0.17; // nischens djup i meter
			vec2 q = m + d.xy / d.z * DEEP;
			vec2 g = (q - id * el) / el;
			vec2 wsize = (hi - lo) * el;
			vec2 w = (g - lo) / (hi - lo);
			if (w.x < 0.0 || w.x > 1.0 || w.y < 0.0 || w.y > 1.0) { // nischens sidor
				float side = (w.y < 0.0) ? 1.25 : (w.y > 1.0 ? 0.35 : 0.6);
				c = vec3(0.24, 0.235, 0.22) * side * (0.55 + 0.4 * n2(q * 6.0));
				rough = 0.9; ao = 0.7; nor = vec3(0.5, 0.5, 1.0);
			} else if (ground && r < 0.6) { // rulljalusi i korrugerad plåt
				vec2 iu = q.yx / vec2(1.1, 1.1);
				c = textureGrad(iron_col, iu, gx.yx / 0.8, gy.yx / 0.8).rgb * mix(vec3(0.75, 0.78, 0.8), vec3(0.75, 0.5, 0.36), step(0.4, r)) * (0.5 + 0.5 * n2(q * 1.7));
				nor = mix(vec3(0.5, 0.5, 1.0), textureGrad(iron_nor, iu, gx.yx / 0.8, gy.yx / 0.8).rgb, smoothstep(0.03, 0.008, length(gx) + length(gy)));
				rough = mix(0.5, 0.95, n2(q * 2.6)); metal = 0.35; ao = smoothstep(1.0, 0.86, w.y);
			} else {
				float nx = ground ? 3.0 : 2.0;
				vec2 pane = abs(fract(vec2(w.x * nx, w.y * (ground ? 1.0 : 1.5))) - 0.5);
				vec2 fr = vec2(0.035 * nx / wsize.x, 0.035 * (ground ? 1.0 : 1.5) / wsize.y);
				bool frame = pane.x > 0.5 - fr.x || pane.y > 0.5 - fr.y;
				float ho = h(id + 77.0);
				if (frame) {
					c = mix(vec3(0.32, 0.31, 0.28), vec3(0.06, 0.075, 0.07), step(0.5, h(vec2(seed, 2.0)))) * (0.6 + 0.4 * n2(q * 9.0));
					rough = 0.6; ao = 0.8; nor = vec3(0.5, 0.5, 1.0);
				} else if (ho < 0.2) { // igenspikat
					float board = floor(w.y * 5.0 + w.x * 0.25);
					c = vec3(0.2, 0.145, 0.09) * (0.55 + 0.6 * h(vec2(board, id.x))) * (0.7 + 0.4 * n2(q * vec2(3.0, 28.0)));
					c *= smoothstep(0.0, 0.07, abs(fract(w.y * 5.0 + w.x * 0.25) - 0.02));
					rough = 0.9; nor = vec3(0.5, 0.5, 1.0);
				} else {
					vec3 inside = room(w, d, id, wsize);
					float lit = step(0.84, h(id + 31.0));
					vec3 lamp = mix(vec3(1.0, 0.55, 0.22), vec3(0.8, 0.09, 0.04), step(0.75, h(id + 9.0)));
					float curtain = smoothstep(0.5, 0.3, abs(w.x - 0.5) + 0.12 * h(id + 11.0));
					em = inside * lamp * lit * 1.5 * mix(0.35, 1.0, curtain);
					c = inside * 0.035 * (1.0 - lit);
					rough = 0.05 + 0.22 * n2(q * 2.0) * n2(q * 7.0); // smutsigt glas
					spec = 0.9; ao = 1.0; nor = vec3(0.5, 0.5, 1.0);
					nor.xy += (vec2(n2(q * 0.9), n2(q * 0.9 + 7.0)) - 0.5) * 0.05; // buktigt gammalt glas
				}
			}
			c *= smoothstep(0.0, 0.12, hi.y - f.y) * 0.5 + 0.5;
		}
		ALBEDO = c;
		ROUGHNESS = clamp(rough, 0.03, 1.0);
		METALLIC = metal;
		SPECULAR = spec;
		AO = ao;
		EMISSION = em;
		NORMAL_MAP = nor;
	}
}
