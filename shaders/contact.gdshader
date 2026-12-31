shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Mjuk markskugga under allt som står på gatan. INSTANCE_CUSTOM.x = hur mörk, y = 1 för fyrkantiga saker.
varying flat float dark;
varying flat float boxy;
void vertex() { dark = INSTANCE_CUSTOM.x; boxy = INSTANCE_CUSTOM.y; }
void fragment() {
	vec2 q = abs(UV * 2.0 - 1.0);
	float d = mix(length(q), length(max(q - 0.45, 0.0)) / 0.55, boxy);
	ALBEDO = vec3(0.004, 0.004, 0.006);
	ALPHA = dark * pow(clamp(1.0 - d, 0.0, 1.0), 1.35);
}
