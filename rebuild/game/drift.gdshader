shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
// The outside wall is hand packed snow. Keep the tunnel lip and vent fixed.
uniform sampler2D grains : repeat_enable, filter_linear_mipmap;
uniform float ground_ring[24];
varying vec3 local;
varying float apron;
void vertex(){
	vec3 q=VERTEX;
	float flank=smoothstep(.0,1.3,q.y)*(1.-smoothstep(1.2,2.15,q.z));
	float shoulder=.12*sin(3.*q.x+q.z)+.063*sin(4.*q.z-3.4*q.y)+.038*sin(8.*q.y+2.9*q.x);
	VERTEX+=NORMAL*shoulder*flank;
	VERTEX.x+=.18*flank;
	// Continue the existing dome into the hillside, beyond the edge of the vault.
	// Protect the short entrance tunnel and both sides of the vent.
	float skirt=(1.-smoothstep(-.26,1.98,q.y))*smoothstep(1.34,2.03,length(q.xz))
		*(1.-smoothstep(.72,1.86,q.z));
	VERTEX.xz*=1.+skirt*(.36+.04*sin(3.*q.z));
	float k=fract(atan(q.z,q.x+0.00001)/TAU+1.)*24.;
	int i=int(k)%24;
	float floor_y=mix(ground_ring[i],ground_ring[(i+1)%24],fract(k));
	apron=smoothstep(.19,.95,skirt);
	VERTEX.y=mix(VERTEX.y,floor_y-.13,apron);
	NORMAL=normalize(mix(NORMAL,vec3(0.,1.,0.),apron*.86));
	local=VERTEX;
}
void fragment(){
	vec3 a=texture(grains,(local.xz+local.y*vec2(.1,.7))*.11).rgb-.5;
	vec3 b=texture(grains,(local.xz+local.y*vec2(.45,-.4))*.38).rgb-.5;
	NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX*MODEL_MATRIX)*vec3(a.g*.12+b.r*.052,.12*a.r,.08*b.g));
	float light=max(apron,smoothstep(-.32,1.62,local.y));
	ALBEDO=mix(vec3(.58,.7,.83),vec3(.94,.965,1.),light)*(.965+.089*a.r+.03*b.b);
}
