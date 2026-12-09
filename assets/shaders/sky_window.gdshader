shader_type spatial;
// A window into another world: a surface (a hub's boss door) that shows that world's sky as
// if you looked through it, from where you stand. The same drawing as the sky itself
// (sky_common.gdshaderinc), all in one pass; it costs only the window's own pixels.
// SkyWindow fills in the world's numbers; the moon sits where moon_dir points (the window's own space).
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;

#define SKY_OWN_CLOCK
uniform float speed = 1.0;              // the world's speed (its sky drifts at its own pace)
#define clock (TIME * speed)
#include "res://assets/shaders/sky_common.gdshaderinc"

uniform vec3 moon_dir = vec3(0.0, 0.2, -1.0);   // in the window's own space (it turns with the window)
uniform vec3 rim_color : source_color = vec3(0.7, 0.45, 1.0);   // a thin glow round the edge (the door's colour)
uniform float rim = 0.5;
uniform float brightness = 1.0;         // the whole window (it can fade in and out)
uniform float tilt = 0.45;              // the view through it leans up (you see that world's sky, not only its horizon)

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 d = normalize(normalize(world_pos - CAMERA_POSITION_WORLD) + vec3(0.0, tilt, 0.0));
	vec3 td = turn != 0.0 ? turned(d) : d;
	vec3 c = full_layers(gradient(d) + half_layers(td), d, td, normalize((MODEL_MATRIX * vec4(moon_dir, 0.0)).xyz), true);
	vec2 e = min(UV, 1.0 - UV);
	float edge = min(e.x * 1.4, e.y);   // (0 at the frame)
	c += rim_color * rim * (smoothstep(0.035, 0.0, edge) + 0.12 * smoothstep(0.15, 0.0, edge));
	ALBEDO = c * brightness;
}
