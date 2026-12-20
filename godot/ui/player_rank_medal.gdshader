shader_type canvas_item;

uniform vec4 tint : source_color = vec4(1.0);
varying vec4 modulation;

void vertex() {
	modulation = COLOR;
}

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	float tone = dot(tex.rgb, vec3(0.23, 0.65, 0.12));
	float glint = smoothstep(0.58, 0.98, tone);
	vec3 metal_color = mix(tone * tint.rgb * 1.38, vec3(tone), glint * 0.8);
	COLOR = vec4(clamp(metal_color, vec3(0.0), vec3(1.0)), tex.a) * modulation;
}
