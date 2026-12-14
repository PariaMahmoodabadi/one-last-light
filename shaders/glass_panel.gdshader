// Frosted glass for the design's panels: the stylebox's 80 % fill is laid over a blurred copy of
// whatever is behind it, so the game shows through softly, as in the design's glass layers.
shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
// The stylebox fill's alpha: fragments at this alpha are the panel's inside (fully covered).
uniform float fill_alpha = 0.8;
uniform float blur_px = 6.0;

void fragment() {
	vec4 fill = COLOR;
	vec2 px = SCREEN_PIXEL_SIZE * blur_px;
	vec3 blur = vec3(0.0);
	float total = 0.0;
	for (int x = -2; x <= 2; x++) {
		for (int y = -2; y <= 2; y++) {
			float w = 1.0 / (1.0 + float(x * x + y * y));
			blur += texture(screen_tex, SCREEN_UV + vec2(float(x), float(y)) * px).rgb * w;
			total += w;
		}
	}
	blur /= total;
	// Inside the panel the fill covers 80 %; the anti-aliased rim fades out; the border stays solid.
	float cover = clamp(fill.a / fill_alpha, 0.0, 1.0);
	COLOR = vec4(mix(blur, fill.rgb, clamp(fill.a, 0.0, 1.0)), cover);
}
