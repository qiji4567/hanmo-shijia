// In metres from the load-bearing palm. Mirror the same pad distances for
// the hand on the table and the other palm moving with the linen.
float pad(vec2 p, vec2 a, vec2 b, float r) {
	vec2 arm=b-a;
	float k=clamp(dot(p-a,arm)/dot(arm,arm),0.,1.);
	return length(p-a-k*arm)-r;
}
float palm_contact(vec2 p) {
	if(max(abs(p.x),abs(p.y))>.131) return 0.;
	float m=pad(p,vec2(.0,.003),vec2(.0,.047),.032);
	m=min(m,pad(p,vec2(-.023,.039),vec2(-.064,.010),.013));
	m=min(m,pad(p,vec2(-.027,.006),vec2(-.032,-.046),.009));
	m=min(m,pad(p,vec2(-.009,.003),vec2(-.010,-.055),.009));
	m=min(m,pad(p,vec2(.009,.005),vec2(.011,-.046),.009));
	m=min(m,pad(p,vec2(.026,.012),vec2(.032,-.027),.008));
	return .30*(1.-smoothstep(-.009,.008,m))+.18*(1.-smoothstep(.001,.039,m));
}
