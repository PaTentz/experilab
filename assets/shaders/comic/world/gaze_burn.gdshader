// Written by tools/comic/writer from res://assets/shaders/gaze_burn.gdshader: don't change it here. (made from: f2b51ee14cfcc04f556621c6e8988357)
shader_type spatial;
// Where a gaze burned a wall or a floor: white hot, then orange, then black, then gone. A patch each (Gaze).
// INSTANCE_CUSTOM: x = when it was burnt, y = its own number.
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never;

uniform sampler2D stone : repeat_enable, filter_linear_mipmap;
uniform vec4 hot : source_color = vec4(1.0, 0.80, 0.42, 1.0);
uniform vec4 deep : source_color = vec4(0.95, 0.17, 0.02, 1.0);
uniform vec4 black : source_color = vec4(0.012, 0.009, 0.008, 1.0);

instance uniform float now = 0.0;
instance uniform float stays = 3.0;     // seconds until it's gone
instance uniform float fade = 1.0;

varying float age;
varying float own;

void vertex() {
	age = (now - INSTANCE_CUSTOM.x) / max(stays, 0.01);
	own = INSTANCE_CUSTOM.y;
	if (age < 0.0 || age >= 1.0) {
		VERTEX = vec3(0.0);
	}
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float n = texture(stone, UV * 0.34 + own).r;
	float fine = texture(stone, UV * 0.9 + own * 1.7).g;
	float r = length(p) + (n - 0.5) * 0.75;
	float patch_ = step(r, 0.66);
	float warm = clamp(1.0 - age * 1.7, 0.0, 1.0);
	float glowing = step(1.12 - warm, (1.0 - r) * 0.8 + fine * 0.5);
	vec3 c = mix(vec3(0.80, 0.25, 0.015), vec3(1.0, 0.72, 0.22), step(0.62, warm + (fine - 0.5) * 0.5));
	ALBEDO = mix(vec3(0.0016, 0.0012, 0.0022), c, glowing);
	ALPHA = patch_ * step(age, 0.70 + 0.28 * own) * fade;
}
