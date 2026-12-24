// A sweep of light behind a blade or a shot, in the pixel look: its fade in a few clear steps, in whole pixels, with no holes between them.
instance uniform float in_front : instance_index(4) = 1.0;   // below 1: drawn in front of the world (WeaponModel.draw_in_front): your own blade's

void vertex() {
	Z_CLIP_SCALE = in_front;
}

void fragment() {
	float block = max(round(VIEWPORT_SIZE.y / 216.0), 2.0);
	vec2 cell = floor(FRAGCOORD.xy / block);
	vec2 off = (cell + 0.5) * block - FRAGCOORD.xy;
	vec4 c = clamp(COLOR + dFdx(COLOR) * off.x + dFdy(COLOR) * off.y, 0.0, 1.0);
	float a = floor(sqrt(c.a) * 6.0 + 0.6) / 6.0;   // (finer steps where it's faint: it keeps its width while it fades)
	a *= a;
	if (a <= 0.0) {
		discard;
	}
	ALBEDO = c.rgb;
	ALPHA = a;
}
