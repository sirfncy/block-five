shader_type spatial;
// Explosion: varje partikel är ett moln som börjar vitglödande, svalnar genom orange och slutar som sot.
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform float smoke_light = 0.035; // himlens ljus på röken
varying flat vec2 seed;
varying flat float age;
void vertex() {
	seed = vec2(fract(float(INSTANCE_ID) * 0.6180339), fract(float(INSTANCE_ID) * 0.7548776));
	age = INSTANCE_CUSTOM.y;
	float a = INSTANCE_CUSTOM.x + seed.x * TAU;
	float s = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * s, INV_VIEW_MATRIX[1] * s, INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	VERTEX.xy = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * VERTEX.xy;
}
void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float r = length(q);
	float n = texture(noise, UV * 0.5 + seed + vec2(age * 0.25, 0.0)).r * 0.6 + texture(noise, UV * 1.2 + seed.yx - vec2(0.0, age * 0.35)).r * 0.4;
	float body = smoothstep(1.0, 0.15, r + (n - 0.45) * 1.5);
	float d = texture(depth_tex, SCREEN_UV).r;
	vec4 w = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0);
	float soft = clamp((VERTEX.z - w.z / w.w) / 0.5, 0.0, 1.0) * smoothstep(0.3, 1.6, -VERTEX.z);
	// hetast i mitten, svalnar utifrån: mörka flagor äter sig in i elden
	float heat = clamp(1.1 - age * 2.7 - r * 0.5 + (n - 0.5) * 2.1, 0.0, 1.0);
	vec3 fire = mix(vec3(0.55, 0.035, 0.002), vec3(1.0, 0.3, 0.03), smoothstep(0.08, 0.45, heat));
	fire = mix(fire, vec3(1.0, 0.78, 0.4), smoothstep(0.5, 1.0, heat)) * (heat * heat * 3.4 + heat * 0.9);
	float a = body * soft * (1.0 - smoothstep(0.35, 1.0, age)) * 0.9;
	vec3 soot = vec3(0.9, 0.95, 1.1) * smoke_light * (0.35 + 0.9 * n) * (1.0 - 0.4 * q.y);
	ALBEDO = (soot + fire) * a;
	ALPHA = a * mix(0.95, 0.72, smoothstep(0.3, 0.9, heat));
}
