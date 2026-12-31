shader_type spatial;
render_mode sss_mode_skin; // skin-tuned blur profile

uniform vec4 albedo : source_color = vec4(0.835, 0.592, 0.424, 1.0); // copy from Blender's swatch
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform bool use_albedo_tex = false;

uniform float roughness : hint_range(0.0, 1.0) = 1.0;
uniform float specular : hint_range(0.0, 1.0) = 0.35;

uniform float sss_strength : hint_range(0.0, 1.0) = 0.8;
uniform vec4 transmit_color : source_color = vec4(0.9, 0.3, 0.15, 1.0);
uniform float transmit_depth : hint_range(0.0, 2.0) = 0.15;
uniform float transmit_boost : hint_range(0.0, 2.0) = 0.7;

void fragment() {
    vec3 base = albedo.rgb;
    if (use_albedo_tex) {
        base *= texture(albedo_tex, UV).rgb;
    }
    ALBEDO = base;
    ROUGHNESS = roughness;
    SPECULAR = specular;

    SSS_STRENGTH = sss_strength;
    SSS_TRANSMITTANCE_COLOR = transmit_color;
    SSS_TRANSMITTANCE_DEPTH = transmit_depth;
    SSS_TRANSMITTANCE_BOOST = transmit_boost;
}