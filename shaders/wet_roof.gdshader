shader_type spatial;
varying vec3 world;
void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float scroll = world.z - TIME * 16.0;
	float puddle = smoothstep(0.3, 1.0, sin(scroll * 0.4 + sin(world.x * 2.0)) * sin(world.x * 3.1 + scroll * 0.13));
	float streak = puddle * (0.5 + 0.5 * sin(world.x * 14.0));
	ALBEDO = vec3(0.025, 0.025, 0.07);
	METALLIC = 0.7;
	ROUGHNESS = 0.15;
	EMISSION = mix(vec3(0.0, 0.5, 0.7), vec3(0.6, 0.05, 0.45), step(0.0, world.x)) * streak * 0.5;
}
