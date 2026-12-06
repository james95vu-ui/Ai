shader_type canvas_item;

void fragment() {
	vec2 dimensions = vec2(1.0, TEXTURE_PIXEL_SIZE.x / TEXTURE_PIXEL_SIZE.y);
	vec2 p = (UV - 0.5) * dimensions;
	vec2 q = abs(p) - dimensions * 0.5 + vec2(0.065);
	float edge = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - 0.065;
	vec4 picture = texture(TEXTURE, UV) * COLOR;
	picture.a *= 1.0 - smoothstep(-0.003, 0.003, edge);
	COLOR = picture;
}
