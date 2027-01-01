// How the game's sun and shade fall on him. The names are the game's own: it sets shade_map, shade_from, canopy, land_size, fill and night
// on every deer at once (sky_light, sun_reach and in_woods in body.gd), so he goes dim under the same trees everything else does.
uniform sampler2D canopy : repeat_disable, filter_linear;
uniform sampler2D shade_map : hint_default_white, repeat_disable, filter_linear;
uniform float land_size = 512.0;
uniform float shade_from = 100000.0;
uniform float night = 0.0;
uniform vec3 fill = vec3(0.0);
uniform float sun_ = 0.62;      // the game has a fierce sun and everything in it is painted a good deal darker than life
varying float occ;      // how much of the sky a spot can see
varying float sunny;    // and how much of the sun gets through the trees to it

// A glint may sparkle, but no dot of the picture may outshine the rest of it: one dot of sun on a wet eye, a hundred times too bright for a single
// frame, set off the game's glow and his whole face flashed white. The first test throws out a sum that went wrong altogether
vec3 glint(vec3 s, float most){ float m = max(s.r,max(s.g,s.b)); return !(m<1e9) ? vec3(0.0) : s*min(1.0,most/max(m,1e-6)); }
// With edge smoothing on, the card works out some dots along an edge from a spot just outside the skin, and there everything handed over from corner to
// corner overshoots. Which way his skin faces came out 2 to 20 times too long, now and then more, and one such dot on a hoof or by his eye, lit by the
// sun, was all the flash needed. So whatever is handed over is first brought back to what it can really be. A dot that was right is left as it was
vec3 facing(vec3 n){ float q = dot(n,n); return q>1e-4&&q<1.0001 ? n : q>1e-12&&q<1e12 ? n*inversesqrt(q) : vec3(0.0,0.0,1.0); }
vec3 whole(vec3 c){ return dot(c,c)<1e12 ? c : vec3(0.0); }      // and a sum that went wrong altogether counts as no light at all
float ss(float a, float b, float x){ float t = clamp((x-a)/(b-a),0.0,1.0); return t*t*(3.0-2.0*t); }      // works with a and b either way round
// the floor of thick woods is far darker than the sky above it. up: metres off the ground
float shelter(vec3 w, float up){ vec2 u = abs(w.xz/land_size+0.5); vec2 c = textureLod(canopy, 1.0-abs(1.0-u), 0.0).rg; return (1.0-0.55*c.r*ss(19.0,2.0,up))*(1.0-0.45*c.g*ss(3.6,0.2,up)); }
float sun_through(vec3 w, float up, float deep_){
	vec2 u = abs(w.xz/land_size+0.5); u = 1.0-abs(1.0-u); vec3 s = textureLod(shade_map,u,0.0).rgb;
	float all_ = up<7.0 ? mix(s.g,s.b,up/7.0) : mix(s.b,1.0,ss(7.0,27.0,up));
	return mix(mix(s.r,1.0,ss(4.0,24.0,up)), all_, ss(shade_from*0.78,shade_from,deep_));
}
// the light of the open sky, so a deer in a tree's shadow goes dim instead of black. up: how far the surface faces the sky, -1 to 1
vec3 sky_fill(vec3 c, float up){ float o = clamp(occ,0.0,1.0); return c*fill*mix(0.26,1.0,o*o)*mix(0.10,0.42,ss(-0.6,0.9,up)); }
// what faces the ground sees less light than what faces the sky
float under(float up){ return mix(0.55,1.0,ss(-0.85,0.35,up)); }
