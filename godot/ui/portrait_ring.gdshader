shader_type canvas_item;

void fragment() {
	float radius = distance(UV, vec2(0.5));
	vec4 portrait = texture(TEXTURE, UV);
	float edge = 1.0 - smoothstep(0.477, 0.498, radius);
	float rim = smoothstep(0.435, 0.462, radius);
	vec3 gold = mix(vec3(0.88, 0.62, 0.27), vec3(1.0, 0.91, 0.62), 1.0 - UV.y);
	COLOR = vec4(mix(portrait.rgb, gold, rim), max(portrait.a, rim) * edge);
}
