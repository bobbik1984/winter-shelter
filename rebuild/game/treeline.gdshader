shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
uniform float night=1.;
uniform float dawn=0.;
// Distant watershed. All heights are a function of the view angle, not a bitmap.
float hash(vec2 v){
	vec3 q=fract(vec3(v.xyx)*vec3(.1031,.103,.0973));
	q+=dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}
uniform sampler2D terrain : filter_linear, repeat_disable;
void fragment(){
	vec2 uv=SCREEN_UV;
	uv.x=(uv.x-.5)*VIEWPORT_SIZE.x/VIEWPORT_SIZE.y;
	float y=uv.y;
	float x=uv.x;
	vec3 horizon=mix(vec3(1.,.775,.60),vec3(.207,.39,.57),night);
	vec3 zenith=mix(vec3(.29,.50,.76),vec3(.027,.066,.16),night);
	vec3 col=mix(zenith,horizon,smoothstep(-.06,.51,y));
	vec2 stars=uv*105.;
	float star=hash(floor(stars));
	col+=night*step(.986,star)*(1.-smoothstep(.0,.132,length(fract(stars)-.5)))*.78;
	vec2 light=uv-vec2(-.346,.176);
	float d=length(light);
	col+=vec3(.58,.72,.76)*night*(.14*exp(-d*7.)+.06*exp(-d*33.));
	col=mix(col,vec3(.95,.965,.94),night*(1.-smoothstep(.025,.027,d)));
	float sunbeam=exp(-length((uv-vec2(-.48,.435))*vec2(1.,2.))*3.);
	col+=dawn*sunbeam*vec3(.44,.17,.068);
	float col_x=x*.28+.5;
	vec3 profile=texture(terrain,vec2(col_x,.5)).rgb;
	float h=profile.r*.29;
	float m=.485-h;
	float face=texture(terrain,vec2(col_x+.0056,.5)).r*.29-h;
	if(y>m){
		float peak=step(y+face*.79,m+.052);
		vec3 cliff=mix(vec3(.42,.50,.65),vec3(.104,.19,.334),night);
		col=cliff+(peak*.5+.12)*horizon*.63;
	}
	float low=.579-profile.g*.25;
	if(y>low) col=mix(vec3(.355,.439,.546),vec3(.064,.14,.25),night);
	for(int i=0;i<2;i++){
		float t=x*(76.-float(i)*30.)+3.;
		float z=.56+float(i)*.06-profile.b*.11;
		float a=hash(vec2(floor(t),float(i)));
		if(y>z-(1.-abs(2.*fract(t)-1.))*(.01+.059*a)){
			col=mix(vec3(.20,.29,.39),vec3(.028,.083,.162),night)*(1.15-float(i)*.37);
		}
	}
	ALBEDO=col;
}
