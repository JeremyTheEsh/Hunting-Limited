shader_type spatial;
#include "res://shaders/hide.gdshaderinc"
void vertex(){ part = floor(COLOR.r*8.0+0.5); fold_ao = pow(COLOR.g,1.45); ln = COLOR.b*2.0; rp = CUSTOM0.xyz; blotch = blotches(rp); occ = shelter((MODEL_MATRIX*vec4(VERTEX,1.0)).xyz, VERTEX.y); }
void fragment(){
	if(bitten()) discard;
	if(abs(part-1.0)<0.3){          // the eye: dark, wet, and always holding a spark of sky
		vec3 r = (INV_VIEW_MATRIX*vec4(reflect(-VIEW,NORMAL),0.0)).xyz; float sky_ = smoothstep(0.05,0.8,r.y), spark = smoothstep(0.945,0.975,dot(reflect(-VIEW,NORMAL),normalize(vec3(0.18,0.74,0.64))));
		ALBEDO = vec3(0.0045,0.0026,0.0018); ROUGHNESS = 0.05; SPECULAR = 0.5; EMISSION = max(fill,vec3(0.10))*(vec3(0.060,0.070,0.085)*sky_*sky_+vec3(1.5)*spark)*mix(0.45,1.0,occ); AO = occ;
	} else {
		vec3 h = texture(hair,UV).rgb; vec4 m = texture(mark,UV); vec3 c = coat_of(h,m); float px = length(fwidth(rp)); float near = smoothstep(0.030,0.0018,px);
		// lift the hairs: the way the light changes across a pixel is worked out from the height painted on the map
		float ht = (h.g*0.0016+h.b*0.0022)*(1.0-m.a)*coat_a.a; vec3 dx = dFdx(VERTEX), dy = dFdy(VERTEX); vec3 r1 = cross(dy,NORMAL), r2 = cross(NORMAL,dx); float det = dot(dx,r1); vec3 sg = sign(det)*(dFdx(ht)*r1+dFdy(ht)*r2); if(abs(det)>1e-12) NORMAL = normalize(mix(NORMAL, normalize(abs(det)*NORMAL-sg), near));
		float shade = mix(fold_ao,1.0,0.55*m.r)*mix(1.0,0.72+0.36*h.g,near*0.8*(1.0-m.a));
		float foot = smoothstep(0.12,0.08,rp.y); ALBEDO = c*shade*(1.0+m.a*foot*0.7); EMISSION = c*shade*fill*mix(0.26,1.0,occ*occ)*mix(0.10,0.42,smoothstep(-0.6,0.9,(INV_VIEW_MATRIX*vec4(NORMAL,0.0)).y)); AO = occ*mix(0.75,1.0,fold_ao)*mix(0.72,1.0,smoothstep(-0.7,0.5,(INV_VIEW_MATRIX*vec4(NORMAL,0.0)).y)); AO_LIGHT_AFFECT = 0.25;
		ROUGHNESS = mix(mix(0.72,0.40,coat_d.w),mix(0.42,0.80,foot),m.a); SPECULAR = mix(0.09,mix(0.45,0.12,foot),m.a); BACKLIGHT = c*(part>3.5 ? vec3(0.26,0.18,0.14) : vec3(0.10)); RIM = 0.04*occ*(1.0-m.a); RIM_TINT = 0.7;
	}
}
