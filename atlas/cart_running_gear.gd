extends Node3D
## Wheel centres, deck and freight form one rigid frame. The yoke stays on
## the animal. Roll and pitch move the axle without translating the shafts.
const Builder=preload("res://atlas/local_mesh_builder.gd")
const YOKE=Vector3(0.,.99,.47)
const RADIUS=.39
const TRACK=1.22
const AXLE=Vector3(0.,RADIUS,-1.92)
static var wheel_mesh:ArrayMesh
var pitch:=0.
var bank:=0.
var centres:=[Vector3.INF,Vector3.INF]
var phase:=[0.,0.]

static func rim()->ArrayMesh:
	if wheel_mesh:return wheel_mesh
	var b=Builder.new()
	var wood=Color("#80502d")
	var iron=Color("#433b35")
	# Closed side, shoulder, tread, inside face. Distinct curved fellies.
	var section=[Vector2(-.038,.326),Vector2(-.045,.34),Vector2(-.045,.373),Vector2(-.039,.387),Vector2(-.03,RADIUS),Vector2(.03,RADIUS),Vector2(.039,.387),Vector2(.045,.373),Vector2(.045,.34),Vector2(.038,.326)]
	for i in 72:
		var u=Vector3.UP.rotated(Vector3.RIGHT,TAU*i/72.)
		var v=Vector3.UP.rotated(Vector3.RIGHT,TAU*(i+1)/72.)
		var tint=wood.lightened(.04+.035*sin(floorf(i/9.)*4.1))
		for k in section.size():
			var a=section[k]
			var c=section[(k+1)%section.size()]
			var paint=iron if k>=2 and k<=6 else tint
			var p=Vector3.RIGHT*a.x+a.y*u
			var q=Vector3.RIGHT*c.x+c.y*u
			var r=Vector3.RIGHT*a.x+a.y*v
			var s=Vector3.RIGHT*c.x+c.y*v
			b.tri(p,q,r,paint)
			b.tri(q,s,r,paint)
		if i%6==0:
			b.tube(u*.055,u*.339,.029,.017,wood.lightened(.12),8)
			for side in [-1.,1.]:
				b.tube(u*.351+Vector3.RIGHT*.043*side,u*.351+Vector3.RIGHT*.049*side,.008,.006,iron,6)
	b.tube(Vector3.LEFT*.084,Vector3.RIGHT*.084,.086,.086,wood,18)
	for side in [-1.,1.]:
		b.tube(Vector3.RIGHT*.062*side,Vector3.RIGHT*.085*side,.09,.089,iron,18)
		b.ellipsoid(Vector3.RIGHT*.085*side,Vector3(.021,.085,.085),wood,16)
		b.ellipsoid(Vector3.RIGHT*.105*side,Vector3(.009,.037,.037),iron,12)
	wheel_mesh=b.finish()
	return wheel_mesh

func settle(wheels:Array,ground:Callable,reset:bool,moving:bool,mark:float):
	var scale_m:=global_basis.x.length()
	if reset:
		transform=Transform3D.IDENTITY
		pitch=0.
		bank=0.
	for k in 3:
		var err=Vector2.ZERO
		for j in 2:
			var c:Vector3=wheels[j].global_position
			var y:float=ground.call(c.x,c.z)
			err[j]=(y-c.y)/scale_m+RADIUS
		if err.length_squared()<.0000002:break
		pitch=clampf(pitch+.5*(err.x+err.y)/(YOKE.z-AXLE.z),-.19,.19)
		bank=clampf(bank+(err.y-err.x)/TRACK,-.17,.17)
		var tilt=Basis(Vector3.RIGHT,pitch)*Basis(Vector3.BACK,bank)
		transform=Transform3D(tilt,YOKE-tilt*YOKE)
	for j in 2:
		var c:Vector3=wheels[j].global_position
		if reset or not centres[j].is_finite() or c.distance_to(centres[j])>4.:
			phase[j]=fposmod(mark/(RADIUS*scale_m),TAU)
		elif moving:
			var delta:Vector3=c-centres[j]
			var advance:float=delta.length()*signf(delta.dot(global_basis.z))
			phase[j]=fposmod(phase[j]+advance/(RADIUS*scale_m),TAU)
		wheels[j].rotation.x=phase[j]
		centres[j]=c

static var timber:ShaderMaterial
static func finish_timber()->ShaderMaterial:
	if timber:return timber
	timber=ShaderMaterial.new()
	timber.shader=preload("res://atlas/cart_wood.gdshader")
	timber.set_shader_parameter("wood",preload("res://atlas/surfaces/brown_planks_03.jpg"))
	return timber

static func board(b,p:Vector3,size:Vector3,tone:Color):
	var e=size*.5
	# Closed ends and narrow bevels on each plank catch grazing light.
	var cut=minf(.006,minf(e.x,e.y)*.31)
	var edge=[Vector3(-e.x+cut,-e.y,0.),Vector3(e.x-cut,-e.y,0.),Vector3(e.x,-e.y+cut,0.),Vector3(e.x,e.y-cut,0.),Vector3(e.x-cut,e.y,0.),Vector3(-e.x+cut,e.y,0.),Vector3(-e.x,e.y-cut,0.),Vector3(-e.x,-e.y+cut,0.)]
	for k in 8:
		var lo=p+edge[k]
		var hi=p+edge[(k+1)%8]
		var back=e.z*Vector3.BACK
		b.tri(lo-back,lo+back,hi-back,tone)
		b.tri(hi-back,lo+back,hi+back,tone)
		b.tri(p+back,hi+back,lo+back,tone.darkened(.09))
		b.tri(p-back,lo-back,hi-back,tone.darkened(.09))

static func deck()->ArrayMesh:
	var b=Builder.new()
	var wood=Color("#855730")
	var band=Color("#493320")
	var fibre=Color("#b49a6d")
	for i in 9:
		var x=(i-4)*.119
		board(b,Vector3(x,.62,-1.878),Vector3(.117,.072,1.395),wood.lightened(.04+.039*sin(i*4.)))
		for z in [-2.493,-1.262]:
			b.ellipsoid(Vector3(x,.656,z),Vector3(.009,.0035,.009),band,6)
	for z in [-2.49,-1.92,-1.26]:
		board(b,Vector3(0.,.532,z),Vector3(1.086,.106,.101),wood.darkened(.18))
	for side in [-1.,1.]:
		var x=side*.518
		var a=Vector3(side*.36,.99,.47)
		var c=Vector3(x,.53,-2.49)
		b.tube(a,c,.037,.044,wood,12)
		for m in [0.,.16,.37,.965]:
			for j in 4:
				var at=m+.0039*j
				b.tube(a.lerp(c,at),a.lerp(c,at+.0038),.046,.047,fibre.darkened(.11*(j%2)),10)
		board(b,Vector3(x,.796,-1.88),Vector3(.038,.082,1.31),wood)
		board(b,Vector3(x,1.016,-1.88),Vector3(.063,.058,1.416),wood)
		board(b,Vector3(.318*side,.463,-1.92),Vector3(.12,.18,.231),band)
		for z in [-2.49,-1.26]:
			board(b,Vector3(x,.781,z),Vector3(.078,.564,.075),wood.darkened(.074))
			for y in [.598,.796,1.016]:
				board(b,Vector3(x,y,z),Vector3(.084,.041,.084),band)
				b.ellipsoid(Vector3(x+.043*side,y,z),Vector3(.006,.012,.012),fibre,8)
			for j in 3:
				board(b,Vector3(x,.936+j*.015,z),Vector3(.083,.013,.081),fibre.darkened(.12*(j%2)))
	b.tube(Vector3(-.67,.39,-1.92),Vector3(.67,.39,-1.92),.058,.058,band,14)
	return b.finish()
