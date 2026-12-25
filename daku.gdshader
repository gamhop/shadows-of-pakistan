shader_type spatial;
render_mode cull_disabled;

// Ek hi texture: mask se kapray (R), dhaat wale hisse (G) aur baal (B) ka rang badalta hai
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap;
uniform sampler2D mask_tex : filter_linear;
uniform vec3 cloth_color : source_color;
uniform vec3 accent_color : source_color;
uniform vec3 hair_color : source_color;
uniform vec3 cloth_base : source_color;
uniform vec3 accent_base : source_color;
uniform vec3 hair_base : source_color;
uniform vec3 skin_color : source_color;
uniform float recolor = 1.0;
uniform float bald = 0.0;
uniform float hair_push = 0.0;
uniform float flash = 0.0;

void vertex() {
	VERTEX += NORMAL * textureLod(mask_tex, UV, 0.0).b * hair_push;
}

float lum(vec3 c) {
	return dot(c, vec3(0.3, 0.59, 0.11));
}

vec3 tint(vec3 c, vec3 col, vec3 base) {
	return clamp(col * clamp(lum(c) / max(lum(base), 0.001), 0.25, 2.2), 0.0, 1.0);
}

void fragment() {
	vec3 c = texture(albedo_tex, UV).rgb;
	vec3 m = step(vec3(0.5), texture(mask_tex, UV).rgb) * recolor;
	vec3 hair = mix(tint(c, hair_color, hair_base), skin_color, bald);
	c = mix(c, tint(c, cloth_color, cloth_base), m.r);
	c = mix(c, tint(c, accent_color, accent_base), m.g);
	c = mix(c, hair, m.b);
	ALBEDO = c;
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	ROUGHNESS = 0.8;
	EMISSION = vec3(flash);
}
