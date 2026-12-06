shader_type canvas_item;

void fragment() {
	vec4 artwork = texture(TEXTURE, UV) * COLOR;
	float shimmer = 0.5 + 0.5 * sin(TIME * 2.4 - UV.x * 9.0);
	artwork.rgb *= mix(0.94, 1.08, shimmer);
	artwork.a *= mix(0.86, 1.0, shimmer);
	COLOR = artwork;
}
