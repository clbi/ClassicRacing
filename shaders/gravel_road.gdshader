shader_type spatial;
#include "ground.gdshaderinc"
// UV.x is metres from the middle of the road, UV.y metres along it.

uniform sampler2D packed_color : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D packed_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D loose_color : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D loose_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D verge_color : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D verge_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;

varying vec3 world;
varying vec3 world_normal;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = NORMAL;
}

void fragment() {
	float coarse = texture(noise, world.xz / 31.0).r;
	float middle = texture(noise, world.xz / 6.0).r;
	float across = abs(UV.x);
	float wander = (texture(noise, vec2(UV.y / 60.0, 0.3)).r - 0.5) * 0.9;

	Layer packed = read_layer(packed_color, packed_normal, world.xz, 2.6);
	Layer loose = read_layer(loose_color, loose_normal, world.xz, 2.2);
	Layer verge = read_layer(verge_color, verge_normal, world.xz, 2.0);
	// Swedish gravel is grey with a little brown, and paler where it is dry and loose.
	packed.color = mix(vec3(brightness(packed.color)), packed.color, 0.35) * vec3(1.12, 1.06, 0.98);
	loose.color = mix(vec3(brightness(loose.color)), loose.color, 0.4) * vec3(0.70, 0.69, 0.66);
	verge.color *= vec3(0.27, 0.34, 0.17);

	// Wheels have packed two tracks and thrown the loose stones to the middle and the edges.
	float track = 1.0 - smoothstep(0.32, 0.8, abs(across - 0.98 + wander * 0.3));
	float stones = brightness(loose.color);
	float is_loose = smoothstep(0.25, 0.75, 1.0 - track + (stones - 0.25) * 1.5 + (middle - 0.5) * 0.8);
	Layer road = mix_layers(packed, loose, is_loose);
	road.color *= mix(1.0, 0.82, track) * (0.82 + 0.36 * coarse);
	// Damp hollows in the tracks.
	float damp = track * smoothstep(0.6, 0.7, middle * 0.5 + coarse * 0.5);
	road.color *= mix(1.0, 0.55, damp);

	float in_ditch = 1.0 - smoothstep(0.3, 1.2, abs(across - 5.55));
	verge.color *= mix(1.0, 0.5, in_ditch);
	float edge = 3.15 + wander * 0.6 + (middle - 0.5) * 1.1 + (stones - 0.3) * 0.6;
	float grown = smoothstep(edge - 0.1, edge + 0.3, across);
	Layer ground = mix_layers(road, verge, grown);

	vec3 bumpy = normalize(world_normal + vec3(ground.slope.x, 0.0, ground.slope.y) * 0.9);
	NORMAL = normalize((VIEW_MATRIX * vec4(bumpy, 0.0)).xyz);
	ALBEDO = ground.color;
	ROUGHNESS = mix(0.95, 0.42, damp * (1.0 - grown));
	SPECULAR = 0.3;
}
