shader_type spatial;
// Strålkastarglas: glödlampa i mitten, reflektorn bakom räfflat glas, mörkare kant. Inte en vit skiva.
uniform vec3 tint : source_color = vec3(1.0, 0.86, 0.6);
uniform float power = 1.0;
varying vec2 q;
void vertex() { q = VERTEX.xz / 0.13; }
void fragment() {
	float r = length(q);
	float ribs = 0.5 + 0.5 * sin(q.x * 46.0);
	float bulb = exp(-r * r * 22.0);
	float bowl = exp(-r * r * 2.6);
	float ring = smoothstep(0.06, 0.0, abs(r - 0.62)) * 0.25;
	vec3 glow = mix(tint * vec3(1.0, 0.82, 0.6), vec3(1.0, 0.97, 0.9), bulb);
	EMISSION = glow * power * (bulb * 7.0 + bowl * (0.7 + 0.75 * ribs) + ring);
	ALBEDO = vec3(0.12, 0.12, 0.11);
	ROUGHNESS = 0.08;
	SPECULAR = 0.6;
}
