shader_type spatial;
render_mode unshaded, cull_disabled;
// Soft animated campfire tongues: height-scaled wind sway + core-to-tip warm gradient.
uniform vec2 wind_dir = vec2(1.0, 0.0);
uniform float intensity = 1.0;

varying float v_height;

void vertex() {
	v_height = clamp(VERTEX.y / 0.85, 0.0, 1.0);
	float sway = sin(TIME * 8.5 + VERTEX.x * 7.0 + VERTEX.z * 5.0) * 0.065
		+ cos(TIME * 13.0 + VERTEX.y * 6.0) * 0.032;
	vec2 drift = normalize(wind_dir) * (0.09 * v_height * v_height);
	VERTEX.x += (sway * v_height) + drift.x;
	VERTEX.z += (sway * 0.7 * v_height) + drift.y;
}

void fragment() {
	// Blend vertex base colour slightly warmer at the glowing heart and ember-amber at low intensity.
	vec3 ember_tint = vec3(0.95, 0.28, 0.08);
	vec3 hot_core = vec3(1.0, 0.94, 0.72);
	float heat = clamp(intensity, 0.15, 1.25);
	vec3 col = mix(ember_tint, COLOR.rgb, smoothstep(0.12, 0.68, heat));
	col = mix(col, hot_core, (1.0 - v_height) * 0.25 * smoothstep(0.35, 1.0, heat));
	ALBEDO = col;
}
