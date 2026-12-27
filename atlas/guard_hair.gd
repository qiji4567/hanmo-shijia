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
	comb(source.surface_get_arrays(0),kind)
	return finish()

# Operate only on the snapshot and this generator's private buffers.
# Keep both the source mesh read and the final upload on the main thread.
func comb(surface:Array,kind:String)->void:
	rng.seed=4127
	var wolf:=kind=="狼"
	var stag:=kind=="马鹿"
	var draft:=kind in ["马","驴"]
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
		var mane:=stag and zone==2 and points[a].x>.23 and points[a].x<.68
		# The orbital fur is short and dense. Keep it out of the moving
		# lids, including on calves with a shorter nasal bridge.
		if draft and face and zone==2 and points[a].y>1.65:
			coverage=4.25 if kind=="马" else 4.80
		if not draft and face and zone==2:
			coverage=3.5 if wolf else 5.4
		if ruff:coverage=2.95
		if mane:coverage=2.15
		var count:=floori(area*density*coverage+rng.randf())
		if count==0: continue
		# A trunk ring can also carry its near shoulder or haunch.
		# Keep all active channels when interpolating the follicle.
		var ids:=PackedInt32Array()
		for v in [a,b,c]:
			for j in 4:
				if influence[4*v+j]<=0.:continue
				var id:=links[4*v+j]
				if not ids.has(id): ids.append(id)
		assert(ids.size()<=4)
		var blend:Array[Vector4]=[]
		for v in [a,b,c]:
			var w:=Vector4.ZERO
			for j in 4:
				if influence[v*4+j]>0.:w[ids.find(links[v*4+j])]+=influence[v*4+j]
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
			if draft and root.x>(1.145 if kind=="驴" else 1.224) and root.y<1.823:continue
			var orbit:=0.
			var ridge:=0.
			var eye_y:=1.011 if wolf else 1.495
			if draft and root.x>.85 and root.y>1.56:
				eye_y=1.912 if kind=="驴" else 2.047
				var eye_x:=.931 if kind=="驴" else .982
				var gap:=Vector2((root.x-eye_x)*.69,root.y-eye_y).length()
				if gap<.039 and absf(root.z)>.081:continue
				orbit=(1.-smoothstep(.051,.126,gap))*smoothstep(.054,.122,absf(root.z))
				ridge=smoothstep(eye_x-.035,eye_x+.097,root.x)
			if not draft and zone==2 and face:
				var eye_x:=.756 if wolf else .782
				var eye_gap:=Vector2((root.x-eye_x)*.72,root.y-eye_y).length()
				if eye_gap<.033 and absf(root.z)>.039:continue
				orbit=(1.-smoothstep(.046,.105,eye_gap))*smoothstep(.026,.074,absf(root.z))
				ridge=smoothstep(eye_x-.035,eye_x+.103,root.x)
			var n:Vector3=(ns[a]*t+ns[b]*u+ns[c]*v).normalized()
			if n.length_squared()<.5: continue
			var neck:=smoothstep(.2,.47,root.x)*(1.-smoothstep(.54,.75,root.x))
			var direction:=Vector3(-1.,-.34-.89*neck,.17*signf(root.z))
			if tail: direction=Vector3(-.96,-.84,0.)
			elif zone==1: direction=Vector3(-.18,-1.,0.)
			elif face: direction=Vector3(-1.,-.08-.37*absf(n.z),0.)
			# Sweep the throat downwards and part the winter ruff below
			# the ear. Adjacent follicles share a large-scale comb direction.
			# The long coat fans over the scapula and haunch, following
			# the short downward nap of the leg where the two meet.
			var skirt:=0.
			if draft and not tail:
				var hind:=root.x<-.12
				var drop:float=(1.326 if hind else 1.255)-root.y
				var centre:float=(-.536 if hind else .472)+drop*(.46 if hind else -.31)
				skirt=(1.-smoothstep(.09,.305,absf(root.x-centre)))*smoothstep(.02,.297,drop)
				skirt*=smoothstep(.08,.224,absf(root.z))*(1.-smoothstep(.42,.73,drop))
				direction=direction.lerp(Vector3(.46 if hind else -.31,-1.,.11*signf(root.z)),skirt)
			if not draft and not wolf and not tail and (zone==2 or absf(tags[a].y-1.25)<.01):
				var slope:float=-.46 if root.x<-.1 else .31
				var drop:=.91-root.y
				var x0:float=(-.43 if root.x<-.1 else .28)-slope*drop
				skirt=(1.-smoothstep(.055,.224,absf(root.x-x0)))*smoothstep(.028,.215,drop)
				skirt*=smoothstep(.045,.14,absf(root.z))
				if zone==1:
					skirt*=1.-smoothstep(.26,.43,drop)
				direction=direction.lerp(Vector3(-slope,-1.,.11*signf(root.z)),skirt)
			if wolf and zone==2:
				var shoulder:=1.-smoothstep(.054,.19,absf(root.x-.21))
				var hip:=1.-smoothstep(.058,.20,absf(root.x+.39))
				skirt=maxf(shoulder,hip)*smoothstep(.083,.16,absf(root.z))
				skirt*=smoothstep(.44,.58,root.y)*(1.-smoothstep(.70,.87,root.y))
				direction=direction.lerp(Vector3(-.38+.46*hip,-1.,.14*signf(root.z)),skirt)
			var cheek:=0.
			if wolf and zone==2 and not tail:
				cheek=smoothstep(.41,.60,root.x)*(1.-smoothstep(.663,.768,root.x))
				cheek*=smoothstep(.042,.117,absf(root.z))*(1.-smoothstep(.993,1.07,root.y))
				direction=direction.lerp(Vector3(-.71,-.77,.54*signf(root.z)),cheek)
			var collar:=0.
			if mane:
				collar=smoothstep(.23,.42,root.x)*(1.-smoothstep(.54,.68,root.x))
				collar*=smoothstep(.81,.97,root.y)*(1.-smoothstep(1.25,1.44,root.y))
				direction=direction.lerp(Vector3(-.49,-1.,.30*signf(root.z)),collar)
			if orbit>0. or ridge>0.:
				# Part the hair around the orbital rim. Growth on the
				# bridge follows the slope towards the brow.
				var fan_y:=smoothstep(-.024,.032,root.y-eye_y)*1.24-.68
				direction=direction.lerp(Vector3(-1.,.92 if draft else .27,.08*signf(root.z)),ridge)
				direction=direction.lerp(Vector3(-.75,fan_y,.19*signf(root.z)),orbit)
			var along:=direction.slide(n)
			if along.length_squared()<.001: along=Vector3.BACK.slide(n)
			var swirl:=.19*sin(38.*root.x+10.*absf(root.z)+sin(root.y*27.))+.12*sin(51.*root.y)
			along=along.normalized().rotated(n,rng.randf_range(-.26,.26)+signf(root.z)*swirl)
			var length:=.026 if wolf else (.011 if kind=="马" else .016)
			length*=rng.randf_range(.57,1.45)
			if tail: length*=1.75
			elif face or zone==1: length*=.49
			elif wolf: length*=1.+.87*neck+.49*skirt
			if not wolf:length*=1.+(.68 if zone==1 else .29)*skirt
			length=lerpf(length,.051*(1.+swirl)*rng.randf_range(.70,1.18),cheek) if cheek>.0 else length
			var tilt:=rng.randf_range(.24,.68) if wolf else rng.randf_range(.16,.44)
			if collar>.0:
				length*=1.+1.42*collar
				tilt+=.18*collar
			var facial:=maxf(orbit,ridge)
			length*=1.-.27*facial
			tilt*=1.-.32*facial
			var axis:Vector3=(along+n*(tilt+.33*cheek)).normalized()
			var side:=n.cross(along).rotated(axis,rng.randf_range(-1.2,1.2))
			var radius:=minf(.00078,length*.058)*rng.randf_range(.6,1.28)
			radius*=1.+.64*cheek+.37*collar
			radius*=1.-.19*facial
			var foot:=root-axis*length*.09
			var w:Vector4=blend[0]*t+blend[1]*u+blend[2]*v
			var tint:Color=(palette[a]*t+palette[b]*u+palette[c]*v)*rng.randf_range(.90,1.11)
			var silver:=rng.randf() if wolf else 0.
			var start:=pos.size()
			# Long fibres loft away from the skin then taper back towards
			# the coat. Both edges of the bend retain the follicle weights.
			var curved := length>.028 or (tail and length>.018)
			var middle := foot.lerp(root+axis*length,.53)+n*length*.115
			var mid_width := side.rotated(axis,swirl)*radius*.61
			for j in (5 if curved else 3):
				if j>=3:
					pos.append(middle+mid_width*(1. if j==4 else -1.))
				else:
					pos.append(root+axis*length if j==2 else foot+side*radius*(1. if j==1 else -1.))
				normal.append((n+along*(.19 if j==2 else .08)).normalized() if j>=2 else n)
				uv.append(Vector2(root.x,root.y))
				uv2.append(Vector2(root.z,5.+zone))
				tint.a=.53 if j>=3 else float(j==2)
				var fibre:=tint
				if wolf and j==2:
					# A mixture of pale ends and banded dark guard hairs.
					fibre=tint.lerp(Color(.94,.89,.80,1.),smoothstep(.66,.96,silver)*.36)
					fibre=fibre.darkened(.33*(1.-smoothstep(.11,.30,silver)))
				if orbit>0. and j==2:
					var highlight:=smoothstep(-.025,.036,root.y-eye_y)
					fibre=fibre.lerp(Color(.95,.82,.63,1.),orbit*(.09+.24*highlight))
				colour.append(fibre)
				joints.append_array(ids)
				weights.append_array(PackedFloat32Array([w.x,w.y,w.z,w.w]))
			if curved:
				face_pair(start,start+1,start+3)
				face_pair(start+3,start+1,start+4)
				face_pair(start+3,start+4,start+2)
			else:
				face_pair(start,start+1,start+2)

func finish()->ArrayMesh:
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

func face_pair(a:int,b:int,c:int) -> void:
	indices.append_array(PackedInt32Array([a,b,c,c,b,a]))
