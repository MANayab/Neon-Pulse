shader_type spatial;
render_mode unshaded, blend_add, cull_disabled;
void fragment() {
	float lines = 0.5 + 0.5 * sin(UV.x * 60.0 + sin(UV.x * 17.0) * 4.0);
	float fall = 0.5 + 0.5 * sin((UV.y - TIME * 0.7) * 30.0 + UV.x * 40.0);
	float edge = sin(UV.x * 3.14159);
	ALBEDO = vec3(0.1, 0.6, 1.0) * edge * (0.25 + 0.5 * lines * fall);
}
