shader_type spatial;
#include "res://shaders/hide.gdshaderinc"
void vertex(){ part = floor(COLOR.r*8.0+0.5); fold_ao = COLOR.g; ln = COLOR.b*2.0; rp = CUSTOM0.xyz; blotch = blotches(rp); occ = shelter((MODEL_MATRIX*vec4(VERTEX,1.0)).xyz, VERTEX.y); }
void fragment(){
	if(bitten()) discard;
	vec4 h = texture(hair,UV); vec3 c = coat_of(fleck(UV),h); float eye = abs(part-1.0)<0.3 ? 1.0 : 0.0, wet = smoothstep(0.10,0.40,h.b)*(1.0-eye); float near = smoothstep(0.012,0.0015,length(fwidth(rp)));
	NORMAL_MAP = texture(bumps,UV).rgb; NORMAL_MAP_DEPTH = mix(1.0,0.0,eye);
	float up = (INV_VIEW_MATRIX*vec4(NORMAL,0.0)).y; float shade = mix(0.55,1.0,fold_ao)*mix(1.0,0.78+0.34*h.r,near*(1.0-wet)*(1.0-eye));
	ALBEDO = c*shade; EMISSION = c*shade*fill*mix(0.26,1.0,occ*occ)*mix(0.10,0.42,smoothstep(-0.6,0.9,up)); AO = occ*mix(0.75,1.0,fold_ao)*mix(0.72,1.0,smoothstep(-0.7,0.5,up)); AO_LIGHT_AFFECT = 0.25;
	ROUGHNESS = mix(mix(0.74,0.40,coat_d.w),0.52,wet); SPECULAR = mix(0.10,0.34,wet); BACKLIGHT = c*(part>3.5 ? vec3(0.26,0.18,0.14) : vec3(0.08)); RIM = 0.04*occ*(1.0-wet)*(1.0-eye); RIM_TINT = 0.7;
	if(eye>0.0){          // the eye: dark, wet, and always holding a spark of sky
		vec3 r = (INV_VIEW_MATRIX*vec4(reflect(-VIEW,NORMAL),0.0)).xyz; float sky_ = smoothstep(-0.25,0.7,r.y), spark = smoothstep(0.955,0.985,dot(reflect(-VIEW,NORMAL),normalize(vec3(0.22,0.52,0.83))));
		ALBEDO = mix(ALBEDO,vec3(0.0048,0.0029,0.0020),eye); ROUGHNESS = mix(ROUGHNESS,0.05,eye); SPECULAR = mix(SPECULAR,0.5,eye); EMISSION = mix(EMISSION,max(fill,vec3(0.10))*(vec3(0.085,0.095,0.110)*sky_*sky_+vec3(1.6)*spark)*mix(0.45,1.0,occ),eye);
	}
}
