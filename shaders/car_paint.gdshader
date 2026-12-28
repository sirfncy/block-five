shader_type spatial;
// Skrotbil: skannad plywood och rostig plåt, sprayschablon som sveper bakifrån och fram, blod.
uniform vec4 spray : source_color = vec4(1.0, 0.35, 0.12, 1.0);
uniform float progress = 0.0;
uniform float blood = 0.0;
uniform sampler2D wood_col : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D wood_nor : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D wood_arm : filter_linear_mipmap_anisotropic;
uniform sampler2D iron_col : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D iron_nor : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D iron_arm : filter_linear_mipmap_anisotropic;
instance uniform vec4 base_color : source_color = vec4(0.5, 0.5, 0.5, 1.0);
instance uniform vec4 part_offset = vec4(0.0); // w = hur mycket färg delen tar emot
instance uniform float surface = 0.0; // 0 = gummi/tyg, 1 = trä, 2 = plåt
varying vec3 p;
varying vec3 ln;

float h(vec3 q) { return fract(sin(dot(q, vec3(12.98, 78.23, 37.71))) * 43758.5); }
float noise(vec3 q) {
	vec3 i = floor(q); vec3 f = fract(q); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h(i), h(i + vec3(1,0,0)), f.x), mix(h(i + vec3(0,1,0)), h(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(h(i + vec3(0,0,1)), h(i + vec3(1,0,1)), f.x), mix(h(i + vec3(0,1,1)), h(i + vec3(1,1,1)), f.x), f.y), f.z);
}
void vertex() { p = VERTEX + part_offset.xyz; ln = NORMAL; }
void fragment() {
	// projicera från den sida ytan vetter mot
	vec3 an = abs(normalize(ln));
	vec2 uv; vec3 U; vec3 V;
	if (an.x > an.y && an.x > an.z) { uv = p.zy; U = vec3(0, 0, 1); V = vec3(0, 1, 0); }
	else if (an.y > an.z) { uv = p.zx; U = vec3(0, 0, 1); V = vec3(1, 0, 0); }
	else { uv = p.xy; U = vec3(1, 0, 0); V = vec3(0, 1, 0); }
	uv += part_offset.xy * 0.37;
	float n = noise(p * 9.0) * 0.6 + noise(p * 34.0) * 0.4;
	vec3 raw = base_color.rgb * (0.7 + 0.4 * n);
	float rough = 0.85;
	float metal = 0.0;
	vec3 nm = vec3(0.0, 0.0, 1.0);
	if (surface > 1.5) {
		vec3 t = texture(iron_col, uv * 0.9).rgb;
		vec3 a = texture(iron_arm, uv * 0.9).rgb;
		float rust = smoothstep(0.12, 0.5, t.r - t.b);
		raw = mix(base_color.rgb * (0.75 + 0.35 * n), t * vec3(0.5, 0.4, 0.34), rust);
		rough = mix(0.38 + 0.25 * n, 0.95, rust);
		metal = mix(0.85, 0.05, rust);
		nm = texture(iron_nor, uv * 0.9).xyz * 2.0 - 1.0;
	} else if (surface > 0.5) {
		vec3 t = texture(wood_col, uv * 0.8).rgb;
		raw = t * (0.62 + 0.35 * n);
		rough = clamp(texture(wood_arm, uv * 0.8).g + 0.1, 0.5, 1.0);
		nm = texture(wood_nor, uv * 0.8).xyz * 2.0 - 1.0;
	}
	raw *= mix(0.45, 1.0, smoothstep(-0.05, 0.42, p.y + n * 0.2)); // lera underifrån
	float edge = smoothstep(-0.12, 0.12, (1.0 - progress * 1.25) * -4.4 + 2.2 + p.z + (n - 0.5) * 0.5);
	// schablon: diagonala stoppade fält som lämnas råa
	float stencil = step(0.17, abs(fract((p.z + p.y * 0.8) * 0.62) - 0.5));
	float worn = smoothstep(0.1, 0.35, n + 0.12) * (1.0 - 0.55 * smoothstep(0.62, 0.75, noise(p * 13.0 + 5.0)));
	float cover = edge * stencil * worn * part_offset.w * step(0.001, progress);
	float lum = dot(raw, vec3(0.3, 0.59, 0.11));
	vec3 c = mix(raw, spray.rgb * (0.55 + 0.9 * clamp(lum * 1.6, 0.0, 0.5)), cover);
	rough = mix(rough, 0.34 + 0.2 * n, cover);
	metal *= 1.0 - cover;
	float b = smoothstep(1.0 - blood * 0.75, 1.08 - blood * 0.6, noise(p * 5.0) * 0.55 + noise(p * 17.0) * 0.3 + clamp(-p.z * 0.16 + 0.12, 0.0, 0.35)) * step(0.01, blood);
	ALBEDO = mix(c, vec3(0.1, 0.004, 0.005), b);
	ROUGHNESS = mix(rough, 0.16, b);
	METALLIC = metal * (1.0 - b);
	SPECULAR = 0.5;
	vec3 bump = (U * nm.x + V * nm.y) * 0.8 * (1.0 - b * 0.7);
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * MODEL_MATRIX * vec4(bump, 0.0)).xyz * (FRONT_FACING ? 1.0 : -1.0));
}
