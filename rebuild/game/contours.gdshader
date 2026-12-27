shader_type canvas_item;
render_mode unshaded;

// Split the height between two channels so linear filtering also blends the
// isolines. Evaluate the line width at display resolution, not at sample size.
uniform vec3 low : source_color;
uniform vec3 high : source_color;
uniform vec3 line_color : source_color;
uniform float interval;
uniform float height_range;

void fragment() {
	vec2 encoded = texture(TEXTURE, UV).rg;
	float h = (encoded.x + encoded.y / 255.0 - 0.5) * height_range;
	float z = h / interval;
	float width = max(0.001,fwidth(z));
	float distance_to_line = abs(fract(z + 0.5) - 0.5);
	float contour = 1.0 - smoothstep(0.15 * width,1.25 * width,distance_to_line);
	contour *= 1.0 - smoothstep(0.24,0.56,width);
	float hillshade = clamp((dFdx(z)+dFdy(z))*0.52,-0.14,0.14);
	vec3 tone = mix(low,high,smoothstep(-1.3,4.5,h)) + hillshade;
	COLOR = vec4(mix(tone,line_color,0.30 * contour),1.0);
}
