shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Blixt: vit kärna i ett svagt blått sken
uniform float power = 0.0;
void fragment() {
	float e = max(0.0, 1.0 - abs(UV.x * 2.0 - 1.0));
	float core = smoothstep(0.62, 0.9, e);
	ALBEDO = (vec3(1.0, 1.0, 1.0) * core * 26.0 + vec3(0.35, 0.5, 1.0) * e * e * 5.0) * power / (1.0 + UV.y * 1.4);
}
