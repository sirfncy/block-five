shader_type spatial;
// Mark: skannad yta + sprickor, tjärskarvar, fläckar och vattenpölar ur ground.png i världskoordinater.
uniform sampler2D surf_col : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D surf_nor : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D surf_arm : filter_linear_mipmap_anisotropic;
uniform sampler2D ground : filter_linear_mipmap_anisotropic, repeat_enable; // R sprickor, G tjära, B höjd, A fläckar
uniform vec4 tint : source_color = vec4(0.8, 0.8, 0.8, 1.0);
uniform vec4 walls = vec4(0.0, 0.0, 9999.0, 9999.0); // husens innerkant och ytterkant, för skuggan vid väggen
uniform float tile_m = 2.2;
uniform float cracks = 1.0;
uniform float slab = 0.0; // >0 = plattor (trottoar)
uniform float lanes = 0.0; // 1 = vägbana: UV.y är meter från mittlinjen
uniform float wetness = 1.0;
uniform float rain = 0.0;
uniform float detail = 0.0; // 1 = djup i sprickor och sten, droppar överallt (kraftig dator)
varying vec3 wp;
#include "res://shaders/mirror.gdshaderinc"
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
// ringar där dropparna slår ner
vec2 rings(vec2 q, float t) {
	vec2 o = vec2(0.0);
	for (int i = 0; i < 2; i++) {
		vec2 c = floor(q);
		float r = h(c + float(i) * 17.0);
		float k = fract(t * (0.9 + r * 0.5) + r * 7.0);
		vec2 d = fract(q) - 0.5 - (vec2(h(c + 3.0), h(c + 9.0)) - 0.5) * 0.45;
		float l = length(d);
		float e = l - k * 0.4;
		o += d / max(l, 0.001) * sin(e * 60.0) * smoothstep(0.09, 0.0, abs(e)) * (1.0 - k) * (1.0 - k);
		q = q * 1.37 + 5.3;
	}
	return o;
}
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	TANGENT = (inverse(MODEL_MATRIX) * vec4(1.0, 0.0, 0.0, 0.0)).xyz;
	BINORMAL = (inverse(MODEL_MATRIX) * vec4(0.0, 0.0, -1.0, 0.0)).xyz;
}
void fragment() {
	vec2 p = wp.xz;
	float eye = -VERTEX.z;
	if (detail > 0.5 && eye < 14.0) { // gå in i ytan längs blicken tills vi träffar botten
		vec3 v = (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz;
		vec2 st = -v.xz / max(v.y, 0.22) * 0.045 * smoothstep(14.0, 7.0, eye) / 8.0;
		vec2 q = p;
		for (int i = 0; i < 8; i++) {
			float deep = textureLod(ground, q / 12.0, 0.0).r * cracks * 0.9 + (1.0 - textureLod(surf_arm, q / tile_m, 1.0).r) * 0.5;
			if (deep <= float(i) / 8.0) { break; }
			q += st;
		}
		p = q;
	}
	vec2 uv = p / tile_m;
	vec2 uv2 = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p / (tile_m * 3.7); // bryter upprepningen
	vec4 g = texture(ground, p / 12.0);
	vec4 g2 = texture(ground, mat2(vec2(0.6, 0.8), vec2(-0.8, 0.6)) * p / 31.0 + 0.37);
	float mixer = smoothstep(0.4, 0.6, g2.b);
	vec3 col = mix(texture(surf_col, uv).rgb, texture(surf_col, uv2).rgb, mixer * 0.55);
	vec3 arm = mix(texture(surf_arm, uv).rgb, texture(surf_arm, uv2).rgb, mixer * 0.55);
	vec3 nor = texture(surf_nor, uv).rgb;
	col = mix(vec3(dot(col, vec3(0.3, 0.59, 0.11))), col, 0.4) * tint.rgb;
	col *= 0.55 + g2.b * 0.55 + g.b * 0.35;
	float low = g2.b * 0.62 + g.b * 0.38;
	float gap = 0.0;
	float tar = 0.0, crack = g.r * cracks;
	if (slab > 0.0) {
		vec2 q = p / slab;
		vec2 id = floor(q);
		vec2 f = fract(q);
		vec2 e = min(f, 1.0 - f);
		gap = 1.0 - smoothstep(0.004, 0.02, min(e.x, e.y));
		float r = h(id);
		col *= (0.72 + 0.5 * r) * (1.0 - gap * 0.75);
		nor.xy += (vec2(r, h(id + 5.0)) - 0.5) * 0.05; // plattorna har satt sig olika
		nor.xy += vec2(f.x < 0.5 ? -1.0 : 1.0, f.y < 0.5 ? 1.0 : -1.0) * vec2(smoothstep(0.035, 0.01, e.x), smoothstep(0.035, 0.01, e.y)) * 0.22;
		low += (r - 0.5) * 0.09 - 0.02 + gap * 0.05;
		crack *= step(0.72, h(id + 11.0));
	} else {
		tar = g.g * step(0.5, lanes);
	}
	if (lanes > 0.5) { // vägen är välvd: vattnet rinner till kanten och ligger i hjulspåren
		float l = abs(UV.y);
		low += 0.17 * smoothstep(4.7, 6.2, l) - 0.055 * smoothstep(1.6, 0.0, l);
		float rut = smoothstep(0.42, 0.0, abs(abs(l - 3.2) - 0.8));
		low += 0.05 * rut;
		col *= 1.0 - 0.16 * rut;
		arm.g -= 0.08 * rut; // polerat av däck
		col = mix(col, col * vec3(0.62, 0.55, 0.45), smoothstep(5.7, 6.35, l) * 0.8); // slam i rännstenen
	}
	col = mix(col, col * 0.34, tar * 0.85);
	col *= 1.0 - crack * 0.78;
	col *= 1.0 - g.a * 0.42;
	float grain = (1.0 - arm.r) * 0.12 + crack * 0.05;
	float dist = -VERTEX.z;
	float damp = smoothstep(0.4, 0.55, low + grain) * wetness;    // mörk, fuktig yta
	float film_ = smoothstep(0.43, 0.57, low + grain) * wetness;  // vatten mellan stenarna
	float puddle = smoothstep(0.525, 0.595, low + grain * 0.4) * wetness; // stående vatten
	col *= mix(1.0, 0.5, max(damp, film_));
	col = mix(col, vec3(0.02, 0.019, 0.017), puddle * 0.55); // grumligt
	col *= mix(1.0, 0.62, rain); // blöt sten är mörk
	float rough = clamp(arm.g * mix(1.02, 0.72, rain), mix(0.45, 0.3, rain), 1.0);
	rough = mix(rough, mix(0.4, 0.3, rain), max(tar * 0.8, damp));
	rough = mix(rough, 0.2, film_ * 0.85);
	rough = mix(rough, 0.085 + 0.03 * smoothstep(5.0, 45.0, dist), puddle);
	// skuggan där marken möter husen
	vec2 a = abs(p);
	float wall_d = min(max(a.x - walls.x, a.y - walls.y), min(walls.z - a.x, walls.w - a.y));
	float ao = mix(0.35, 1.0, smoothstep(-0.05, 1.1, wall_d));
	col *= mix(0.6, 1.0, smoothstep(0.0, 0.5, wall_d));
	ALBEDO = col;
	AO = arm.r * (1.0 - gap * 0.5) * (1.0 - crack * 0.5) * ao;
	AO_LIGHT_AFFECT = 0.3;
	ROUGHNESS = rough;
	SPECULAR = mix(0.5, 0.3, puddle);
	vec3 water = vec3(0.5, 0.5, 1.0);
	// vinden krusar ytan en aning
	vec2 wv = p * 0.23 + vec2(TIME * 0.021, TIME * 0.013);
	water.xy += (vec2(texture(ground, wv).b, texture(ground, wv.yx + 0.5).b) - 0.5) * 0.035;
	float near = smoothstep(17.0, 4.0, dist);
	float hit = max(puddle, film_ * 0.55 * detail);
	near = mix(near, smoothstep(30.0, 6.0, dist), detail);
	if (rain * hit * near > 0.01) {
		vec2 r = rings(p * 3.2, TIME) * 0.13;
		if (detail > 0.5) { r += rings(p * 5.3 + 2.7, TIME * 1.2) * 0.1; }
		water.xy += r * rain * near;
	}
	NORMAL_MAP = mix(mix(nor, water, film_ * 0.45), water, puddle * 0.97);
	NORMAL_MAP_DEPTH = 1.35 - damp * 0.3;
	if (mirror_on > 0.0) {
		vec2 nm = (NORMAL_MAP.xy * 2.0 - 1.0) * NORMAL_MAP_DEPTH * mix(0.35, 1.0, max(puddle, film_)) * smoothstep(60.0, 8.0, dist);
		vec3 v = -(INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz;
		float ign = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
		RADIANCE = mirror(wp, v, normalize(vec3(nm.x, 1.0, -nm.y)), rough, ign);
	}
}
