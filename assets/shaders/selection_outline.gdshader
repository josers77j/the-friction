shader_type spatial;
render_mode cull_front, unshaded;

uniform vec4 outline_color : source_color = vec4(1.0, 1.0, 1.0, 0.96);
uniform float outline_width : hint_range(0.001, 0.04) = 0.0085;

void vertex() {
	vec3 n = length(NORMAL) > 0.001 ? normalize(NORMAL) : vec3(0.0, 1.0, 0.0);
	VERTEX += n * outline_width;
}

void fragment() {
	ALBEDO = outline_color.rgb;
	ALPHA = outline_color.a;
}
