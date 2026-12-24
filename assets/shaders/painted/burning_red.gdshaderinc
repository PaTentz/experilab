// Winding up what you can only dodge, a painted body burns red in its own drawing: its hide goes bright red, its dark lines stay dark, so you still see who
// it is and what it does. `own`: its picture there. `red_now`: 1 = as it holds, more = it flares up. `colour`: Only Dodge Color. (Both: AttackColors.)
void burn_red(vec3 own, float red_now, vec3 colour, inout vec3 albedo, inout float specular, inout float metallic, inout vec3 emission) {
	float pale = dot(own, vec3(0.3, 0.6, 0.1));
	float r = min(red_now, 1.0);
	albedo = mix(albedo, own * max(colour * 0.5, vec3(0.0, 0.02, 0.015)), r);
	specular *= 1.0 - 0.8 * r;
	metallic *= 1.0 - r;
	emission = mix(emission, max(colour, vec3(0.0, 0.022, 0.018)) * (0.05 + min(pow(pale, 0.6) * 1.25, 0.95)) * max(red_now, 1.0), r);
}
