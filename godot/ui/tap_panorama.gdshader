shader_type canvas_item;

void fragment() {
	vec2 art_uv = mix(vec2(0.117, 0.024), vec2(0.883, 0.956), UV);
	vec4 art = texture(TEXTURE, art_uv);
	float top = smoothstep(0.0, 0.19, UV.y);
	float bottom = 1.0 - smoothstep(0.73, 1.0, UV.y);
	COLOR = vec4(art.rgb, top * bottom);
}
