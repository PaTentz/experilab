// What every painted shader needs (assets/textures/painted): its picture shown in sharp pixels.

// Where to read a picture (in its own dots) so its pixels are sharp but their edges don't crawl: each one blends into the next over one dot of
// the screen only. `one` = how many of the picture's dots one dot of the screen covers. (Far away the picture's smaller copies do the smoothing.)
vec2 sharp(vec2 p, vec2 one) {
	vec2 line = floor(p + 0.5);
	return line + clamp((p - line) / clamp(one, vec2(0.0001), vec2(1.0)), -0.5, 0.5);
}
