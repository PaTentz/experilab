#ifndef BLOOD_PAINT
#define BLOOD_PAINT
// What somebody's blood is painted with in the comic, from the one colour in its own file (WoundLook.color; `is_`: that colour as light). Everything of it goes through here:
// wounds, the spray and the splash, drops, marks on the floor, what's on you. The files' colours are dark, as the game without the comic needs them: here they're lifted.
// Whatever is picked, it can't be taken for a sign: all red is this one red, far darker than the red that says dodge, and nothing comes near the white of a parry.
const vec3 ST_RED = vec3(0.14, 0.003, 0.011);
const float ST_LIFT = 5.7;       // (the red of the files comes out as ST_RED)
const float ST_BRIGHTEST = 0.35;
vec3 st_paint(vec3 is_) {
	float red = smoothstep(0.55, 0.80, (is_.r - max(is_.g, is_.b)) / max(is_.r, 0.0001));
	vec3 c = is_ * ST_LIFT;
	c *= min(1.0, ST_BRIGHTEST / max(max(c.r, max(c.g, c.b)), 0.0001));
	return mix(c, ST_RED, red);
}
#endif
