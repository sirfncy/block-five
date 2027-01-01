shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, ambient_light_disabled;
// Vattenrök, ånga och rök: mjuka moln som lyses igenom av lampor bakom dem.
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec4 tint : source_color = vec4(0.6, 0.66, 0.72, 1.0);
uniform float base_light = 0.05; // himlen
uniform float through = 1.0;     // hur mycket ljus som går igenom
uniform float soft_m = 0.6;
uniform float torn = 0.9; // hur trasigt molnet är
varying flat vec2 seed;
varying flat float age;
void vertex() {
	seed = vec2(fract(float(INSTANCE_ID) * 0.6180339), fract(float(INSTANCE_ID) * 0.7548776));
	age = INSTANCE_CUSTOM.y;
	float a = INSTANCE_CUSTOM.x + seed.x * TAU;
	vec3 s = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), 1.0);
	mat4 bb = mat4(INV_VIEW_MATRIX[0] * s.x, INV_VIEW_MATRIX[1] * s.y, INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = VIEW_MATRIX * bb;
	VERTEX.xy = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * VERTEX.xy;
}
void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float n = texture(noise, UV * 0.55 + seed + vec2(0.0, age * 0.18)).r * 0.65 + texture(noise, UV * 1.3 + seed.yx - vec2(age * 0.12)).r * 0.35;
	float body = smoothstep(1.0, 0.0, length(q) + (n - 0.5) * torn);
	body *= smoothstep(0.15, 0.85, n + 0.15 * body);
	float d = texture(depth_tex, SCREEN_UV).r;
	vec4 w = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0);
	float gap = clamp((w.z / w.w * -1.0 + VERTEX.z) / soft_m, 0.0, 1.0);
	float near = smoothstep(0.4, 2.2, -VERTEX.z);
	NORMAL = VIEW;
	ALBEDO = tint.rgb * COLOR.rgb;
	EMISSION = tint.rgb * COLOR.rgb * base_light;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	ALPHA = clamp(body * (0.35 + n) * gap * near * COLOR.a * tint.a, 0.0, 1.0);
}
void light() {
	// starkast när lampan är bakom molnet
	float f = max(dot(-VIEW, LIGHT), 0.0);
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * (0.16 + through * f * f * f * 0.7) / PI;
}
