shader_type spatial;
render_mode cull_disabled;
uniform sampler2D tex : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D canopy : repeat_disable, filter_linear;
uniform float land_size = 512.0;
varying float occ;
void vertex(){ vec3 p = (MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; vec2 c = textureLod(canopy, clamp(p.xz/land_size+0.5,0.0,1.0), 0.0).rg; occ = (1.0-0.60*c.r)*(1.0-0.15*c.g); UV.x += INSTANCE_CUSTOM.r; }
void fragment(){
	vec4 c = texture(tex,UV); if(c.a<0.5) discard;
	ALBEDO = FRONT_FACING ? c.rgb*0.56 : vec3(0.42,0.40,0.34); ROUGHNESS = 0.72; SPECULAR = 0.25; AO = occ; AO_LIGHT_AFFECT = 0.25; if(!FRONT_FACING) NORMAL = -NORMAL;
}
