shader_type spatial;
render_mode cull_disabled;

uniform vec2 push;
uniform vec2 bend;
uniform float reach;

void vertex() {
	// One loaded cantilever per tree. Position is measured from the fixed
	// lower trunk. No oscillators or independent side motion on the needles.
	vec2 root = MODEL_MATRIX[3].xz;
	float delay = fract(dot(root,vec2(0.073,0.047)));
	float load = mix(bend.x,bend.y,delay) * reach;
	// The model crown is 5.8 units high. A cubic curve starts flat and
	// rotates the entire branch cross-section with the trunk tangent.
	float span = 5.2;
	float h = clamp((VERTEX.y-0.6)/span,0.0,1.0);
	float offset = 0.5*h*h*(3.0-h);
	float slope = 1.5*h*(2.0-h)/span;
	vec2 axis = (vec3(push.x,0.0,push.y)*mat3(MODEL_MATRIX)).xz;
	axis /= max(length(MODEL_MATRIX[0].xyz),0.001);
	VERTEX.y -= dot(VERTEX.xz,axis)*load*slope;
	VERTEX.xz += axis*load*offset;
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 1.0;
}
