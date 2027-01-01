// The sun past the reach of real shadows. Every few steps the game works out, from a map of all the trees, how much of the sun gets through to
// each square metre (shade.gdshader): r = held back only by trees too far off to cast a real shadow, g = by every tree, b = the same 7 m up.
uniform sampler2D shade_map : hint_default_white, repeat_disable, filter_linear;
uniform float night = 0.0;                // after dark, loose leaves (LOOSE) sink into the floor they lie on instead of shining out of it
uniform float shade_from = 100000.0;      // where real shadows end
float sun_through(vec3 w, float up, float deep_){
	vec2 u = abs(w.xz/land_size+0.5); u = 1.0-abs(1.0-u); vec3 s = textureLod(shade_map,u,0.0).rgb;
	float all_ = up<7.0 ? mix(s.g,s.b,up/7.0) : mix(s.b,1.0,smoothstep(7.0,27.0,up));
	return mix(mix(s.r,1.0,smoothstep(4.0,24.0,up)), all_, smoothstep(shade_from*0.78,shade_from,deep_));
}
// the engine's own plain light, with that let into it
void light(){
	float a = ATTENUATION*(LIGHT_IS_DIRECTIONAL ? clamp(sunny,0.0,1.0)*mix(1.0,LOOSE,night) : 1.0), nl = clamp(dot(NORMAL,LIGHT),0.0,1.0); vec3 c = LIGHT_COLOR*a/PI;
	DIFFUSE_LIGHT += c*(nl+(1.0-nl)*BACKLIGHT);
	vec3 h = normalize(VIEW+LIGHT); float nh = clamp(dot(NORMAL,h),0.0,1.0), nv = max(dot(NORMAL,VIEW),1e-3), r = max(ROUGHNESS*ROUGHNESS,0.002), r2 = r*r, q = nh*nh*(r2-1.0)+1.0;
	float fr = pow(1.0-clamp(dot(LIGHT,h),0.0,1.0),5.0); vec3 s = c*nl*SPECULAR_AMOUNT*(r2/(q*q))*(0.5/mix(2.0*nl*nv,nl+nv,r))*(GLINT+GLINT*10.0*fr); float m = max(s.r,max(s.g,s.b));
	SPECULAR_LIGHT += !(m<1e9) ? vec3(0.0) : s*min(1.0,2.5/max(m,1e-6));      // nothing wet may be so bright for one frame that the glow flares up round it
}
