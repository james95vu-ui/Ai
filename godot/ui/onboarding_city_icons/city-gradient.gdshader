shader_type canvas_item;
render_mode unshaded;
uniform vec4 high : source_color = vec4(0.0235, 0.1176, 0.1569, 1.0);
uniform vec4 low : source_color = vec4(0.0039, 0.0902, 0.1255, 1.0);
void fragment(){
	float light = max(0.0, 1.0 - length((UV - vec2(0.45,0.28)) * vec2(0.95,1.3)));
	COLOR = mix(low, high, clamp((1.0 - UV.y) * 0.74 + light * 0.26, 0.0, 1.0));
}