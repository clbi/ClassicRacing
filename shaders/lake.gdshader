shader_type spatial;
render_mode depth_draw_always;

uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform sampler2D behind : hint_screen_texture, filter_linear_mipmap;
uniform sampler2D depth : hint_depth_texture;

varying vec3 world;

float height(vec2 at) {
	return (
		texture(noise, at / 19.0 + TIME * vec2(0.006, 0.003)).r
		+ texture(noise, at / 7.0 - TIME * vec2(0.004, 0.011)).r * 0.5
	);
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float here = height(world.xz);
	vec2 slope = vec2(height(world.xz + vec2(0.3, 0.0)) - here, height(world.xz + vec2(0.0, 0.3)) - here);
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(-slope.x, 0.55, -slope.y)), 0.0)).xyz);
	vec4 bottom = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth, SCREEN_UV).r, 1.0);
	float through = max(0.0, VERTEX.z - bottom.z / bottom.w);
	// Forest lakes are brown and clear only at the very edge.
	vec3 seen = texture(behind, SCREEN_UV).rgb * exp(-through * vec3(0.9, 1.3, 2.0));
	ALBEDO = vec3(0.012, 0.012, 0.008);
	EMISSION = seen * 0.8;
	ROUGHNESS = 0.04;
	SPECULAR = 0.6;
}
