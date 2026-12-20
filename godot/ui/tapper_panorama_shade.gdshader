shader_type canvas_item;
render_mode unshaded;

void fragment() {
	vec2 position_from_medallion = (UV - vec2(0.5, 0.53)) * vec2(1.0, 1.2);
	float center_shade = 1.0 - smoothstep(0.03, 0.47, length(position_from_medallion));
	COLOR = vec4(vec3(0.018, 0.043, 0.075), 0.14 * center_shade);
}
