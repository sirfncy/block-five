shader_type spatial;
// Blodstänk på asfalten. Fyra olika stänk ur assets/blood/splats.png, slumpade per fläck.
render_mode blend_mix, depth_draw_never, cull_disabled;
uniform sampler2D splats : filter_linear_mipmap_anisotropic;
uniform vec2 cells = vec2(2.0); // hur många bilder texturen är delad i
uniform vec2 cell = vec2(0.0);  // vilken, när ytan inte är en MultiMesh
varying flat vec2 pick;
void vertex() { pick = vec2(floor(INSTANCE_CUSTOM.x * 2.0), floor(INSTANCE_CUSTOM.y * 2.0)) + cell; }
void fragment() {
	vec4 t = texture(splats, (UV * 0.992 + 0.004 + pick) / cells);
	vec2 n = t.rg * 2.0 - 1.0;
	ALBEDO = mix(vec3(0.24, 0.006, 0.006), vec3(0.075, 0.001, 0.002), t.b);
	ROUGHNESS = mix(0.36, 0.17, t.b);
	SPECULAR = 0.45;
	NORMAL = normalize(NORMAL + (TANGENT * n.x + BINORMAL * n.y) * 0.8);
	ALPHA = t.a * 0.96;
}
