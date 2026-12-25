shader_type spatial;
// The upper storeys of a big building: rows of windows drawn on a plain box.
// UV is in metres, across and up, so windows are the same size on every box;
// a negative UV is the roof.
uniform vec3 wall : source_color = vec3(0.7, 0.66, 0.58);
uniform vec3 trim : source_color = vec3(0.5, 0.47, 0.42);
uniform vec3 glass : source_color = vec3(0.13, 0.19, 0.25);
uniform vec2 bay = vec2(2.5, 3.4);
uniform vec2 pane = vec2(0.62, 0.62);   // The share of a bay that's glass.
uniform float metal = 0.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 at = UV / bay;
	vec2 cell = fract(at);
	vec2 soft = max(fwidth(at), vec2(0.001));
	vec2 lo = (1.0 - pane) * 0.5;
	vec2 in_pane = smoothstep(lo - soft, lo + soft, cell) * (1.0 - smoothstep(1.0 - lo - soft, 1.0 - lo + soft, cell));
	float window = in_pane.x * in_pane.y * step(0.0, UV.x);
	float bar = (1.0 - smoothstep(0.02, 0.02 + soft.x * 2.0, abs(cell.x - 0.5))) * window;
	float ledge = 1.0 - smoothstep(0.06, 0.06 + soft.y * 2.0, cell.y);
	float blind = step(0.72, hash(floor(at))) * step(cell.y, 1.0) * smoothstep(0.45, 0.5, cell.y);
	vec3 outside = mix(wall, trim, ledge * step(0.0, UV.x));
	vec3 inside = mix(glass * (0.8 + 0.5 * hash(floor(at) + 3.0)), wall * 0.75, blind * 0.6);
	window -= bar * 0.8;
	ALBEDO = mix(outside, inside, clamp(window, 0.0, 1.0));
	ROUGHNESS = mix(mix(0.9, 0.4, metal), 0.12, window);
	METALLIC = mix(metal * 0.6, 0.25, window);
}
