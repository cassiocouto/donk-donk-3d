shader_type spatial;
// Stylised ground for the generated terrain: grass with mottled patches, bare
// dirt where a low-frequency noise dips, rock on steep faces. The terrain mesh
// has flat (per-face) normals, so each facet gets one material — the low-poly
// look. Colours come from uniforms so the generator / stage tint can tune them.
render_mode diffuse_lambert, specular_disabled;

uniform vec3 grass_dark : source_color = vec3(0.20, 0.36, 0.16);
uniform vec3 grass_light : source_color = vec3(0.33, 0.48, 0.20);
uniform vec3 dirt : source_color = vec3(0.44, 0.35, 0.24);
uniform vec3 rock : source_color = vec3(0.50, 0.47, 0.43);
uniform vec3 tint : source_color = vec3(1.0);
uniform sampler2D noise : filter_linear, repeat_enable;
uniform float noise_scale = 0.0021;   // 1 / world units
uniform float dirt_amount = 0.30;     // share of the ground that's bare dirt
uniform float rock_slope = 0.86;      // normal.y below this turns to rock

varying vec3 world_pos;
varying vec3 world_normal;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float n1 = texture(noise, world_pos.xz * noise_scale).r;
	float n2 = texture(noise, world_pos.xz * noise_scale * 5.0 + vec2(0.37, 0.71)).r;
	vec3 g = mix(grass_dark, grass_light, smoothstep(0.35, 0.68, n1));
	g *= 0.9 + 0.2 * n2;
	float d = 1.0 - smoothstep(dirt_amount - 0.04, dirt_amount + 0.04, n1);
	vec3 c = mix(g, dirt * (0.92 + 0.16 * n2), d);
	float r = 1.0 - smoothstep(rock_slope - 0.04, rock_slope + 0.04, world_normal.y);
	c = mix(c, rock * (0.9 + 0.2 * n2), r);
	ALBEDO = c * tint;
	ROUGHNESS = 1.0;
}
