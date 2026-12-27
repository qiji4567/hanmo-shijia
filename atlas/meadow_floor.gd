extends RefCounted
## Understory for the near meadow. Blade groups have an arched centreline,
## broad basal leaves and a slender tip. Shared normals keep the sunlit blade
## from switching abruptly between black and white as it turns in the wind.

var surface := SurfaceTool.new()
var simple := false
var bank_segments := 0
const BANK_VERTICAL_SCALE := 1.35
# CUSTOM0.w below 4 belongs to reed joints and flowering stems.
const MIDRIB_TAG := 4.
var midrib_scale:=0.
var bank_start:Color
var bank_end:Color
var bank_v:=0.
var rng := RandomNumberGenerator.new()

# Keep rock footprints local to the district or streamed tile. Register a
# stone only in buckets from which a neighbouring flower can reach it.
class RockBeds:
	const STEP := 4.
	const GROWTH_MARGIN := 1.45
	var cells := {}

	func add(stones:Array) -> void:
		for stone:Transform3D in stones:
			var p:=Vector2(stone.origin.x,stone.origin.z)
			# Botany.rock's widest ring extends .65 model units from its centre.
			var radius:=.65*maxf(stone.basis.x.length(),stone.basis.z.length())
			var reach:=Vector2.ONE*(radius+GROWTH_MARGIN)
			var lo:=Vector2i(((p-reach)/STEP).floor())
			var hi:=Vector2i(((p+reach)/STEP).floor())
			for x in range(lo.x,hi.x+1):
				for y in range(lo.y,hi.y+1):
					var key:=Vector2i(x,y)
					if not cells.has(key): cells[key]=[]
					cells[key].append(Vector3(p.x,p.y,radius))

	func clear_at(p:Vector2,margin:float)->bool:
		var bucket:=Vector2i((p/STEP).floor())
		if not cells.has(bucket): return true
		for rock:Vector3 in cells[bucket]:
			var r:=rock.z+margin
			if p.distance_squared_to(Vector2(rock.x,rock.y))<r*r: return false
		return true

	# Journal entries keep their order and identity. Only move plants that
	# would have grown through a stone. No extra draws from the world RNG.
	func relocate(plants:Array,check:Callable,ground:Callable=Callable())->void:
		for i in plants.size():
			var pose:Transform3D=plants[i]
			var origin:=Vector2(pose.origin.x,pose.origin.z)
			var margin:=.70*maxf(pose.basis.x.length(),pose.basis.z.length())
			if clear_at(origin,margin): continue
			for j in 48:
				var next:=origin+Vector2.from_angle(i+j*2.39996)*(.75+j*.096)
				if not clear_at(next,margin) or not check.call(next): continue
				var height:float=ground.call(next) if ground.is_valid() else pose.origin.y
				pose.origin=Vector3(next.x,height,next.y)
				plants[i]=pose
				break

# U runs across the blade. V 0.05–1 marks a leaf, 2–3 a petal, 4 the disc.
# UV2 stays at the common root for movement and footprints.
func vertex(point: Vector3, normal: Vector3, tint: Color, u:=0.,v:=0.) -> void:
	if midrib_scale>0.:
		surface.set_custom(0,bank_start if v<bank_v-.0001 else bank_end)
	surface.set_uv(Vector2(u,v))
	surface.set_normal(normal)
	surface.set_color(tint)
	surface.add_vertex(point)

func leaf(base: Vector3, rise: float, reach: Vector3, width: float, tint: Color, curl: float) -> void:
	if bank_segments>0:
		sedge_leaf(base,rise,reach,width,tint,curl)
		return
	var direction := reach.normalized()
	var side := Vector3(-direction.z,0,direction.x)*width
	var tip := base + Vector3.UP*rise*curl + reach
	var shade := tint.darkened(.31)
	var glint := tint.lightened(.07)
	var n := (Vector3.UP-direction*.74).normalized()
	var top := (Vector3.UP+direction*.19).normalized()
	if simple:
		vertex(base-side*1.34,n,shade,-1.,.05)
		vertex(tip,top,glint,0.,1.)
		vertex(base+side*1.34,n,tint,1.,.05)
		return
	# Bow the growing edge, then twist around the tangent. Shape variation
	# comes from the existing seed positions and never advances the plant RNG.
	var twist:=sin(base.x*54.+base.z*17.+reach.z*41.)
	var control1:=base+Vector3.UP*rise*.61+side*twist
	var control2:=base+Vector3.UP*rise*(.63+.56*curl)+reach*.36-side*twist
	var prev:=base
	var span:=side
	var normal:=n
	var tone:=shade
	var tilt:=direction.cross(Vector3.UP)*.18
	for k in range(1,5):
		var t:=k*.2
		var at:=base.bezier_interpolate(control1,control2,tip,t)
		var tangent:=base.bezier_derivative(control1,control2,tip,t).normalized()
		var width_t:=side.rotated(tangent,twist*t*t*1.19)*(1.-pow(t,1.57))
		var next_normal:=normal.lerp(width_t.cross(tangent).normalized(),.55).normalized()
		var next_tone:=tint.lerp(glint,t).darkened(.24*(1.-t)*(1.-t))
		strip(prev,at,span,width_t,normal,next_normal,tone,next_tone,.05+.19*(k-1),.05+.19*k,tilt)
		prev=at
		span=width_t
		normal=next_normal
		tone=next_tone
	vertex(prev-span,(normal+tilt).normalized(),tone,-1.,.81)
	vertex(tip,top,glint,0.,1.)
	vertex(prev+span,(normal-tilt).normalized(),tone,1.,.81)

# The same curve and seed supply both distances. The tip droops beyond
# the crown and the leaf twists around its own tangent, not the tuft axis.
func sedge_leaf(base:Vector3,rise:float,reach:Vector3,width:float,tint:Color,curl:float)->void:
	var outward:=reach.normalized()
	var edge:=outward.cross(Vector3.UP)
	var twist:=sin(base.x*54.+base.z*17.+reach.z*41.)
	var lean:=reach.length()/rise
	# Store the centre and cumulative length of each section at the bank's
	# actual height scale. Equal integration steps keep both LODs in phase.
	var arc:=0.
	var cursor:=base
	bank_end=Color(base.x,base.y,base.z,MIDRIB_TAG)
	var top:=base+Vector3.UP*rise*curl+reach
	var a:=base+Vector3.UP*rise*.66+edge*width*twist
	var b:=top+Vector3.UP*rise*(.11+.32*lean)-reach*.58
	var prev:=base
	var span:=edge*width*.82
	var n:=-outward
	var tone:=tint.darkened(.38)
	var tilt:=edge*.23
	for j in range(1,bank_segments+1):
		var t:=float(j)/bank_segments
		var at:=base.bezier_interpolate(a,b,top,t)
		var tangent:=base.bezier_derivative(a,b,top,t).normalized()
		var across:=edge.rotated(tangent,twist*t*t*1.47)
		var next_normal:=across.cross(tangent).normalized()
		var next_span:=across*width*(.82+.21*sin(t*PI))*(1.-pow(t,1.78))
		var next_color:=tint.darkened(.38*(1.-t)*(1.-t)).lerp(Color("#c1a862"),.29*smoothstep(.76,1.,t))
		var v:=.05+.95*t
		if midrib_scale>0.:
			bank_v=v
			bank_start=bank_end
			var samples:=maxi(1,12/bank_segments)
			for i in range(1,samples+1):
				var f:=float((j-1)*samples+i)/(bank_segments*samples)
				var sample:=base.bezier_interpolate(a,b,top,f)
				arc+=((sample-cursor)*Vector3(1.,midrib_scale,1.)).length()
				cursor=sample
			bank_end=Color(at.x,at.y,at.z,MIDRIB_TAG+arc)
		if j==bank_segments:
			vertex(prev-span,(n+tilt).normalized(),tone,-1.,v-.95/bank_segments)
			vertex(at,next_normal,next_color,0.,1.)
			vertex(prev+span,(n-tilt).normalized(),tone,1.,v-.95/bank_segments)
		else:
			strip(prev,at,span,next_span,n,next_normal,tone,next_color,v-.95/bank_segments,v,tilt)
		prev=at
		span=next_span
		n=next_normal
		tone=next_color

func sedges(steps:int)->ArrayMesh:
	bank_segments=steps
	midrib_scale=BANK_VERTICAL_SCALE
	return tuft(831,false)

func strip(a:Vector3,b:Vector3,w0:Vector3,w1:Vector3,n0:Vector3,n1:Vector3,c0:Color,c1:Color,v0:float,v1:float,tilt:Vector3):
	vertex(a-w0,(n0+tilt).normalized(),c0,-1.,v0)
	vertex(b-w1,(n1+tilt).normalized(),c1,-1.,v1)
	vertex(a+w0,(n0-tilt).normalized(),c0,1.,v0)
	vertex(a+w0,(n0-tilt).normalized(),c0,1.,v0)
	vertex(b-w1,(n1+tilt).normalized(),c1,-1.,v1)
	vertex(b+w1,(n1-tilt).normalized(),c1,1.,v1)

func middle(seed_value:int,low:bool,near_mesh:Mesh) -> ArrayMesh:
	simple=true
	var mesh:=tuft(seed_value,low)
	simple=false
	# The range transition uses the AABB centre. Both meshes must switch
	# on exactly the same frame, even on a slope or in an asymmetric tile.
	mesh.custom_aabb=near_mesh.get_aabb()
	return mesh

func tuft(seed_value: int, low: bool) -> ArrayMesh:
	rng.seed = seed_value
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	if midrib_scale>0.:surface.set_custom_format(0,SurfaceTool.CUSTOM_RGBA_FLOAT)
	var length := .17 if low else .34
	var count := 15 if low else 23
	for i in count:
		var a := rng.randf()*TAU
		var out := Vector3(cos(a),0,sin(a))
		var foot := Vector3(rng.randfn(0,.13),-.008,rng.randfn(0,.13))
		surface.set_uv2(Vector2(foot.x,foot.z))
		var h := length*rng.randf_range(.37,1.14)
		var lean := rng.randf_range(.21,1.17)
		var tint := Color("#415b35").lerp(Color("#809448"),rng.randf())
		if i%7==0: tint = tint.lerp(Color("#a9975a"),.49)
		leaf(foot,h,out*lean*h,rng.randf_range(.004,.011),tint,1.20-lean*.35)
		if not low and i%4==0:
			leaf(foot,h*.68,-out*h*.67,.014,tint,.82)
	surface.index()
	return surface.commit()

# Match stalk bases, petal tips, wind pivots and visibility bounds. At
# distance the eight petal silhouettes cover only a few screen pixels.
func middle_blossoms(seed_value:int,near_mesh:Mesh) -> ArrayMesh:
	simple=true
	var mesh:=blossoms(seed_value)
	simple=false
	mesh.custom_aabb=near_mesh.get_aabb()
	return mesh

func blossoms(seed_value: int) -> ArrayMesh:
	rng.seed = seed_value
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_custom_format(0,SurfaceTool.CUSTOM_RGB_FLOAT)
	for j in 4:
		var foot := Vector3(rng.randfn(0,.12),-.002,rng.randfn(0,.12))
		surface.set_uv2(Vector2(foot.x,foot.z))
		var size := rng.randf_range(.14,.32)
		var angle := rng.randf()*TAU
		var axis := Vector3(cos(angle),0,sin(angle))
		var top := foot+Vector3.UP*size+axis*size*.22
		var stem := Color("#65773c")
		surface.set_custom(0,Color(0.,0.,0.))
		for side in [Vector3.RIGHT,Vector3.BACK]:
			# Leaf bases share these stem joints when the stalk bends.
			var a:=foot
			var edge0:Vector3=side*.002
			var knots:=[.22,.50,1.] if simple else [.08,.22,.36,.50,.76,1.]
			for t in knots:
				var b:=foot.lerp(top,t)
				var edge1:Vector3=side*lerpf(.002,.00086,t)
				vertex(a-edge0,Vector3.UP,stem)
				vertex(b-edge1,Vector3.UP,stem)
				vertex(a+edge0,Vector3.UP,stem)
				vertex(a+edge0,Vector3.UP,stem)
				vertex(b-edge1,Vector3.UP,stem)
				vertex(b+edge1,Vector3.UP,stem)
				a=b
				edge0=edge1
		for i in 4:
			var out := axis.rotated(Vector3.UP,i*2.4)
			leaf(foot+(top-foot)*(.08+.14*i),size*.27,out*size*.35,.012,stem,.84)
		# The calyx, disc and all eight petals rotate about the same top.
		# Keep this rest-space attachment separate from the plant root.
		surface.set_custom(0,Color(top.x,top.y,top.z))
		var petal := [Color("#fff8d4"),Color("#ffcd54"),Color("#cca6cf")][j%3] as Color
		var up := (Vector3.UP+axis*.55).normalized()
		var radius := rng.randf_range(.016,.026)
		# Curved petals wrap around a raised centre. The stagger and cup
		# depend on petal number, keeping the seeded clump positions intact.
		for i in 8:
			var out:=axis.slide(up).normalized().rotated(up,TAU*i/8.)
			var across:=up.cross(out)
			var r:=radius*(1.04+.12*sin(i*4.61+j))
			if simple:
				var point:=top+out*r+up*r*(.26+.13*cos(i*5.))
				var rim:=top+out*r*.77
				var size_across:=across*r*.32
				vertex(top,up,petal,0.,2.)
				vertex(rim-size_across,up,petal,-1.,2.77)
				vertex(point,up,petal,0.,3.)
				vertex(top,up,petal,0.,2.)
				vertex(point,up,petal,0.,3.)
				vertex(rim+size_across,up,petal,1.,2.77)
				continue
			var prev:=top+out*r*.09
			var span:=across*.0015
			var shade:=petal.darkened(.27)
			var v:=0.
			for t:float in [.38,.71,.92,1.]:
				var curve:=t*t*(.26+.13*cos(i*5.))+.04*sin(t*PI)
				var next:=top+out*(r*t)+up*r*curve
				var w:=across*r*(.035+.333*pow(maxf(0.,sin(PI*pow(t,1.43))),.52))
				var tone:=petal.lightened(t*.085)
				strip(prev,next,span,w,up-out*.38*v,up-out*.38*t,shade,tone,2.+v,2.+t,across*.26)
				prev=next
				span=w
				shade=tone
				v=t
			var edge:=out.rotated(up,TAU/8.)
			# Join the disc rim to the actual tip of the stalk.
			vertex(top-up*.004,-up,stem.darkened(.25),0.,-1.)
			vertex(top+edge*.0058+up*.0017,edge-up*.4,stem,0.,-1.)
			vertex(top+out*.0058+up*.0017,out-up*.4,stem,0.,-1.)
			vertex(top+up*.005,up,Color("#ffc33f"),0.,4.)
			vertex(top+out*.0058+up*.0017,up+out*.45,Color("#c77a24"),0.,4.)
			vertex(top+edge*.0058+up*.0017,up+edge*.45,Color("#e9941d"),0.,4.)
	surface.index()
	return surface.commit()
