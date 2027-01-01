shader_type canvas_item;
render_mode unshaded, blend_disabled;
// Looks down on the whole property. From each spot, walk toward the sun through a map of trunks, crowns and evergreens until you are above the trees.
// The steps get longer and the map blurrier as they go, so a shadow is crisp near its tree and soft a long way off, which is what a real one does.
uniform sampler2D woods : repeat_disable, filter_linear_mipmap;      // trunks, evergreen crowns, bare crowns, low evergreens: how much each stops, per metre
uniform sampler2D height : repeat_disable, filter_nearest;
uniform float land_size = 512.0; uniform float cell = 2.0;
uniform vec3 to_sun = vec3(0.0,1.0,0.0); uniform vec2 eye; uniform float cast = 80.0;      // trees nearer than this cast shadows of their own
vec2 fold(vec2 u){ u = abs(u); return 1.0-abs(1.0-u); }
float land(vec2 u){ vec2 g = u*(float(textureSize(height,0).x)-1.0); ivec2 i = ivec2(g); vec2 f = fract(g); ivec2 m = textureSize(height,0)-1; return mix(mix(texelFetch(height,i,0).r,texelFetch(height,min(i+ivec2(1,0),m),0).r,f.x),mix(texelFetch(height,min(i+ivec2(0,1),m),0).r,texelFetch(height,min(i+ivec2(1,1),m),0).r,f.x),f.y); }
vec2 through(vec2 p, float y0){
	float flat_ = max(length(to_sun.xz),0.02); vec2 d = to_sun.xz/flat_; float rise = to_sun.y/flat_, slant = 1.0/flat_, texel = land_size/float(textureSize(woods,0).x);
	float x = 0.9; vec2 dark = vec2(0.0); float hill = 0.0;
	for(int i=0;i<40;i++){
		float dx = 0.75+x*0.115; vec2 q = p+d*(x+dx*0.5); vec2 u = fold(q/land_size+0.5); float y = y0+(x+dx*0.5)*rise, up = y-land(u); x += dx;
		if(up>31.0) break;
		vec4 w = textureLod(woods,u,max(0.0,log2(dx/texel)));
		hill = max(hill, smoothstep(0.0,-0.6-0.01*x,up)*smoothstep(4.0,14.0,x));
		float limbs = w.b*smoothstep(4.0,9.0,up)*smoothstep(25.0,17.0,up)*dx*slant;
		float rest = w.r*smoothstep(25.0,9.0,up)*dx + (w.g*smoothstep(11.0,15.0,up)*smoothstep(31.0,25.0,up)+w.a*smoothstep(6.0,2.5,up))*dx*slant;
		float off = smoothstep(cast-9.0,cast+5.0,distance(q,eye));
		dark += vec2(limbs*mix(0.55,1.0,off)+rest*off, limbs+rest);      // fine twigs never cast a real shadow, even close by
	}
	dark = vec2(0.85,1.35)*(1.0-exp(-dark/vec2(0.85,1.35)));      // however thick the woods, a little sun always finds its way down
	return exp(-dark)*(1.0-hill);
}
void fragment(){
	vec2 p = (UV-0.5)*land_size; if(distance(p,eye)>420.0){ COLOR = vec4(0.3,0.3,0.45,1.0); }
	else { float g = land(UV); vec2 a = through(p,g+0.25); COLOR = vec4(a, through(p,g+7.0).y, 1.0); }
}
