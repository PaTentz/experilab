shader_type spatial;
// The clothes of the VOW that hang loose: her lace (its skirt, its train, its veil) and the tails of his coat. It sways with
// them and lies on the floor. Baked in: UV = metres on the cloth; colour r = how near its torn end, g = light that reaches it,
// b = how far it hangs (0 = sewn on, 1 = its end), a = how thickly it's embroidered.
render_mode cull_disabled, specular_schlick_ggx;

uniform vec4 colour : source_color = vec4(0.52, 0.47, 0.38, 1.0);
uniform vec4 colour_b : source_color = vec4(0.17, 0.12, 0.085, 1.0);   // rot, old stains
uniform vec4 end_colour : source_color = vec4(0.05, 0.035, 0.03, 1.0); // its torn ends
uniform bool lace = true;                                              // holes: a net with flowers in it
uniform float net : hint_range(5.0, 120.0) = 34.0;                     // meshes in a metre
uniform float flowers : hint_range(1.0, 30.0) = 5.2;                 // flowers in a metre
uniform float torn : hint_range(0.0, 1.0) = 0.5;
uniform float rim : hint_range(0.0, 2.0) = 0.25;
uniform vec3 rim_colour : source_color = vec3(0.75, 0.68, 0.60);
instance uniform float shift = 0.0;
instance uniform vec3 blow = vec3(0.0);        // how it's blown back as they go, their own space (1 = as far as it hangs)
instance uniform float ground = -1000.0;       // the floor, in its own space
instance uniform vec4 glow : source_color = vec4(0.0);   // what it glows in now (red: only dodge, light blue: open), alpha = how much

varying vec3 at;

float h(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float n2(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }

void vertex() {
	at = VERTEX;
	float hang = COLOR.b;
	float t = TIME * 1.3 + shift;
	float strong = min(length(blow), 1.6);
	vec3 p = VERTEX;
	p += blow * hang * hang * 0.9;
	p.x += hang * (sin(t * 1.1 + p.y * 3.1 + UV.x * 2.0) * 0.020 + sin(TIME * 9.0 + UV.x * 7.0 - hang * 6.0) * 0.045 * strong);
	p.z += hang * (cos(t * 0.9 + p.y * 2.3 + UV.x * 3.0) * 0.020 + sin(TIME * 8.0 + UV.x * 9.0 - hang * 7.0) * 0.045 * strong);
	if (p.y < ground) {
		p.y = ground + 0.010 + 0.012 * (0.5 + 0.5 * sin(UV.x * 21.0 + UV.y * 9.0));
	}
	VERTEX = p;
}

void fragment() {
	vec2 uv = UV + 17.0;
	float strips = abs(n2(vec2(uv.x * 7.0, uv.y * 0.9)) * 2.0 - 1.0) * 0.60 + n2(vec2(uv.x * 26.0, uv.y * 2.5 + 9.0)) * 0.28 + n2(uv * vec2(90.0, 50.0)) * 0.12;
	float end = COLOR.r * 1.22 - strips * smoothstep(0.0, 0.55, COLOR.r) * 0.95 * (0.5 + torn);
	float hole_ = smoothstep(0.80 - 0.10 * torn, 0.83 - 0.10 * torn, n2(uv * vec2(6.0, 3.6) + 4.0) + 0.12 * (n2(uv * 24.0) - 0.5)) * smoothstep(0.10, 0.45, COLOR.r + COLOR.b * 0.5);
	if (end > 0.50 || hole_ > 0.5) {
		discard;
	}
	float fray = max(smoothstep(0.30, 0.50, end), smoothstep(0.05, 0.5, hole_));
	float thick = 1.0;
	float high = 0.0;
	float through = 0.0;
	if (lace) {
		// the net: six-sided meshes; the flowers: closed cloth with a rim, in rows, thicker toward its hem
		vec2 q = uv * net * vec2(1.0, 0.577);
		vec2 a = fract(q) - 0.5, b = fract(q + 0.5) - 0.5;
		a.y *= 1.732; b.y *= 1.732;
		vec2 m = dot(a, a) < dot(b, b) ? a : b;
		m = abs(m);
		float cell = max(m.x, dot(m, vec2(0.5, 0.866)));               // (0 in the middle of a mesh, 0.5 on its threads)
		float far = smoothstep(0.20, 0.60, fwidth(q.x));
		float thread = mix(smoothstep(0.34, 0.42, cell), 0.52, far);
		vec2 fq = uv * flowers;
		fq.x += 0.5 * mod(floor(fq.y), 2.0);
		vec2 fi = floor(fq), fp = fract(fq) - 0.5;
		fp = (fp + (vec2(h(fi + 3.0), h(fi + 5.0)) - 0.5) * 0.42) * (0.95 + 1.1 * h(fi + 9.0));   // (none of them the same size, nor in line)
		float turn = h(fi) * 6.28, ang = atan(fp.y, fp.x) + turn, r = length(fp);
		float petals = 0.29 + 0.07 * cos(ang * 5.0) + 0.045 * cos(ang * 10.0 + 0.8);
		float vine = abs(fp.x + 0.16 * sin(fp.y * 6.28 + turn));
		float flower = smoothstep(0.02, -0.02, r - petals), rim_ = smoothstep(0.045, 0.0, abs(r - petals)), heart = smoothstep(0.09, 0.05, r);
		float worked = max(max(flower * (1.0 - 0.55 * smoothstep(0.10, 0.22, r) * (1.0 - rim_)), rim_), smoothstep(0.035, 0.012, vine));
		worked = max(worked, heart) * step(0.25, h(fi + 7.0) + COLOR.a) * step(0.02, COLOR.a);   // (none where alpha is 0: over her eyes)
		thick = max(thread * 0.9, worked);
		thick = max(thick, smoothstep(0.35, 0.95, COLOR.a));
		if (thick < 0.45 && glow.a < 0.5) {   // (lit up in one colour its net would only flicker: solid then)
			discard;
		}
		high = worked * 0.7 + thread * 0.3;
		through = far * (1.0 - clamp(max(worked, smoothstep(0.35, 0.95, COLOR.a)), 0.0, 1.0));   // (too far to see its holes: it's darker instead)
	}
	float big = n2(uv * 2.3), mid = n2(uv * 9.0 + 3.0), fine = n2(uv * 60.0);
	vec3 c = mix(colour.rgb, colour_b.rgb, clamp(smoothstep(0.40, 0.80, big * 0.55 + mid * 0.45) * 0.85 + COLOR.b * COLOR.b * 0.55, 0.0, 1.0));
	c = mix(c, end_colour.rgb, fray * 0.85) * (0.75 + 0.35 * fine) * (0.66 + 0.55 * high) * (1.0 - 0.5 * through);
	float light = mix(1.0, clamp(COLOR.g, 0.0, 1.0), FRONT_FACING ? 1.0 : 0.6);
	c *= mix(0.05, 1.0, light) * (FRONT_FACING ? 1.0 : 0.55);
	float height = high * 0.003 + mid * 0.004 + fine * 0.0008;
	vec3 dx = dFdx(VERTEX), dy = dFdy(VERTEX), r1 = cross(dy, NORMAL), r2 = cross(NORMAL, dx);
	float det = dot(dx, r1);
	vec3 g = sign(det) * (dFdx(height) * r1 + dFdy(height) * r2), n = normalize(abs(det) * NORMAL - g);
	NORMAL = mix(NORMAL, n, step(1e-12, abs(det)) * 0.8);
	ALBEDO = c;
	ROUGHNESS = 0.9;
	SPECULAR = 0.15;
	BACKLIGHT = colour.rgb * 0.45;
	float edge = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 3.0);
	EMISSION = mix(rim_colour * edge * rim * light, glow.rgb, glow.a);
	ALBEDO *= 1.0 - glow.a;
}
