shader_type canvas_item;

void fragment() {
	vec4 art = texture(TEXTURE, UV);
	// Recolor the outer enamel and rim while retaining the panorama.
	float radius = distance(UV, vec2(0.5));
	float cyan_trim = smoothstep(0.12, 0.40, min(art.g, art.b) - art.r);
	float rim = max(smoothstep(0.39, 0.465, radius), smoothstep(0.36, 0.40, radius) * cyan_trim);
	float brightness = max(art.r, max(art.g, art.b));
	vec3 violet = mix(vec3(0.14, 0.078, 0.31), vec3(0.69, 0.48, 1.0), brightness);
	float highlight = smoothstep(0.75, 1.0, min(art.r, min(art.g, art.b)));
	violet = mix(violet, vec3(0.88, 0.76, 1.0), highlight);
	COLOR = vec4(mix(art.rgb, violet, rim), art.a);
}
