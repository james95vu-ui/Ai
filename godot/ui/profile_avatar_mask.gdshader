shader_type canvas_item;

void fragment() {
	float radius = distance(UV,vec2(0.5));
	float alpha = 1.0-smoothstep(0.488,0.5,radius);
	vec4 portrait = texture(TEXTURE,UV)*COLOR;
	COLOR = vec4(portrait.rgb,portrait.a*alpha);
}
