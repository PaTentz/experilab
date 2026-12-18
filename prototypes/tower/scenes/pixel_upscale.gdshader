shader_type canvas_item;

// Nearest-neighbor upscale of the low-res backdrop buffer (PixelBackdrop).
// ViewportTextures are sampled with the viewport's own filtering, which
// ignores the canvas item's texture_filter — so the upscale happens here,
// where the sampler can be pinned to nearest. This is what keeps the chunky
// pixel look instead of a blurry linear stretch.

uniform sampler2D tex : filter_nearest, repeat_disable;

void fragment() {
	COLOR = texture(tex, UV);
}
