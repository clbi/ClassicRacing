shader_type spatial;
render_mode cull_disabled, diffuse_burley;
// Branches, leaves and grass: flat cards cut out by their alpha.
// COLOR is a tint, darker deep inside the plant. UV2.x is how much the wind moves a vertex.

uniform sampler2D picture : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
// Fades out between these distances from the camera, or in if fade_in is set.
uniform float fade_from = 0.0;
uniform float fade_to = 0.0;
uniform bool fade_in = false;
uniform float sway = 0.1;
uniform float see_through = 0.35;

varying float visible_share;

float pattern(vec2 pixel) {
	return fract(52.9829189 * fract(dot(floor(pixel), vec2(0.06711056, 0.00583715))));
}

void vertex() {
	vec3 root = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float gust = sin(TIME * 0.7 + root.x * 0.05 + root.z * 0.08) * 0.5 + 0.6;
	float flutter = sin(TIME * 2.3 + at.x * 1.7 + at.z * 1.3 + at.y * 0.6);
	VERTEX.xz += vec2(0.8, 0.5) * UV2.x * sway * gust * flutter;
	float away = distance(root, MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
	visible_share = fade_to > 0.0 ? 1.0 - smoothstep(fade_from, fade_to, away) : 1.0;
	if (fade_in) {
		visible_share = 1.0 - visible_share;
	}
	if (visible_share <= 0.0) {
		VERTEX = vec3(0.0);
	}
}

void fragment() {
	vec4 leaf = texture(picture, UV);
	float grain = pattern(FRAGCOORD.xy);
	if (leaf.a < 0.45 || (fade_in ? 1.0 - grain : grain) > visible_share) {
		discard;
	}
	// The normals already point out from the plant on both sides of the card.
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	ALBEDO = leaf.rgb * COLOR.rgb;
	BACKLIGHT = leaf.rgb * COLOR.rgb * see_through;
	ROUGHNESS = 0.75;
	SPECULAR = 0.25;
}
