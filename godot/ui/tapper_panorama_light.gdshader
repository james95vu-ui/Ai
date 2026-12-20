shader_type canvas_item;
render_mode unshaded;

uniform float tone_gamma : hint_range(0.7, 1.0, 0.01) = 1.0;
uniform bool monochrome = false;
uniform bool soften = true;
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	// Blur only the panorama, not the HUD, and do not capture the whole screen.
	vec4 scene = texture(TEXTURE, UV);
	if (soften) {
		vec2 step_uv = TEXTURE_PIXEL_SIZE * 2.8;
		scene *= 4.0;
		scene += (texture(TEXTURE, UV + vec2(step_uv.x, 0.0))
			+ texture(TEXTURE, UV - vec2(step_uv.x, 0.0))
			+ texture(TEXTURE, UV + vec2(0.0, step_uv.y))
			+ texture(TEXTURE, UV - vec2(0.0, step_uv.y))) * 2.0;
		scene += texture(TEXTURE, UV + step_uv) + texture(TEXTURE, UV - step_uv)
			+ texture(TEXTURE, UV + vec2(step_uv.x, -step_uv.y))
			+ texture(TEXTURE, UV + vec2(-step_uv.x, step_uv.y));
		scene /= 16.0;
	}
	scene *= tint;
	if (monochrome) {
		scene.rgb = vec3(dot(scene.rgb, vec3(0.2126, 0.7152, 0.0722)));
	}
	if (tone_gamma < 1.0) {
		scene.rgb = pow(clamp(scene.rgb, vec3(0.0), vec3(1.0)), vec3(tone_gamma));
	}
	if (!monochrome) {
		// Diffuse daylight behind the balance and page headings, retain detail below.
		float light = 1.0 - smoothstep(0.37, 0.49, SCREEN_UV.y);
		vec3 haze = vec3(0.70, 0.80, 0.88);
		scene.rgb = mix(scene.rgb * 0.83, haze, 0.40 * light);
	}
	COLOR = scene;
}
