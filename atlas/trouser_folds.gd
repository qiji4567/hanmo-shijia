extends RefCounted
## Three poses of the same sewn panel in bind space. Bending the knee
## gathers the cloth behind it. Flexing the ankle bunches the lower cuff.
const Wardrobe=preload("res://atlas/wardrobe.gd")
const SIDES=44
const RINGS=[
	Vector3(.047,-.55,.052),Vector3(.052,-.538,.057),
	Vector3(.055,-.526,.061),Vector3(.054,-.515,.060),
	Vector3(.066,-.505,.070),Vector3(.068,-.488,.072),
	Vector3(.064,-.468,.071),Vector3(.071,-.405,.077),
	Vector3(.078,-.34,.082),Vector3(.075,-.32,.087),
	Vector3(.084,-.30,.093),Vector3(.099,-.21,.105),
	Vector3(.105,.015,.111),Vector3(.094,.09,.10)
]

static func point(r:Vector3,a:float,pose:int)->Vector3:
	var y=r.y
	var fold=Wardrobe.fold_at(a,y,7)
	var gathered=exp(-pow((y+.476)/.047,2.))
	var line=y+.484+.013*cos(a-.37)+.005*sin(3.*a+y*7.2)
	var calf=.0049*sin(line*212.)+.0019*cos(line*125.+1.7)
	var radial=calf*gathered*smoothstep(-.523,-.493,y)
	var strap=exp(-pow((y+.524)/.011,2.))
	radial-=strap*.0023
	var back=smoothstep(-.83,.89,sin(a))
	var crease=y+.275-.016*sin(a*2.)+.013*cos(a)+.012*sin(a)
	var pinch=exp(-pow(crease/.064,2.))
	var knee=sin(crease*153.)+.34*sin(crease*261.+.44)
	radial+=pinch*(.0018+.001*back)*knee
	if pose==1:
		# Let fabric collect at the hollow of the knee. Pull the long folds
		# taut across the patella without letting the seam move vertically.
		radial+=pinch*(back*.0082*knee-.0017*maxf(0.,-sin(a)))
		y-=.0038*back*pinch*sin(crease*133.)
	elif pose==2:
		var instep=smoothstep(-.37,.88,-sin(a))
		radial+=gathered*instep*.0054*cos(202.*line+.16)
		y+=.0041*instep*gathered
	return Vector3(cos(a)*(r.x*fold+radial),y,sin(a)*(r.z*fold+radial))

static func geometry(mesh:ArrayMesh):
	var rings=[]
	for i in RINGS.size()-1:
		var lo:Vector3=RINGS[i]
		var hi:Vector3=RINGS[i+1]
		var step=.009 if hi.y<-.15 else .029
		var count=maxi(1,ceili((hi.y-lo.y)/step))
		for j in count:rings.append(lo.lerp(hi,float(j)/count))
	rings.append(RINGS[-1])
	var uv=PackedVector2Array()
	var free=PackedVector2Array()
	var indices=PackedInt32Array()
	for j in rings.size():
		for i in range(SIDES+1):
			var y=rings[j].y
			uv.append(Vector2(float(i)/SIDES,y))
			free.append(Vector2(2.,.021+.084*smoothstep(-.51,-.29,y)))
			if i==SIDES or j+1==rings.size():continue
			var k=j*(SIDES+1)+i
			for n in [0,1,SIDES+1,1,SIDES+2,SIDES+1]:indices.append(k+n)
	var base=[]
	var shapes:Array[Array]=[]
	mesh.blend_shape_mode=Mesh.BLEND_SHAPE_MODE_NORMALIZED
	for pose in 3:
		var verts=PackedVector3Array()
		var normals=PackedVector3Array()
		for r in rings:
			for i in range(SIDES+1):verts.append(point(r,TAU*(i%SIDES)/SIDES,pose))
		for j in rings.size():
			var row=j*(SIDES+1)
			for i in range(SIDES+1):
				var along=verts[row+(i+1)%SIDES]-verts[row+posmod(i-1,SIDES)]
				var up=verts[mini(j+1,rings.size()-1)*(SIDES+1)+i]-verts[maxi(0,j-1)*(SIDES+1)+i]
				normals.append(up.cross(along).normalized())
		var arrays=[]
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX]=verts
		arrays[Mesh.ARRAY_NORMAL]=normals
		if pose==0:
			base=arrays
			base[Mesh.ARRAY_TEX_UV]=uv
			base[Mesh.ARRAY_TEX_UV2]=free
			base[Mesh.ARRAY_INDEX]=indices
		else:
			mesh.add_blend_shape("KneePress" if pose==1 else "AnkleGather")
			shapes.append(arrays)
	return [base,shapes]
