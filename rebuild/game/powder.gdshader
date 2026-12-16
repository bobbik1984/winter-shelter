shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_disabled;
varying vec3 wp;
uniform vec3 rim : source_color = vec3(0.8,0.9,1.0);
uniform vec2 walker;
uniform vec3 camp;
uniform vec4 dig; // Door direction, surveyed floor height, site.
uniform vec2 slope;
uniform float sunlight = 1.0;
uniform sampler2D grains : repeat_enable, filter_linear_mipmap;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
	// Shave through the existing bank at the sill. Blend back to undisturbed snow.
	vec2 d=wp.xz-camp.xy;
	vec2 q=vec2(dot(d,vec2(dig.y,-dig.x)),dot(d,dig.xy));
	float cut=length((q+vec2(0.,.35))/vec2(1.45,2.1));
	if(dig.w>.5) cut=min(length(q)/1.91,length(q*vec2(1.25,.40)));
	if (dig.w>=0. && dig.w<1.5) {
		// A steep bank cut and a tapering ramp. The floor comes from the measured snow column.
		if(dig.w<.5) cut=max(abs(q.x)/1.18,abs(q.y+.46)/1.83);
		else cut=min(length(q)/1.76,max(abs(q.x)/.86,abs(q.y-1.6)/1.35));
		float digDepth=(1.-smoothstep(.83,1.43,cut))*max(0.,wp.y-dig.z+.13);
		VERTEX.y-=digDepth;
	}
	wp.y=VERTEX.y;
}
void fragment(){
	vec2 p=wp.xz;
	// Cross-wind fluting, larger patches of compacted blue ice and fine glitter.
	vec3 a=texture(grains,p*vec2(.019,.044)).rgb-.5;
	vec3 b=texture(grains,p*vec2(.062,.21)+a.r*.04).rgb-.5;
	vec3 c=texture(grains,p*.69).rgb-.5;
	float furrow=sin(p.y*6.+p.x*.8+2.6*a.r+1.2*b.g);
	vec2 bump=vec2(a.r*.10+b.g*.052+c.b*.042, a.g*.15+b.r*.1+c.r*.038+furrow*.042);
	// Curved wind lips along the natural shoulder above the deep probe.
	vec2 offset=p-slope;
	float lip=offset.y+.16*offset.x*offset.x+2.2+a.g*.6;
	float shelf=exp(-.16*lip*lip-.045*offset.x*offset.x);
	bump.y+=shelf*(.19+.13*sin(lip*4.+b.r));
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
