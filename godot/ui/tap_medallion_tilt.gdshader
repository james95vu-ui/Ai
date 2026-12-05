shader_type canvas_item;

uniform vec2 half_size = vec2(221.5);
uniform vec2 press_direction = vec2(0.0);

void vertex() {
	vec2 from_center = VERTEX - half_size;
	vec2 normalized_position = UV * 2.0 - 1.0;
	float depth = dot(normalized_position, press_direction);
	VERTEX = half_size + from_center * (0.985 - depth * 0.036 + (1.0 - length(press_direction)) * 0.015)
		+ press_direction * 5.0;
}
