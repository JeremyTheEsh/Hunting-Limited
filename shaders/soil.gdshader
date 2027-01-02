shader_type spatial;
render_mode cull_disabled;
// bare dirt a deer has pawed open: same light under the trees as the leaves around it. COLOR.rgb is how damp and deep it is
uniform sampler2D tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic; uniform sampler2D tex_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D mud : source_color, repeat_enable, filter_linear_mipmap_anisotropic; uniform sampler2D mud_n : repeat_enable, filter_linear_mipmap_anisotropic; varying vec2 at; uniform sampler2D canopy : repeat_disable, filter_linear; uniform float land_size = 512.0; varying float occ;
void vertex(){ vec3 w = (MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; at = w.xz; vec2 c = textureLod(canopy, w.xz/land_size+0.5, 0.0).rg; occ = (1.0-0.55*c.r)*(1.0-0.45*c.g); }
// UV2.x runs past 0.8 toward the edge, where crumbs of dirt break up among the leaves instead of stopping at a line
void fragment(){ // the strokes come from tex, the grain of the dirt from a photo of real mud, evened out to one dark, fresh-dug brown
	float s = dot(texture(tex,UV).rgb,vec3(0.3,0.6,0.1))/0.024; vec3 m = texture(mud,at*1.7).rgb; float g = dot(m,vec3(0.3,0.6,0.1))/max(dot(textureLod(mud,at*1.7,9.0).rgb,vec3(0.3,0.6,0.1)),0.001);
	vec3 c = vec3(0.050,0.030,0.019)*mix(1.0,s,0.35)*mix(1.0,g,0.8)*COLOR.rgb; float br = texture(tex_n,UV*3.1).r*0.6+texture(tex,UV*4.3).g*1.6; if(UV2.x > 0.80+0.34*clamp(br-0.12,0.0,1.0)) discard; ALBEDO = c; NORMAL_MAP = mix(texture(tex_n,UV).rgb,texture(mud_n,at*1.7).rgb,0.6); NORMAL_MAP_DEPTH = 0.7; ROUGHNESS = 0.95; SPECULAR = 0.15; AO = occ*COLOR.a; AO_LIGHT_AFFECT = 0.35; if(!FRONT_FACING) NORMAL = -NORMAL; }
