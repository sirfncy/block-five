shader_type spatial;
render_mode cull_disabled;
// Läser förbakade animationsbilder ur en textur. INSTANCE_CUSTOM:
//   x = bildruta (0..rader), y = individens slumptal, z = blodighet
uniform sampler2D pos_tex : filter_nearest, repeat_disable;
uniform sampler2D nrm_tex : filter_nearest, repeat_disable;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic;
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
// klädfärger: allt en stad kan ha haft på sig, urtvättat och smutsigt
const vec3 DYE[10] = {vec3(0.55, 0.6, 0.72), vec3(0.95, 0.9, 0.8), vec3(0.3, 0.34, 0.42), vec3(0.62, 0.5, 0.36), vec3(0.36, 0.38, 0.3),
	vec3(0.2, 0.2, 0.22), vec3(0.62, 0.32, 0.28), vec3(0.75, 0.74, 0.72), vec3(0.3, 0.42, 0.44), vec3(0.45, 0.33, 0.25)};
void fragment() {
	vec3 n0 = normalize(FRONT_FACING ? NORMAL : -NORMAL);
	// tangentrymd ur skärmderivator: animationstexturen har inga tangenter
	vec3 dpx = dFdx(VERTEX), dpy = dFdy(VERTEX);
	vec2 dux = dFdx(UV), duy = dFdy(UV);
	vec3 px = cross(dpy, n0), py = cross(n0, dpx);
	vec3 T = px * dux.x + py * duy.x;
	vec3 B = px * dux.y + py * duy.y;
	float inv = inversesqrt(max(max(dot(T, T), dot(B, B)), 1e-20));
	vec2 m = texture(normal_tex, UV).xy * 2.0 - 1.0;
	float mz = sqrt(max(1.0 - dot(m, m), 0.04));
	vec4 al = texture(albedo_tex, UV);
	vec3 orm = texture(orm_tex, UV).rgb;
	vec3 c = al.rgb;
	float cloth = smoothstep(0.08, 0.42, al.a); // 0,5 = underdel, 1 = överdel

	// varje individ får egna kläder (över- och underdel var för sig) och egen hudton
	float g = dot(c, vec3(0.3, 0.59, 0.11));
	float who = fract(tint * 57.31 + step(0.75, al.a) * fract(tint * 13.7));
	vec3 dye = DYE[int(who * 9.99)];
	c = mix(c * mix(vec3(0.8, 0.88, 0.72), vec3(1.02, 0.95, 0.96), fract(tint * 3.7)) * (1.35 + 0.6 * fract(tint * 5.13)),
		mix(vec3(g), c, 0.35) * dye * 3.4, cloth);

	// likblek hud: blodet har sjunkit undan, kvar är grågrönt med blålila fläckar
	float livor = texture(blood_tile, vec2(lp.z - lp.x * 0.6, lp.y) * 0.55 + tint * 5.0).b;
	vec3 dead = vec3(g) * mix(vec3(0.98, 1.04, 0.86), vec3(0.74, 0.66, 0.84), smoothstep(0.25, 0.75, livor) * 0.8) * 1.15;
	c = mix(c, dead, (1.0 - cloth) * 0.68 * smoothstep(0.04, 0.12, g));

	// blodet börjar vid munnen, händerna och såren och sprider sig ju blodigare individen är
	vec3 bt = texture(blood_tile, vec2(lp.x + lp.z * 0.7, -lp.y) * 0.75 + tint * vec2(7.3, 3.1)).rgb;
	float b = orm.b + (max(bt.r, bt.g) - 0.45) * 0.34 - (1.0 - gore * 0.74);
	float soak = smoothstep(-0.02, mix(0.035, 0.16, cloth), b);
	float thick = smoothstep(0.04, 0.42, b) * (0.55 + 0.45 * bt.b);
	vec3 on_skin = mix(vec3(0.085, 0.0045, 0.0035), vec3(0.012, 0.0002, 0.0005), thick);
	vec3 in_cloth = mix(c * vec3(0.62, 0.1, 0.08) + vec3(0.03, 0.0008, 0.0006), vec3(0.02, 0.0007, 0.0008), thick * 0.85);
	c = mix(c, mix(on_skin, in_cloth, cloth), soak * mix(0.94, 1.0, cloth));
	// väv: trådar i varp och inslag, slitna fläckar och mörka sömmar. Tonar bort innan den börjar flimra
	float wpx = length(fwidth(lp));
	vec2 wv = vec2(lp.x + lp.z, lp.y) * 420.0;
	float weave = cloth * (1.0 - soak) * (1.0 - smoothstep(0.0025, 0.006, wpx));
	if (weave > 0.01) { // bara på nära håll
	float over = step(0.5, fract((floor(wv.x / PI) + floor(wv.y / PI)) * 0.5));
	float thread = mix(abs(sin(wv.x)), abs(sin(wv.y)), over);
	c *= mix(1.0, 0.55 + 0.6 * thread, weave * 0.75);
	m += (vec2(cos(wv.x), cos(wv.y)) * 0.22) * weave * vec2(over, 1.0 - over);
	}
	float rub = texture(blood_tile, vec2(lp.x - lp.z * 0.5, lp.y) * 1.7 + tint * 3.0).b;
	c = mix(c, c * mix(0.55, 1.5, smoothstep(0.25, 0.8, rub)), cloth * 0.55); // urtvättat och smutsigt om vartannat
	m *= 1.0 + 0.7 * cloth; // djupare veck
	mz = sqrt(max(1.0 - dot(m, m), 0.04));
	ALBEDO = min(c * mix(1.3, 1.45, cloth), vec3(0.75)); // genomblöt av regnet
	NORMAL = normalize(-T * inv * m.x + B * inv * m.y + n0 * mz);
	ROUGHNESS = mix(orm.g * mix(0.86, 0.9, cloth), mix(mix(0.3, 0.1, thick), mix(0.62, 0.3, thick), cloth), soak);
	SPECULAR = mix(0.42, 0.3, cloth);
	float hair = (1.0 - smoothstep(0.02, 0.1, al.a)) * smoothstep(0.13, 0.05, g) * (1.0 - soak); // blött hår, inte lackat trä
	ALBEDO *= 1.0 - 0.55 * hair;
	ROUGHNESS = mix(ROUGHNESS, 0.72, hair);
	SPECULAR *= 1.0 - 0.6 * hair;
	// regn: blöt hud blänker fläckvis, tyget suger åt sig och blir mörkare uppifrån
	float film = 1.0 - livor; // samma läsning som fläckarna
	float skin = (1.0 - cloth) * (1.0 - hair);
	ROUGHNESS = mix(ROUGHNESS, 0.24, skin * (0.35 + 0.45 * film));
	SPECULAR = mix(SPECULAR, 0.55, skin);
	ALBEDO *= 1.0 - 0.3 * cloth * smoothstep(0.7, 1.6, lp.y + film * 0.3);
	AO = mix(1.0, orm.r, 0.75);
	AO_LIGHT_AFFECT = 0.25;
	// regnvått: himlen glider längs konturen så att gestalterna lossnar från mörkret
	RIM = 0.35;
	RIM_TINT = 0.4;
}
