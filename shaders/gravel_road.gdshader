shader_type spatial;
// UV.x is metres from the middle of the road, UV.y metres along it.

uniform sampler2D noise : repeat_enable, filter_linear_mipmap_anisotropic;

const vec3 GRAVEL = vec3(0.33, 0.285, 0.23);
const vec3 PACKED = vec3(0.235, 0.195, 0.15);
const vec3 GRASS = vec3(0.10, 0.16, 0.035);
const vec3 DRY_GRASS = vec3(0.23, 0.215, 0.075);
const vec3 DITCH = vec3(0.07, 0.07, 0.03);

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float coarse = texture(noise, world.xz / 23.0).r;
	float middle = texture(noise, world.xz / 5.0).r;
	float fine = texture(noise, world.xz / 1.3).r;
	float across = abs(UV.x);
	float wander = (coarse - 0.5) * 0.7;

	// Two packed wheel tracks with looser stones between and beside them.
	float track = 1.0 - smoothstep(0.25, 0.75, abs(across - 0.95 + wander * 0.4));
	vec3 road = mix(GRAVEL, PACKED, track * (0.55 + 0.6 * middle));
	float stones = texture(noise, world.xz / 0.37).r;
	road *= 0.45 + 0.6 * fine + 0.5 * stones;
	road *= 0.85 + 0.3 * coarse;

	vec3 verge = mix(GRASS, DRY_GRASS, smoothstep(0.35, 0.7, middle)) * (0.65 + 0.7 * fine);
	float in_ditch = 1.0 - smoothstep(0.4, 1.3, abs(across - 5.55));
	verge = mix(verge, DITCH * (0.6 + 0.8 * fine), in_ditch * 0.75);

	float edge = 3.25 + wander + (fine - 0.5) * 0.9;
	float grown = smoothstep(edge - 0.12, edge + 0.25, across);
	ALBEDO = mix(road, verge, grown);
	ROUGHNESS = 0.95;
	SPECULAR = 0.2;
}
