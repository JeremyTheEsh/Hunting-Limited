// How light sits in fur: soft wrap for the pelt, two faint sheens along the strands, and a glow round the edges when the light is behind him.
varying vec3 strand;      // which way the hair lies here
varying vec4 tuft;        // how far along the hair, how finely it can be made out, how much sheen, and whether this is fur at all. Where it is not, the first says how it shines
void light(){
	vec3 sun = LIGHT_COLOR*ATTENUATION*(LIGHT_IS_DIRECTIONAL ? clamp(sunny,0.0,1.0) : 1.0), L = LIGHT, N = NORMAL; float nl = dot(N,L);
	if(tuft.w>0.5){
		vec3 T = normalize(strand); float s = tuft.x, tl = dot(T,L), tv = dot(T,VIEW), sl = sqrt(max(0.0,1.0-tl*tl)), sv = sqrt(max(0.0,1.0-tv*tv));
		float root = mix(0.80,mix(0.40,1.0,ss(0.0,0.62,s)),tuft.y); s = mix(0.68,s,tuft.y);
		vec3 d = vec3(clamp((nl+0.18)/1.18,0.0,1.0)*mix(0.62,1.0,sl)*root/PI); float edge = clamp(nl*1.5+0.35,0.0,1.0)*tuft.z*ss(0.15,0.7,s);
		d += edge*0.045*pow(max(0.0,sl*sv-(tl+0.10)*(tv+0.10)),7.0);
		d += (pow(clamp(dot(-L,VIEW),0.0,1.0),5.0)*1.1+0.10)*pow(1.0-clamp(dot(N,VIEW),0.0,1.0),2.2)*ss(0.25,1.0,s)*0.55*clamp(nl+0.75,0.0,1.0);
		DIFFUSE_LIGHT += whole(sun*d); SPECULAR_LIGHT += whole(sun*edge*0.007*pow(max(0.0,sl*sv-tl*tv),34.0));
	} else {
		nl = max(nl,0.0); vec3 h = normalize(VIEW+L); float nh = clamp(dot(N,h),0.0,1.0), nv = max(dot(N,VIEW),0.02), r = max(ROUGHNESS*ROUGHNESS,0.002), r2 = r*r, q = nh*nh*(r2-1.0)+1.0, fr = pow(1.0-clamp(dot(L,h),0.0,1.0),5.0);
		DIFFUSE_LIGHT += sun/PI*nl; SPECULAR_LIGHT += glint(sun/PI*nl*SPECULAR_AMOUNT*(r2/(q*q))*(0.5/mix(2.0*nl*nv,nl+nv,r))*(1.0+20.0*fr)*tuft.x,1.1);
	}
}
