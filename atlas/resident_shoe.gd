extends RefCounted
## One shared surface for the turned edge, sewn soles and two instep ties.
## All additions travel with the same shin, ankle and forefoot skin.
const SIDES=48
# Height, half-width, toe reach and heel reach from the ankle.
const PROFILE=[
	Vector4.ZERO, Vector4(.0,.035,.100,.048), Vector4(.0,.054,.153,.074),
	Vector4(.002,.060,.162,.081), Vector4(.004,.062,.165,.083),
	Vector4(.006,.061,.164,.082), Vector4(.008,.063,.167,.084),
	Vector4(.011,.063,.167,.084), Vector4(.013,.064,.169,.085),
	Vector4(.015,.064,.169,.085), Vector4(.018,.061,.164,.081),
	Vector4(.019,.059,.163,.080), Vector4(.026,.059,.161,.080),
	Vector4(.035,.059,.155,.079), Vector4(.043,.058,.148,.078),
	Vector4(.052,.056,.135,.076), Vector4(.061,.053,.120,.073),
	Vector4(.071,.052,.104,.071), Vector4(.078,.051,.093,.069),
	Vector4(.084,.052,.084,.068), Vector4(.092,.053,.076,.068),
	Vector4(.098,.055,.072,.068), Vector4(.101,.055,.070,.066),
	Vector4(.104,.058,.069,.068), Vector4(.111,.059,.069,.069),
	Vector4(.115,.058,.067,.066), Vector4(.117,.055,.063,.062),
	Vector4(.113,.048,.054,.055), Vector4(.082,.045,.050,.052)
]

static func point(u:float,r:Vector4)->Vector3:
	var across=cos(TAU*u)
	var along=sin(TAU*u)
	var ankle=smoothstep(.051,.115,r.x)
	var heel_taper=1.-.21*smoothstep(-.15,.86,along)*(1.-ankle)
	var roundness=lerpf(.77,1.,ankle)
	var x=signf(across)*pow(absf(across),roundness)*r.y*heel_taper
	var z=signf(along)*pow(absf(along),roundness)*(r.z if along<0. else r.w)
	var y=-.650+r.x+.008*ankle*along
	var upper=smoothstep(.018,.035,r.x)*(1.-smoothstep(.091,.104,r.x))
	var folds=sin(230.*r.x+6.*along+1.1*cos(13.*u))*.0015+cos(413.*r.x+9.*along)*.00065
	x+=folds*upper*across
	z+=folds*upper*along*.76
	# Rolled raised cord where the toe panel meets the quarter.
	var toe=smoothstep(.68,.96,-along)
	y+=toe*(smoothstep(.031,.061,r.x)-smoothstep(.061,.091,r.x))*.004
	return Vector3(x,y,z)

static func sample(u:float,h:float)->Vector3:
	for i in range(1,PROFILE.size()-2):
		var lo:Vector4=PROFILE[i-1]
		var hi:Vector4=PROFILE[i]
		if h<=hi.x:
			return point(u,lo).lerp(point(u,hi),inverse_lerp(lo.x,hi.x,h))
	return point(u,PROFILE[-3])

static func ties(st:SurfaceTool,side:int):
	const N=52
	const WIDTHS=[-1.,-.86,0.,.86,1.]
	for i in N:
		for j in WIDTHS.size()-1:
			for corner in [0,1,2,1,3,2]:
				var t=float(i+corner%2)/N
				var u=.25+t
				var w=WIDTHS[j+(corner>>1)]
				var h=.073+.023*side*cos(TAU*u)+.0053*w+.003*sin(TAU*u)
				var p=sample(u,h)
				var along=sample(u+.001,h)-sample(u-.001,h)
				var above=sample(u,h+.0005)-sample(u,h-.0005)
				var normal=above.cross(along).normalized()
				var border=1.-smoothstep(.84,1.,absf(w))
				var depth=.0005+.0015*border+.0006*(1.-w*w)
				if side>0:depth+=.0029*(1.-smoothstep(.04,.11,absf(t-.5)))
				depth+=.0027*(1.-smoothstep(.02,.072,minf(t,1.-t))) if side>0 else .0
				st.set_uv(Vector2(u,h))
				st.set_uv2(Vector2(1.,w))
				st.add_vertex(p+normal*depth)

static func make()->ArrayMesh:
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in PROFILE.size()-1:
		for i in SIDES:
			for corner in [0,1,2,1,3,2]:
				var r:Vector4=PROFILE[j+(corner>>1)]
				var u=float(i+corner%2)/SIDES
				st.set_uv(Vector2(u,r.x))
				st.set_uv2(Vector2.ZERO)
				st.add_vertex(point(u,r))
	for side in [-1,1]:ties(st,side)
	st.generate_normals()
	st.index()
	return st.commit()
