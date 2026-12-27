extends RefCounted
## A lacquered watch baton follows the actual grip, including forearm roll.
const Builder=preload("res://atlas/local_mesh_builder.gd")
const Fingers=preload("res://atlas/resident_fingers.gd")
const PALM=Basis(Vector3.DOWN,Vector3.BACK,Vector3.LEFT)
static var rod:ArrayMesh
static var material:StandardMaterial3D

static func shape():
	if rod:return rod
	material=StandardMaterial3D.new()
	material.vertex_color_use_as_albedo=true
	material.roughness=.74
	material.cull_mode=BaseMaterial3D.CULL_DISABLED
	var b=Builder.new()
	var wood=Color("#633220")
	var bronze=Color("#ac8852")
	var cord=Color("#523d31")
	var x=Vector3.RIGHT
	b.tube(x*-.148,x*.265,.019,.026,wood,16)
	b.ellipsoid(x*.264,Vector3(.016,.026,.026),wood,14)
	b.ellipsoid(x*-.149,Vector3(.014,.020,.020),bronze,14)
	for i in 19:
		var u=-.066+.0066*i
		b.tube(x*u,x*(u+.0066),.021,.0204,cord.lightened(.046*(i%2)),14)
	for u in [-.141,-.072,.061,.228,.246]:
		var r=.023 if u<.2 else .027
		b.tube(x*u,x*(u+.008),r,r,bronze,14)
	rod=b.finish()
	return rod

static func present(row:Array,nearby:bool,holding:bool,gait,t:float):
	var arm:Node3D=row[4][1]
	var wrist:Node3D=arm.get_meta("wrist")
	var staff=wrist.get_node_or_null("Baton")
	wrist.get_node("DutyStaff").visible=not nearby and holding
	if not nearby or not holding:
		if staff and staff.visible:
			staff.hide()
			wrist.get_node("Knuckles").close(0.)
		return
	var hand=Fingers.fit(wrist,1)
	if not staff:
		staff=MeshInstance3D.new()
		staff.name="Baton"
		staff.mesh=shape()
		staff.material_override=material
		wrist.add_child(staff)
		staff.position=Fingers.GRIP
	staff.show()
	var elbow:Node3D=arm.get_meta("elbow")
	var swing=.10*sin(2.*t)
	if gait and gait.enabled:swing=cos(gait.phase*PI-.43)*gait.strength
	arm.rotation=Vector3(-.14+.12*swing,.0,.324)
	elbow.rotation=Vector3(1.19+.12*swing,-.05,-.063)
	var frame=Basis(Vector3.RIGHT,-.42+.13*swing)*Basis(Vector3.FORWARD,.13)*PALM
	wrist.basis=(arm.basis*elbow.basis).inverse()*frame
	hand.close(1.)
