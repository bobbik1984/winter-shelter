shader_type spatial;
render_mode diffuse_lambert, specular_disabled;

uniform sampler2D grains : repeat_enable, filter_linear_mipmap;
uniform vec2 wind_dir = vec2(1.0, 0.0);
uniform float sunlight = 1.0;
varying vec3 world_pos;
varying vec3 world_norm;
varying float height;
// In the live bed view a boulder can sit directly between the lens and the
// opening. Collapse the entire instance rather than slicing its visible face.
uniform vec4 sight = vec4(0.0);
uniform vec2 corridor = vec2(0.0);


void vertex() {
	if (corridor.x>0.0) {
		vec2 d=MODEL_MATRIX[3].xz-sight.xy;
		float ahead=dot(d,sight.zw);
		if (ahead>-1.4 && ahead<corridor.x && abs(dot(d,vec2(sight.w,-sight.z)))<corridor.y) VERTEX=vec3(0.);
	}
	height = VERTEX.y;
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// Inverse transpose for non-uniformly scaled, orthogonal instance axes.
	mat3 axes = mat3(MODEL_MATRIX);
	vec3 sq = vec3(dot(axes[0],axes[0]), dot(axes[1],axes[1]), dot(axes[2],axes[2]));
	world_norm = normalize(axes * (NORMAL / sq));
}

void fragment() {
	vec3 n = normalize(world_norm);
	// Two different projections keep the grain visible on both walls and crowns.
	vec3 patch = texture(grains, world_pos.xz * 0.057 + world_pos.y * vec2(0.023,-0.071)).rgb - 0.5;
	vec3 grit = texture(grains, vec2(world_pos.x + world_pos.z * 0.67, world_pos.y - world_pos.z * 0.39) * 0.31).rgb - 0.5;
	float seam = dot(world_pos,vec3(0.36,2.65,-0.59)) + patch.r * 0.48 + grit.r * 0.12;
	float split = abs(fract(seam) - 0.5);
	float width = min(0.21, fwidth(seam));
	float crack = 1.0 - smoothstep(0.018, 0.055 + width, split);
	float fleck = smoothstep(0.07,0.28,patch.g + grit.g * 0.48);
	vec3 slate = mix(vec3(0.25,0.28,0.34),vec3(0.49,0.43,0.38), smoothstep(-0.28,0.34,patch.r));
	vec3 stone = mix(slate,COLOR.rgb,0.21) + (grit.r * 0.21 + grit.b * 0.09 + patch.g * 0.13);
	stone *= (0.72 + 0.36 * smoothstep(0.0,0.44,height)) * (1.0 - crack * 0.48);
	stone += vec3(0.16,0.15,0.13) * fleck * (1.0 - smoothstep(0.02,0.10,abs(split-0.12)));
	float ledge = n.y + 0.14 * dot(n.xz, wind_dir) + patch.g * 0.29 + grit.r * 0.22;
	float cap = smoothstep(0.49,0.69,ledge);
	float frost = smoothstep(0.21,0.53,ledge);
	vec3 snow = mix(vec3(0.60,0.71,0.84),vec3(0.94,0.97,1.0),smoothstep(0.36,0.95,n.y));
	snow += vec3(0.035,0.02,0.0) * sunlight + patch.r * 0.06;
	vec3 bump = vec3(grit.r,patch.g,grit.g) * mix(0.39,0.12,cap);
	NORMAL = normalize(NORMAL + mat3(VIEW_MATRIX) * bump);
	ALBEDO = mix(stone,snow,mix(frost * 0.44,1.0,cap));
	ROUGHNESS = 0.94;
}
