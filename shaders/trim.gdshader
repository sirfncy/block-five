shader_type spatial;
// Sten, puts och plåt på allt som sticker ut från husen, och kantstenen. Mönstret ligger i världens
// koordinater, så att delarna kan skalas och sättas intill varandra. Vertexfärg som lådbilarna: R = yta, B = skugga.
uniform sampler2D surf_col : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D surf_nor : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D surf_arm : filter_linear_mipmap_anisotropic;
uniform sampler2D ground : filter_linear_mipmap, repeat_enable;
uniform vec4 base : source_color = vec4(1.0);
uniform bool per_item = false; // färgen kommer från MultiMesh
uniform float tile_m = 1.6;
uniform float joint = 0.0; // stenlängd i meter, längs UV.x
varying vec3 wp;
varying vec3 wn;
varying flat vec3 dye;
varying flat float kind;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(mat3(MODEL_MATRIX) * NORMAL);
	dye = per_item ? INSTANCE_CUSTOM.rgb : base.rgb;
	kind = floor(COLOR.r * 16.0);
}
void fragment() {
	vec3 n = normalize(wn);
	vec3 an = abs(n);
	vec2 uv; vec3 U; vec3 V;
	if (an.y > 0.75) { uv = wp.xz; U = vec3(1, 0, 0); V = vec3(0, 0, -1); }
	else if (an.x > an.z) { uv = vec2(wp.z, -wp.y); U = vec3(0, 0, 1); V = vec3(0, 1, 0); }
	else { uv = vec2(wp.x, -wp.y); U = vec3(1, 0, 0); V = vec3(0, 1, 0); }
	vec3 c = texture(surf_col, uv / tile_m).rgb;
	vec3 arm = texture(surf_arm, uv / tile_m).rgb;
	vec3 nm = texture(surf_nor, uv / tile_m).xyz * 2.0 - 1.0;
	float ao = COLOR.b * arm.r;
	float a = texture(ground, uv * 0.09).b;
	float b = texture(ground, vec2((uv.x) * 0.5, uv.y * 0.05)).b; // rinner nedåt
	float metal = 0.0, rough = arm.g;
	if (kind > 1.5 && kind < 5.5) { // plåt
		c = mix(vec3(0.16, 0.17, 0.175), vec3(0.17, 0.085, 0.045), smoothstep(0.5, 0.66, a * 0.6 + b * 0.4));
		rough = 0.42 + a * 0.4; nm.xy *= 0.25; metal = 0.3;
	} else {
		c *= dye;
	}
	float grime = clamp((a - 0.4) * 1.4 + (b - 0.42) * 1.6 + (1.0 - COLOR.b) * 0.9, 0.0, 1.0);
	c *= mix(vec3(1.25), vec3(0.32, 0.31, 0.285), grime);
	c *= mix(1.0, 0.45, smoothstep(-0.3, -0.8, n.y)); // undersidor
	float up = smoothstep(0.5, 0.9, n.y);
	c = mix(c, c * vec3(0.5, 0.52, 0.45), up * smoothstep(0.35, 0.6, a));
	rough = mix(rough, 0.3, clamp(up * 0.8 + smoothstep(0.5, 0.75, b) * 0.6, 0.0, 1.0)); // regnvått
	if (joint > 0.0) {
		float j = UV.x / joint;
		float s = abs(fract(j) - 0.5) * joint;
		float gap = smoothstep(joint * 0.5 - 0.014, joint * 0.5 - 0.005, s);
		float id = fract(sin(floor(j) * 91.7) * 4371.3);
		c *= (0.7 + 0.5 * id) * (1.0 - gap * 0.75);
		ao *= 1.0 - gap * 0.6;
		c = mix(c, c * 0.5, smoothstep(0.05, 0.0, wp.y));
	}
	ALBEDO = c;
	ROUGHNESS = clamp(rough, 0.08, 1.0);
	METALLIC = metal;
	AO = ao;
	AO_LIGHT_AFFECT = 0.45;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4((U * nm.x + V * nm.y) * 0.8, 0.0)).xyz);
}
