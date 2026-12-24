// A body in pictures painted for it: each piece is seen from up to six sides, and each side has its own part of the sheet
// (tools/painted/blade.js and meat.js paint them, materials.js writes down where each one is). Its shape and the light on it are the game's own.
#include "res://assets/shaders/painted/painted.gdshaderinc"
#include "res://assets/shaders/painted/burning_red.gdshaderinc"

uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D wounds : hint_default_black, filter_linear_mipmap_anisotropic, repeat_disable;   // what you did to it (Wounds)
uniform vec4 view_at[6];         // the sides on the sheet: where this piece's middle is (x, y), how many dots of it are really the body (z)...
uniform vec4 view_box[6];        // ...and where that side begins and ends
uniform vec4 middle;             // the piece's middle, and how thick it is
uniform int along;               // 0: it stands or hangs, 1: it reaches forward, 2: a blade, 3: any shape (each spot from the side it looks to)
uniform float a_metre = 64.0;    // dots a metre
uniform float bright : hint_range(0.0, 2.0) = 0.5;
instance uniform float calm = 1.0;   // less: a red light lies over it, and what's under that goes dark, or pale hide would turn it pink (FighterFeel)
instance uniform float red = 0.0;    // it burns red in its own drawing instead (burning_red.gdshaderinc)...
instance uniform vec3 red_colour = vec3(1.0, 0.0, 0.0);   // ... in this colour

varying vec3 at;
varying vec3 way;

void vertex() {
	at = VERTEX;
	way = NORMAL;
}

// Where this spot is on the sheet, and how that changes from one dot of the screen to the next. (Wounds.spot_of chooses the side the same way.)
void on_sheet(vec3 ax, vec3 ay, out vec2 uv, out vec2 ux, out vec2 uy) {
	int side;
	vec2 p, px, py;
	if (along == 0) {
		vec2 d = (at.xz - middle.xy) / middle.zw;
		if (normalize(way).y > 0.8) { side = 4; p = at.xz; px = ax.xz; py = ay.xz; }
		else if (abs(d.x) > abs(d.y)) { side = d.x < 0.0 ? 2 : 3; p = at.zy; px = ax.zy; py = ay.zy; }
		else { side = d.y < 0.0 ? 0 : 1; p = at.xy; px = ax.xy; py = ay.xy; }
	} else if (along == 3) {
		vec3 n = abs(way);
		if (n.y > max(n.x, n.z)) { side = way.y > 0.0 ? 4 : 5; p = at.xz; px = ax.xz; py = ay.xz; }
		else if (n.x > n.z) { side = way.x < 0.0 ? 2 : 3; p = at.zy; px = ax.zy; py = ay.zy; }
		else { side = way.z < 0.0 ? 0 : 1; p = at.xy; px = ax.xy; py = ay.xy; }
	} else {
		vec2 d = (at.xy - middle.xy) / middle.zw;
		if (along == 1 && abs(d.y) > abs(d.x)) { side = d.y > 0.0 ? 0 : 1; p = at.zx; px = ax.zx; py = ay.zx; }
		else { side = (along == 2 ? 0 : 2) + (d.x < 0.0 ? 0 : 1); p = at.zy; px = ax.zy; py = ay.zy; }
	}
	vec2 size = vec2(textureSize(picture, 0)), k = vec2(a_metre, -a_metre);
	vec2 spot = clamp(view_at[side].xy + p * k, view_box[side].xy + 0.5, view_box[side].zw - 0.5);
	uv = sharp(spot, (abs(px) + abs(py)) * a_metre) / size;
	ux = px * k / size;
	uy = py * k / size;
}

// A wound on pale hide full of black stitches: dark red flesh round a black slit, or nobody sees it's a wound.
vec3 wounded(vec3 c, float w) {
	c = mix(c, c * vec3(0.035, 0.015, 0.018) + vec3(0.0950, 0.0036, 0.0050), clamp(w * 4.0, 0.0, 1.0));
	return mix(c, vec3(0.0100, 0.0012, 0.0015), clamp(w * 4.0 - 1.6, 0.0, 1.0));
}
