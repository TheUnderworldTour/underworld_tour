shader_type spatial;
render_mode ambient_light_disabled;

uniform vec4 color_a : source_color = vec4(0.235, 0.239, 0.267, 1.0);
uniform vec4 color_b : source_color = vec4(0.333, 0.384, 0.447, 1.0);
uniform float normal_mix : hint_range(0.0, 1.0) = .095;
uniform float light_strength : hint_range(0.0, 4.0) = 1.0;
uniform float ambient_floor : hint_range(0.0, 1.0) = 0.0;

varying vec3 obj_dir_view;

void vertex() {
    obj_dir_view = (MODELVIEW_MATRIX * vec4(VERTEX, 0.0)).xyz;
}

void fragment() {
    NORMAL = normalize(mix(NORMAL, normalize(obj_dir_view), normal_mix));

    ALBEDO = vec3(1.0);
    EMISSION = color_a.rgb;
    SPECULAR = 0.0;
    ROUGHNESS = 1.0;
}

void light() {
    float f = clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION;
    f *= dot(LIGHT_COLOR, vec3(0.333)) * light_strength;
    f = clamp(max(f, ambient_floor), 0.0, 1.0);
    DIFFUSE_LIGHT += pow(f,3.0) * (color_b.rgb - color_a.rgb);
}