extends MultiMeshInstance3D
## Floor litter belongs to the current sweep. Stalks push it as a swept
## line segment. A lifted return and a camera cut carry no impulse.
const Builder=preload("res://atlas/local_mesh_builder.gd")
const COUNT=37
static var leaf:ArrayMesh
static var finish:StandardMaterial3D
var pos=PackedVector2Array()
var speed=PackedVector2Array()
var spin=PackedFloat32Array()
var angles=PackedFloat32Array()
var scale_x=PackedFloat32Array()
var scale_z=PackedFloat32Array()
var hits=PackedByteArray()
var last:=Vector2.INF
var total:=0
var queued:=false
var peak:=.0
var sweep_distance:=.0

static func shape():
	var b=Builder.new()
	var vein=Color(.94,.90,.64)
	var tone=Color.WHITE
	for i in 8:
		var a=i/8.
		var c=(i+1.)/8.
		var p=Vector3((a-.5)*.074,.001+.19*pow(a-.35,4.),.003*sin(PI*a))
		var q=Vector3((c-.5)*.074,.001+.19*pow(c-.35,4.),.003*sin(PI*c))
		for side in [-1.,1.]:
			var left=p+Vector3(.0,.003+side*.001,side*.013)*sin(PI*a)
			var right=q+Vector3(.0,.003+side*.001,side*.013)*sin(PI*c)
			var tint=tone.darkened(.12 if side<.0 else .0)
			if i>0:b.tri(p,left,q,tint)
			if i<7:b.tri(q,left,right,tint)
			if i in [2,4,6]:b.tube(p+Vector3.UP*.00019,right,.00043,.0002,vein,4)
		b.tube(p+Vector3.UP*.00021,q+Vector3.UP*.00021,.00054,.00049,vein,5)
		if i==0:b.tube(p-Vector3(.011,.0003,.0),p,.00091,.00069,vein,5)
	return b.finish()

func fit(parent:Node3D,seed_value:int):
	name="Husks"
	if not leaf:
		leaf=shape()
		finish=StandardMaterial3D.new()
		finish.vertex_color_use_as_albedo=true
		finish.cull_mode=BaseMaterial3D.CULL_DISABLED
		finish.roughness=.92
	material_override=finish
	var mm=MultiMesh.new()
	mm.mesh=leaf
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.use_colors=true
	mm.instance_count=COUNT
	multimesh=mm
	custom_aabb=AABB(Vector3(-1.65,-.05,-1.21),Vector3(2.75,.22,1.04))
	var rng=RandomNumberGenerator.new()
	rng.seed=seed_value
	for i in COUNT:
		var x=rng.randf_range(-.537,.281)
		var z=-.687+.32*(x+.123)*(x+.123)+rng.randf_range(-.117,.096)
		pos.append(Vector2(x,z))
		speed.append(Vector2.ZERO)
		spin.append(.0)
		angles.append(rng.randf_range(-PI,PI))
		hits.append(0)
		var size=rng.randf_range(.51,1.13)
		scale_x.append(size)
		scale_z.append(size*(.31 if i%3==1 else 1.))
		var tone=Color("#a45f24").lerp(Color("#e2b452"),rng.randf())
		mm.set_instance_color(i,tone.darkened(rng.randf_range(.0,.28)))
		place(i)
	parent.add_child(self)

func place(i:int):
	var rotation_=Basis(Vector3.UP,angles[i])
	var size=Vector3(scale_x[i],.27*scale_x[i],scale_z[i])
	var p=pos[i]
	multimesh.set_instance_transform(i,Transform3D(rotation_*Basis.from_scale(size),Vector3(p.x,.001+.00036*(i%4),p.y)))

func move_stalks(tip:Vector3,along:Vector3,dt:float,on_ground:bool):
	var p=Vector2(tip.x,tip.z)
	if not last.is_finite() or dt<=.0 or dt>.16:
		last=p
		return
	var displacement=p-last
	var axis=Vector2(along.x,along.z).normalized()
	var normal=Vector2(-axis.y,axis.x)
	var step=displacement.dot(normal)
	var stroke=on_ground and displacement.length_squared()>.000002
	var any=queued
	queued=false
	if stroke or any:
		for i in COUNT:
			var start=pos[i]
			var v=speed[i]
			if stroke:
				var from_tip=start-last
				var u=clampf(from_tip.dot(normal)/step,.0,1.) if absf(step)>.0001 else .5
				var gap=from_tip-displacement*u
				var side=gap.dot(axis)
				if absf(side)<.115 and absf(gap.dot(normal))<.033:
					var push=displacement/dt
					v=(push*.78+axis*side*1.44).limit_length(1.32)
					spin[i]=clampf(side*push.length()*52.,-9.,9.)
					if hits[i]==0:total+=1
					hits[i]=1
			if v.length_squared()<.000009:continue
			var position_=start+v*dt
			sweep_distance+=start.distance_to(position_)
			pos[i]=position_
			speed[i]=v*exp(-7.7*dt)
			angles[i]+=spin[i]*dt
			spin[i]*=exp(-5.2*dt)
			peak=maxf(peak,v.length())
			queued=true
			place(i)
	last=p
