shader_type spatial;
// Dirty fire on a sphere mesh (Fx.explosion, with Sooty Fire on): flames churning through soot, burning out into
// black smoke from the outside in. color.a = how much of it is left (1 to 0), as soft_glow's, so both fade the same way.
render_mode unshaded, cull_back, depth_draw_never, shadows_disabled, fog_disabled;

#include "res://assets/shaders/noise3.gdshaderinc"
#include "res://assets/shaders/ball_moves.gdshaderinc"
#include "res://assets/shaders/pixels.gdshaderinc"

uniform vec4 color : source_color = vec4(1.0, 0.6, 0.15, 1.0);   // the flames'
uniform vec4 soot : source_color = vec4(0.035, 0.028, 0.025, 1.0);
instance uniform float heat : hint_range(0.0, 2.0), instance_index(9) = 1.0;   // 1 = a fire, 0.3 = smoke with some left in it, 0 = only smoke
instance uniform float own : instance_index(10) = 0.0;                         // each one's own (any number)
uniform float radius = 0.5;                             // the mesh's own
uniform float grain : hint_range(0.5, 8.0) = 3.6;       // how many folds it has across
uniform float glow : hint_range(0.0, 8.0) = 1.7;
uniform float blend_near = 0.35;                        // fades where it meets a wall, over this share of its size
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;

varying vec3 at;
varying vec3 eye;
varying float world_r;
varying flat vec4 shown;   // its colour now, and how much of it is left
varying flat float size;   // how big it is now, as a share of its full size (EffectStage.add_ball)

void vertex() {
	VERTEX *= 1.35;
	size = max(ball_size(), 0.0001);
	shown = vec4(color.rgb * tint.rgb, color.a * tint.a * ball_left());
	at = VERTEX * size;
	eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	world_r = radius * length(MODEL_MATRIX[0].xyz) * size;
	bool inside = length(eye) < radius * 1.35 * size;
	if (inside) {                         // from outside you see its near side; from inside its far side: turned inside out
		at.x = -at.x;
	}
	VERTEX = at;
	POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * (MODEL_MATRIX * vec4(VERTEX, 1.0)));
	if (inside) {                         // (and walls nearer than its far side don't cut it off)
		POSITION.z = POSITION.w;
	}
}

void fragment() {
	float r = radius * 1.35 * size;
	float deep = length(eye) / r;
	bool inside = deep < 1.0;
	vec3 way = normalize(at - eye);
	if (pixel_look) {
		way = sight_in_pixels(way, VIEW_MATRIX * MODEL_MATRIX, clamp(world_r / 7.0, 0.012, 0.22));
	}
	float along = -dot(eye, way);
	vec3 q = eye + way * max(along, 0.0);            // the nearest spot to the middle along this line
	float off = length(q) / r;
	if (off >= 1.0) {
		discard;
	}
	float left = shown.a;
	// the skin of the ball you see here: its folds roll outward and up as it burns
	vec3 skin = (q - way * sqrt(max(1.0 - off * off, 0.0)) * r * (inside ? -0.6 : 0.75)) / r;
	float age = 1.0 - left;
	vec3 p = skin * grain * (1.15 - 0.45 * age) + vec3(own * 7.13, own * 3.71 - TIME * 0.9, own * 5.39);
	float warp = noise3(p * 0.9);
	float big = noise3(p + vec3(warp * 1.6, -warp, warp * 1.1));
	float mid = noise3(p * 2.3 + vec3(big * 1.8, own, -big));
	float fine = noise3(p * 5.1 - vec3(mid * 1.4));
	float ash = noise3(p * 11.0 + vec3(fine * 1.2));
	float folds = big * 0.44 + mid * 0.30 + fine * 0.17 + ash * 0.09;
	// solid in the middle, torn at the edge, eaten away as it goes
	float body = 1.0 - off;
	float a = smoothstep(0.0, 0.20, body * 1.25 + (folds - 0.62) * 0.75 - age * age * 0.55);
	a *= smoothstep(0.0, 0.35, left) ;
	// hot where the folds are open and toward the middle; what cools turns to soot
	float hot = heat * left * 1.05 + (body - 0.45) * 0.50 * heat + (0.50 - folds) * 3.2 * min(heat * 1.4, 1.0) - 0.62;
	hot = clamp(hot, 0.0, 1.0) * min(heat * 3.0, 1.0);
	vec3 deep_red = shown.rgb * vec3(0.50, 0.07, 0.02);
	vec3 pale = mix(shown.rgb, vec3(1.0, 0.80, 0.42), 0.65);
	vec3 fire = mix(deep_red, shown.rgb, smoothstep(0.12, 0.50, hot));
	fire = mix(fire, pale, smoothstep(0.62, 1.0, hot));
	float sky = (INV_VIEW_MATRIX * vec4(normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(skin, 0.0)).xyz), 0.0)).y;   // (its top side is lighter, its folds dark)
	vec3 c = soot.rgb * smoothstep(0.32, 0.82, folds) * (1.2 + 1.2 * sky) + soot.rgb * 0.10;
	c += shown.rgb * vec3(0.035, 0.006, 0.001) * heat * left * smoothstep(0.62, 0.40, folds);   // (lit from inside)
	c = mix(c, fire * (0.45 + glow * hot * hot), smoothstep(0.0, 0.30, hot));
	if (blend_near > 0.0) {
		vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth_tex, SCREEN_UV).r, 1.0);
		float front = inside ? (VIEW_MATRIX * MODEL_MATRIX * vec4(q, 1.0)).z + 0.5 * world_r : VERTEX.z;
		a *= clamp((front - v.z / v.w) / max(blend_near * world_r, 0.001), 0.0, 1.0);
	}
	if (inside) {                                     // (right in it, it stays faint: you still see the fight)
		a *= mix(0.2, 1.0, smoothstep(0.3, 1.0, deep));
	}
	if (pixel_look) {
		float most = max(c.r, max(c.g, max(c.b, 0.00001)));
		float lit = max(floor(sqrt(most) * 7.0 + 0.5), 1.0) / 7.0;   // (fewer shades, the same colour)
		c *= lit * lit / most;
		a = floor(a * 3.0 + 0.5) / 3.0;
	}
	ALBEDO = c;
	ALPHA *= a;
}
