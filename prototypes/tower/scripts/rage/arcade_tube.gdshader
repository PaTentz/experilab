shader_type canvas_item;
// THE ARCADE SCREEN: a big curved tube behind glass, in a dark frame. Every row of the picture is a beam of light that gets fatter
// where it's bright; the light lands on little red, green and blue stripes; bright things bleed; the three colours don't quite meet
// near the edges; the frame catches the glow. From RITUAL LOOP (newgameproject, view/arcade.gdshader; owner, 2026-12-19). Here it
// reads the screen itself, and its small copies (mipmaps) are the glow. arcade_look.gd bends the pointer the same way (`bend`).
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform vec2 game = vec2(640.0, 360.0);
uniform float k = 2.0;        // screen pixels per game pixel
uniform float inset = 1.035;  // the frame: how much smaller than the window the tube is
uniform vec2 curve = vec2(0.034, 0.055);

vec2 bend(vec2 uv) {
	vec2 q = (uv * 2.0 - 1.0) * inset;
	q *= 1.0 + curve * q.yx * q.yx;
	return q * 0.5 + 0.5;
}

vec3 glow_of(vec2 at) {                          // a game pixel as light
	if (at.x < 0.0 || at.y < 0.0 || at.x >= game.x || at.y >= game.y) return vec3(0.0);
	vec3 c = textureLod(screen_tex, at / game, 0.0).rgb;
	return c * c;
}

vec3 soft(vec2 uv) {                          // the same picture, about 80 pixels wide
	return textureLod(screen_tex, uv, log2(game.x * k / 80.0)).rgb;
}

vec3 row(float x, float y) {                   // along one beam: soft between neighbours, not blurred
	float f = fract(x - 0.5), i = floor(x - 0.5);
	f = smoothstep(0.18, 0.82, f);
	return mix(glow_of(vec2(i + 0.5, y)), glow_of(vec2(i + 1.5, y)), f);
}

vec3 beams(vec2 p) {
	float y = floor(p.y - 0.5) + 0.5;
	vec3 o = vec3(0.0);
	float thin = k > 2.9 ? 1.0 : 0.55;          // with few screen pixels, thick dark lines would only shimmer
	for (int i = 0; i < 2; i++) {
		float r = y + float(i);
		vec3 c = row(p.x, r);
		float d = p.y - r;
		vec3 w = mix(vec3(0.30), vec3(0.41), sqrt(c));           // brighter: fatter (more than this and thin dark letters on paper fill up)
		w = mix(vec3(0.52), w, thin);
		o += c * exp(-d * d / (2.0 * w * w)) * mix(1.0, 1.18, thin);
	}
	return o;
}

void fragment() {
	vec2 uv = bend(UV), q = uv * 2.0 - 1.0;
	vec2 e = abs(q) - 1.0 + 0.055;                                              // rounded corners of the tube
	float r = length(max(e, 0.0)) - 0.055 + min(max(e.x, e.y), 0.0);
	float px = 2.0 / (game.y * k);
	float tube = 1.0 - smoothstep(-px, px, r);
	vec2 p = uv * game;
	float off = dot(q, q) * 0.16 + 0.05;                                        // the colours part a little towards the edges
	vec3 c = beams(p);
	c.r = mix(c.r, beams(p + q * off * 1.6).r, 0.85);
	c.b = mix(c.b, beams(p - q * off * 1.6).b, 0.85);
	// the stripes of phosphor
	vec2 at = floor(UV * game * k);
	vec3 m = vec3(1.0);
	if (k > 2.9) {
		float x = mod(at.x, 3.0);
		m = x < 0.5 ? vec3(1.0, 0.48, 0.48) : (x < 1.5 ? vec3(0.48, 1.0, 0.48) : vec3(0.48, 0.48, 1.0));
		m *= mod(at.y + 3.0 * mod(floor(at.x / 3.0), 2.0), 6.0) < 1.0 ? 0.72 : 1.0;                // and the little bridges between them
		m *= 1.55;
	} else if (k > 1.4) {
		m = mod(at.x, 2.0) < 0.5 ? vec3(1.12, 0.84, 1.12) : vec3(0.84, 1.12, 0.84);
	}
	c *= mix(m, vec3(1.12), clamp(max(c.r, max(c.g, c.b)) * 0.45, 0.0, 0.45));   // the brightest light drowns the stripes
	// light that bleeds through the glass
	vec3 b = vec3(0.0);
	for (int i = 0; i < 4; i++) {               // (Ritual Loop looks at 16 spots; 4 softer ones look the same and cost a quarter less)
		float a = float(i) * 1.5708 + 0.7854;
		b += textureLod(screen_tex, clamp(uv + vec2(cos(a), sin(a) * 1.7) * 0.030, 0.0, 1.0), log2(game.x * k / 80.0) + 1.0).rgb;
	}
	b /= 4.0;
	float lit = max(b.r, max(b.g, b.b));
	float paper = 1.0 - 0.92 * smoothstep(0.42, 0.72, dot(b, vec3(0.30, 0.59, 0.11)));     // a whole bright page doesn't glow: dark letters on it must stay dark
	c += (b * b * 0.24 + b * smoothstep(0.32, 0.95, lit) * 0.24) * paper;
	c *= 1.28;
	c *= 1.0 - 0.42 * smoothstep(0.55, 1.75, dot(q, q));                        // darker towards the edges
	c *= 1.0 + 0.012 * sin(TIME * 61.0) + 0.035 * exp(-pow((fract(uv.y * 0.8 - TIME * 0.11) - 0.5) * 9.0, 2.0));
	c = sqrt(max(c, 0.0));
	c += vec3(0.006, 0.007, 0.010) * tube;                                      // the glass is never quite black
	float shine = smoothstep(0.10, 0.0, abs(q.x * 0.55 + q.y + 1.12 - 0.10 * q.x * q.x)) * smoothstep(1.1, 0.1, abs(q.x + 0.25));
	c += vec3(0.75, 0.85, 1.0) * shine * 0.030;
	// the frame, catching the light of what's next to it
	vec2 near = clamp(uv, vec2(0.02), vec2(0.98));
	vec3 g = soft(mix(near, vec2(0.5), 0.06));
	float depth = clamp(r * 11.0, 0.0, 1.0);
	vec3 frame = vec3(0.030, 0.028, 0.032) * (1.0 - 0.4 * UV.y) + g * g * 0.55 * exp(-depth * 4.2);
	frame *= smoothstep(0.0, 0.10, depth) * 0.75 + 0.25;
	COLOR = vec4(mix(frame, c, tube), 1.0);
}
