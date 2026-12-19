shader_type canvas_item;
// THE OLD MONITOR: the game's 640x360 picture, every game pixel made of little red, green and blue lights, a dark line under
// each row, a soft glow round what's bright, darker edges, rounded corners. It never bends the picture: the pointer stays true.
uniform sampler2D pic : filter_nearest;
uniform sampler2D soft : filter_linear;   // the same picture, very small
uniform vec2 game = vec2(640.0, 360.0);
uniform float k = 2.0;        // screen pixels per game pixel
uniform float amount = 1.0;   // 0: just the pixels
uniform float red = 0.0;      // the whole screen flashes red
uniform float white = 0.0;

void fragment() {
	vec3 c = texture(pic, UV).rgb;
	c = mix(c, vec3(0.75, 0.02, 0.01), red * 0.55);
	c = mix(c, vec3(1.0, 0.93, 0.75), white);
	if (amount > 0.0) {
		vec2 at = floor(UV * game * k);
		vec2 in_px = fract((at + 0.5) / k);
		float line = in_px.y > 1.0 - 1.0 / max(k, 1.0) ? 0.66 : 1.0;
		vec3 m = vec3(1.0);
		float gain = 1.0;
		if (k > 2.9) {
			float x = mod(at.x, 3.0);
			m = x < 0.5 ? vec3(1.0, 0.66, 0.66) : (x < 1.5 ? vec3(0.66, 1.0, 0.66) : vec3(0.66, 0.66, 1.0));
			gain = 1.48;
		} else if (k > 1.6) {
			m = vec3(mod(at.x, 2.0) < 0.5 ? 1.0 : 0.86);
			gain = 1.30;
		}
		if (k < 1.6) line = 1.0;
		vec3 b = texture(soft, UV).rgb;
		vec2 o = vec2(6.0, 5.0) / game;
		b = (b + texture(soft, UV + o).rgb + texture(soft, UV - o).rgb + texture(soft, UV + vec2(o.x, -o.y)).rgb + texture(soft, UV - vec2(o.x, -o.y)).rgb) / 5.0;
		vec3 d = c * mix(vec3(1.0), m * line * gain, amount);
		d += b * smoothstep(0.35, 1.0, max(b.r, max(b.g, b.b))) * 0.30 * amount;
		vec2 q = UV - 0.5;
		d *= 1.0 - 0.18 * amount * smoothstep(0.16, 0.50, dot(q, q));
		vec2 e = abs(q) * game - (game * 0.5 - 5.0);
		d *= 1.0 - amount * smoothstep(4.0, 5.4, length(max(e, 0.0)));
		c = d;
	}
	COLOR = vec4(c, 1.0);
}
