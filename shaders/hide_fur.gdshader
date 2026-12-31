shader_type spatial;
render_mode cull_back, depth_draw_opaque;
#include "res://shaders/hide.gdshaderinc"
// one thin layer of the outer coat, a little farther out than the last. Only the hairs that stand that high are drawn, so his outline is hair and not a hard edge
uniform float lay = 0.5;
void vertex(){
	part = floor(COLOR.r*8.0+0.5); fold_ao = COLOR.g; ln = COLOR.b*2.0*smoothstep(0.30,0.72,fold_ao); rp = CUSTOM0.xyz; blotch = blotches(rp); occ = shelter((MODEL_MATRIX*vec4(VERTEX,1.0)).xyz, VERTEX.y);
	VERTEX += (NORMAL*0.55+CUSTOM1.xyz*(0.35+0.75*lay))*ln*0.0150*lay;
}
void fragment(){
	if(bitten()) discard;
	float px = length(fwidth(rp)); if(ln<0.02 || px>0.0085) discard; vec4 h = texture(hair,UV); float keep_ = 1.0-smoothstep(0.0040,0.0085,px);
	if(h.r*mix(0.86,1.06,h.a) < 0.30+lay*0.58+(1.0-keep_)*0.35 || h.b>0.06) discard;
	vec3 c = coat_of(fleck(UV),h);
	float shade = mix(0.55,1.0,fold_ao)*(0.86+0.26*lay); ALBEDO = c*shade; EMISSION = c*shade*fill*mix(0.26,1.0,occ*occ)*mix(0.10,0.42,smoothstep(-0.6,0.9,(INV_VIEW_MATRIX*vec4(NORMAL,0.0)).y)); AO = occ; AO_LIGHT_AFFECT = 0.25; ROUGHNESS = 0.74; SPECULAR = 0.08; BACKLIGHT = c*0.18;
}
