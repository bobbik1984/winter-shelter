shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_disabled;
varying vec3 wp;
uniform vec3 rim : source_color = vec3(0.8,0.9,1.0);
uniform vec2 walker;
uniform vec3 camp;
uniform float sunlight = 1.0;
uniform sampler2D grains : repeat_enable, filter_linear_mipmap;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
}
void fragment(){
	vec2 p=wp.xz;
	// Cross-wind fluting, larger patches of compacted blue ice and fine glitter.
	vec3 a=texture(grains,p*vec2(.019,.044)).rgb-.5;
	vec3 b=texture(grains,p*vec2(.062,.21)+a.r*.04).rgb-.5;
	vec3 c=texture(grains,p*.69).rgb-.5;
	float furrow=sin(p.y*6.+p.x*.8+2.6*a.r+1.2*b.g);
	vec2 bump=vec2(a.r*.10+b.g*.052+c.b*.042, a.g*.15+b.r*.1+c.r*.038+furrow*.042);
	NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*vec3(bump.x,0.,bump.y));
	float ao=COLOR.r;
	vec2 foot=(p-walker)*vec2(1.9,2.45);
	float shadow=.58*exp(-dot(foot,foot));
	float bank=1.-smoothstep(camp.z*.54,camp.z*1.36,distance(camp.xy,p));
	ao*=1.-clamp(shadow+bank*.58,0.,.78);
	float spark=pow(max(0.,c.b*2.),24.)*smoothstep(.05,.48,b.r);
	vec3 hue=mix(vec3(.31,.47,.69),vec3(.97,.988,1.),ao);
	ALBEDO=hue*(.97+.052*a.r+.032*b.r+.025*c.g+.011*furrow);
	EMISSION=rim*(spark*.55*sunlight+.025*ao);
}
