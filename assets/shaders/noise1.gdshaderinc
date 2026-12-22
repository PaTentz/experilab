// Cheap noise along a line, 0..1: the ragged edges of the Blade's cuts (rand: one random number for a spot).
float rand(float x) { return fract(sin(x * 127.1) * 43758.5453); }

float noise1(float x) {
	float i = floor(x);
	float f = fract(x);
	return mix(rand(i), rand(i + 1.0), f * f * (3.0 - 2.0 * f));
}
