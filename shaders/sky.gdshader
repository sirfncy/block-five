shader_type sky;
// Himlen ur en riktig 360-bild, men sträckt så att fotots egen horisont (palmer, höghus) hamnar under vår.
uniform sampler2D pano : source_color, filter_linear, repeat_enable;
uniform vec3 haze : source_color = vec3(0.24, 0.27, 0.34);
uniform float lift = 0.27;
uniform float sun_u = 0.55; // här är fotots horisont ren och solen nyss nere: behåll den
void sky() {
	float e = asin(clamp(EYEDIR.y, -1.0, 1.0));
	float u = fract(atan(EYEDIR.x, -EYEDIR.z) / TAU);
	float far = abs(fract(u - sun_u + 0.5) - 0.5);
	float e2 = mix(mix(0.07, lift, smoothstep(0.1, 0.24, far)), PI * 0.5, clamp(e / (PI * 0.5), 0.0, 1.0));
	vec3 c = textureLod(pano, vec2(u, 0.5 - e2 / PI), 0.0).rgb;
	COLOR = mix(haze, c, smoothstep(-0.12, 0.05, e));
}
