// The eye and its reflection in water look through the same air column.
vec3 horizon_radiance(vec3 ray, vec3 panorama_rgb, vec3 solar, float clouds) {
	float up=max(ray.y,0.);
	float daylight=smoothstep(-.12,.13,solar.y);
	float air=exp(-up*5.5);
	float twilight=1.-smoothstep(.015,.27,abs(solar.y+.025));
	float facing=max(dot(ray,solar),0.);
	vec3 sky=1.-exp(-min(panorama_rgb,vec3(3.))*1.72);
	vec3 diffuse=mix(vec3(.64,.72,.79),vec3(.38,.47,.58),sqrt(up));
	sky=mix(sky,diffuse,.20+clouds*.47);
	sky=mix(sky,vec3(.71,.79,.83),air*(.74-clouds*.18));
	// As cloud closes in, the blue gaps fill with diffuse light from the cloud base.
	float blanket=smoothstep(.55,.97,clouds);
	float layer=dot(sky,vec3(.27,.58,.15));
	vec3 gray_cloud=mix(vec3(.42,.46,.49),vec3(.70,.71,.70),clamp(layer*.78+air*.20+.07*facing,0.,1.));
	sky=mix(sky,gray_cloud,blanket*.95);
	vec3 night=mix(vec3(.014,.025,.055),vec3(.075,.099,.14),air);
	vec3 color=mix(night,sky,daylight);
	vec3 sunset=mix(vec3(.46,.44,.54),vec3(.93,.51,.29),facing*facing);
	color=mix(color,sunset,twilight*air*(.39+.41*facing)*(1.-.47*clouds));
	return color+vec3(.84,.42,.18)*twilight*pow(facing,14.)*.29*(1.-clouds);
}
