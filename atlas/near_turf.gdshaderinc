/* World-anchored fragments of blades, seed husks and fine soil relief. Keep
   the long-distance palette; the new layer fades with the pixel footprint. */
vec3 straw_detail(vec2 cell, float width) {
	vec2 tile=floor(cell);
	vec3 bits=fract(vec3(tile.xyx)*vec3(.1031,.1030,.0973));
	bits+=dot(bits,bits.yzx+33.33);
	vec3 roll=fract((bits.xxy+bits.yzz)*bits.zyx);
	vec2 blade=fract(cell)-.5-(roll.xy-.5)*.22;
	float angle=roll.z*6.283185;
	vec2 axis=vec2(cos(angle),sin(angle));
	float along=dot(blade,axis)*mix(1.,2.8,fract(roll.y*81.));
	float across=dot(blade,vec2(-axis.y,axis.x))+.38*along*along;
	float rim=.029*(1.-smoothstep(.08,.34,abs(along)));
	float tip=1.-smoothstep(.24,.35,abs(along));
	float edge=max(width,.005);
	float fibre=(1.-smoothstep(-edge,edge,abs(across)-rim))*tip;
	float occlusion=(1.-smoothstep(.015,.085+edge,abs(across-.027)))*tip;
	float scatter=smoothstep(.32,.72,fract(roll.x*13.));
	return vec3(fibre*scatter,occlusion*scatter,roll.x);
}

void near_turf(inout vec3 color, inout vec3 normal_view, mat3 to_view, vec2 p,
		float pixel, float exposed, float turf, sampler2D grit_map, sampler2D moss_map) {
	float blend=exposed*(1.-smoothstep(.002,.014,pixel));
	if (blend<.001) return;
	// The world map wraps at 65536 m. Integer texture periods prevent seams.
	vec2 q=mod(p,64.);
	float level=max(0.,log2(max(pixel,.0001)*float(textureSize(grit_map,0).x)*2.25));
	vec2 uv=q*2.25;
	vec2 h=vec2(max(.0015,pixel)*2.25,0.);
	vec3 speck=textureLod(grit_map,uv,level).rgb;
	vec2 slope=speck.gg-vec2(textureLod(grit_map,uv+h.xy,level).g,textureLod(grit_map,uv+h.yx,level).g);
	vec3 moss=textureLod(moss_map,vec2(q.x+q.y,q.x-q.y)*1.5,level).rgb;
	float variation=clamp((speck.g-.37)*1.21+(moss.g-.42)*.85,-.36,.36);
	vec3 bed=color*(1.+variation);
	vec3 straw=straw_detail(vec2(15.*q.x-6.*q.y,6.*q.x+15.*q.y),pixel*11.);
	float straw_mix=turf*(.54+.46*smoothstep(.21,.58,moss.g))*(1.-smoothstep(.001,.005,pixel));
	bed*=1.-.38*straw.y*straw_mix;
	bed=mix(bed,mix(color*vec3(.54,.71,.56),vec3(.63,.51,.27),straw.z),.79*straw.x*straw_mix);
	color=mix(color,bed,blend);
	normal_view=normalize(normal_view+to_view*vec3(slope.x,0.,slope.y)*blend*.95);
}
