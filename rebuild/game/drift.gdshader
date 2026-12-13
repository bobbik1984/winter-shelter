shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
// The outside wall is hand packed snow. Keep the tunnel lip and vent fixed.
uniform sampler2D grains : repeat_enable, filter_linear_mipmap;
varying vec3 local;
void vertex(){
	vec3 q=VERTEX;
	float flank=smoothstep(.0,1.3,q.y)*(1.-smoothstep(1.2,2.15,q.z));
	float shoulder=.12*sin(3.*q.x+q.z)+.063*sin(4.*q.z-3.4*q.y)+.038*sin(8.*q.y+2.9*q.x);
	VERTEX+=NORMAL*shoulder*flank;
	VERTEX.x+=.28*flank;
	local=VERTEX;
}
void fragment(){
	vec3 a=texture(grains,(local.xz+local.y*vec2(.1,.7))*.11).rgb-.5;
	vec3 b=texture(grains,(local.xz+local.y*vec2(.45,-.4))*.38).rgb-.5;
	NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX*MODEL_MATRIX)*vec3(a.g*.12+b.r*.052,.12*a.r,.08*b.g));
	float light=smoothstep(-.32,1.62,local.y);
	ALBEDO=mix(vec3(.58,.7,.83),vec3(.94,.965,1.),light)*(.965+.089*a.r+.03*b.b);
}
