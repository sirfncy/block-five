shader_type canvas_item;
// Blodridå som rinner ner: varje bit av kanten har sin egen fart.
uniform float run = 0.0;
uniform float delay = 0.0;
float h(float x) { return fract(sin(x * 127.1) * 43758.5453); }
void fragment() {
	float x = UV.x * 9.0;
	float slow = mix(h(floor(x)), h(floor(x) + 1.0), smoothstep(0.0, 1.0, fract(x)));
	float down = (1.0 - run) * (0.55 + 0.45 * slow);
	vec4 t = texture(TEXTURE, vec2(UV.x, UV.y + down));
	t.a *= step(UV.y + down, 0.995);
	COLOR = t * COLOR;
}
