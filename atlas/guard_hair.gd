extends RefCounted
## Sample the skinned animal once per shared mesh. Roots and tips carry the
## interpolated joint weights of their follicle. No particles or CPU updates.
static var library:Dictionary={}
var rng:=RandomNumberGenerator.new()
var pos:=PackedVector3Array()
var normal:=PackedVector3Array()
var colour:=PackedColorArray()
var uv:=PackedVector2Array()
var uv2:=PackedVector2Array()
var joints:=PackedInt32Array()
var weights:=PackedFloat32Array()
var indices:=PackedInt32Array()

static func shared(source:Mesh,kind:String)->ArrayMesh:
	if not library.has(source):
		library[source]=new().grow(source,kind)
	return library[source]

func grow(source:Mesh,kind:String)->ArrayMesh:
	rng.seed=4127
	var wolf:=kind=="狼"
	var draft:=kind in ["马","驴"]
	var surface:=source.surface_get_arrays(0)
	var points:PackedVector3Array=surface[Mesh.ARRAY_VERTEX]
	var ns:PackedVector3Array=surface[Mesh.ARRAY_NORMAL]
	var palette:PackedColorArray=surface[Mesh.ARRAY_COLOR]
	var tags:PackedVector2Array=surface[Mesh.ARRAY_TEX_UV2]
	var links:PackedInt32Array=surface[Mesh.ARRAY_BONES]
	var influence:PackedFloat32Array=surface[Mesh.ARRAY_WEIGHTS]
	var faces:PackedInt32Array=surface[Mesh.ARRAY_INDEX]
	var density:=7900. if wolf else (2400. if draft else 5150.)
	for i in range(0,faces.size(),3):
		var a:=faces[i]
		var b:=faces[i+1]
		var c:=faces[i+2]
		var zone:=roundi(tags[a].y)
		if zone not in [1,2]: continue
		var ab:=points[b]-points[a]
		var ac:=points[c]-points[a]
		var area:=ab.cross(ac).length()*.5
		var tail:=links[4*a] in [8,9]
		var face:=points[a].x>(.62 if wolf else (.87 if draft else .68))
		var ruff:=wolf and zone==2 and points[a].x>.31 and points[a].x<.715
		var coverage:=2.24 if face or tail else (1. if zone==2 else .58)
		if ruff:coverage=2.95
		var count:=floori(area*density*coverage+rng.randf())
		if count==0: continue
		# Each loft triangle spans two rings with at most two weights each.
		var ids:=PackedInt32Array()
		for v in [a,b,c]:
			for j in 2:
				var id:=links[4*v+j]
				if not ids.has(id): ids.append(id)
		assert(ids.size()<=4)
		var blend:Array[Vector4]=[]
		for v in [a,b,c]:
			var w:=Vector4.ZERO
			for j in 2: w[ids.find(links[v*4+j])]+=influence[v*4+j]
			blend.append(w)
		ids.resize(4)
		for k in count:
			var u:=rng.randf()
			var v:=rng.randf()
			if u+v>1.:
				u=1.-u
				v=1.-v
			var t:=1.-u-v
			var root:=points[a]+ab*u+ac*v
			if root.y<.134 or root.x>(.928 if wolf else (1.24 if draft else .966)): continue
			var n:Vector3=(ns[a]*t+ns[b]*u+ns[c]*v).normalized()
			if n.length_squared()<.5: continue
			var neck:=smoothstep(.2,.47,root.x)*(1.-smoothstep(.54,.75,root.x))
			var direction:=Vector3(-1.,-.34-.89*neck,.17*signf(root.z))
			if tail: direction=Vector3(-.96,-.84,0.)
			elif zone==1: direction=Vector3(-.18,-1.,0.)
			elif face: direction=Vector3(-1.,-.08-.37*absf(n.z),0.)
			# Sweep the throat downwards and part the winter ruff below
			# the ear. Adjacent follicles share a large-scale comb direction.
			var cheek:=0.
			if wolf and zone==2 and not tail:
				cheek=smoothstep(.41,.60,root.x)*(1.-smoothstep(.663,.768,root.x))
				cheek*=smoothstep(.042,.117,absf(root.z))*(1.-smoothstep(.993,1.07,root.y))
				direction=direction.lerp(Vector3(-.71,-.77,.54*signf(root.z)),cheek)
			var along:=direction.slide(n)
			if along.length_squared()<.001: along=Vector3.BACK.slide(n)
			var swirl:=.19*sin(38.*root.x+10.*absf(root.z)+sin(root.y*27.))+.12*sin(51.*root.y)
			along=along.normalized().rotated(n,rng.randf_range(-.26,.26)+signf(root.z)*swirl)
			var length:=.026 if wolf else (.011 if kind=="马" else .016)
			length*=rng.randf_range(.57,1.45)
			if tail: length*=1.75
			elif face or zone==1: length*=.49
			elif wolf: length*=1.+.87*neck
			length=lerpf(length,.051*(1.+swirl)*rng.randf_range(.70,1.18),cheek) if cheek>.0 else length
			var tilt:=rng.randf_range(.24,.68) if wolf else rng.randf_range(.16,.44)
			var axis:Vector3=(along+n*(tilt+.33*cheek)).normalized()
			var side:=n.cross(along).rotated(axis,rng.randf_range(-1.2,1.2))
			var radius:=minf(.00078,length*.058)*rng.randf_range(.6,1.28)
			radius*=1.+.64*cheek
			var foot:=root-axis*length*.09
			var w:Vector4=blend[0]*t+blend[1]*u+blend[2]*v
			var tint:Color=(palette[a]*t+palette[b]*u+palette[c]*v)*rng.randf_range(.90,1.11)
			var silver:=rng.randf() if wolf else 0.
			var start:=pos.size()
			for j in 3:
				pos.append(root+axis*length if j==2 else foot+side*radius*(1. if j==1 else -1.))
				normal.append((n+along*.19).normalized() if j==2 else n)
				uv.append(Vector2(root.x,root.y))
				uv2.append(Vector2(root.z,5.+zone))
				tint.a=1. if j==2 else 0.
				var fibre:=tint
				if wolf and j==2:
					# A mixture of pale ends and banded dark guard hairs.
					fibre=tint.lerp(Color(.94,.89,.80,1.),smoothstep(.66,.96,silver)*.36)
					fibre=fibre.darkened(.33*(1.-smoothstep(.11,.30,silver)))
				colour.append(fibre)
				joints.append_array(ids)
				weights.append_array(PackedFloat32Array([w.x,w.y,w.z,w.w]))
			indices.append_array(PackedInt32Array([start,start+1,start+2,start+2,start+1,start]))
	var data:=[]
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX]=pos
	data[Mesh.ARRAY_NORMAL]=normal
	data[Mesh.ARRAY_COLOR]=colour
	data[Mesh.ARRAY_TEX_UV]=uv
	data[Mesh.ARRAY_TEX_UV2]=uv2
	data[Mesh.ARRAY_BONES]=joints
	data[Mesh.ARRAY_WEIGHTS]=weights
	data[Mesh.ARRAY_INDEX]=indices
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	return mesh
