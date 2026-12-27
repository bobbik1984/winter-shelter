shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_disabled;
varying vec3 wp;
varying float cut_shade;
uniform vec3 rim : source_color = vec3(0.8,0.9,1.0);
uniform vec2 walker;
uniform vec3 camp;
uniform vec4 dig; // Door direction, surveyed floor height, site.
uniform vec2 slope;
uniform vec2 wind_dir = vec2(1.0, 0.0);
uniform vec3 sun_dir = vec3(-0.6, 0.35, 0.7);
uniform float sunlight = 1.0;
uniform float evening = 0.0;
uniform sampler2D grains : repeat_enable, filter_linear_mipmap;

uniform sampler2D imprint : repeat_disable, filter_linear;
uniform vec3 snow_window;
uniform vec3 fade_rate;
uniform vec2 sink;
uniform float snowfall;
uniform vec2 excavation;
uniform bool open_cut=false;

vec3 marks(vec2 p) {
	vec2 uv=(p-snow_window.xy)*snow_window.z;
	vec2 edge=abs(uv-0.5);
	float border=1.0-smoothstep(.44,.5,max(edge.x,edge.y));
	vec4 h=textureLod(imprint,uv,0.0);
	return max(vec3(0.0),h.rgb-fade_rate*max(0.0,snowfall-h.a))*border;
}
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
	// Shave through the existing bank at the sill. Blend back to undisturbed snow.
	cut_shade=0.;
	vec3 trail=marks(wp.xz);
	VERTEX.y-=dot(trail.rb,sink);
	vec2 d=wp.xz-camp.xy;
	vec2 q=vec2(dot(d,vec2(dig.y,-dig.x)),dot(d,dig.xy));
	float cut=length((q+vec2(0.,.35))/vec2(1.45,2.1));
	if(dig.w>.5) cut=min(length(q)/1.91,length(q*vec2(1.25,.40)));
	if (dig.w>=0. && dig.w<1.5) {
		// A steep bank cut and a tapering ramp. The floor comes from the measured snow column.
		if(dig.w<.5) cut=max(abs(q.x)/1.18,abs(q.y+.46)/1.83);
		else cut=min(length(q)/1.76,max(abs(q.x)/.86,abs(q.y-1.6)/1.35));
		float digDepth=(1.-smoothstep(.83,1.43,cut))*max(0.,wp.y-dig.z+.13);
		// First shovelfuls cut a narrow opening. Heap the displaced snow at the sides.
		float scoop=smoothstep(0.,.38,excavation.x);
		VERTEX.y-=digDepth*scoop;
		cut_shade=clamp(digDepth*1.6,0.,1.)*scoop;
		float lip=1.-smoothstep(.02,.48,abs(cut-1.42));
		VERTEX.y+=lip*smoothstep(.48,1.25,abs(q.x))*excavation.y*(.88+.12*sin(q.y*5.));
	}
	// A temporary viewing slot on the near (+X) side of the bed. Retain the
	// surveyed floor, real snow surface on the far side, and the entrance ramp.
	if(open_cut) {
		float side=smoothstep(-0.9,0.25,q.x)*(1.0-smoothstep(3.8,6.7,q.x));
		float width=1.0-smoothstep(2.15,3.45,abs(q.y+0.18));
		float grade=dig.z-0.018-0.055*max(q.x,0.0);
		VERTEX.y=mix(VERTEX.y,grade,side*width);
	}
	wp.y=VERTEX.y;
}

void fragment(){
	vec2 p=wp.xz;
	// Wind-aligned sastrugi fluting so snow ripples faithfully track the active wind direction.
	vec2 wd=normalize(wind_dir);
	vec2 wp_w=vec2(dot(p,wd), dot(p,vec2(-wd.y,wd.x)));
	vec3 a=texture(grains,wp_w*vec2(.019,.044)).rgb-.5;
	vec3 b=texture(grains,wp_w*vec2(.062,.21)+a.r*.04).rgb-.5;
	vec3 c=texture(grains,p*.69).rgb-.5;
	float furrow=sin(wp_w.y*5.6+wp_w.x*.65+2.6*a.r+1.2*b.g);
	vec2 local_bump=vec2(a.r*.10+b.g*.052+c.b*.042, a.g*.15+b.r*.1+c.r*.038+furrow*.046);
	vec2 bump=wd*local_bump.x + vec2(-wd.y,wd.x)*local_bump.y;
	// Curved wind lips along the natural shoulder above the deep probe.
	vec2 offset=p-slope;
	float lip=offset.y+.16*offset.x*offset.x+2.2+a.g*.6;
	float shelf=exp(-.16*lip*lip-.045*offset.x*offset.x);
	bump.y+=shelf*(.19+.13*sin(lip*4.+b.r));
	vec3 world_n=normalize(vec3(bump.x,1.0,bump.y));
	NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*vec3(bump.x,0.,bump.y));

	// Enriched cold-blue contact AO around tree bases, rock feet, hiker, and camp spoil banks.
	float ao=COLOR.r;
	vec2 foot=(p-walker)*vec2(1.9,2.45);
	float shadow=.60*exp(-dot(foot,foot));
	float bank=1.-smoothstep(camp.z*.52,camp.z*1.38,distance(camp.xy,p));
	ao*=1.-clamp(shadow+bank*.62,0.,.82);
	float spark=pow(max(0.,c.b*2.),24.)*smoothstep(.05,.48,b.r);

	vec3 shadow_blue=mix(vec3(.24,.40,.65), vec3(.28,.36,.58), evening);
	vec3 snow_white=mix(vec3(.965,.985,1.), vec3(1.,.95,.90), evening*.38);
	vec3 hue=mix(shadow_blue, snow_white, smoothstep(0.05, 0.96, ao));

	// Subtle warm grazing sunlight on wind-carved crests without blowing out snow readability.
	float sun_graze=pow(clamp(dot(world_n, normalize(sun_dir)), 0.0, 1.0), 1.6);
	vec3 warm_rim=mix(vec3(1.0,.91,.78), vec3(1.0,.72,.46), evening);
	hue=mix(hue, hue*warm_rim*1.06, sun_graze*sunlight*(0.16+0.26*evening)*ao);

	vec3 track=marks(p);
	// Blue shadow under a compressed track, damp edge and char in the hottest core.
	float worn=clamp(track.r*(.82+.26*c.g),0.,1.);
	hue*=mix(vec3(1.),vec3(.51,.66,.79),worn);
	hue*=mix(vec3(1.),vec3(.36,.46,.57),track.g*(1.-.83*smoothstep(.33,.93,worn)));
	hue*=mix(vec3(1.),vec3(.46,.59,.76),cut_shade);
	float ridge=smoothstep(.015,.12,track.g)*(1.-smoothstep(.12,.29,track.g));
	hue+=vec3(.068,.065,.052)*ridge*(1.-worn);
	float pit=track.b*(.98+.26*c.r+.28*b.g);
	hue=mix(hue,vec3(.23,.31,.36),smoothstep(.035,.71,pit));
	hue=mix(hue,vec3(.052,.036,.028)*(.94+.65*c.b),smoothstep(.69,1.03,pit));
	ALBEDO=hue*(.97+.052*a.r+.032*b.r+.025*c.g+.012*furrow);
	EMISSION=rim*(spark*.58*sunlight+.024*ao) + warm_rim*(sun_graze*evening*sunlight*0.045*ao);
}
