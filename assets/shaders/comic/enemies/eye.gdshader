shader_type spatial;
render_mode unshaded;
uniform vec3 tint : source_color;
void fragment() { ALBEDO = tint; ROUGHNESS = 1.0; }
