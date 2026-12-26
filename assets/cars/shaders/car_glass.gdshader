shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, shadows_disabled;
// Window glass: clear when seen straight on, mirror-like at grazing angles.

uniform vec4 tint : source_color = vec4(0.02, 0.035, 0.03, 1.0);
uniform float opacity : hint_range(0.0, 1.0) = 0.22;

void fragment() {
	float edge = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 4.0);
	ALBEDO = tint.rgb;
	METALLIC = 0.0;
	SPECULAR = 0.6;
	ROUGHNESS = 0.02;
	// from the driver's seat the glass is almost invisible
	float outside = smoothstep(0.5, 2.0, length(VERTEX));
	ALPHA = mix(opacity * 0.25, mix(opacity, 0.75, edge), outside);
}
