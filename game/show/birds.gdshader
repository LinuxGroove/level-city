shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// A flock with no bookkeeping: each bird rounds its own circle, by its numbers.

void vertex() {
	vec4 n = INSTANCE_CUSTOM;
	float turn = (n.x > 0.5 ? 1.0 : -1.0) * TIME * (0.16 + 0.12 * n.y) + n.z * TAU;
	float wide = 9.0 + 22.0 * n.w;
	float glide = smoothstep(-0.2, 0.5, sin(TIME * 0.7 + n.z * 20.0));
	VERTEX.y += abs(VERTEX.x) * (0.25 + 0.75 * glide * sin(TIME * (9.0 + 3.0 * n.y) + n.w * 30.0));
	float face = n.x > 0.5 ? -turn : PI - turn;
	VERTEX.xz = mat2(vec2(cos(face), -sin(face)), vec2(sin(face), cos(face))) * VERTEX.xz;
	VERTEX += vec3(cos(turn) * wide, sin(TIME * 0.4 + n.z * 9.0) * 1.5, sin(turn) * wide);
}

void fragment() {
	ALBEDO = vec3(0.13, 0.15, 0.2);
}
