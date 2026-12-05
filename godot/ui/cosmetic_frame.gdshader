shader_type canvas_item;

uniform vec4 tint : source_color = vec4(1.0);
uniform float tint_strength = 0.0;
uniform bool animated = false;

void fragment() {
	vec4 art = texture(TEXTURE, UV);
	float lightness = dot(art.rgb, vec3(0.299, 0.587, 0.114));
	vec3 rgb = mix(art.rgb, tint.rgb * (0.28 + lightness * 0.91), tint_strength);
	if (animated) {
		float sweep = fract(TIME * 0.35) * 2.6 - 0.3;
		float glint = 1.0 - smoothstep(0.0, 0.23, abs(UV.x + UV.y - sweep));
		rgb += tint.rgb * (0.035 * (1.0 + sin(TIME * 4.0)) + glint * 0.28);
	}
	COLOR = vec4(rgb, art.a);
}
