shader_type spatial;
// Wind sway for ground cover drawn by a ScatterField (MultiMesh). Same look as
// the model's StandardMaterial3D (albedo, texture, alpha scissor); vertices
// bend sideways in proportion to their height above the model's base, with a
// per-instance phase taken from the instance's world position.
render_mode cull_disabled, diffuse_lambert, specular_disabled;

uniform vec4 albedo : source_color = vec4(1.0);
uniform sampler2D albedo_texture : source_color, filter_linear_mipmap, repeat_enable;
uniform bool use_texture = false;
uniform float alpha_scissor = 0.0;
uniform float strength = 1.5;
uniform float speed = 1.6;

void vertex() {
	vec3 base = MODEL_MATRIX[3].xyz;
	float phase = base.x * 0.013 + base.z * 0.017;
	float h = max(VERTEX.y, 0.0);
	float w = sin(TIME * speed + phase) + 0.35 * sin(TIME * speed * 2.3 + phase * 1.7);
	VERTEX.x += w * strength * h;
	VERTEX.z += w * strength * 0.5 * h;
}

void fragment() {
	vec4 c = albedo;
	if (use_texture) {
		c *= texture(albedo_texture, UV);
	}
	if (alpha_scissor > 0.0 && c.a < alpha_scissor) {
		discard;
	}
	ALBEDO = c.rgb;
	ROUGHNESS = 1.0;
}
