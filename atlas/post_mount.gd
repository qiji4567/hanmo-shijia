extends Node3D

const HanRig = preload("res://atlas/han_rig.gd")
const WalkerBody = preload("res://atlas/walker_body.gd")
const Wardrobe = preload("res://atlas/wardrobe.gd")

var gait := 0.
var moving := false
var skeleton: Skeleton3D
var rider: Node3D
var lod0: Array[MeshInstance3D] = []
var lod1: Array[MeshInstance3D] = []

func build() -> void:
	var hide := StandardMaterial3D.new()
	hide.albedo_color = Color("#8a6a4c")
	hide.roughness = .86
	hide.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mane := StandardMaterial3D.new()
	mane.albedo_color = Color("#2c241c")
	var cloth := StandardMaterial3D.new()
	cloth.albedo_color = Color("#7a3b2e")
	cloth.roughness = .74
	var pack := StandardMaterial3D.new()
	pack.albedo_color = Color("#b08958")
	pack.roughness = .8
	var built := HanRig.mule()
	skeleton = built.skeleton
	add_child(skeleton)
	var torso := add_skinned_node(HanRig.attach(skeleton, "Spine"), loft_body(), hide, Vector3.ZERO, lod1)
	torso.rotation.y = PI * .5
	var barrel := add_skinned_node(HanRig.attach(skeleton, "Spine"), capsule(), hide, Vector3(0, .02, 0), lod1, Vector3(.22, .20, .46))
	barrel.rotation.x = PI * .5
	add_skinned(HanRig.attach(skeleton, "Chest"), capsule(), hide, Vector3(0, .02, .04), lod0, Vector3(.20, .18, .22))
	add_skinned(HanRig.attach(skeleton, "Neck"), capsule(), hide, Vector3(0, .08, .10), lod1, Vector3(.11, .18, .12))
	add_skinned(HanRig.attach(skeleton, "Head"), capsule(), hide, Vector3(0, .02, .12), lod1, Vector3(.10, .11, .18))
	add_skinned(HanRig.attach(skeleton, "Head"), box(), mane, Vector3(0, .12, -.02), lod0, Vector3(.05, .16, .30))
	add_skinned(HanRig.attach(skeleton, "Head"), box(), hide, Vector3(-.07, .16, .06), lod0, Vector3(.035, .16, .03))
	add_skinned(HanRig.attach(skeleton, "Head"), box(), hide, Vector3(.07, .16, .06), lod0, Vector3(.035, .16, .03))
	add_skinned(HanRig.attach(skeleton, "Spine"), box(), cloth, Vector3(0, .20, 0), lod1, Vector3(.48, .07, .54))
	add_skinned(HanRig.attach(skeleton, "Spine"), box(), pack, Vector3(0, .34, -.02), lod0, Vector3(.38, .22, .44))
	add_skinned(HanRig.attach(skeleton, "Tail"), capsule(), mane, Vector3(0, -.10, -.12), lod0, Vector3(.04, .18, .04))
	for side in ["Left", "Right"]:
		for end in ["Front", "Hind"]:
			add_skinned(HanRig.attach(skeleton, side+end+"Upper"), capsule(), hide, Vector3(0, -.20, 0), lod1, Vector3(.085, .23, .085))
			add_skinned(HanRig.attach(skeleton, side+end+"Lower"), capsule(), hide, Vector3(0, -.20, 0), lod0, Vector3(.07, .22, .07))
			add_skinned(HanRig.attach(skeleton, side+end+"Hoof"), box(), hide, Vector3(0, -.03, .03), lod0, Vector3(.09, .07, .13))
	rider = WalkerBody.new()
	add_child(rider)
	rider.call("build")
	rider.position = Vector3(0, .46, .02)
	rider.scale = Vector3.ONE * .94
	set_lod(0)

func capsule() -> CapsuleMesh:
	var mesh := CapsuleMesh.new()
	mesh.radius = 1.
	mesh.height = 2.
	mesh.radial_segments = 14
	mesh.rings = 8
	return mesh

func box() -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = Vector3.ONE
	return mesh

func loft_body() -> ArrayMesh:
	var builder = preload("res://atlas/animal_mesh_builder.gd").new()
	var hide := Color("#8a6a4c")
	var belly := Color("#6d543c")
	builder.loft([
		Vector4(-.52, 0, .20, .18),
		Vector4(-.18, .02, .24, .21),
		Vector4(.16, .03, .25, .22),
		Vector4(.48, .02, .20, .18)
	], hide, belly, 14)
	return builder.finish()

func add_skinned(slot:BoneAttachment3D, mesh:Mesh, material:Material, at:Vector3, bucket:Array[MeshInstance3D], scale3:Vector3=Vector3.ONE) -> void:
	add_skinned_node(slot, mesh, material, at, bucket, scale3)

func add_skinned_node(slot:BoneAttachment3D, mesh:Mesh, material:Material, at:Vector3, bucket:Array[MeshInstance3D], scale3:Vector3=Vector3.ONE) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = material
	part.position = at
	part.scale = scale3
	part.set_meta("walker_lod", 0 if bucket == lod0 else 1)
	slot.add_child(part)
	bucket.append(part)
	return part

func set_lod(level:int) -> void:
	for part in lod0:
		part.visible = level <= 0
	for part in lod1:
		part.visible = level <= 1

func present(dt:float, riding:bool, gait_name:String="trot") -> void:
	moving = riding
	var rate := 5.2 if gait_name == "walk" else (11.6 if gait_name == "canter" else 8.4)
	var stride := .7 if gait_name == "walk" else (1.35 if gait_name == "canter" else 1.0)
	if riding:
		gait += dt * rate
	HanRig.pose_mule(skeleton, gait, riding, stride)
	if rider != null:
		var rig: Skeleton3D = rider.get("skeleton")
		HanRig.pose_rider(rig, gait, riding)
		if rider.has_method("present"):
			rider.present(false, dt, rider.rotation.y)
			HanRig.pose_rider(rig, gait, riding)
			if rider.figure:
				Wardrobe.drive_cloth(rider.figure, rider.arms, .42 if riding else .10, gait, .18, rider.legs)
	set_lod(0)
