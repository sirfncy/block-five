shader_type spatial;
// Husvägg i skannat material med indragna fönster och rum bakom glaset. Vad som sitter i varje ruta
// (fönster, brädor, jalusi, skyltfönster, dörr) bestäms av FacadeLibrary, som också ställer ut listerna.
// Finns ett foto i refs/ används det istället (use_photo).
uniform sampler2D wall_col : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D wall_nor : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D wall_arm : filter_linear_mipmap_anisotropic;
uniform sampler2D under_col : source_color, filter_linear_mipmap_anisotropic; // teglet bakom putsen
uniform sampler2D under_nor : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D iron_col : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D iron_nor : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D wood_col : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D ground : filter_linear_mipmap_anisotropic, repeat_enable; // B = moln, A = fläckar
uniform sampler2D cells : filter_nearest, repeat_disable; // R = sort, G = slump, B = ljus, A = gardin
uniform vec4 tint : source_color = vec4(1.0);
uniform vec4 frame_col : source_color = vec4(0.3, 0.29, 0.26, 1.0);
uniform vec4 win = vec4(0.26, 0.28, 0.74, 0.84);
uniform vec2 panes = vec2(2.0, 2.0);
uniform float peel = 0.0; // hur mycket puts som ramlat ner
uniform float tile_m = 2.0;
uniform vec2 size_m = vec2(20.0, 14.0);
uniform float seed = 1.0;
uniform bool use_photo = false;
uniform sampler2D photo : source_color, filter_linear_mipmap_anisotropic;
const float DEEP = 0.2; // nischens djup i meter
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7)) + seed * 7.13) * 43758.5453); }
float cloud(vec2 p) { return texture(ground, p).b; }

// Låtsasrum: strålen följs in i en låda bakom rutan. Lampan i taket ger ljuset en riktning.
vec3 room(vec2 w, vec3 d, vec2 id, vec2 wsize, bool shop, out float lum) {
	vec3 pos = vec3(w * 2.0 - 1.0, 0.0);
	vec3 dir = vec3(d.xy / wsize * 2.0, max(d.z, 0.05) / (shop ? 3.2 : 2.2));
	vec3 tm = (sign(dir) - pos) / (dir + vec3(1e-5));
	float tz = 1.0 / dir.z;
	float t = min(min(tm.x, tm.y), tz);
	vec3 hit = pos + dir * t;
	vec3 base = mix(vec3(0.55, 0.47, 0.36), vec3(0.34, 0.4, 0.38), h(id + 3.0));
	if (tm.y < min(tm.x, tz)) { base *= dir.y > 0.0 ? 1.2 : 0.35; }
	else if (tz <= tm.x) { // bakre väggen: möbel, tavla, hyllor
		float hx = h(id + 5.0) - 0.5;
		if (shop) { base *= mix(1.0, 0.25, step(0.2, abs(fract(hit.y * 2.5) - 0.5) + 0.3 * h(floor(hit.xy * vec2(9.0, 2.5))))); }
		else { base *= (1.0 - 0.75 * step(abs(hit.x - hx), 0.38) * step(hit.y, 0.05)) * (1.0 - 0.6 * step(abs(hit.x + hx), 0.16) * step(abs(hit.y - 0.35), 0.2)); }
	} else { base *= 0.7; }
	vec3 to = hit - vec3((h(id + 21.0) - 0.5) * 0.8, 0.75, 0.55);
	lum = 0.16 + 1.1 / (1.0 + 5.0 * dot(to, to));
	return base;
}

void fragment() {
	if (use_photo) {
		ALBEDO = texture(photo, UV).rgb;
		ROUGHNESS = 0.85;
	} else {
		vec2 m = vec2(UV.x, 1.0 - UV.y) * size_m;
		vec2 gx = dFdx(m), gy = dFdy(m); // måste räknas före grenarna, annars flimrar kanterna
		float px = length(gx) + length(gy);
		// siktlinjen i väggens eget rum: x höger, y upp, z in i väggen
		vec3 v = -VIEW;
		vec3 d = normalize(vec3(dot(v, TANGENT), dot(v, BINORMAL), max(dot(v, -NORMAL), 0.02)));
		vec2 n_el = vec2(floor(size_m.x / 3.2), floor(size_m.y / 2.9));
		vec2 el = vec2(size_m.x / n_el.x, 2.9);
		vec2 id = floor(m / el);
		vec2 f = fract(m / el);
		bool ground_floor = id.y < 0.5;
		vec4 cell = texelFetch(cells, ivec2(clamp(id, vec2(0.0), n_el - 1.0)), 0);
		int kind = id.y >= n_el.y ? 5 : int(cell.r * 8.0 + 0.5);
		vec2 lo = win.xy, hi = win.zw;
		if (kind == 4) { lo = vec2(0.5 - 0.66 / el.x, 0.045); hi = vec2(0.5 + 0.66 / el.x, 0.793); }
		else if (ground_floor) { lo = vec2(0.5 - 1.39 / el.x, 0.02); hi = vec2(0.5 + 1.39 / el.x, 0.79); }
		bool open = kind != 5 && f.x > lo.x && f.x < hi.x && f.y > lo.y && f.y < hi.y;

		// ---- väggen
		vec2 uv = m / tile_m;
		vec3 c = texture(wall_col, uv).rgb * tint.rgb;
		vec3 arm = texture(wall_arm, uv).rgb;
		vec3 nor = texture(wall_nor, uv).rgb;
		float rough = arm.g, ao = arm.r, spec = 0.4, metal = 0.0;
		vec3 em = vec3(0.0);
		vec2 o = vec2(seed * 0.137, seed * 0.071);
		float big = cloud(m * vec2(0.021, 0.027) + o);
		float mid = cloud(m * 0.13 + o.yx);
		float run = cloud(vec2(m.x * 0.19 + o.x, m.y * 0.009 + o.y)); // regnets rännilar
		float run2 = cloud(vec2(m.x * 0.63 + o.y, m.y * 0.021));
		if (peel > 0.0) { // putsen har släppt: tegel i ett hål med tjocklek
			vec2 pu = m * vec2(0.047, 0.06) + o * 3.0;
			float k = cloud(pu) * 0.62 + mid * 0.38 + smoothstep(1.6, 0.0, m.y) * 0.05;
			float e = 0.68 - peel * 0.12;
			float hole = smoothstep(e, e + 0.012, k);
			float up = cloud(pu + vec2(0.0, 0.003)) * 0.62 + mid * 0.38, rt = cloud(pu + vec2(0.003, 0.0)) * 0.62 + mid * 0.38;
			float lip = smoothstep(e - 0.03, e, k) * (1.0 - smoothstep(e + 0.004, e + 0.03, k));
			vec2 uu = m / 1.9;
			c = mix(c * (1.0 + lip * 0.35), texture(under_col, uu).rgb * vec3(0.8, 0.72, 0.68), hole);
			nor = mix(nor, texture(under_nor, uu).rgb, hole);
			nor.xy -= clamp(vec2(rt - k, up - k) * 26.0, vec2(-0.4), vec2(0.4)) * lip;
			ao *= 1.0 - 0.55 * lip * hole;
			rough = mix(rough, 0.92, hole);
		}
		float grime = clamp((big - 0.3) * 0.9 + (mid - 0.5) * 0.7 + (run - 0.38) * 1.3 + (run2 - 0.5) * 0.7, 0.0, 1.0);
		float top = size_m.y - m.y;
		grime = clamp(grime + smoothstep(2.2, 0.0, top) * run * 0.8, 0.0, 1.0);
		if (!open && kind < 4 && f.y < lo.y) { // smutsvatten från fönsterblecken
			float dx = min(abs(f.x - lo.x), abs(f.x - hi.x)) * el.x;
			float below = (lo.y - f.y) * el.y;
			grime = clamp(grime + smoothstep(0.2, 0.0, dx + (run2 - 0.5) * 0.3) * exp(-below * 1.1) * 0.9 + step(lo.x, f.x) * step(f.x, hi.x) * exp(-below * 2.4) * run2 * 0.7, 0.0, 1.0);
		}
		c *= mix(vec3(1.3), vec3(0.36, 0.345, 0.32), grime);
		float splash = smoothstep(1.1, 0.0, m.y + (mid - 0.5) * 1.6);
		c = mix(c, c * vec3(0.42, 0.4, 0.36), splash);
		float wet = clamp(smoothstep(0.5, 0.72, run) * 0.75 + splash * 0.8, 0.0, 1.0);
		rough = mix(rough, 0.34, wet);
		c *= 1.0 - wet * 0.25;
		nor = mix(vec3(0.5, 0.5, 1.0), nor, smoothstep(0.16, 0.02, px));
		if (!open && kind < 5) { // skuggan i hörnet mot omfattningen
			vec2 q = max(lo - f, f - hi) * el;
			ao *= mix(0.55, 1.0, smoothstep(0.0, 0.42, max(q.x, q.y)));
		}
		ao *= mix(0.45, 1.0, smoothstep(0.0, 0.7, top)) * mix(0.5, 1.0, smoothstep(0.0, 0.5, m.y));

		if (open) {
			vec2 q = m + d.xy / d.z * DEEP;
			vec2 g = (q - id * el) / el;
			vec2 wsize = (hi - lo) * el;
			vec2 w = (g - lo) / (hi - lo);
			vec2 edge = min(w, 1.0 - w) * wsize; // meter från nischens kant
			float corner = smoothstep(0.0, 0.3, min(edge.x, wsize.y - w.y * wsize.y));
			float r = cell.g;
			float dirt = cloud(q * 0.31 + o);
			ao = 1.0;
			if (w.x < 0.0 || w.x > 1.0 || w.y < 0.0 || w.y > 1.0) { // nischens sidor
				float side = (w.y < 0.0) ? 1.2 : (w.y > 1.0 ? 0.3 : 0.55);
				c = tint.rgb * vec3(0.26, 0.25, 0.235) * side * (0.5 + 0.7 * dirt);
				rough = 0.85; nor = vec3(0.5, 0.5, 1.0); ao = 0.6;
			} else if (kind == 2) { // rulljalusi i korrugerad plåt
				vec2 iu = q.yx / 1.1;
				c = textureGrad(iron_col, iu, gx.yx / 1.1, gy.yx / 1.1).rgb * mix(vec3(0.85, 0.88, 0.9), vec3(0.8, 0.52, 0.36), step(0.55, r)) * (0.45 + 0.75 * dirt);
				nor = mix(vec3(0.5, 0.5, 1.0), textureGrad(iron_nor, iu, gx.yx / 1.1, gy.yx / 1.1).rgb, smoothstep(0.05, 0.01, px));
				c *= mix(0.35, 1.0, smoothstep(0.0, 0.25, edge.y));
				rough = mix(0.38, 0.9, dirt); metal = 0.35; ao = corner;
			} else if (kind == 1) { // igenspikat
				float sl = (h(id + 40.0) - 0.5) * 0.5;
				float by = q.y * 5.2 + (w.x - 0.5) * sl;
				float bi = floor(by);
				float hb = h(vec2(bi, id.x + id.y * 7.0));
				float inb = abs(fract(by) - 0.5);
				vec2 bu = vec2(q.x * 0.5 + hb * 3.0, q.y * 0.5 + hb);
				float gone = step(hb, 0.14); // någon har brutit loss en bräda
				c = textureGrad(wood_col, bu, gx * 0.5, gy * 0.5).rgb * mix(vec3(0.34, 0.31, 0.28), vec3(0.7, 0.58, 0.44), hb) * (0.45 + 0.8 * dirt);
				float gap = max(smoothstep(0.44, 0.48, inb), gone);
				c *= 1.0 - gap * 0.96;
				nor = vec3(0.5, 0.5 + (fract(by) - 0.5) * 0.25 * (1.0 - gap), 1.0);
				rough = 0.75; ao = corner;
			} else if (kind == 4 && w.y < 0.84) { // dörr med speglar
				vec2 dq = vec2(w.x * 2.0, w.y / 0.84);
				vec2 pn = vec2(fract(dq.x), fract(dq.y * 2.0));
				vec2 pe = min(pn, 1.0 - pn) * vec2(wsize.x * 0.5, wsize.y * 0.42);
				float inner = smoothstep(0.1, 0.13, min(pe.x, pe.y));
				float bevel = inner * (1.0 - smoothstep(0.13, 0.17, min(pe.x, pe.y)));
				c = frame_col.rgb * (0.4 + 0.75 * dirt) * mix(1.0, 0.8, inner) * (1.0 - 0.6 * smoothstep(0.012, 0.004, abs(w.x - 0.5) * wsize.x));
				nor = vec3(0.5, 0.5, 1.0);
				nor.xy += (pe.x < pe.y ? vec2(sign(pn.x - 0.5), 0.0) : vec2(0.0, sign(pn.y - 0.5))) * bevel * 0.3;
				c = mix(c, vec3(0.35, 0.27, 0.12), step(length((w - vec2(0.55, 0.4)) * wsize), 0.035));
				rough = 0.42 + 0.3 * dirt; ao = corner;
			} else {
				bool shop = kind == 3;
				vec2 pc = shop ? vec2(3.0, 1.0) : (kind == 4 ? vec2(2.0, 1.0) : panes);
				vec2 pw = kind == 4 ? vec2(w.x, (w.y - 0.84) / 0.16) : w;
				vec2 cellw = pw * pc;
				if (!shop && pc.y == 2.0) { cellw.y = pw.y < 0.64 ? pw.y / 0.64 : 1.0 + (pw.y - 0.64) / 0.36; } // tvärposten sitter högt
				vec2 pid = floor(cellw);
				vec2 pf = fract(cellw);
				vec2 pm = min(pf, 1.0 - pf) * wsize / pc;
				float bar = min(pm.x, pm.y);
				float th = min(edge.x, edge.y) < 0.07 ? 0.07 : (pc.x > 3.0 ? 0.018 : 0.034);
				if (bar < th) {
					c = frame_col.rgb * (0.45 + 0.8 * dirt);
					c = mix(c, vec3(0.16, 0.11, 0.075), smoothstep(0.56, 0.6, cloud(q * 0.9)) * 0.8); // färgen flagnar
					rough = 0.5; nor = vec3(0.5, 0.5, 1.0); ao = corner;
					nor.xy += (pm.x < pm.y ? vec2(sign(pf.x - 0.5), 0.0) : vec2(0.0, sign(pf.y - 0.5))) * smoothstep(th * 0.5, th, bar) * 0.3;
				} else {
					float lum;
					vec3 inside = room(w, d, id, wsize, shop, lum);
					vec3 lamp = cell.b < 0.5 ? vec3(1.0, 0.56, 0.24) : (cell.b < 0.8 ? vec3(0.45, 0.62, 0.85) : vec3(0.85, 0.08, 0.035));
					float lit = step(0.1, cell.b);
					if (cell.b > 0.5 && cell.b < 0.8) { lum *= 0.45 + 0.25 * sin(TIME * 7.0 + r * 40.0) * sin(TIME * 2.3 + r * 9.0); } // en tv som står på
					// någon står där inne
					if (lit > 0.5 && r > 0.55) {
						vec2 s = (w + d.xy / d.z * 0.5 / wsize - vec2(0.3 + 0.4 * h(id + 61.0) + 0.012 * sin(TIME * 0.8 + r * 30.0), 0.0)) * wsize;
						float hd = length((s - vec2(0.02 * sin(TIME * 0.5 + r * 9.0), 1.08)) * vec2(1.0, 0.82)) - 0.115;
						float bd = max(abs(s.x) - 0.24 + 0.55 * max(s.y - 0.72, 0.0), s.y - 0.95);
						lum *= smoothstep(-0.015, 0.03, min(hd, bd));
					}
					vec3 cloth = mix(vec3(0.36, 0.3, 0.24), vec3(0.2, 0.24, 0.22), h(id + 13.0));
					float cur = 0.0;
					if (!shop && cell.a > 0.62) { // gardiner i veck
						float wide = 0.17 + 0.22 * fract(cell.a * 17.0) + 0.03 * w.y;
						cur = step(min(w.x, 1.0 - w.x), wide);
						inside = mix(inside, cloth * (0.65 + 0.35 * sin(w.x * 70.0 + sin(w.y * 5.0) * 1.2)), cur);
						lum = mix(lum, 0.5, cur);
					} else if (!shop && cell.a > 0.38) { // persienn på trekvart
						cur = step(1.0 - fract(cell.a * 13.0) * 0.8 + 0.06 * (w.x - 0.5), w.y);
						inside = mix(inside, vec3(0.42, 0.4, 0.36) * (0.45 + 0.55 * smoothstep(0.1, 0.5, fract(w.y * 26.0))), cur);
						lum = mix(lum, 0.42, cur);
					}
					float ph = h(id * 3.1 + pid + 0.5);
					// trasig ruta: hål med taggig kant
					vec2 cr = (pf - vec2(0.3 + 0.4 * ph, 0.45)) * wsize / pc;
					float ang = atan(cr.y, cr.x);
					float sec = (ang / TAU + 0.5) * 9.0;
					float r0 = h(vec2(floor(sec), ph * 90.0)), r1 = h(vec2(mod(floor(sec) + 1.0, 9.0), ph * 90.0));
					float cl = length(cr);
					float hit = step(ph, shop ? 0.13 : 0.08);
					float jag = mix(r0, r1, fract(sec)) * (0.8 + 0.2 * step(0.5, fract(sec * 2.0))) * (shop ? 0.62 : 0.34) + 0.05;
					float hole = hit * step(cl, jag);
					float split = hit * (1.0 - hole) * smoothstep(0.006, 0.002, abs(fract(sec + 0.12 * sin(cl * 9.0 + ph * 20.0)) - 0.5) * cl * 0.7) * smoothstep(1.3, 0.2, cl); // sprickor ut från hålet
					em = inside * lamp * lit * lum * 2.1;
					c = inside * (cur > 0.5 ? 0.3 : 0.05) * (1.0 - lit) * (0.4 + 0.6 * lum);
					float film = smoothstep(0.45, 0.75, dirt) * 0.7 + smoothstep(0.16, 0.0, bar) * 0.35 + (shop ? smoothstep(0.9, 0.0, w.y) * 0.25 : 0.0);
					c = mix(c, vec3(0.1, 0.098, 0.088), clamp(film, 0.0, 1.0) * 0.5 * (1.0 - hole));
					c += split * 0.16 + hit * (1.0 - hole) * smoothstep(0.016, 0.0, cl - jag) * 0.12;
					em *= 1.0 - clamp(film, 0.0, 1.0) * 0.45 * (1.0 - hole);
					rough = mix(0.03 + 0.3 * clamp(film, 0.0, 1.0), 1.0, hole);
					spec = mix(0.6, 0.0, hole);
					nor = vec3(0.5, 0.5, 1.0); // varje ruta sitter lite snett: speglingen bryts mellan dem
					nor.xy += (vec2(h(id + pid * 5.0), h(id + pid * 5.0 + 2.0)) - 0.5) * 0.045 + (vec2(cloud(q * 0.11), cloud(q * 0.11 + 0.4)) - 0.5) * 0.06;
				}
			}
			c *= mix(0.35, 1.0, smoothstep(0.0, 0.34, (hi.y - f.y) * el.y)); // skuggan från valvet
		}
		ALBEDO = c;
		ROUGHNESS = clamp(rough, 0.03, 1.0);
		METALLIC = metal;
		SPECULAR = spec;
		AO = ao;
		AO_LIGHT_AFFECT = 0.4;
		EMISSION = em;
		NORMAL_MAP = nor;
		NORMAL_MAP_DEPTH = 1.35;
	}
}
