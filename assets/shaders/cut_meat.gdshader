shader_type spatial;
// The inside of a dead body where your blade went through (DeadCut): skin, meat and its strands, bone in the middle. Hot at the edge right
// after the cut, as in a killing one (cut_face), then it's only meat. UV.x: 0 in the middle, 1 at the skin.
render_mode cull_disabled, specular_disabled;
#include "res://assets/shaders/noise3.gdshaderinc"
#include "res://assets/shaders/pixels.gdshaderinc"

uniform vec4 glow_color : source_color = vec4(1.0, 0.45, 0.1, 1.0);
uniform vec4 inside_color : source_color = vec4(0.22, 0.008, 0.01, 1.0);
uniform vec4 bone : source_color = vec4(0.62, 0.50, 0.34, 1.0);
uniform float bone_size = 0.17;
uniform float glow = 0.0;
uniform float width = 0.45;
instance uniform float floor_y = -100000.0;   // what's lower than this in the world isn't drawn (it sinks into the floor)

varying vec3 at;
varying float world_y;

void vertex() {
	at = VERTEX;
	world_y = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}

void fragment() {
	if (world_y < floor_y) {
		discard;
	}
	NORMAL = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	NORMAL *= dot(NORMAL, VIEW) < 0.0 ? -1.0 : 1.0;
	vec3 here = at;
	float out_at = UV.x;
	if (pixel_look) {   // (each pixel one colour: how far out it is, in small steps, a little uneven)
		here = pixel_middle(at, 48.0);
		out_at = clamp(floor(UV.x * 14.0 + (noise3(here * 61.0) - 0.5) * 1.4 + 0.5) / 14.0, 0.0, 1.0);
	}
	float r = out_at + (noise3(here * 17.0) - 0.5) * 0.10;
	float strands = noise3(here * 38.0) * 0.6 + noise3(here * 90.0) * 0.4;
	vec3 c = inside_color.rgb * mix(0.30, 1.5, strands) * mix(0.55, 1.15, noise3(here * 7.0));
	c = mix(c, vec3(0.36, 0.16, 0.11), smoothstep(0.045, 0.0, abs(noise3(here * 8.0 + 4.0) - 0.5)) * 0.55);   // (fat between the muscles)
	float in_bone = smoothstep(bone_size + 0.025, bone_size, r);
	float marrow = smoothstep(bone_size * 0.62, bone_size * 0.5, r);
	c = mix(c, mix(bone.rgb * mix(0.6, 1.0, strands), vec3(0.16, 0.01, 0.012), marrow), in_bone);
	c *= mix(1.0, 0.25, smoothstep(0.90, 1.0, out_at));   // (the skin's edge)
	if (pixel_look) {
		c = fewer_shades(c, 9.0);
	}
	ALBEDO = c;
	ROUGHNESS = 0.9;
	float rim = smoothstep(1.0 - width, 1.0, out_at);
	EMISSION = mix(glow_color.rgb, vec3(1.0), clamp(glow * 0.12, 0.0, 0.6) * rim) * rim * glow;
}
