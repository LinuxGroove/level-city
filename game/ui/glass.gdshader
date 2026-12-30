shader_type canvas_item;
// Frosted glass: what's behind the plate, blurred and dimmed, under the plate's
// own colour. The plate's alpha is only its soft edge.

uniform sampler2D behind : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float tint : hint_range(0.0, 1.0) = 0.68;
uniform float blur : hint_range(0.0, 6.0) = 3.2;

void fragment() {
	vec4 plate = COLOR;
	// Five looks at a smaller copy, so its pixels don't show as squares.
	vec2 off = SCREEN_PIXEL_SIZE * exp2(blur) * 0.75;
	vec3 seen = textureLod(behind, SCREEN_UV, blur).rgb * 0.28;
	seen += textureLod(behind, SCREEN_UV + off, blur).rgb * 0.18;
	seen += textureLod(behind, SCREEN_UV - off, blur).rgb * 0.18;
	seen += textureLod(behind, SCREEN_UV + vec2(off.x, -off.y), blur).rgb * 0.18;
	seen += textureLod(behind, SCREEN_UV + vec2(-off.x, off.y), blur).rgb * 0.18;
	COLOR = vec4(mix(seen * 0.7, plate.rgb, tint), plate.a);
}
