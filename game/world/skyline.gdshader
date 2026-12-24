shader_type spatial;
// The far city: plain blocks with rows of dark windows, cut by position so one
// box does for all of them.
varying vec3 world;
varying vec3 facing;
varying flat float shade;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = normalize(mat3(MODEL_MATRIX) * NORMAL);
	shade = fract(sin(float(INSTANCE_ID) * 12.9898) * 43758.5453);
}

void fragment() {
	vec3 wall = mix(vec3(0.42, 0.27, 0.21), vec3(0.62, 0.57, 0.49), step(0.45, shade));
	wall = mix(wall, vec3(0.42, 0.47, 0.52), step(0.8, shade));
	float along = abs(facing.x) > 0.5 ? world.z : world.x;
	vec2 cell = fract(vec2(along / 3.2, world.y / 3.4));
	float window = step(0.3, cell.x) * step(cell.x, 0.7) * step(0.25, cell.y) * step(cell.y, 0.75);
	window *= step(abs(facing.y), 0.5);
	window *= 1.0 - smoothstep(250.0, 700.0, length(VERTEX)) * 0.6;
	ALBEDO = mix(wall * (0.85 + 0.3 * shade), vec3(0.10, 0.13, 0.17), window);
	ROUGHNESS = mix(0.95, 0.35, window);
}
