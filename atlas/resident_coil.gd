extends RefCounted
## A gathered coil. Each meridian winds from the narrow bound base over
## the large outer rolls to a small tucked depression at the crown.
const SIDES=64
const ROWS=30
static var cache:Dictionary={}

static func sample(u:float,v:float,style:int)->Vector3:
	var t=v*PI
	var axis=u*TAU
	var twist=1. if style in [0,2] else -1.
	var around=axis+twist*(v*3.02+.11*sin(2.*t+axis+style))
	var base=maxf(.0,sin(t))
	var swell=pow(base,.73)
	var band=1.-.26*exp(-pow((v-.30)/.108,2.))
	var roll=.039*cos(6.*axis+style+.9*sin(t))+.022*cos(9.*axis+3.*v)+.013*sin(axis*15.+v)
	var radius=(.49+roll+.022*sin(2.*around+style))*swell*band+.002
	var height=-.472*cos(t)-.14*smoothstep(.78,.995,v)
	height+=(.086*sin(around+.61*style)+.45*roll)*swell
	return Vector3(radius*cos(around)+.054*swell*swell,height,.94*radius*sin(around))

static func mesh(style:int)->ArrayMesh:
	if cache.has(style):return cache[style]
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_custom_format(0,SurfaceTool.CUSTOM_RGBA_FLOAT)
	for j in ROWS+1:
		var v=j/float(ROWS)
		for i in SIDES+1:
			var u=i/float(SIDES)
			var across=sample(u+.002,v,style)-sample(u-.002,v,style)
			var flow=sample(u,minf(1.,v+.002),style)-sample(u,maxf(.0,v-.002),style)
			flow=flow.normalized()
			st.set_normal(flow.cross(across).normalized())
			st.set_custom(0,Color(flow.x*.5+.5,flow.y*.5+.5,flow.z*.5+.5,1.))
			st.set_uv(Vector2(u,v))
			st.add_vertex(sample(u,v,style))
	var stride=SIDES+1
	for j in ROWS:
		for i in SIDES:
			var a=j*stride+i
			for index in [a,a+1,a+stride,a+1,a+stride+1,a+stride]:st.add_index(index)
	cache[style]=st.commit()
	return cache[style]
