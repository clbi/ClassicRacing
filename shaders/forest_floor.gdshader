shader_type spatial;

uniform sampler2D noise : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float water_level;
// Middle x, middle z and how far out the shore can be.
uniform vec3 lake;

const vec3 MOSS = vec3(0.09, 0.14, 0.03);
const vec3 BLUEBERRY = vec3(0.05, 0.10, 0.03);
const vec3 NEEDLES = vec3(0.13, 0.085, 0.04);
const vec3 SAND = vec3(0.27, 0.22, 0.14);

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float coarse = texture(noise, world.xz / 61.0).r;
	float middle = texture(noise, world.xz / 11.0).r;
	float fine = texture(noise, world.xz / 1.9).r;
	vec3 ground = mix(BLUEBERRY, MOSS, smoothstep(0.35, 0.65, coarse));
	ground = mix(ground, NEEDLES, smoothstep(0.52, 0.72, middle) * 0.7);
	ground *= 0.6 + 0.8 * fine;
	float near_lake = step(distance(world.xz, lake.xy), lake.z);
	float shore = 1.0 - smoothstep(0.25, 0.6, world.y - water_level + (fine - 0.5) * 0.3);
	ALBEDO = mix(ground, SAND * (0.7 + 0.5 * fine), shore * near_lake);
	ROUGHNESS = 1.0;
	SPECULAR = 0.1;
}
