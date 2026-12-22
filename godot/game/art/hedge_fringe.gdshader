shader_type spatial;
render_mode cull_disabled;
// PT21-5: the leafy fringe along the hedges' top edges (ExteriorBuilder
// `_hedge_fringe`): leaf-spray cards, alpha-cut, both faces, shaded by vertex
// colour. A card on a garden hedge carries the fence's outward direction in UV2
// and is dropped for a camera a short way outside it, like the hedge it sits
// on (fence_cutaway.gdshader); a street hedge's cards carry zero and always draw.

uniform vec4 albedo : source_color = vec4(1.0);
uniform sampler2D albedo_texture : source_color, filter_linear_mipmap, repeat_disable;
uniform float cut_reach = 600.0;

varying vec3 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 outward = vec3(UV2.x, 0.0, UV2.y);
	float beyond = dot(CAMERA_POSITION_WORLD - world_position, outward);
	if (beyond > 0.0 && beyond < cut_reach) {
		discard;
	}
	vec4 leaf = texture(albedo_texture, UV);
	ALBEDO = albedo.rgb * leaf.rgb * COLOR.rgb;
	ALPHA = leaf.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ROUGHNESS = 1.0;
}
