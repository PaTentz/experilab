// Written by tools/comic/writer from res://assets/shaders/sky.gdshader: don't change it here. (made from: 57ecbdce2338fefacc83986f14b17383)
shader_type sky;
// EXPERILAB's one sky. Every place's sky is this shader with a SkyLook's numbers in it
// (Skies, the autoload, puts them in and moves them). The drawing itself is shared with the
// windows into other worlds (sky_common.gdshaderinc). Layers whose strength is 0 cost next
// to nothing (the branches go by uniforms, so the whole screen takes the same path).
//
// Cost on purpose: no loops, no raymarching. The marbled veins, the aurora and the cloud sea
// (the texture reads) are drawn at half resolution; the full pass adds the cheap sharp bits
// (gradient, stars, moon, the far skyline). The lighting pass (AT_CUBEMAP_PASS) gets the plain
// gradient only - the world isn't lit by the sky anyway (Skies sets a fixed ambient colour).
render_mode use_half_res_pass, disable_fog;

// The sky's drawing, shared: the sky itself (sky.gdshader) and the windows into other
// worlds (sky_window.gdshader, the hub's boss doors) both draw with it, so a world looks the
// same in both. A SkyLook's numbers go into these uniforms.
// A user that drives the clock itself defines SKY_OWN_CLOCK and `clock` before including.

// The gradient: below the horizon, at it, half-way up, straight up.
uniform vec3 below_color : source_color = vec3(0.0, 0.02, 0.015);
uniform vec3 horizon_color : source_color = vec3(0.0, 0.16, 0.12);
uniform vec3 mid_color : source_color = vec3(0.0, 0.06, 0.04);
uniform vec3 top_color : source_color = vec3(0.0, 0.01, 0.01);
uniform float horizon_glow = 1.0;       // how bright the band at the horizon is
uniform float bands = 0.0;              // toon steps in the gradient (0: smooth)

uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
#ifndef SKY_OWN_CLOCK
uniform float clock = 0.0;              // Skies advances it (its speed can change smoothly)
#endif
uniform vec2 seed = vec2(0.0);          // each visit: the veins and the skyline sit elsewhere

// The marbled veins (the signature look).
uniform float veins = 1.0;
uniform vec3 vein_a : source_color = vec3(0.5, 0.0, 0.16);
uniform vec3 vein_b : source_color = vec3(0.0, 1.0, 0.7);
uniform float vein_mix = 0.3;           // how much of vein_b (0: all vein_a)
uniform float vein_scale = 1.4;
uniform float vein_warp = 1.3;          // how much the marble swirls
uniform float vein_thin = 14.0;         // higher: thinner, sharper veins
uniform float vein_glow = 2.2;          // above 1 they bloom
uniform float vein_cover = 0.4;          // how much of the sky has veins (0: none, 1: all of it)
uniform float pulse = 0.0;              // a heartbeat in the veins (events, moods)

// Stars.
uniform float stars = 1.0;
uniform vec3 star_color : source_color = vec3(0.85, 1.0, 0.95);
uniform float star_density = 0.05;

// The moon: it sits where the sun light comes from (so the shadows fall from it).
uniform float moon = 1.0;
uniform vec3 moon_color : source_color = vec3(1.0, 0.25, 0.22);
uniform vec3 halo_color : source_color = vec3(0.6, 0.0, 0.1);
uniform float moon_size = 0.09;         // radius (radians)
uniform float moon_halo = 0.5;
uniform float moon_bright = 2.0;
uniform float eclipse = 0.0;            // 0: full, 1: black with a ring of light
uniform float corona = 0.0;             // tongues of light standing out of that ring (0: none)

// The far skyline: spires on the horizon, a few lit windows.
uniform float skyline = 1.0;
uniform vec3 skyline_color : source_color = vec3(0.0, 0.015, 0.012);
uniform vec3 window_color : source_color = vec3(0.0, 1.0, 0.7);
uniform float skyline_height = 0.07;

// The cloud sea below the horizon.
uniform float cloud_sea = 0.0;
uniform vec3 cloud_color : source_color = vec3(0.05, 0.12, 0.1);

// The aurora (curtains up high).
uniform float aurora = 0.0;
uniform vec3 aurora_color : source_color = vec3(0.0, 1.0, 0.7);

// The sky turning slowly round you (veins, stars, aurora, grid; not the moon: the light stays put).
uniform float turn = 0.0;               // turns per 1000 clock (0: still)

// A faint grid on the sky (the Proving Sky: it feels like practice).
uniform float grid = 0.0;
uniform vec3 grid_color : source_color = vec3(0.3, 0.9, 1.0);
uniform float grid_lines = 24.0;        // lines round the horizon (half as many up the sky)

// A flash (lightning in the veins).
uniform float flash = 0.0;
uniform vec3 flash_color : source_color = vec3(0.8, 1.0, 0.95);

// The colour draining out (you're low on health).
uniform float drain = 0.0;

float hash3(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.71, 0.113, 0.419));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float hash2(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

vec3 gradient(vec3 d) {
	float y = d.y;
	if (y < 0.0) {
		return mix(horizon_color, below_color, smoothstep(0.0, 0.25, -y));
	}
	float t = y + (textureLod(noise, vec2(atan(d.z, d.x) / TAU * 5.0, y * 1.2), 3.0).r - 0.5) * 0.16 + (textureLod(noise, vec2(atan(d.z, d.x) / TAU * 23.0, y * 5.0), 2.0).r - 0.5) * 0.03;
	t = max(floor(t * 9.0 + 0.5) / 9.0, 0.0);
	if (bands > 0.5) {
		t = floor(t * bands + 0.5) / bands;
	}
	vec3 c = mix(horizon_color * horizon_glow, mid_color, smoothstep(0.0, 0.35, t));
	return mix(c, top_color, smoothstep(0.3, 1.0, t));
}

// The expensive bits (half resolution): veins, aurora, cloud sea.
vec3 half_layers(vec3 d) {
	vec3 c = vec3(0.0);
	if (d.y > -0.02) {
		float up = smoothstep(-0.02, 0.25, d.y);
		if (veins > 0.001) {
			vec2 uv = d.xz / (d.y + 0.35) * vein_scale + seed;
			vec2 q = vec2(
				texture(noise, uv * 0.35 + vec2(clock * 0.011, 0.0)).r,
				texture(noise, uv * 0.35 + vec2(5.2, 1.3) - vec2(0.0, clock * 0.009)).r);
			float n = textureLod(noise, uv * vec2(0.20, 0.34) + (q - 0.5) * 0.35 * vein_warp + vec2(clock * 0.004), 2.5).r * 0.86 + textureLod(noise, uv * 0.9, 2.0).r * 0.14;
			// Most of the sky is dark: the veins only show where a big slow patch is (vein_cover).
			float patch = texture(noise, uv * 0.09 + vec2(-clock * 0.0015, clock * 0.001) + 0.37).r;
			float edge = mix(0.78, 0.3, vein_cover);   // (the noise sits round 0.5: rarely near 0 or 1)
			float cover = smoothstep(edge, edge + 0.15, patch);
			float ridge = 1.0 - abs(n - 0.5) * 2.0;
			float line = step(0.88, ridge) * step(0.12, cover) * 0.12;
			float haze = step(0.66, ridge) * 0.12 * step(0.05, cover);
			vec3 col = mix(vein_a, vein_b, step(0.67, q.x + (vein_mix - 0.3)));
			c += col * (line * vein_glow * (1.0 + pulse) + haze) * veins * up;
			c += flash_color * flash * (line * 3.0 + haze * 6.0) * up;
		}
		if (aurora > 0.001) {
			float a = atan(d.z, d.x) / TAU;
			float curtain = texture(noise, vec2(a * 2.0 + clock * 0.006, clock * 0.01 + d.y * 0.4)).r;
			float band = smoothstep(0.12, 0.35, d.y) * smoothstep(0.85, 0.45, d.y);
			c += aurora_color * pow(curtain, 4.0) * band * aurora * 3.0;
		}
	} else if (cloud_sea > 0.001) {
		vec2 uv = d.xz / (-d.y + 0.03) * 0.06 + seed * 0.3 + vec2(clock * 0.003, 0.0);
		float n = texture(noise, uv).r;
		float lit = step(0.50, n) * 0.45 + step(0.60, n) * 0.55;
		c += cloud_color * lit * cloud_sea * smoothstep(0.0, 0.08, -d.y);
	}
	return c;
}

vec3 turned(vec3 d) {
	float a = clock * turn * 0.00628318;
	float c = cos(a);
	float s = sin(a);
	return vec3(c * d.x - s * d.z, d.y, s * d.x + c * d.z);
}


// The sharp bits on top (full resolution): stars, grid, moon (toward md; moon_on: there is
// one), the far skyline; then the drain. d: the view direction, td: d turned (turn).
vec3 full_layers(vec3 c, vec3 d, vec3 td, vec3 md, bool moon_on) {
	// Stars: one in some cells of a grid on the sphere, twinkling.
	if (stars > 0.001 && d.y > 0.0) {
		vec3 p = td * 90.0;
		vec3 cell = floor(p);
		float h = hash3(cell + vec3(seed, 0.0) * 7.0);
		if (h > 1.0 - star_density) {
			vec3 at = cell + 0.25 + 0.5 * vec3(hash3(cell + 1.3), hash3(cell + 2.7), hash3(cell + 4.1));
			float r = length(p - at);
			float tw = 0.6 + 0.4 * sin(clock * (1.0 + h * 3.0) + h * 80.0);
			c += star_color * smoothstep(0.12, 0.0, r) * tw * stars * smoothstep(0.0, 0.2, d.y) * 1.5;
		}
	}
	// The grid: lines of longitude and latitude, fading to the horizon and the top.
	if (grid > 0.001 && d.y > 0.0) {
		float lon = (atan(td.z, td.x) / TAU + 0.5) * grid_lines;
		float lat = asin(clamp(d.y, 0.0, 1.0)) / (TAU * 0.25) * grid_lines * 0.5;
		float w = 0.02;   // (line width, in grid cells)
		float to_lon = abs(fract(lon + 0.5) - 0.5);   // (0 on a line)
		float to_lat = abs(fract(lat + 0.5) - 0.5);
		float lines = max(1.0 - to_lon / w, 1.0 - to_lat / w);
		lines = max(lines, 0.0);
		c += grid_color * lines * grid * smoothstep(0.0, 0.15, d.y) * smoothstep(1.0, 0.7, d.y);
	}
	// The moon.
	if (moon > 0.001 && moon_on) {
		float ang = acos(clamp(dot(d, md), -1.0, 1.0));
		vec3 right = normalize(cross(md, vec3(0.0, 1.0, 0.0001)));
		vec3 upv = cross(right, md);
		vec2 local = vec2(dot(d, right), dot(d, upv)) / moon_size;
		float disc = smoothstep(moon_size, moon_size * 0.96, ang);
		float crater = texture(noise, local * 0.3 + seed).r;
		vec3 face = moon_color * moon_bright * (crater > 0.55 ? 1.05 : crater > 0.42 ? 0.80 : 0.55);
		// The eclipse: a shadow disc slides over it, a ring of light stays.
		float shadow = smoothstep(1.0, 0.96, length(local - vec2(2.2 * (1.0 - eclipse), 0.0)));
		face = mix(face, vec3(0.0), shadow);
		float ring = smoothstep(moon_size * 0.2, 0.0, abs(ang - moon_size)) * eclipse;
		float st_o = exp(-ang / max(moon_halo * moon_size * 3.0, 0.001)) + (crater - 0.5) * 0.06;
		c += halo_color * (st_o > 0.40 ? 0.42 : st_o > 0.20 ? 0.22 : st_o > 0.08 ? 0.08 : 0.0) * moon * (1.0 - eclipse * 0.6);
		c = mix(c, face, disc * moon);
		c += moon_color * ring * moon * 4.0;
		if (corona > 0.001) {
			float away = ang / moon_size - 1.0;   // (0 at its edge, in its own size)
			vec2 round_it = normalize(local + vec2(1e-5));
			float tongue = texture(noise, round_it * 0.42 + vec2(0.0, clock * 0.0012) + seed).r;
			float fine = texture(noise, round_it * 1.9 - vec2(clock * 0.002, 0.0) + seed * 1.7).r;
			float reach = 0.25 + 3.6 * pow(smoothstep(0.38, 0.78, tongue), 1.6) + 0.5 * fine;
			float rays = exp(-max(away, 0.0) * 3.2 / reach) * (0.45 + 0.9 * fine) * smoothstep(-0.03, 0.02, away);
			c += moon_color * rays * corona * moon * eclipse;
		}
	}
	// The far skyline: blocky spires round the horizon, a few lit windows.
	if (skyline > 0.001 && d.y > -0.03 && d.y < skyline_height * 1.5) {
		float a = atan(d.z, d.x) / TAU + 0.5;
		float k = 180.0;
		float slot = floor(a * k);
		float h = hash2(vec2(slot, seed.x));
		float hh = h * h * h * skyline_height + 0.006;
		float wide = hash2(vec2(floor(a * k * 0.25), seed.y));   // some stretches stand empty
		hh *= step(0.35, wide);
		if (d.y < hh) {
			vec2 win = vec2(floor(a * k * 6.0), floor(d.y * 400.0));
			float lit = step(0.985, hash2(win + seed)) * step(0.004, hh - d.y);
			c = mix(c, skyline_color + window_color * lit * 1.5, skyline);
		}
	}
	c = mix(c, vec3(dot(c, vec3(0.3, 0.59, 0.11))), clamp(drain, 0.0, 1.0));
	return c;
}


void sky() {
	vec3 d = EYEDIR;
	vec3 td = turn != 0.0 ? turned(d) : d;   // (the moon keeps d: it's where the light is)
	if (AT_CUBEMAP_PASS) {   // the lighting's copy: plain and cheap
		COLOR = gradient(d);
	} else if (AT_HALF_RES_PASS) {
		COLOR = half_layers(td);
		ALPHA = 1.0;
	} else {
		COLOR = full_layers(gradient(d) + HALF_RES_COLOR.rgb, d, td, LIGHT0_DIRECTION, LIGHT0_ENABLED);
	}
}
