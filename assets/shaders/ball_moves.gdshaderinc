// A ball that grows and fades by itself (EffectStage.add_ball), for the ball shaders (soft_glow, sooty_fire): set once as it
// comes, so nothing has to touch it again. A material with `moves` off is as its node says.
uniform bool moves = false;
uniform float now = 0.0;                          // the effects' own clock, in seconds
instance uniform vec4 tint : source_color, instance_index(5) = vec4(1.0);   // its own colour (times the material's)
instance uniform vec4 grows : instance_index(6) = vec4(1.0, 0.0, 0.0, 0.0);   // when it came, how big it starts (a share of its full size), how long it grows, how (0 evenly, 1 fast then slow, 2 the same but milder)
instance uniform vec4 fades : instance_index(7) = vec4(0.0);   // when it starts to fade, how long that takes; when it starts to shrink away, how long that takes (0 = it doesn't)

float ball_age() {
	return now - grows.x;
}

// How big it is now, as a share of its full size.
float ball_size() {
	if (!moves) {
		return 1.0;
	}
	float t = grows.z > 0.0 ? clamp(ball_age() / grows.z, 0.0, 1.0) : 1.0;
	float back = t - 1.0;
	float far = t >= 1.0 || grows.w < 0.5 ? t : grows.w < 1.5 ? 1.001 * (1.0 - exp2(-10.0 * t)) : back * back * back + 1.0;
	float size = mix(grows.y, 1.0, far);
	return fades.w > 0.0 ? size * (1.0 - clamp((ball_age() - fades.z) / fades.w, 0.0, 1.0)) : size;
}

// How much of it is left: 1, then down to 0.
float ball_left() {
	return moves && fades.y > 0.0 ? 1.0 - clamp((ball_age() - fades.x) / fades.y, 0.0, 1.0) : 1.0;
}
