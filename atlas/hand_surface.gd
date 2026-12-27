extends RefCounted
## One orientable surface from the wrist to all five fingertips. The three
## interdigital folds share vertices and skin weights between neighbours.
## Model the right hand in its bind frame, then reflect winding for the left.
const AROUND=14
const PALM=44
const COLUMNS=[-.0366,-.018,.0,.0175,.0347]
const WEB_Y=[-.066,-.0735,-.073,-.068,-.061]
const ROOT_Y=[-.068,-.072,-.068,-.063]
const SHAFT=[
	Vector2(.23,1.07),Vector2(.34,.93),Vector2(.40,.98),Vector2(.48,.92),
	Vector2(.59,.88),Vector2(.68,.90),Vector2(.77,.83),Vector2(.89,.78),
	Vector2(.95,.60),Vector2(1.,.08)]
const CROSS=[
	Vector3(.023,.00486,.018),Vector3(.026,-.009,.020),
	Vector3(.029,-.01701,.021),Vector3(.037,-.03969,.023),
	Vector3(.0385,-.051,.0217),Vector3(.039,-.06237,.020)]
var pts:=PackedVector3Array()
var normals:=PackedVector3Array()
var joints:Array[PackedInt32Array]=[]
var blends:Array[PackedFloat32Array]=[]
var faces:=PackedInt32Array()
var uv:=PackedVector2Array()
var webs:Dictionary={}
var side:=1

func add(p:Vector3,a:=0,w:=1.,b:=0,u:=.0)->int:
	p.x*=side
	pts.append(p)
	normals.append(Vector3.ZERO)
	joints.append(PackedInt32Array([a,b,0,0]))
	blends.append(PackedFloat32Array([w,u,1.-w-u,.0]))
	return pts.size()-1

func tri(a:int,b:int,c:int,p:Vector2,q:Vector2,r:Vector2):
	if side<0:
		var tmp=b
		b=c
		c=tmp
		var coord=q
		q=r
		r=coord
	faces.append(a)
	faces.append(b)
	faces.append(c)
	uv.append(p)
	uv.append(q)
	uv.append(r)
	var n=(pts[c]-pts[a]).cross(pts[b]-pts[a])
	normals[a]+=n
	normals[b]+=n
	normals[c]+=n

func link(top:Array,bottom:Array,start:float,end:float,cut:=false):
	var count=top.size()
	for i in count:
		if cut and i>=19 and i<23:continue
		var j=(i+1)%count
		var v=float(i)/count
		var w=float(i+1)/count
		var a=Vector2(start,v)
		var b=Vector2(end,v)
		var c=Vector2(start,w)
		var d=Vector2(end,w)
		tri(top[i],bottom[i],top[j],a,b,c)
		tri(top[j],bottom[i],bottom[j],c,b,d)

func fold(column:int,level:int)->int:
	var key=Vector2i(column,level)
	if webs.has(key):return webs[key]
	var p=Vector3(COLUMNS[column],WEB_Y[column]+.0025*absf(level),-.0007+level*.0059)
	var id:int
	if column==0 or column==4:id=add(p,1+3*clampi(column,0,3),.38)
	else:id=add(p,1+3*(column-1),.32,1+3*column,.32)
	webs[key]=id
	return id

func root_loop(f:int)->Array:
	var band=[]
	for i in AROUND:
		if i in [13,0,1]:
			band.append(fold(f+1,-1 if i==13 else i))
		elif i in [6,7,8]:
			band.append(fold(f,7-i))
		else:
			var a=i*TAU/AROUND
			var x=lerpf(COLUMNS[f],COLUMNS[f+1],.5+.5*cos(a))
			var z=-.002+(.014 if sin(a)<.0 else .015)*sin(a)
			var y=ROOT_Y[f]+.0015*maxf(.0,-sin(a))
			band.append(add(Vector3(x,y,z),1+3*f,.34))
	return band

func fingers_base(loops:Array)->Array:
	# Exclude the two shared edges of each web from the hand perimeter.
	var contour=[loops[3][0],loops[3][1]]
	for f in range(3,-1,-1):
		for k in range(2,7):contour.append(loops[f][k])
	contour.append(loops[0][7])
	contour.append(loops[0][8])
	for f in 4:
		for k in range(9,14):contour.append(loops[f][k])
	assert(contour.size()==PALM)
	return contour

func dorsum(boundary:Array)->Array:
	var bands=[]
	for j in CROSS.size():
		var section=CROSS[j]
		var loop=[]
		for i in PALM:
			var a=TAU*i/PALM
			var u=j/float(CROSS.size()-1)
			var x=section.x*cos(a)
			var y=section.y
			var z=section.z*sin(a)*.974928
			if sin(a)<0.:
				var ridge=.0
				for k in 4:
					var tendon=lerpf((k-1.5)*.007,COLUMNS[k]+.009,smoothstep(.0,.98,u))
					ridge+=exp(-pow((x-tendon)/(.002+.003*u),2.))
				z-=ridge*(.0011+.0024*pow(u,5.))*smoothstep(.0,.31,u)
				z-=.0016*pow(absf(cos(a)),2.)*u
			if j==5:
				var knuckle=pts[boundary[i]]
				x=lerpf(x,knuckle.x*side,.48)
				y+=maxf(.0,knuckle.y+.067)
			loop.append(add(Vector3(x,y,z)))
		if j>0:link(bands[-1],loop,1.+(j-1)*.13,1.+j*.13,j>=2 and j<=4)
		bands.append(loop)
	link(bands[-1],boundary,1.65,1.85)
	# Opening on the radial side. Loop traverses the thenar pad and palm
	# rim before returning underneath the thumb-index fold.
	var port=[]
	for k in [21,20,19]:port.append(bands[4][k])
	for j in [3,2,1]:port.append(bands[j][19])
	for k in [20,21,22,23]:port.append(bands[1][k])
	for j in [2,3,4]:port.append(bands[j][23])
	port.append(bands[4][22])
	return port

func digit(base:Array,f:int,o:Vector3,d:Vector3,length:float,r:float,pivots:Array):
	var lateral=Vector3(-d.y,d.x,0.).normalized()
	var normal=lateral.cross(d).normalized()
	var last=base
	var start=f+2.+.071
	for ring in SHAFT:
		var u=ring.x
		var joint=1 if u<.55 else 2
		var bone=1+3*f+joint
		var weight=smoothstep(pivots[joint]-.10,pivots[joint]+.10,u)
		if f==4 and joint==1:
			# The thick thenar fold rolls around the joint during thumb
			# opposition. Share it over the metacarpal and proximal bone.
			weight=clampf((u-.095)/.546,.0,1.)
		var width=r*ring.y*(1.-.33*u if f==4 else 1.)
		var loop=[]
		for i in AROUND:
			var angle=TAU*i/AROUND
			var p=o+d*length*u+lateral*(cos(angle)*width)-normal*(sin(angle)*width)
			if f!=4:
				# Keep the broad pads and flexion creases, with flatter
				# inner faces where neighbouring phalanges pass each other.
				var breadth=minf(width,.00864 if f<2 else .00819)
				p.x-=lateral.x*cos(angle)*(width-breadth)
			loop.append(add(p,bone,weight,bone-1,1.-weight))
		var end=f+2.+.071+.87*u
		link(last,loop,start,end)
		last=loop
		start=end
	var tip=add(o+d*length*1.003,3+3*f)
	for i in AROUND:
		var v=float(i)/AROUND
		tri(last[i],tip,last[(i+1)%AROUND],Vector2(start,v),Vector2(start+.005,v+.5/AROUND),Vector2(start,v+1./AROUND))

func build(s:int,origins:Array,axes:Array,lengths:Array,widths:Array,pivots:Array)->ArrayMesh:
	side=s
	var bases=[]
	for f in 4:bases.append(root_loop(f))
	bases.append(dorsum(fingers_base(bases)))
	for f in 5:digit(bases[f],f,origins[f],axes[f],lengths[f],widths[f],pivots)
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in faces.size():
		var i=faces[k]
		st.set_uv(uv[k])
		st.set_uv2(Vector2(pts[i].x*side,pts[i].y))
		st.set_normal(normals[i].normalized())
		st.set_bones(joints[i])
		st.set_weights(blends[i])
		st.add_vertex(pts[i])
	st.index()
	return st.commit()
