// Shared by the road and the forest floor. Textures are laid flat on the world, in metres.

uniform sampler2D noise : repeat_enable, filter_linear_mipmap;

struct Layer {
	vec3 color;
	vec2 slope;
};

// Two differently turned copies mixed by noise hide that the picture repeats.
Layer read_layer(sampler2D colors, sampler2D normals, vec2 place, float size) {
	vec2 a = place / size;
	vec2 b = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * place / (size * 1.37) + 0.37;
	float share = smoothstep(0.42, 0.58, texture(noise, place / 17.0).r);
	vec2 slope_a = texture(normals, a).xy * 2.0 - 1.0;
	vec2 slope_b = mat2(vec2(0.8, -0.6), vec2(0.6, 0.8)) * ((texture(normals, b).xy * 2.0 - 1.0) * vec2(1.0, -1.0));
	Layer layer;
	layer.color = mix(texture(colors, a).rgb, texture(colors, b).rgb, share);
	layer.slope = mix(slope_a * vec2(1.0, -1.0), slope_b, share);
	return layer;
}

Layer mix_layers(Layer a, Layer b, float share) {
	Layer layer;
	layer.color = mix(a.color, b.color, share);
	layer.slope = mix(a.slope, b.slope, share);
	return layer;
}

float brightness(vec3 color) {
	return dot(color, vec3(0.3, 0.6, 0.1));
}
