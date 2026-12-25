shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
// Stylized snow-weathered alpine crag: world-normal snow cap + windward drift + rock strata.
uniform sampler2D grains : repeat_enable, filter_linear_mipmap;
uniform vec2 wind_dir = vec2(1.0, 0.0);
uniform float sunlight = 1.0;

varying vec3 world_pos;
varying vec3 world_norm;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_norm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 wn = normalize(world_norm);
	vec3 g_big = texture(grains, world_pos.xz * 0.14 + vec2(world_pos.y * 0.09)).rgb;
	vec3 g_fine = texture(grains, world_pos.xz * 0.48 - vec2(world_pos.y * 0.22)).rgb;
	// Subtle horizontal geological cleavage strata on exposed faces.
	float strata = sin(world_pos.y * 7.5 + g_big.r * 3.8 + world_pos.x * 1.1) * 0.075;
	vec3 rock = COLOR.rgb * (0.86 + strata + (g_fine.r - 0.5) * 0.12);
	// Slight cold shadow tint in lower/shaded crevices.
	rock = mix(rock * vec3(0.76, 0.84, 0.98), rock, smoothstep(-0.2, 0.65, wn.y));

	// Seamless snow deposition on upward facets & leeward ledges (no detached white domes).
	vec2 wd = normalize(wind_dir);
	float lee = dot(wn.xz, wd) * 0.14;
	float snow_mask = smoothstep(0.49, 0.74, wn.y + lee + (g_big.g - 0.5) * 0.24);
	// Soft snow micro-relief so flat top rock planes read as drifted wind-packed snow.
	vec3 bump = vec3((g_fine.r - 0.5) * 0.16, 0.0, (g_fine.g - 0.5) * 0.16) * snow_mask;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(bump, 0.0)).xyz);
	vec3 snow_col = mix(vec3(0.68, 0.80, 0.93), vec3(0.95, 0.975, 1.0), smoothstep(0.45, 0.92, wn.y));
	snow_col *= 0.95 + (g_big.r - 0.5) * 0.08 + (g_fine.b - 0.5) * 0.05;
	// Thin rim of frost right below the snowline.
	float frost = smoothstep(0.32, 0.52, wn.y + lee + (g_big.g - 0.5) * 0.18) * (1.0 - snow_mask);
	vec3 col = mix(rock, mix(rock, snow_col, 0.42), frost);
	col = mix(col, snow_col, snow_mask);
	// Subtle grazing warmth during daylight.
	col += vec3(0.04, 0.025, 0.005) * sunlight * snow_mask * smoothstep(0.4, 0.95, wn.y);
	ALBEDO = col;
	ROUGHNESS = mix(0.95, 0.84, snow_mask);
}
