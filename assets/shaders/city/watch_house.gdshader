shader_type spatial;
// The neighbourhood watch: a building with eyes where others have windows. They follow whoever looks at them.
// Its roof is one big one.
#include "res://assets/shaders/city/city.gdshaderinc"

uniform vec4 hide : source_color = vec4(0.085, 0.145, 0.120, 1.0);
uniform vec4 lid : source_color = vec4(0.17, 0.215, 0.125, 1.0);
uniform vec4 ball : source_color = vec4(0.50, 0.45, 0.30, 1.0);
uniform vec4 lamp : source_color = vec4(0.50, 0.85, 0.08, 1.0);
uniform float brightness : hint_range(0.0, 4.0) = 1.0;

const vec3 IRIS[4] = {vec3(1.0, 0.46, 0.03), vec3(0.04, 0.75, 0.55), vec3(0.42, 0.80, 0.05), vec3(0.06, 0.42, 0.85)};

// One eye. q = from its middle, r = how big, to_you = which way you are from it (along the wall), a = which one.
// Gives how deep inside the lids; color and light through `c` and `shine`.
float eye(vec2 q, float r, vec2 to_you, float a, float px, inout vec3 c, inout vec3 shine) {
	float t = TIME * (0.25 + 0.2 * a) + a * 90.0;
	float blink = smoothstep(0.955, 0.985, sin(t) * 0.5 + 0.5);
	float sleepy = 0.55 + 0.35 * fract(a * 13.0);
	float open = r * mix(sleepy, 0.02, blink);
	float lids = abs(q.y) - open * (1.0 - pow(min(abs(q.x) / r, 1.0), 2.0));
	lids = max(lids * 0.8, abs(q.x) - r);
	float crease = abs(lids - 0.10 * r) - 0.030 * r;
	c = mix(c, lid.rgb * (0.7 + 0.5 * fbm(q * 4.0 + a * 20.0)), in_it(lids - 0.30 * r, px * 2.0));
	c *= 1.0 - 0.6 * in_it(crease, px);
	float in_eye = in_it(lids, px);
	vec2 at = to_you * r * 0.42;
	float d = length((q - at) * (1.0 + 0.25 * length(to_you)));
	vec3 iris = IRIS[int(fract(a * 5.7) * 3.99)];
	float ray = 0.65 + 0.5 * n2(vec2(atan(q.y - at.y, q.x - at.x) * 7.0, a * 30.0));
	float wide = r * 0.46;
	vec3 look = ball.rgb * (0.55 + 0.45 * smoothstep(r, 0.0, length(q)));
	float vein = 1.0 - smoothstep(0.0, 0.06, abs(n2(q * 3.5 / r + a * 50.0) - 0.5));
	look = mix(look, vec3(0.30, 0.10, 0.05), vein * 0.5 * smoothstep(0.35, 1.0, length(q) / r));
	float in_iris = in_it(d - wide, px);
	look = mix(look, iris * 0.35 * ray, in_iris);
	vec2 slit = (q - at) / vec2(fract(a * 3.1) > 0.5 ? 0.16 : 0.42, fract(a * 3.1) > 0.5 ? 0.85 : 0.42);
	float pupil = in_it((length(slit) - wide) * 0.4, px);
	look = mix(look, vec3(0.004), pupil);
	look *= 0.45 + 0.55 * smoothstep(0.0, 0.25 * r, -lids);
	c = mix(c, look, in_eye);
	shine = mix(shine, (iris * ray * in_iris * (1.0 - pupil) * 0.85 * smoothstep(0.1, 1.0, d / wide) + look * 0.10) * brightness, in_eye);
	return lids;
}

void fragment() {
	vec2 p = UV;
	float side = floor(COLOR.g * 10.0 + 0.5);
	float px = max(length(dFdx(p)), length(dFdy(p))) * 0.75;
	float e = max(px, 0.03);
	float bump = fbm(p * 2.6 + side * 7.0);
	vec3 c = hide.rgb * (0.45 + 1.0 * bump);
	vec3 shine = vec3(0.0);
	float lids;
	if (side > 3.5) {
		vec3 d = -normalize(VERTEX - TANGENT * p.x - BINORMAL * p.y);
		lids = eye(p, 6.6, vec2(dot(d, TANGENT), dot(d, BINORMAL)), 0.22, px, c, shine);
		shine *= 0.55;
		float edge = min(UV2.x, UV2.y) * 0.5 - max(abs(p.x), abs(p.y));
		shine += lamp.rgb * in_it(abs(edge - 0.10) - 0.045, px) * 1.1;
	} else {
		float row = floor((p.y - 0.4) / 2.2);
		float x = p.x / 2.6 + 0.5 * mod(row, 2.0);
		vec2 id = vec2(floor(x), row);
		float a = h1(id + side * 17.0 + 4.0);
		vec2 q = vec2((fract(x) - 0.5) * 2.6, p.y - 0.4 - (row + 0.5) * 2.2);
		float r = 0.62 + 0.48 * fract(a * 9.0);
		vec2 off = (h2(id + side * 5.0) - 0.5) * vec2(0.3, 0.15);
		vec3 mid = VERTEX - TANGENT * (q.x - off.x) - BINORMAL * (q.y - off.y);
		vec3 d = -normalize(mid);
		float from = p.x - q.x;
		if (abs(from) < 6.9 && row >= 0.0 && row < 5.0) {
			lids = eye(q - off, r, vec2(dot(d, TANGENT), dot(d, BINORMAL)), a, px, c, shine);
		} else {
			lids = 1.0;
		}
		// warts and hairs between them
		float wart = length((fract(p / 0.9) - 0.5) * 0.9 - (h2(floor(p / 0.9)) - 0.5) * 0.5) - 0.10 * h1(floor(p / 0.9) + 8.0);
		c = mix(c, lid.rgb * 0.8, in_it(wart, px + 0.02) * step(0.45 * r, lids));
		c *= 0.6 + 0.4 * smoothstep(0.0, 1.5, p.y);
		shine += lamp.rgb * in_it(abs(UV2.y - p.y - 0.10) - 0.045, px) * 0.9;
	}
	float rough_skin = 0.22 * step(0.0, lids);
	NORMAL = tilted(NORMAL, TANGENT, BINORMAL, bump * rough_skin, fbm((p + vec2(e, 0.0)) * 2.6 + side * 7.0) * rough_skin, fbm((p + vec2(0.0, e)) * 2.6 + side * 7.0) * rough_skin, e);
	ALBEDO = c;
	ROUGHNESS = 0.62;
	SPECULAR = 0.2;
	EMISSION = shine;
}
