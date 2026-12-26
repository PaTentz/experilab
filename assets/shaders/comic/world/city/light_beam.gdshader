// Written by tools/comic/writer from res://assets/shaders/city/light_beam.gdshader: don't change it here. (made from: 40bf5c44c7cd3b42a46a2140a7caf96f)
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// A spotlight's beam (CitySpotlight): a cone of light along -Z, its origin at the lamp. The mesh is a pipe 1 m
// long and 1 m wide; its real size comes from here, so it can change while it moves. It thins out near your
// eyes and is gone while you're inside it: you only see the light on the ground then.

uniform vec4 tint : source_color = vec4(1.0, 0.62, 0.12, 1.0);
uniform float power = 0.55;
uniform float reach = 75.0;      // metres
uniform float lamp = 0.45;       // its radius at the lamp
uniform float wide = 5.5;        // and at the far end
uniform float end_power : hint_range(0.0, 1.0) = 0.0;     // what's left of it at the far end (0: fades out in the sky)
varying float down;
varying float outside;

void vertex() {
	down = clamp(0.5 - VERTEX.y, 0.0, 1.0);
	vec2 way = normalize(VERTEX.xz);
	VERTEX = vec3(way * mix(lamp, wide, down), -down * reach);
	NORMAL = normalize(vec3(way, (wide - lamp) / reach));
	vec3 you = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	float there = mix(lamp, wide, clamp(-you.z / reach, 0.0, 1.0));
	float beyond = max(max(you.z, -you.z - reach), 0.0);     // (past one of its ends)
	outside = smoothstep(there, there * 1.8 + 1.0, length(you.xy) + beyond);
}

void fragment() {
	float facing = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float along = mix(pow(1.0 - down, 1.6), 1.0, end_power) + 0.25 * exp(-down * 22.0);
	float st_e = facing > 0.72 ? 0.62 : facing > 0.34 ? 0.34 : 0.0;
	ALBEDO = tint.rgb * power * st_e * (floor(along * 5.0 + 0.6) / 5.0) * outside * smoothstep(1.0, 6.0, length(VERTEX));
}
