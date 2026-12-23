shader_type spatial;
render_mode unshaded, cull_back, depth_draw_opaque;

// Procedural molten floor adapted from the domain-warped FBM approach used
// by Godot's canvas lava shaders, but evaluated in world space so neighbouring
// converted tiles share one continuous flow. No texture or extra pass is used.
uniform vec3 color_deep : source_color = vec3(0.22, 0.025, 0.018);
uniform vec3 color_mid : source_color = vec3(0.72, 0.085, 0.025);
uniform vec3 color_hot : source_color = vec3(1.0, 0.30, 0.055);
uniform vec3 color_bright : source_color = vec3(1.0, 0.72, 0.20);
uniform vec3 color_crust : source_color = vec3(0.075, 0.030, 0.028);
uniform float seed = 0.0;
uniform float flow_speed = 1.0;
uniform float emission_gain = 0.82;
uniform float bump_strength = 1.45;

varying vec3 world_position;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm(vec2 p) {
	float value = 0.0;
	float amp = 0.55;
	mat2 turn = mat2(vec2(1.58, 1.16), vec2(-1.16, 1.58));
	for (int i = 0; i < 3; i++) {
		value += value_noise(p) * amp;
		p = turn * p + vec2(11.7, 7.3);
		amp *= 0.5;
	}
	return value;
}

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_position.xz * 1.32 + vec2(seed * 13.7, seed * 7.1);
	float t = TIME * 0.42 * flow_speed;

	// Two counter-moving FBM samples warp the coordinate field. The hot vein
	// therefore bends and creeps instead of sliding as a flat texture.
	float warp_a = fbm(p * 1.13 + vec2(t * 0.22, -t * 0.14));
	float warp_b = fbm(p * 1.51 + vec2(-t * 0.11, t * 0.19) + vec2(7.3, 2.1));
	vec2 warp = vec2(warp_a, warp_b) - 0.5;
	float flow_field = fbm(p * 1.48 + warp * 1.86 + vec2(t * 0.075, -t * 0.045));

	float molten = smoothstep(0.30, 0.68, flow_field);
	float hot = smoothstep(0.55, 0.76, flow_field + 0.055 * sin(p.x * 2.1 + p.y * 1.35 + t * 2.2));
	vec3 col = mix(color_deep, color_mid, molten);
	col = mix(col, color_hot, hot * 0.78);

	// Cooled crust drifts as soft islands. Its boundary becomes a hot seam, so
	// cracks close and reopen as the two noise fields slide past each other.
	float crust_field = fbm(p * 0.96 - warp * 1.48 + vec2(-t * 0.035, t * 0.052) + vec2(3.9, 8.2));
	float crust = 1.0 - smoothstep(0.385, 0.535, crust_field);
	float seam = clamp(1.0 - abs(crust_field - 0.475) * 15.0, 0.0, 1.0);
	seam = seam * seam;
	col = mix(col, color_hot, seam * (0.42 + 0.42 * (1.0 - crust)));
	col = mix(col, color_crust, crust * 0.88);

	// Per-cell bubbles swell, brighten and disappear. One grid is enough to add
	// life without a particle system or a second transparent render pass.
	vec2 bp = p * 2.28 + vec2(t * 0.25, -t * 0.18);
	vec2 cell = floor(bp);
	vec2 local = fract(bp) - 0.5;
	float chance = hash21(cell + vec2(seed * 5.1, seed * 2.7));
	float life = fract(TIME * (0.16 + 0.13 * chance) + chance * 4.73);
	float radius = sin(life * PI) * 0.125 * (0.55 + 0.55 * chance);
	float bubble_core = 0.0;
	float bubble_rim = 0.0;
	if (radius > 0.002) {
		vec2 offset = (vec2(hash21(cell + 17.0), hash21(cell + 31.0)) - 0.5) * 0.42;
		float dist = length(local - offset);
		bubble_core = clamp((1.0 - smoothstep(radius * 0.25, radius, dist)) * 0.78, 0.0, 1.0);
		bubble_rim = clamp((1.0 - smoothstep(0.0, max(radius * 0.20, 0.004), abs(dist - radius))) * 0.52, 0.0, 1.0);
		col = mix(col, color_bright, bubble_core);
		col = mix(col, color_hot, bubble_rim);
	}

	float pulse = 0.5 + 0.5 * sin(TIME * 1.05 + flow_field * 8.0 + seed * 6.283);
	// Cheap directional relief from the already computed height gradient. This
	// preserves the wet/3D glints of a lit surface without invoking the full
	// multi-light normal pipeline for a handful of floor tiles.
	float height = flow_field * 0.62 + hot * 0.42 + seam * 0.20 + bubble_core * 0.34 + bubble_rim * 0.14 - crust * 0.26;
	float dhdx = dFdx(height);
	float dhdy = dFdy(height);
	float relief = clamp((dhdx * 0.78 + dhdy * 0.62) * bump_strength * 5.4, -0.8, 0.9);
	col *= 1.0 + relief * 0.24;
	col += color_bright * max(relief, 0.0) * 0.16;
	col *= 1.0 - max(-relief, 0.0) * 0.16;
	ALBEDO = col * emission_gain * (0.84 + 0.16 * pulse);
}
