shader_type canvas_item;

void fragment() {
	vec4 effect = texture(TEXTURE, UV) * COLOR;
	// Keep the sample text readable between the two decorative trails.
	effect.a *= mix(0.12, 1.0, smoothstep(0.12, 0.30, abs(UV.x - 0.5)));
	COLOR = effect;
}
