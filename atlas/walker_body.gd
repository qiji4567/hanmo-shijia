extends Node3D

const HanRig = preload("res://atlas/han_rig.gd")
const Wardrobe = preload("res://atlas/wardrobe.gd")
const Workwear = preload("res://atlas/resident_workwear.gd")

var stride := 0.
var skeleton: Skeleton3D
var lod0: Array[MeshInstance3D] = []
var lod1: Array[MeshInstance3D] = []
var walker_head: Node3D
var figure: Node3D
var arms: Array = []
var legs: Array = []
var gait
var shutter
var awareness=preload("res://atlas/road_awareness.gd").new()
var gear
var row:Array
var surface:Callable
var time:=0.
var previous:=Vector3.INF

# Only use ground contacts for walkers. Mounted travellers have their own
# seated poses and post-route animation.
func bind_ground(sample:Callable) -> void:
	surface=sample
	row=[figure,Vector3.ZERO,Vector3.ZERO,legs,arms,"行路"]
	gait=preload("res://atlas/resident_stride.gd").new()
	gait.controlled=true
	gait.fit(row)
	gear.fit_leggings(legs,gait)
	visibility_changed.connect(release_walk)

func release_walk():
	if is_visible_in_tree() or not gait:return
	previous=Vector3.INF
	awareness.clear()
	gait.relax()

func height_at(x:float,z:float)->float:
	return surface.call(x,z)


func build() -> void:
	var built := HanRig.humanoid()
	skeleton = built.skeleton
	add_child(skeleton)
	figure = Node3D.new()
	figure.name = "Figure"
	add_child(figure)
	walker_head = Node3D.new()
	walker_head.name = "Head"
	walker_head.position = Vector3(0, 1.523, 0)
	figure.add_child(walker_head)
	figure.set_meta("head",walker_head)
	var walker_person := {"age": 28, "variant": 0, "hair": 0, "tone": 1, "form": 1, "voice": 5}
	var walker_ball := SphereMesh.new()
	walker_ball.radial_segments = 16
	walker_ball.rings = 10
	preload("res://atlas/resident_head.gd").build(walker_head, walker_person, Color("#c49a78"), walker_ball)
	for side in [-1, 1]:
		var leg := Node3D.new()
		figure.add_child(leg)
		leg.position = Vector3(side * .095, .65, 0)
		Wardrobe.mesh_part(leg, Wardrobe.make_trousers(), Wardrobe.dyed_cloth(5, 0), Vector3.ZERO, Vector3.ONE).name = "Trousers"
		Workwear.attach_shoe(leg, 28)
		legs.append(leg)
		var arm := Node3D.new()
		figure.add_child(arm)
		arm.position = Vector3(side * .175, 1.318, 0)
		Workwear.attach_arm(arm, side, Color("#c49a78"), false)
		arm.rotation.z = side * .035
		arms.append(arm)
	Wardrobe.apply(figure, arms, Wardrobe.encode(PackedInt32Array([6, 8, 6, 0, 0])),true)
	gear=preload("res://atlas/travel_attire.gd").new()
	gear.attach(figure.get_node("Attire"),walker_head)
	_collect_lod()
	var fill := OmniLight3D.new()
	fill.name = "WalkerFill"
	fill.light_color = Color("#f0d2a4")
	fill.light_energy = .28
	fill.omni_range = 3.4
	fill.position = Vector3(0, 1.35, .15)
	add_child(fill)
	set_lod(0)

func _collect_lod() -> void:
	lod0.clear()
	lod1.clear()
	for part in figure.find_children("*", "MeshInstance3D", true, false):
		var piece := part as MeshInstance3D
		var near := piece.name in ["ClothShoe", "Trousers"] or str(piece.get_parent().name) in ["Wrist", "Elbow"]
		piece.set_meta("walker_lod", 0 if near else 1)
		if near:
			lod0.append(piece)
		else:
			lod1.append(piece)

func set_lod(level: int) -> void:
	for part in lod0:
		part.visible = level <= 0
	for part in lod1:
		part.visible = level <= 1
	if walker_head:
		walker_head.visible = level <= 1
	if figure:
		figure.visible = level <= 1

func present(moving: bool, dt: float, facing: float, running: bool = false,parties:Dictionary={}) -> void:
	if gait and surface.is_valid():
		present_on_foot(moving,dt,facing,running,parties)
		return
	rotation.y = facing
	if moving:
		stride += dt * (10.4 if running else 7.2)
	HanRig.pose_humanoid(skeleton, stride, moving, running)
	var step := sin(stride)
	if figure:
		figure.position.y = absf(step) * (.028 if running else .018) if moving else 0.
	for j in 2:
		var swing := sin(stride + j * PI)
		var arm: Node3D = arms[j]
		var elbow: Node3D = arm.get_meta("elbow")
		var wrist: Node3D = arm.get_meta("wrist")
		var leg: Node3D = legs[j]
		arm.rotation.y = 0.
		arm.rotation.z = (-1. if j == 0 else 1.) * .035
		wrist.rotation = Vector3.ZERO
		if moving:
			arm.rotation.x = -swing * (.28 if running else .21)
			elbow.rotation = Vector3(.25 - .12 * swing, 0, 0)
			leg.rotation.x = swing * (.34 if running else .26)
			leg.position.y = .65 + maxf(0., -swing) * .043
		else:
			arm.rotation.x = .02 * sin(stride * .35 + j)
			elbow.rotation = Vector3(.13, 0, 0)
			leg.rotation.x = .012 * (1 - 2 * j)
			leg.position.y = .65
	Wardrobe.sync_sleeves(arms)
	var gait := 1.35 if running else (1.05 if moving else .12)
	if figure:
		Wardrobe.drive_cloth(figure, arms, gait, stride, 0.0, legs)
		var face: MeshInstance3D = walker_head.get_node_or_null("Face") if walker_head else null
		if face != null:
			preload("res://atlas/resident_head.gd").express(face, {"voice": 5, "age": 28}, false)
	var fill := get_node_or_null("WalkerFill") as OmniLight3D
	if fill != null:
		fill.light_energy = .10 if moving else .16


func present_on_foot(requested:bool,dt:float,facing:float,running:bool,parties:Dictionary):
	if dt<=0.:
		if not previous.is_finite():rotation.y=facing
		return
	time+=dt
	var position_now=global_position
	var first=not previous.is_finite() or previous.distance_to(position_now)>maxf(1.2,dt*9.)
	var travel=Vector3.ZERO if first else position_now-previous
	previous=position_now
	var moved=Vector2(travel.x,travel.z).length()
	var moving=requested if first else moved>.0001
	var wanted=atan2(-travel.x,-travel.z) if moving and not first else facing
	if shutter and shutter.arrived:wanted=shutter.yaw
	rotation.y=wanted if first else rotate_toward(rotation.y,wanted,dt*7.9)
	var lead=wrapf(wanted-rotation.y,-PI,PI)
	var gaze=Vector2(-sin(lead),-cos(lead))
	if first:awareness.clear()
	awareness.watch(self,parties,dt)
	var handling=shutter and shutter.working
	gait.travel_twist=.0 if handling else awareness.shoulder
	if handling:shutter.prepare(self,dt)
	gait.drive(row,time,moving,self,gaze,running)
	stride=gait.phase*PI
	if not moving:
		var quiet=1.-gait.strength
		walker_head.rotation.x=-.04+.014*sin(time*1.38)
		walker_head.rotation.y=.04*sin(time*.91)
		for j in 2:
			var side=j*2.-1.
			var arm=arms[j]
			var elbow=arm.get_meta("elbow")
			var wrist=arm.get_meta("wrist")
			var sway=.037*sin(time*1.46+j*1.31)
			var k=1.-exp(-dt*(8.3+quiet*4.))
			arm.quaternion=arm.quaternion.slerp(Quaternion.from_euler(Vector3(-.053+sway,0.,side*.17)),k)
			elbow.quaternion=elbow.quaternion.slerp(Quaternion.from_euler(Vector3(.205-sway,-.123*side,-.053*side)),k)
			wrist.quaternion=wrist.quaternion.slerp(Quaternion.from_euler(Vector3(0.,-side*1.32,.08*side)),k)
			gait.free_curls[j].close(.15+.028*sin(time*1.25+j))
	walker_head.rotation.y=clampf(walker_head.rotation.y*(1.-awareness.attention*.75)+awareness.yaw,-1.14,1.14)
	walker_head.rotation.x+=awareness.pitch
	walker_head.rotation.z-=awareness.yaw*.068
	if handling:shutter.pose(self)
	walker_head.get_meta("nape").follow(walker_head)
	sync_pose()
	if is_instance_valid(gear):gear.present(time,gait)
	Wardrobe.sync_sleeves(arms,time,true)
	Wardrobe.drive_cloth(figure,arms,gait.strength*(1.05+.30*gait.sprint),stride,0.,legs)
	var face=walker_head.get_node_or_null("Face")
	if face:
		preload("res://atlas/resident_head.gd").express(face,{"voice":5,"age":28},false)
		preload("res://atlas/resident_eyes.gd").present(face,time,awareness.yaw*.83)
	get_node("WalkerFill").light_energy=.16-.06*gait.strength

# Existing equipment can continue to attach to named HanRig bones. Drive
# that skeleton from the rendered limbs, including the planted foot angles.
func sync_pose():
	var hip=skeleton.find_bone("Hips")
	skeleton.set_bone_pose_position(hip,Vector3(0.,.92,0.)+gait.body_offset)
	for i in 3:
		var b=skeleton.find_bone(["Hips","Spine","Chest"][i])
		skeleton.set_bone_pose_rotation(b,gait.drape.get_bone_pose_rotation(i))
	# Keep attachment bones at the actual base of the throat and skull.
	var cervical=walker_head.get_meta("nape")
	var throat=skeleton.find_bone("Neck")
	var skull=skeleton.find_bone("Head")
	var neck_pose=skeleton.get_bone_global_pose(skeleton.find_bone("Chest")).affine_inverse()*cervical.transform
	var head_pose=cervical.transform.affine_inverse()*walker_head.transform
	skeleton.set_bone_pose_position(throat,neck_pose.origin)
	skeleton.set_bone_pose_rotation(throat,neck_pose.basis.get_rotation_quaternion())
	skeleton.set_bone_pose_position(skull,head_pose.origin)
	skeleton.set_bone_pose_rotation(skull,head_pose.basis.get_rotation_quaternion())
	for j in 2:
		var side="Left" if j==0 else "Right"
		for i in 3:
			var joint=skeleton.find_bone(side+["UpperLeg","LowerLeg","Foot"][i])
			skeleton.set_bone_pose_rotation(joint,gait.rigs[j].get_bone_pose_rotation(i))
		skeleton.set_bone_pose_rotation(skeleton.find_bone(side+"UpperArm"),arms[j].quaternion)
		skeleton.set_bone_pose_rotation(skeleton.find_bone(side+"LowerArm"),arms[j].get_meta("elbow").quaternion)
		skeleton.set_bone_pose_rotation(skeleton.find_bone(side+"Hand"),arms[j].get_meta("wrist").quaternion)
