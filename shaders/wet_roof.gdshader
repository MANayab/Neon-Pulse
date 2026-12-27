shader_type spatial;
uniform sampler2D grain : repeat_enable;
uniform sampler2D bumps : hint_normal, repeat_enable;
uniform sampler2D reflection : source_color, filter_linear;
varying vec3 world;
void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float scroll = world.z - TIME * 16.0;
	vec2 uv = vec2(world.x, scroll) * 0.25;
	float g = texture(grain, uv).r;
	float puddle = smoothstep(0.45, 0.65, texture(grain, uv * 0.23).r);
	vec3 n = texture(bumps, uv).rgb;
	ALBEDO = mix(vec3(0.07, 0.07, 0.11) * (0.5 + g), vec3(0.02, 0.02, 0.05), puddle);
	METALLIC = mix(0.2, 0.7, puddle);
	ROUGHNESS = mix(0.75, 0.08, puddle);
	NORMAL_MAP = n;
	NORMAL_MAP_DEPTH = 1.0 - puddle * 0.9;
	// planar reflection, rippled by the normal map, strongest in puddles
	vec2 screen = vec2(SCREEN_UV.x, 1.0 - SCREEN_UV.y) + (n.xy - 0.5) * 0.03 * (1.0 - puddle);
	EMISSION = texture(reflection, screen).rgb * mix(0.18, 0.65, puddle);
}
