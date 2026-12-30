shader_type spatial;
render_mode cull_disabled, alpha_to_coverage;
uniform sampler2D tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
void fragment(){ vec4 c=texture(tex,UV); ALBEDO=c.rgb*COLOR.g*0.55; ALPHA=c.a; ALPHA_SCISSOR_THRESHOLD=0.35; ALPHA_ANTIALIASING_EDGE=0.6; ALPHA_TEXTURE_COORDINATE=UV*vec2(textureSize(tex,0)); ROUGHNESS=1.0; SPECULAR=0.0; if(!FRONT_FACING) NORMAL=-NORMAL; }
