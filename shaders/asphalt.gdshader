shader_type spatial;
// Mark: skannad yta + stora variationer, sprickor och vattenpölar i världskoordinater.
uniform sampler2D surf_col : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D surf_nor : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D surf_arm : filter_linear_mipmap_anisotropic;
uniform vec4 tint : source_color = vec4(0.8, 0.8, 0.8, 1.0);
uniform float tile_m = 2.2;
uniform float cracks = 1.0;
uniform float slab = 0.0; // >0 = plattor (trottoar)
uniform float wetness = 1.0;
varying vec3 wp;
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float n2(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	TANGENT = (inverse(MODEL_MATRIX) * vec4(1.0, 0.0, 0.0, 0.0)).xyz;
	BINORMAL = (inverse(MODEL_MATRIX) * vec4(0.0, 0.0, -1.0, 0.0)).xyz;
}
void fragment() {
	vec2 p = wp.xz;
	vec2 uv = vec2(p.x, p.y) / tile_m;
	vec2 uv2 = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p / (tile_m * 3.7); // bryter upprepningen
	float mixer = smoothstep(0.35, 0.65, n2(p * 0.23 + 3.0));
	vec3 col = mix(texture(surf_col, uv).rgb, texture(surf_col, uv2).rgb, mixer * 0.55);
	vec3 arm = mix(texture(surf_arm, uv).rgb, texture(surf_arm, uv2).rgb, mixer * 0.55);
	vec3 nor = texture(surf_nor, uv).rgb;
	col = mix(vec3(dot(col, vec3(0.3, 0.59, 0.11))), col, 0.35) * tint.rgb;
	float big = n2(p * 0.11) * 0.6 + n2(p * 0.43) * 0.4;
	col *= 0.62 + big * 0.7;
	float patchy = step(0.72, h(floor(p / vec2(5.0, 3.4)))) * step(slab, 0.0); // lagningar
	col *= 1.0 - patchy * 0.28;
	// sprickor: smala kanter i ett förvridet brus
	vec2 q = p + vec2(n2(p * 1.7), n2(p * 1.7 + 9.0)) * 0.7;
	float crack = smoothstep(0.014, 0.0, abs(n2(q * 0.55) - 0.5)) * smoothstep(0.5, 0.62, n2(p * 0.1 + 7.0)) * cracks;
	col *= 1.0 - crack * 0.75;
	float low = n2(p * 0.17 + 21.0) * 0.55 + n2(p * 0.61) * 0.3 + n2(p * 2.3) * 0.1;
	float gap = 0.0;
	if (slab > 0.0) {
		vec2 g = fract(p / slab);
		gap = 1.0 - smoothstep(0.0, 0.022, min(min(g.x, 1.0 - g.x), min(g.y, 1.0 - g.y)));
		col *= (0.86 + 0.24 * h(floor(p / slab))) * (1.0 - gap * 0.7);
		low -= 0.05;
	}
	float damp = smoothstep(0.36, 0.56, low) * wetness;   // mörk, fuktig yta
	float puddle = smoothstep(0.56, 0.6, low - arm.r * 0.03) * wetness; // stående vatten
	col *= mix(1.0, 0.52, max(damp, puddle));
	ALBEDO = col;
	AO = arm.r * (1.0 - gap * 0.5);
	ROUGHNESS = mix(mix(clamp(arm.g * 1.02, 0.5, 1.0), 0.36, damp), 0.035, puddle);
	SPECULAR = mix(0.5, 0.65, puddle);
	NORMAL_MAP = mix(nor, vec3(0.5, 0.5, 1.0), puddle * 0.96);
	NORMAL_MAP_DEPTH = 1.25 - damp * 0.3;
}
