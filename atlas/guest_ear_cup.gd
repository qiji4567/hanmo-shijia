extends RefCounted
## Lacquer ear cup. The profile is measured from the standing ring, with
## a closed inner well and two flat carrying ledges for the fingers.
const PROFILE=[
	Vector2(.0,.004),Vector2(.022,.004),Vector2(.023,.0),Vector2(.026,.0),
	Vector2(.027,.002),Vector2(.027,.008),Vector2(.032,.011),Vector2(.036,.015),
	Vector2(.043,.025),Vector2(.047,.034),Vector2(.051,.048),Vector2(.054,.061),
	Vector2(.055,.067),Vector2(.0548,.069),Vector2(.0534,.070),Vector2(.051,.0696),
	Vector2(.050,.068),Vector2(.049,.061),Vector2(.046,.048),Vector2(.042,.034),
	Vector2(.038,.026),Vector2(.032,.019),Vector2(.023,.014),Vector2(.015,.012),
	Vector2(.0,.011)]
const RATIO=.55
const SIDES=72
const STEPS=36
const UNDER=.064
const SURFACE=.070
const WRIST=Vector3(.091,.0414,.078)
static var shape:ArrayMesh
static var lacquer:ShaderMaterial

static func ring(k:int,j:int)->Vector3:
	var a=TAU*j/SIDES
	var radius=PROFILE[k].x
	return Vector3(sin(a)*radius,PROFILE[k].y,cos(a)*radius/RATIO)

static func wing(s:int,j:int,outer:bool,upper:bool)->Vector3:
	var a=PI*(float(j)/STEPS-.5)
	var z=sin(a)*.054
	var x=.046+.054*cos(a)/.86 if outer else .052*sqrt(1.-pow(z*.55/.053,2.))
	return Vector3(s*x,SURFACE if upper else UNDER,z)

static func face(st:SurfaceTool,layer:int,a:Vector3,b:Vector3,c:Vector3):
	var n=(c-a).cross(b-a).normalized()
	if n.length_squared()<.1:return
	for v in [a,b,c]:
		st.set_uv(Vector2(v.x,v.z))
		st.set_uv2(Vector2(layer,v.y))
		st.set_normal(n)
		st.add_vertex(v)

static func prepare():
	if shape:return
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in PROFILE.size()-1:
		var layer=0 if k<6 else 1 if k<12 else 2 if k<16 else 3
		for j in SIDES:
			var a=ring(k,j)
			var b=ring(k,j+1)
			var c=ring(k+1,j)
			var d=ring(k+1,j+1)
			face(st,layer,a,c,b)
			face(st,layer,b,c,d)
	for s in [-1,1]:
		for j in STEPS:
			var from=j if s==1 else j+1
			var to=j+1 if s==1 else j
			var band=[]
			for u in [from,to]:
				band.append_array([wing(s,u,false,true),wing(s,u,true,true),wing(s,u,true,false),wing(s,u,false,false)])
			for k in 4:
				var next=(k+1)%4
				var layer=4 if k==0 else 5
				face(st,layer,band[k],band[next],band[k+4])
				face(st,layer,band[next],band[next+4],band[k+4])
			if j==0 or j==STEPS-1:
				var m=0 if from==0 or from==STEPS else 4
				face(st,5,band[m],band[m+1],band[m+2])
				face(st,5,band[m+2],band[m+3],band[m])
	st.generate_normals()
	st.index()
	shape=st.commit()
	lacquer=ShaderMaterial.new()
	lacquer.shader=preload("res://atlas/guest_lacquer.gdshader")

static func make(actor:Node3D,index:int)->MeshInstance3D:
	prepare()
	var cup=MeshInstance3D.new()
	cup.name="EarCup%d"%index
	cup.mesh=shape
	cup.material_override=lacquer
	actor.add_child(cup)
	return cup
