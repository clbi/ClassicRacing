shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, diffuse_lambert_wrap, specular_disabled, shadows_disabled;
// A puff of dust: noise-eroded, lit by the sun, soft where it meets the ground.

uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;

varying float age;
varying vec2 shift;

void vertex() {
	// Billboard that keeps the particle's own rotation and size.
	float size = length(MODEL_MATRIX[0].xyz);
	float angle = INSTANCE_CUSTOM.x;
	mat2 turn = mat2(vec2(cos(angle), sin(angle)), vec2(-sin(angle), cos(angle)));
	vec3 centre = (VIEW_MATRIX * MODEL_MATRIX[3]).xyz;
	POSITION = PROJECTION_MATRIX * vec4(centre + vec3(turn * VERTEX.xy * size, 0.0), 1.0);
	VERTEX = (inverse(MODELVIEW_MATRIX) * vec4(centre + vec3(turn * VERTEX.xy * size, 0.0), 1.0)).xyz;
	NORMAL = normalize((inverse(MODELVIEW_MATRIX) * vec4(0.0, 0.7, 0.7, 0.0)).xyz);
	age = INSTANCE_CUSTOM.y;
	shift = vec2(float(INSTANCE_ID) * 0.37, float(INSTANCE_ID) * 0.71);
}

void fragment() {
	vec2 from_centre = UV * 2.0 - 1.0;
	float body = 1.0 - smoothstep(0.1, 1.0, length(from_centre));
	float cloud = texture(noise, UV * 0.45 + shift).r * 0.65 + texture(noise, UV * 1.1 + shift.yx).r * 0.35;
	float density = body * smoothstep(0.15 + age * 0.35, 0.75, cloud * 0.8 + body * 0.35);

	float depth = texture(depth_texture, SCREEN_UV).r;
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	float gap = VERTEX.z - behind.z / behind.w;
	// Thin out near the camera too, so that a cloud never slaps flat against it.
	density *= smoothstep(0.0, 0.6, gap) * smoothstep(0.4, 2.0, -VERTEX.z);

	ALBEDO = COLOR.rgb * (0.85 + 0.3 * cloud);
	ALPHA = density * COLOR.a;
}
