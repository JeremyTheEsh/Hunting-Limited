shader_type spatial;
render_mode cull_disabled, shadows_disabled;
// Strings and fence wire: never drawn thinner than about a pixel, so they stay whole lines far off, only fainter
uniform vec3 col : source_color = vec3(0.3); uniform float radius = 0.003; varying float seen;
void vertex(){ float d = length((MODELVIEW_MATRIX*vec4(VERTEX,1.0)).xyz); float need = 0.62*d/(max(abs(PROJECTION_MATRIX[1][1]),0.1)*0.5*VIEWPORT_SIZE.y); seen = clamp(radius/max(need,1e-5),0.35,1.0); VERTEX += NORMAL*max(0.0,need-radius); }
void fragment(){ ALBEDO = col; ROUGHNESS = 0.7; SPECULAR = 0.2; ALPHA = seen; }
