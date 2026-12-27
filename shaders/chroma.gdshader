shader_type canvas_item;
uniform sampler2D screen : hint_screen_texture, filter_linear;
uniform float amount = 0.0;
void fragment() {
	vec2 d = (SCREEN_UV - 0.5) * amount;
	COLOR = vec4(texture(screen, SCREEN_UV + d).r, texture(screen, SCREEN_UV).g, texture(screen, SCREEN_UV - d).b, 1.0);
}
