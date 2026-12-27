extends Skeleton3D
## Local Y runs along the handle. Only the reed bundle bends. Its lowest
## ring remains parallel to the hall floor, even when the shaft is tilted.
const Builder=preload("res://atlas/local_mesh_builder.gd")
const W=preload("res://atlas/wardrobe.gd")
const Reach=preload("res://atlas/citizen_load.gd")
const Fingers=preload("res://atlas/resident_fingers.gd")
const Wrist=preload("res://atlas/resident_meal.gd")
const BANDS=[.0,.057,.107,.152,.20,.257,.302]
const HANDS=[1.046,1.316]
const TOTAL=1.447
static var cane:ArrayMesh
static var reeds:ArrayMesh
static var bindings:Skin
static var material:StandardMaterial3D
var staff:MeshInstance3D
var tufts:MeshInstance3D
var drag:=Vector3.ZERO
var tension:=Vector3.ZERO
var clock:=-INF
var contact:=Vector3.ZERO
var previous:=Vector3.INF
var tip:=Vector3.ZERO
var pressure:=0.
var motion:=.0
var gap:=.0
var goal:=Vector3.ZERO
var litter

static func handle():
	var b=Builder.new()
	var tone=Color("#946b37")
	var dark=Color("#57351f")
	var line=Color("#a98c54")
	b.tube(Vector3.UP*.22,Vector3.UP*TOTAL,.0175,.0144,tone,16)
	b.ellipsoid(Vector3.UP*TOTAL,Vector3(.0145,.009,.0145),tone,12)
	for h in [.36,.637,.88,1.161,1.407]:
		b.tube(Vector3.UP*(h-.005),Vector3.UP*(h+.005),.0178,.0181,dark,14)
		b.tube(Vector3.UP*(h+.004),Vector3.UP*(h+.007),.018,.0175,line,14)
	for j in 12:
		var y=.24+.0053*j
		var r=.036-j*.00061
		b.tube(Vector3.UP*y,Vector3.UP*(y+.0056),r,r+.00035,dark.lightened(.05*(j%3)),15)
	for band in [.308,.322,.342]:
		b.tube(Vector3.UP*band,Vector3.UP*(band+.007),.0205,.020,Color("#763b24"),16)
	return b.finish()

static func bundle():
	var b=Builder.new()
	var rng=RandomNumberGenerator.new()
	rng.seed=4731
	var straw=Color("#b18a46")
	for i in 27:
		var x=i/13.-1.
		for k in 4:
			var z=k/1.5-1.
			var hue=straw.darkened(rng.randf_range(.0,.43)).lightened(rng.randf_range(.0,.12))
			var foot=Vector3(x*.112+rng.randf_range(-.004,.004),rng.randf_range(.0024,.013),z*.027+rng.randf_range(-.005,.005))
			var top=Vector3(x*.019,.286+rng.randf_range(-.012,.012),z*.013)
			var prev=foot
			for j in 5:
				var t=(j+1.)/5.
				var next=Vector3(lerpf(foot.x,top.x,t*(1.54-.54*t)),lerpf(foot.y,top.y,t),lerpf(foot.z,top.z,t))
				next.x+=rng.randf_range(-.003,.003)*sin(t*PI)
				next.z+=.007*sin(t*2.*PI+x)*sin(t*PI)
				b.tube(prev,next,.00425-.0017*t,.00425-.0017*(t+.2),hue,4)
				prev=next
	# Hemp securing the stalks just beneath the ferrule.
	for j in 5:
		var y=.191+.006*j
		b.tube(Vector3.UP*y,Vector3.UP*(y+.0064),.047-j*.0017,.046-j*.0017,Color("#5c3e21").lightened(.063*(j%3)),18)
	var a=b.finish().surface_get_arrays(0)
	var v=a[Mesh.ARRAY_VERTEX]
	var bones=PackedInt32Array()
	var weights=PackedFloat32Array()
	bones.resize(4*v.size())
	weights.resize(4*v.size())
	for i in v.size():
		var k=0
		while k<BANDS.size()-2 and v[i].y>BANDS[k+1]:k+=1
		var u=clampf(inverse_lerp(BANDS[k],BANDS[k+1],v[i].y),0.,1.)
		bones[i*4]=k
		bones[i*4+1]=k+1
		weights[i*4]=1.-u
		weights[i*4+1]=u
	a[Mesh.ARRAY_BONES]=bones
	a[Mesh.ARRAY_WEIGHTS]=weights
	var mesh=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	return mesh

func fit(actor:Node3D):
	name="ReedBroom"
	actor.add_child(self)
	for i in BANDS.size():
		var j=add_bone("Sheaf_%d"%i)
		set_bone_rest(j,Transform3D(Basis.IDENTITY,Vector3.UP*BANDS[i]))
	reset_bone_poses()
	if not cane:
		material=StandardMaterial3D.new()
		material.vertex_color_use_as_albedo=true
		material.cull_mode=BaseMaterial3D.CULL_DISABLED
		material.roughness=.85
		cane=handle()
		reeds=bundle()
		bindings=Skin.new()
		for j in BANDS.size():bindings.add_bind(j,get_bone_global_rest(j).affine_inverse())
	staff=W.mesh_part(self,cane,material)
	staff.name="Cane"
	tufts=W.mesh_part(self,reeds,material)
	tufts.name="Stalks"
	tufts.skin=bindings
	tufts.skeleton=NodePath("..")
	tufts.extra_cull_margin=1.6
	litter=preload("res://atlas/hall_litter.gd").new()
	litter.fit(self,71+int(actor.get_meta("resident_index",0))*143)
	hide()

func sweep(gait,time:float):
	var beat=time*2.66+.26*sin(time*1.76)+.104*cos(time*3.34)
	motion=sin(beat)
	var rate=cos(beat)
	# Apply load on the inward stroke and skim above the paving on return.
	pressure=1.-smoothstep(-.21,.31,rate)
	var arc=.495+.055*sin(time*1.01)
	var lift=.067*smoothstep(.11,.87,rate)
	contact=Vector3(-.124+arc*motion,.0006+lift,-.671+.080*motion*motion+.054*rate)
	goal=Vector3(.038-.038*motion,1.29+.029*rate,-.480+.014*cos(beat*2.))
	var down=sin(beat+.28)
	gait.work_shift=Vector3(.068*down+.023,-.067-.026*pressure-.024*absf(motion),-.085)
	gait.work_bend=Vector3(-.348-.098*pressure,-.227*down-.044*rate,-.044*down)

func apply(row:Array,gait,t:float,hands:Array)->float:
	var axis=(goal-contact).normalized()
	var flat=Basis(Vector3.UP,1.18+.39*motion)
	var shaft=Basis(Quaternion(Vector3.UP,axis))*flat
	staff.transform=Transform3D(shaft,contact)
	var dt=t-clock
	if not visible or not previous.is_finite() or dt<.0 or dt>.18:
		drag=Vector3.ZERO
		tension=Vector3.ZERO
		litter.last=Vector2.INF
	elif dt>.00001:
		var vel=(contact-previous)/dt
		vel.y=.0
		var aim=(-vel*.068).limit_length(.082)*pressure
		var pieces=ceili(dt*90.)
		var h=dt/pieces
		for j in pieces:
			tension+=((aim-drag)*206.-tension*21.)*h
			drag=(drag+tension*h).limit_length(.094)
	previous=contact
	clock=t
	show()
	tip=contact+drag
	litter.move_stalks(tip,flat.x,dt,pressure>.45)
	gait.ground_shade.contact(to_global(tip),global_basis*flat.x,.49-.39*smoothstep(.0,.069,tip.y))
	for j in BANDS.size():
		var reach=BANDS[j]
		var lock=smoothstep(.013,.235,reach)
		var pose=flat.slerp(shaft,lock)
		set_bone_pose_position(j,contact+axis*reach+drag*(1.-lock))
		set_bone_pose_rotation(j,pose.get_rotation_quaternion())
	gap=.0
	for j in 2:
		var side=j*2.-1.
		var arm=row[4][j]
		hands[j]=contact+axis*HANDS[j]
		var along=-axis*side
		var back=Vector3(.51*side,.0,1.).slide(along).normalized()
		var palm=Basis(along,back,along.cross(back))
		Reach.work_reach(arm,hands[j]-palm*Fingers.GRIP,palm,Vector3(side*.77,-1.,.52))
		gait.free_curls[j].close(1.)
		gap=maxf(gap,hands[j].distance_to(Wrist.wrist_pose(arm)*Fingers.GRIP))
	return gap
