shader_type spatial;

uniform vec4 albedo_color : source_color = vec4(0.11, 0.11, 0.12, 1.0);
uniform float roughness : hint_range(0.0, 1.0) = 0.88;
uniform float flatness : hint_range(0.0, 1.0) = 0.0;
uniform float overpressure : hint_range(0.0, 1.0) = 0.0;
uniform float blown_out : hint_range(0.0, 1.0) = 0.0;
uniform float wheel_radius = 0.33;
uniform float rim_radius = 0.205;

void vertex() {
	vec3 down_local = normalize(vec3(-MODEL_MATRIX[0][1], -MODEL_MATRIX[1][1], -MODEL_MATRIX[2][1]));
	vec2 down_rad = vec2(down_local.y, down_local.z);
	float upright = clamp(length(down_rad), 0.0, 1.0);
	vec2 down_dir = upright > 0.001 ? down_rad / upright : vec2(-1.0, 0.0);

	float r = length(VERTEX.yz);
	float rubber_mask = smoothstep(rim_radius, rim_radius + 0.032, r);
	vec2 rad_dir = r > 0.001 ? VERTEX.yz / r : vec2(0.0, 1.0);

	float cut_r = mix(wheel_radius, rim_radius + 0.022, flatness * upright);
	float proj_down = dot(VERTEX.yz, down_dir);

	if (proj_down > cut_r) {
		float push = (proj_down - cut_r) * rubber_mask;
		VERTEX.yz -= down_dir * push;
		float bulge = smoothstep(cut_r - 0.055, wheel_radius, proj_down) * rubber_mask;
		VERTEX.x += sign(VERTEX.x) * push * 0.58 * bulge;
	}

	if (overpressure > 0.001) {
		float vib = sin(TIME * 46.0 + VERTEX.y * 25.0) * 0.0018 * overpressure;
		VERTEX.yz += rad_dir * (0.011 * overpressure + vib) * rubber_mask;
	}

	if (blown_out > 0.5) {
		float ang = atan(VERTEX.y, VERTEX.z);
		float tear = sin(ang * 7.0) * 0.016 * rubber_mask;
		VERTEX.x += sign(VERTEX.x) * abs(tear) * 0.6;
		VERTEX.yz += rad_dir * tear * 0.4;
	}
}

void fragment() {
	ALBEDO = mix(albedo_color.rgb, vec3(0.05, 0.05, 0.055), blown_out * 0.6);
	ROUGHNESS = roughness;
}
