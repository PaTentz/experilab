shader_type canvas_item;
// The style meter's word as a glass of blood (BloodLetter): pale where it's empty, dark blood up to `level`, its surface moving.
// Drawn letters only: a point's height is counted from the line they stand on. How high that line is over the lowest one comes in the letters' red,
// how far along it they begin in their green: the big letter and the rest of its word are one surface.

uniform float level = 0.0;       // 0 = empty, 1 = full
uniform float tall = 60.0;       // how high a big letter is, in its own units
uniform float whole = 60.0;      // ...and all of it, when words stand on each other
uniform float wide = 200.0;      // how long the longest line is
uniform float swing = 0.0;       // how far the surface leans now, from one end of the word to the other (it sloshes when more comes in)
uniform float clock = 0.0;
uniform vec4 empty : source_color = vec4(0.93, 0.91, 0.88, 1.0);
uniform vec4 blood : source_color = vec4(0.42, 0.02, 0.04, 1.0);
uniform vec4 surface : source_color = vec4(0.66, 0.05, 0.07, 1.0);   // the light along the top of it

varying vec2 at;   // in big letters; y goes up from the lowest line

void vertex() {
	at = vec2(COLOR.g * wide + VERTEX.x, COLOR.r * whole - VERTEX.y) / tall;   // (before the letters lean: the blood stays level in them)
}

void fragment() {
	float wave = 0.022 * sin(at.x * 7.0 + clock * 3.1) + 0.012 * sin(at.x * 13.0 - clock * 4.3);
	float top = mix(-0.08, whole / tall + 0.08, level) + (wave + swing * (at.x * tall / wide - 0.5)) * smoothstep(0.0, 0.06, level) * smoothstep(1.0, 0.94, level);
	float under = top - at.y;
	float soft = max(fwidth(under), 0.0001);
	float wet = smoothstep(-soft, soft, under);
	float light = wet * (1.0 - smoothstep(0.055 - soft, 0.055 + soft, under)) * step(level, 0.985);
	COLOR.rgb = mix(mix(empty.rgb, blood.rgb, wet), surface.rgb, light);
}
