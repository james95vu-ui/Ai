shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float blur_lod : hint_range(0.0, 5.0, 0.1) = 3.0;

void fragment() {
	// This layer is drawn before the preview panel, keeping the product sharp.
	COLOR = vec4(textureLod(screen_texture, SCREEN_UV, blur_lod).rgb, 1.0);
}
