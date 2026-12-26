shader_type spatial;
#include "ground.gdshaderinc"

uniform sampler2D moss_color : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D moss_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D needles_color : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D needles_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D undergrowth_color : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D undergrowth_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform float water_level;
// Middle x, middle z and how far out the shore can be.
uniform vec3 lake;

varying vec3 world;
varying vec3 world_normal;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = NORMAL;
}

void fragment() {
	float coarse = texture(noise, world.xz / 53.0).r;
	float middle = texture(noise, world.xz / 9.0).r;
	Layer moss = read_layer(moss_color, moss_normal, world.xz, 2.4);
	Layer needles = read_layer(needles_color, needles_normal, world.xz, 2.0);
	Layer undergrowth = read_layer(undergrowth_color, undergrowth_normal, world.xz, 2.0);
	moss.color *= vec3(0.26, 0.33, 0.16);
	needles.color *= vec3(0.34, 0.31, 0.24);
	undergrowth.color *= vec3(0.6, 1.0, 0.7);

	Layer ground = mix_layers(undergrowth, moss, smoothstep(0.40, 0.55, coarse));
	ground = mix_layers(ground, needles, smoothstep(0.50, 0.62, middle));
	ground.color *= 0.8 + 0.4 * coarse;

	float near_lake = step(distance(world.xz, lake.xy), lake.z);
	float above_water = world.y - water_level + (middle - 0.5) * 0.4;
	float shore = near_lake * (1.0 - smoothstep(0.25, 0.6, above_water));
	ground.color = mix(ground.color, vec3(0.16, 0.13, 0.09) * (0.7 + 0.6 * brightness(needles.color) * 4.0), shore);

	vec3 bumpy = normalize(world_normal + vec3(ground.slope.x, 0.0, ground.slope.y) * 0.8);
	NORMAL = normalize((VIEW_MATRIX * vec4(bumpy, 0.0)).xyz);
	ALBEDO = ground.color;
	ROUGHNESS = mix(1.0, 0.5, shore);
	SPECULAR = 0.2;
}
