shader_type canvas_item;
// CASTLE STONE beside the tower: big dark blocks and lit windows, one colour per game pixel, solid (no bricks of
// the backdrop show through). Fixed to the tower: it scrolls exactly with the walls.
uniform vec2 size = vec2(132.0, 320.0);   // this panel, in game pixels
uniform float scroll = 0.0;               // the tower's y at the top of the screen
uniform bool tower_on_right = true;       // the left panel has the tower on its right
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	vec2 p = floor(vec2(UV.x * size.x, UV.y * size.y + scroll));
	float d = tower_on_right ? size.x - 1.0 - p.x : p.x;   // distance from the tower's wall
	float row = floor(p.y / 24.0);
	float x = d + mod(row, 2.0) * 20.0;
	vec2 at = vec2(mod(x, 40.0), mod(p.y, 24.0));
	vec3 c = vec3(0.135, 0.10, 0.125) * (0.82 + 0.36 * hash(vec2(floor(x / 40.0), row)));
	if (hash(floor(vec2(d, mod(p.y, 1536.0)) / 2.0)) > 0.93) c *= 0.8;   // pits
	if (at.y < 1.0 || at.x < 1.0) c *= 1.35;                             // lit edge
	if (at.y > 21.0 || at.x > 38.0) c = vec3(0.045, 0.03, 0.05);         // mortar
	// a window every 168 px, some left out; 28 px from the far edge on the right, clear of the progress bar
	float n = floor(p.y / 168.0) + (tower_on_right ? 0.0 : 500.0);
	if (hash(vec2(n, 7.0)) > 0.35) {
		vec2 w = vec2(d - (tower_on_right ? 28.0 : 100.0), mod(p.y, 168.0) - 70.0);
		float r = w.y < 8.0 ? length(w - vec2(0.0, 8.0)) : abs(w.x);
		if (w.y < 31.0 && r < 8.0) {
			c = mix(vec3(0.95, 0.62, 0.22), vec3(0.62, 0.28, 0.12), clamp(w.y / 31.0, 0.0, 1.0));
			if (abs(w.x) < 1.0 || abs(w.y - 14.0) < 1.0) c = vec3(0.2, 0.12, 0.12);
		} else if (w.y < 34.0 && r < 11.0) {
			c = vec3(0.24, 0.17, 0.18);
		} else {
			c += vec3(0.16, 0.08, 0.02) * (1.0 - smoothstep(8.0, 46.0, length(w - vec2(0.0, 14.0))));
		}
	}
	c *= d < 2.0 ? 0.25 : mix(0.55, 1.0, smoothstep(2.0, 12.0, d));      // the wall's shadow
	COLOR = vec4(c, 1.0);
}
