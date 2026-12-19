shader_type canvas_item;

// The sky shader, in two layers:
//   1. a dark BRICK WALL backdrop (running-bond masonry, black mortar) tinted
//      by sky_color — the tower's wall, nearly static, always visible;
//   2. dark CLOUDS drifting ON TOP of the wall, semi-transparent
//      (cloud_opacity), wandering in slow random circles.
// Exposed parameters so you can tweak the disaster in the Inspector
uniform vec4 sky_color : source_color = vec4(0.80, 0.18, 0.24, 1.0);
uniform vec4 cloud_color : source_color = vec4(0.26, 0.13, 0.20, 1.0);
uniform float cloud_scale = 8.0;       // How zoomed in the clouds are
uniform float cloud_density = 0.55;     // 0.0 is clear sky, 1.0 is overcast
uniform float cloud_fluffiness = 0.25; // 0.0 is sharp pixels, 1.0 is super blurry
uniform float cloud_opacity = 0.95;    // how see-through the clouds are — the wall shows through
uniform float cloud_hstretch = 0.4;    // horizontal squash of the cloud noise: BELOW 1
                                        // stretches the clouds WIDE, above 1 makes them tall
uniform float sky_opacity = 1.0;       // 1.0 = the brick wall is drawn; 0.0 = ONLY the clouds
                                        // (the in-game cloud layer uses 0 so the wall layer
                                        //  behind it shows through)
uniform vec2 fill = vec2(1.0);          // how many 180x320 screens the rect covers: a wide one gets MORE
                                        // bricks and clouds, not stretched ones (1 = the phone picture)
uniform float wind_offset = 0.0;        // horizontal cloud drift, accumulated on the CPU
uniform float lightning = 0.0;          // storm flash 0..1 — lights the cloud shapes from within

// Random math function to generate static
vec2 random(vec2 uv) {
    uv = vec2(dot(uv, vec2(127.1,311.7)), dot(uv, vec2(269.5,183.3)));
    return -1.0 + 2.0 * fract(sin(uv) * 43758.5453123);
}

// 2D Noise function (turns static into smooth bumps)
float noise(vec2 uv) {
    vec2 i = floor(uv);
    vec2 f = fract(uv);
    vec2 u = f * f * (3.0 - 2.0 * f);
    
    return mix(
        mix(dot(random(i + vec2(0.0,0.0)), f - vec2(0.0,0.0)),
            dot(random(i + vec2(1.0,0.0)), f - vec2(1.0,0.0)), u.x),
        mix(dot(random(i + vec2(0.0,1.0)), f - vec2(0.0,1.0)),
            dot(random(i + vec2(1.0,1.0)), f - vec2(1.0,1.0)), u.x), u.y);
}

// Fractal Brownian Motion (stacks multiple noise layers to make them fluffy)
float fbm(vec2 uv) {
    float value = 0.0;
    float amplitude = 0.5;
    float frequency = 1.0;
    // Layering the noise 5 times
    for (int i = 0; i < 5; i++) {
        value += amplitude * noise(uv * frequency);
        uv *= 2.0;
        amplitude *= 0.5;
    }
    return value;
}

void fragment() {
    vec2 uv = (UV - 0.5) * fill + 0.5;   // from the middle, so zooming grows out of it
    // 1. THE BRICK WALL: dark tower masonry in running bond — staggered
    //    bricks, a tone per brick, black mortar seams, a hint of top-lit
    //    face and large grime blotches. FULLY STATIC — the clouds do the
    //    moving, the wall never budges.
    vec2 b = uv * vec2(8.0, 28.0);
    float row = floor(b.y);
    float shift = mod(row, 2.0) * 0.5;   // running bond: odd rows offset
    float col = floor(b.x + shift);
    vec2 f = vec2(fract(b.x + shift), fract(b.y));
    // Per-brick tone (classic sine hash).
    float tone = fract(sin(row * 12.9898 + col * 78.233) * 43758.5453);
    // Black mortar seams between the bricks.
    float mx = min(f.x, 1.0 - f.x);
    float my = min(f.y, 1.0 - f.y);
    float mortar = min(smoothstep(0.0, 0.12, mx), smoothstep(0.0, 0.20, my));
    // Face shading: per-brick tone, slightly darker toward each brick's bottom.
    float face = (0.62 + 0.38 * tone) * (0.80 + 0.20 * f.y);
    // Grime: large, slow blotches for depth.
    float grime = fbm(vec2(b.x * 0.5, b.y * 0.22)) * 0.5 + 0.5;
    face *= 0.72 + 0.28 * grime;
    // Assemble: a dark, bloody wall with black seams.
    float shade = face * mortar * 0.58;

    vec3 rock = sky_color.rgb * shade;

    // 2. THE CLOUDS, on top: no fixed scroll — they WANDER slowly in lazy,
    // random circles (two smooth noise streams steer the drift), plus the
    // disaster's wind push. The horizontal noise frequency is squashed, so
    // the cloud shapes are stretched WIDE.
    vec2 moving_uv = vec2(uv.x * cloud_hstretch, uv.y) * cloud_scale;
    vec2 wander = vec2(
        noise(vec2(TIME * 0.1, 31.7)),
        noise(vec2(TIME * 0.1, 71.3))
    );
    moving_uv += wander * 3.0;
    moving_uv.x += wind_offset;          // disaster wind drift (accumulated, smooth)

    // Generate the noise map, remapped to a clean 0.0 to 1.0
    float n = fbm(moving_uv) * 0.5 + 0.5;

    // Carve out the clouds using the density and fluffiness sliders
    float lower_edge = 1.0 - cloud_density - cloud_fluffiness;
    float upper_edge = 1.0 - cloud_density + cloud_fluffiness;
    float cloud_mask = smoothstep(lower_edge, upper_edge, n);

    // Paint: semi-transparent clouds — the rock stays visible BEHIND them.
    float cloud_amount = cloud_mask * cloud_opacity;
    vec3 base = mix(rock, cloud_color.rgb, cloud_amount);

    // 3. Lightning: the cloud SHAPES light up bright, the rock only lifts a bit.
    float bolt = clamp(lightning, 0.0, 1.0);
    base = mix(base, vec3(0.92, 0.95, 1.0), cloud_amount * bolt);
    base += vec3(0.10, 0.11, 0.16) * bolt;

    // Where there is no cloud, the backdrop is see-through when sky_opacity
    // is 0 — so whatever is behind this rect (the parallax rock) shows.
    COLOR = vec4(base, max(sky_opacity, cloud_amount));
}