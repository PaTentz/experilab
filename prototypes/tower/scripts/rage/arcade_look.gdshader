shader_type canvas_item;
// THE ARCADE LOOK: flat colour becomes rows of tiny lights. 3+ screen pixels per game pixel: red, green and
// blue lights; 2: plain dots (no room for three colours). One dark line per game pixel, a soft glow on bright
// things, dark edges, rounded corners. It never bends or moves the picture: aiming stays true.
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform vec2 canvas = vec2(640.0, 360.0);   // game pixels shown
uniform float k = 3.0;                      // screen pixels per game pixel
void fragment() {
	vec3 c = textureLod(screen_tex, SCREEN_UV, 0.0).rgb;
	vec2 at = floor(UV * canvas * k);       // whole screen pixels from the picture's corner
	vec3 m = vec3(1.0);
	float gain = 1.0;
	if (k > 1.9) {
		float row = fract((at.y + 0.5) / k) > 1.0 - 1.0 / k ? 0.66 : 1.0;
		if (k > 2.9) {
			float x = mod(at.x, 3.0);
			m = (x < 0.5 ? vec3(1.0, 0.58, 0.58) : (x < 1.5 ? vec3(0.58, 1.0, 0.58) : vec3(0.58, 0.58, 1.0))) * row;
			gain = 1.62;
		} else {
			m = vec3(mod(at.x, 2.0) < 0.5 ? 1.0 : 0.74) * row;
			gain = 1.36;
		}
	}
	vec3 b = (textureLod(screen_tex, SCREEN_UV, 2.5).rgb + textureLod(screen_tex, SCREEN_UV, 4.0).rgb) * 0.5;
	c = c * m * gain + b * smoothstep(0.35, 0.95, max(b.r, max(b.g, b.b))) * 0.38;
	vec2 d = UV - 0.5;
	c *= 1.0 - 0.16 * smoothstep(0.20, 0.50, dot(d, d));
	vec2 q = abs(d) * canvas - (canvas * 0.5 - 12.0);
	COLOR = vec4(c * (1.0 - smoothstep(11.0, 12.5, length(max(q, 0.0)))), 1.0);
}
