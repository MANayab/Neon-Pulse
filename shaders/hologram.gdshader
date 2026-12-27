shader_type spatial;
render_mode unshaded, blend_add, cull_disabled;
uniform vec3 tint : source_color = vec3(0.0, 0.9, 1.0);
uniform float beat = 0.0;
void fragment() {
	vec2 cell = floor(vec2(UV.x * 7.0, UV.y * 12.0 + TIME * 3.0));
	float glyph = step(0.55, fract(sin(dot(cell, vec2(12.9, 78.2))) * 43758.5));
	float flicker = 0.75 + 0.25 * step(0.08, fract(sin(floor(TIME * 9.0)) * 91.7));
	ALBEDO = tint * (glyph * 0.8 + 0.15) * flicker * (1.0 + beat);
}
