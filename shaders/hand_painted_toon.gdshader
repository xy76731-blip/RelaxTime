shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_toon, specular_disabled;

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap;
uniform vec4 tint_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 shadow_color : source_color = vec4(0.68, 0.65, 0.80, 1.0); // 暖紫藍陰影（不死黑）
uniform float shadow_threshold : hint_range(0.0, 1.0) = 0.45;
uniform float shadow_smoothness : hint_range(0.01, 0.5) = 0.08;

void fragment() {
    vec4 tex = texture(albedo_texture, UV);
    ALBEDO = tex.rgb * tint_color.rgb;
}

void light() {
    // 計算受光角度，轉換成柔和的 2D 手繪階調
    float ndotl = dot(NORMAL, LIGHT);
    float diffuse_step = smoothstep(shadow_threshold - shadow_smoothness, shadow_threshold + shadow_smoothness, ndotl * 0.5 + 0.5);
    
    // 在陰影色與受光色之間做平滑過渡
    vec3 toon_light = mix(shadow_color.rgb, LIGHT_COLOR * ATTENUATION, diffuse_step);
    DIFFUSE_LIGHT += toon_light * 0.85;
}
