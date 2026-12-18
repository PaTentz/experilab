shader_type spatial;
// The building that's a mouth: gums, two rows of teeth, and in the holes somebody at work with a hammer.
// Its roof is the tongue.
#include "res://assets/shaders/city/city.gdshaderinc"

uniform vec4 gum : source_color = vec4(0.42, 0.055, 0.10, 1.0);
uniform vec4 gum_dark : source_color = vec4(0.14, 0.010, 0.030, 1.0);
uniform vec4 ivory : source_color = vec4(0.66, 0.57, 0.36, 1.0);
uniform vec4 stain : source_color = vec4(0.26, 0.15, 0.03, 1.0);
uniform float brightness : hint_range(0.0, 4.0) = 1.2;

const float WIDE = 2.0;   // one tooth, metres

float bite_line(float x, float side) {
	return 7.2 + 0.25 * sin(x * 0.55 + side * 2.0);
}

// How deep inside a tooth (metres, below 0 = inside); id = which one (y: 0 lower, 1 upper, + 4 a side).
float tooth(vec2 p, float side, out vec2 id) {
	float bite = bite_line(p.x, side);
	float row = step(bite, p.y);
	float x = p.x + (1.0 - row) * 0.8 + side * 0.37;
	id = vec2(floor(x / WIDE), row + side * 4.0);
	float a = h1(id + 3.0);
	float q = (fract(x / WIDE) - 0.5) * WIDE;
	float open = 0.10 + 0.07 * sin(TIME * 0.9 + side) + 0.25 * a;
	float from = row > 0.5 ? bite + open : 3.4 - 0.5 * a;
	float to = row > 0.5 ? 11.4 + 0.6 * a : bite - open;
	float narrow = 0.10 * (row > 0.5 ? smoothstep(from, to, p.y) : 1.0 - smoothstep(from, to, p.y));
	return sd_box(vec2(q, p.y - (from + to) * 0.5), vec2(0.95 - narrow, (to - from) * 0.5), 0.42);
}

float flesh(vec2 p) {
	return fbm(p * vec2(0.9, 0.45) + vec2(0.0, 0.10 * sin(TIME * 0.8 + p.x * 0.3)));
}

float high(vec2 p, float side) {
	vec2 id;
	float d = tooth(p, side, id);
	return d < 0.0 ? 0.28 + 0.20 * smoothstep(0.0, 0.55, -d) : 0.30 * flesh(p) + 0.10 * (1.0 - smoothstep(0.0, 0.5, d));
}

float tongue(vec2 p) {
	float groove = abs(p.x + 0.35 * sin(p.y * 0.4));
	vec2 o = (h2(floor(p / 0.45)) - 0.5) * 0.35;
	float bud = (1.0 - smoothstep(0.05, 0.34, length(fract(p / 0.45) - 0.5 - o))) * 0.035;
	return bud * smoothstep(0.3, 1.2, groove) + 0.22 * smoothstep(0.0, 1.1, groove) + 0.18 * n2(p * 0.8 + vec2(0.0, 0.15 * sin(TIME * 0.7)));
}

void fragment() {
	vec2 p = UV;
	float side = floor(COLOR.g * 10.0 + 0.5);
	float px = max(length(dFdx(p)), length(dFdy(p))) * 0.75;
	float e = max(px, 0.03);
	vec3 shine = vec3(0.0);
	vec3 c;
	float rough;
	float metal = 0.0;
	if (side > 3.5) {
		float edge = min(UV2.x, UV2.y) * 0.5 - max(abs(p.x), abs(p.y));
		float h = tongue(p);
		NORMAL = tilted(NORMAL, TANGENT, BINORMAL, h, tongue(p + vec2(e, 0.0)), tongue(p + vec2(0.0, e)), e);
		c = mix(gum_dark.rgb * 1.3, gum.rgb * vec3(1.0, 1.3, 1.3), smoothstep(0.05, 0.40, h)) * (0.6 + 0.6 * fbm(p * 1.3));
		c = mix(c, vec3(0.50, 0.46, 0.28), smoothstep(0.55, 0.80, fbm(p * 0.6 + 5.0)) * 0.35);
		rough = 0.55;
		float along = abs(p.x) > abs(p.y) ? p.y : p.x;   // a rim of teeth
		float rim = in_it(sd_box(vec2((fract(along / 0.8) - 0.5) * 0.8, edge - 0.35), vec2(0.37, 0.36), 0.14), px);
		c = mix(c, gum_dark.rgb, in_it(edge - 0.70, px));
		c = mix(c, ivory.rgb * (0.7 + 0.4 * h1(vec2(floor(along / 0.8), 2.0))), rim);
		shine = ivory.rgb * rim * 0.16;
	} else {
		vec2 id;
		float d = tooth(p, side, id);
		float row = id.y - side * 4.0;
		float a = h1(id + 3.0);
		float b = h1(id + 17.0);
		float inside = in_it(d, px);
		NORMAL = tilted(NORMAL, TANGENT, BINORMAL, high(p, side), high(p + vec2(e, 0.0), side), high(p + vec2(0.0, e), side), e);
		vec3 meat = mix(gum_dark.rgb, gum.rgb, smoothstep(0.25, 0.75, flesh(p)));
		float vein = (1.0 - smoothstep(0.0, 0.05, abs(n2(p * vec2(1.1, 0.6) + 3.0 * n2(p * 0.4)) - 0.5))) * 0.5;
		meat = mix(meat, vec3(0.20, 0.02, 0.10), vein);
		meat *= smoothstep(0.0, 0.35, d) * 0.6 + 0.4;
		float into_mouth = 1.0 - smoothstep(0.10, 0.55, abs(p.y - bite_line(p.x, side)));
		meat = mix(meat, vec3(0.01, 0.0, 0.0), into_mouth);
		shine = vec3(0.35, 0.85, 0.08) * into_mouth * (1.0 - inside) * 0.22 * brightness;
		vec3 bone = ivory.rgb * (0.65 + 0.5 * fbm(p * vec2(3.0, 0.7) + id * 5.0));
		float root = row > 0.5 ? smoothstep(9.2, 11.6, p.y) : 1.0 - smoothstep(3.2, 5.2, p.y);
		bone = mix(bone, stain.rgb, clamp(root * 0.85 + 0.6 * smoothstep(0.55, 0.75, fbm(p * 1.2 + a * 30.0)), 0.0, 0.9));
		bone *= 0.45 + 0.55 * smoothstep(0.0, 0.30, -d);
		rough = mix(0.60, 0.50, inside);
		bool gold = b > 0.90;
		if (gold) {
			bone = vec3(0.80, 0.42, 0.06) * (0.5 + 0.5 * smoothstep(0.0, 0.3, -d));
			metal = 0.8 * inside;
		}
		c = mix(meat, bone, inside);
		if (a > 0.45 && !gold) {   // a hole, and who's working in it
			vec2 q = p - vec2((id.x + 0.5) * WIDE - (1.0 - row) * 0.8 - side * 0.37, row > 0.5 ? 9.0 + b : 4.9 + 0.8 * b);
			float hole = length(q * vec2(1.0, 0.85)) - 0.46 - 0.22 * n2(q * 2.2 + a * 20.0) - 0.08 * n2(q * 7.0);
			c = mix(c, stain.rgb * 0.35, (1.0 - smoothstep(0.0, 0.35, hole)) * 0.9);
			float o = in_it(hole, px);
			vec3 bulb = a > 0.75 ? vec3(1.0, 0.46, 0.10) : vec3(0.06, 0.85, 0.50);
			float who = somebody((q - vec2(0.05, -0.52)) / 0.98, b < 0.45 ? 0.78 : fract(b * 9.0), TIME) * 0.98;
			vec3 room = bulb * brightness * (0.35 + 0.75 * exp(-length(q - vec2(0.0, 0.35)) * 1.6)) * (1.0 - 0.92 * in_it(who, max(px, 0.02)));
			shine = mix(shine, room, o);
			c = mix(c, vec3(0.0), o);
		}
		if (side < 0.5 || side > 2.5) {   // braces, on two sides
			vec2 q = vec2((fract((p.x + side * 0.37) / WIDE) - 0.5) * WIDE, p.y - 9.2);
			float wire = abs(q.y - 0.12 * sin(p.x * 1.5)) - 0.045;
			float m = in_it(min(wire, sd_box(q, vec2(0.24, 0.24), 0.05)), px);
			c = mix(c, vec3(0.30, 0.32, 0.33), m);
			metal = mix(metal, 0.7, m);
			shine *= 1.0 - m;
			shine += vec3(0.05, 0.85, 0.55) * in_it(length(q) - 0.085, px) * 1.2;
		}
	}
	ALBEDO = c;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = 0.22;
	EMISSION = shine;
}
