shader_type canvas_item;
render_mode unshaded;
uniform vec4 top_colour : source_color = vec4(0.086,0.227,0.306,1.0);
uniform vec4 middle_colour : source_color = vec4(0.349,0.255,0.463,1.0);
uniform vec4 bottom_colour : source_color = vec4(0.063,0.094,0.157,1.0);
uniform int shape = 0;
uniform float dim : hint_range(0.0,1.0) = 1.0;
void fragment(){
	float t = UV.y;
	if(shape==1) { t = (UV.x + UV.y)*0.5; }
	if(shape==2) { t = clamp(length((UV-vec2(0.5,0.42))*vec2(1.25,1.05))*1.4,0.0,1.0); }
	vec3 rgb = t<0.5 ? mix(top_colour.rgb,middle_colour.rgb,smoothstep(0.0,0.5,t)) :
		mix(middle_colour.rgb,bottom_colour.rgb,smoothstep(0.5,1.0,t));
	COLOR = vec4(rgb*dim,1.0);
}
