shader_type spatial;
// Skenet runt ett bakljus: mjuk skiva som alltid vänder sig mot kameran.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform float power = 0.4;
varying float seen; // syns bakifrån, inte rakt igenom bilen
void vertex() {
	// en bit mot kameran, annars skymmer glaset sin egen glöd
	vec4 c = MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0);
	seen = smoothstep(-0.05, 0.45, dot(normalize((MODELVIEW_MATRIX * vec4(0.0, 0.0, 1.0, 0.0)).xyz), -normalize(c.xyz)));
	c.xyz *= 1.0 - 0.07 / max(length(c.xyz), 0.1);
	float s = 0.7 + 0.5 * power;
	POSITION = PROJECTION_MATRIX * (c + vec4(VERTEX.xy * s, 0.0, 0.0));
}
void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float core = exp(-r * r * 60.0) * 3.0;
	float halo = exp(-r * r * 7.0) * 0.32 * (1.0 - smoothstep(0.7, 1.0, r));
	ALBEDO = (vec3(1.0, 0.035, 0.015) * halo + vec3(1.0, 0.16, 0.08) * core) * power * seen;
}
