shader_type spatial;
render_mode cull_disabled;
#include "res://shaders/FishPalette.gdshaderinc"
uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_texture : hint_normal, filter_linear_mipmap_anisotropic;
uniform bool use_normal_map = false;
uniform vec4 tint : source_color = vec4(1.0);
uniform float normal_depth = 0.16;
uniform float surface_roughness = 0.28;
uniform float wet_style = 0.6;
uniform vec4 iris_colour : source_color = vec4(0.894,0.910,0.816,1.0);
uniform float iris_amount : hint_range(0.0,1.0) = 0.0;
uniform float bend_yaw = 0.0;
uniform float bend_pitch = 0.0;
uniform vec3 head_pivot = vec3(0.0, 0.0, 3.4);
vec3 bend_rotate(vec3 value, vec3 axis, float angle) {
	return value * cos(angle) + cross(axis, value) * sin(angle) + axis * dot(axis, value) * (1.0 - cos(angle));
}
void vertex() {
	// Bend the animated, normalized fish as a tube: each cross-section rotates
	// with its centreline, preserving thickness through a turn in either plane.
	float curvature = length(vec2(bend_yaw, bend_pitch));
	if (curvature > 0.0001) {
		vec3 relative = VERTEX - head_pivot;
		float distance = -relative.z;
		float angle = curvature * distance;
		vec3 lateral = vec3(bend_yaw, bend_pitch, 0.0) / curvature;
		vec3 axis = vec3(bend_pitch, -bend_yaw, 0.0) / curvature;
		vec3 centre = head_pivot + lateral * (1.0 - cos(angle)) / curvature + vec3(0.0, 0.0, -sin(angle) / curvature);
		VERTEX = centre + bend_rotate(vec3(relative.xy, 0.0), axis, angle);
		NORMAL = bend_rotate(NORMAL, axis, angle);
		TANGENT = bend_rotate(TANGENT, axis, angle);
		BINORMAL = bend_rotate(BINORMAL, axis, angle);
	}
}
// Dedicated eye meshes share an atlas with two eye islands. Guard the
// pupil and outer rim using feathered ellipses in wrapped UV space.
float iris_ring(vec2 uv, vec2 centre, vec2 outer, vec2 inner) {
	vec2 q = uv-centre;
	return smoothstep(0.95,1.2,length(q/inner))*(1.0-smoothstep(0.88,1.02,length(q/outer)));
}
vec3 recolour_iris(vec3 src, vec2 uv) {
	vec2 wrapped=fract(uv);
	float mask=max(iris_ring(wrapped,vec2(0.727,0.288),vec2(0.267,0.282),vec2(0.139,0.115)),
		iris_ring(wrapped,vec2(0.322,0.705),vec2(0.266,0.270),vec2(0.142,0.115)));
	float lum=dot(src,vec3(0.2126,0.7152,0.0722));
	mask *= 1.0-smoothstep(0.72,0.97,lum);
	vec3 pigment=clamp(iris_colour.rgb*(0.63+0.70*lum)+src*0.12,0.0,1.0);
	return mix(src,pigment,mask*iris_amount);
}
void fragment() {
	vec3 source=texture(albedo_texture, UV).rgb;
	if (iris_amount>0.0) { source=recolour_iris(source,UV); }
	ALBEDO = fish_colour(source) * tint.rgb;
	ROUGHNESS = surface_roughness;
	METALLIC = 0.06;
	SPECULAR = 0.55;
	CLEARCOAT = wet_style;
	ROUGHNESS = fish_roughness(ROUGHNESS);
	EMISSION = fish_shimmer(abs(dot(normalize(NORMAL), normalize(VIEW))));
	if (use_normal_map) {
		NORMAL_MAP = texture(normal_texture, UV).rgb;
		NORMAL_MAP_DEPTH = normal_depth;
	}
}
