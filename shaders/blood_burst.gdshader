shader_type spatial;
// Blod i luften. INSTANCE_CUSTOM: x = föddes, y = livslängd, z = slump, w = dimma (0/1).
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, skip_vertex_transform;
uniform sampler2D splats : filter_linear_mipmap;
uniform float now = 0.0;
varying flat float mist;
varying flat vec2 cell;
varying float age;
float h(float x) { return fract(sin(x * 127.1) * 43758.5453); }
void vertex() {
	float t = now - INSTANCE_CUSTOM.x;
	age = clamp(t / INSTANCE_CUSTOM.y, 0.0, 1.0);
	mist = INSTANCE_CUSTOM.w;
	cell = floor(vec2(h(INSTANCE_CUSTOM.z), h(INSTANCE_CUSTOM.z + 3.0)) * 2.0);
	vec3 vel = MODEL_MATRIX[0].xyz;
	float size = MODEL_MATRIX[1].y * (0.35 + 1.15 * sqrt(age)) * step(t, INSTANCE_CUSTOM.y);
	vec3 at = MODEL_MATRIX[3].xyz + vel * t * mix(0.75, 0.3, mist) - vec3(0.0, mix(4.5, 0.6, mist) * t * t, 0.0);
	vec3 v = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
	// sjoket dras ut längs farten som den ser ut på skärmen
	vec2 dir = (VIEW_MATRIX * vec4(vel, 0.0)).xy;
	float sp = length(dir);
	float a = INSTANCE_CUSTOM.z * 6.283;
	dir = sp > 0.5 ? dir / sp : vec2(cos(a), sin(a));
	vec2 q = VERTEX.xy * vec2(1.0 + min(sp * 0.07, 1.3) * (1.0 - mist * 0.6), 1.0) * size;
	v.xy += dir * q.x + vec2(-dir.y, dir.x) * q.y;
	VERTEX = v;
	NORMAL = vec3(0.0, 0.0, 1.0);
}
void fragment() {
	vec4 s = textureLod(splats, (UV * 0.99 + 0.005 + cell) * 0.5, mist * 4.5);
	float fade = 1.0 - age;
	if (mist > 0.5) {
		float r = length(UV - 0.5) * 2.0;
		ALBEDO = vec3(0.13, 0.004, 0.004);
		ROUGHNESS = 1.0;
		SPECULAR = 0.0;
		ALPHA = smoothstep(1.0, 0.1, r) * (0.25 + s.a) * 0.42 * fade * fade * smoothstep(0.0, 0.08, age);
	} else {
		// tunna delar brister först, så sjoket blir trådar och droppar
		float hold = s.a * smoothstep(age * 0.85 - 0.12, age * 0.85 + 0.04, s.b + 0.16 * s.a);
		ALBEDO = mix(vec3(0.19, 0.003, 0.003), vec3(0.03, 0.0002, 0.0008), smoothstep(0.02, 0.6, s.b));
		ROUGHNESS = 0.12;
		SPECULAR = 0.5;
		NORMAL = normalize(vec3((s.r * 2.0 - 1.0) * 1.4, -(s.g * 2.0 - 1.0) * 1.4, 1.0));
		ALPHA = hold * 0.94 * smoothstep(1.0, 0.7, age);
	}
}
