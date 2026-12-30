shader_type spatial;
render_mode cull_disabled, shadows_disabled;
// Vanes on an arrow you've shot: thin bright plastic the light comes through, never drawn so thin from far off that they vanish
uniform vec3 col : source_color = vec3(0.8,0.3,0.1); 
void vertex(){ float d = length((MODELVIEW_MATRIX*vec4(VERTEX,1.0)).xyz); float px = 2.0*d/(max(abs(PROJECTION_MATRIX[1][1]),0.1)*VIEWPORT_SIZE.y); VERTEX.xy *= clamp(1.15*px/0.0165,1.0,3.0); }
void fragment(){ ALBEDO = col; ROUGHNESS = 0.7; SPECULAR = 0.2; BACKLIGHT = col*0.45; if(!FRONT_FACING) NORMAL = -NORMAL; }
