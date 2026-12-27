shader_type spatial;
render_mode diffuse_lambert, cull_disabled, specular_disabled;
// Rock caps, little shrubs and snow at tree roots share one world-space mesh.
uniform vec4 sight;
uniform vec2 corridor;
varying vec3 position;
void vertex() {
	position=VERTEX;
}
void fragment() {
	vec2 d=position.xz-sight.xy;
	float ahead=dot(d,sight.zw);
	if (ahead>-0.8 && ahead<corridor.x && abs(dot(d,vec2(sight.w,-sight.z)))<corridor.y) discard;
	ALBEDO=COLOR.rgb;
}
