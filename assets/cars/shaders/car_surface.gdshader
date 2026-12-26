shader_type spatial;
// Car paint and trim: clear coat over the base colour, with road dust that
// settles low on the body and behind the wheels.

uniform vec4 base_color : source_color = vec4(0.5, 0.5, 0.5, 1.0);
uniform float metallic : hint_range(0.0, 1.0) = 0.0;
uniform float roughness : hint_range(0.0, 1.0) = 0.3;
uniform float clearcoat : hint_range(0.0, 1.0) = 1.0;
uniform float flakes : hint_range(0.0, 1.0) = 0.0;
uniform vec4 dust_color : source_color = vec4(0.36, 0.30, 0.23, 1.0);
/// 0 is newly washed, 1 is after a long stage.
uniform float dirt : hint_range(0.0, 1.0) = 0.35;
/// Distance from the car's origin to the front and rear axles.
uniform float half_wheelbase = 1.32;

varying vec3 local;
varying vec3 local_normal;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float value_noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y),
		f.z);
}

void vertex() {
	local = VERTEX;
	local_normal = NORMAL;
}

void fragment() {
	float cloud = value_noise(local * 5.0) * 0.6 + value_noise(local * 17.0) * 0.3 + value_noise(local * 60.0) * 0.1;
	// low on the body
	float low = 1.0 - smoothstep(0.22, 0.85, local.y);
	// thrown up behind each wheel, and over the tail
	float front = exp(-pow((local.z + half_wheelbase - 0.50) * 2.6, 2.0));
	float rear = exp(-pow((local.z - half_wheelbase - 0.50) * 2.2, 2.0));
	float spray = max(front, rear) * (1.0 - smoothstep(0.30, 0.95, local.y));
	float tail = smoothstep(half_wheelbase + 0.75, half_wheelbase + 1.15, local.z) * (1.0 - smoothstep(0.5, 1.1, local.y)) * 0.7;
	float settled = smoothstep(0.6, 1.0, local_normal.y) * 0.18;
	float amount = clamp((low * 0.9 + spray * 0.8 + tail + settled) * (0.35 + 1.1 * cloud), 0.0, 1.0);
	amount = clamp(amount * dirt * 1.9, 0.0, 0.92);

	vec3 flake = vec3(hash(floor(local * 900.0)), hash(floor(local * 900.0) + 7.0), hash(floor(local * 900.0) + 19.0)) - 0.5;
	float near = 1.0 - smoothstep(1.5, 5.0, length(VERTEX));

	ALBEDO = mix(base_color.rgb, dust_color.rgb * (0.8 + 0.4 * cloud), amount);
	METALLIC = metallic * (1.0 - amount);
	ROUGHNESS = mix(roughness, 0.95, sqrt(amount));
	NORMAL = normalize(NORMAL + flake * flakes * near * 0.05);
	CLEARCOAT = clearcoat * (1.0 - smoothstep(0.0, 0.5, amount));
	CLEARCOAT_ROUGHNESS = 0.04;
	SPECULAR = 0.5;
}
