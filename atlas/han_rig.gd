extends RefCounted

# Original Han-dynasty Skeleton3D rigs. Meshes hang from BoneAttachment3D
# nodes so idle, walk, run and the mule gait are driven by bones.

static func add_bone(skeleton:Skeleton3D, bone_name:String, parent:int, rest:Transform3D) -> int:
	var index := skeleton.get_bone_count()
	skeleton.add_bone(bone_name)
	if parent >= 0:
		skeleton.set_bone_parent(index, parent)
	skeleton.set_bone_rest(index, rest)
	return index

static func attach(skeleton:Skeleton3D, bone_name:String) -> BoneAttachment3D:
	var slot := BoneAttachment3D.new()
	slot.bone_name = bone_name
	skeleton.add_child(slot)
	return slot

static func humanoid() -> Dictionary:
	var skeleton := Skeleton3D.new()
	skeleton.name = "HanRig"
	var root := add_bone(skeleton, "Root", -1, Transform3D.IDENTITY)
	var hips := add_bone(skeleton, "Hips", root, Transform3D(Basis.IDENTITY, Vector3(0, .92, 0)))
	var spine := add_bone(skeleton, "Spine", hips, Transform3D(Basis.IDENTITY, Vector3(0, .18, 0)))
	var chest := add_bone(skeleton, "Chest", spine, Transform3D(Basis.IDENTITY, Vector3(0, .20, 0)))
	var neck := add_bone(skeleton, "Neck", chest, Transform3D(Basis.IDENTITY, Vector3(0, .22, 0)))
	add_bone(skeleton, "Head", neck, Transform3D(Basis.IDENTITY, Vector3(0, .12, 0)))
	var lup := add_bone(skeleton, "LeftUpperArm", chest, Transform3D(Basis.IDENTITY, Vector3(-.22, .16, 0)))
	var llo := add_bone(skeleton, "LeftLowerArm", lup, Transform3D(Basis.IDENTITY, Vector3(0, -.28, 0)))
	add_bone(skeleton, "LeftHand", llo, Transform3D(Basis.IDENTITY, Vector3(0, -.24, 0)))
	var rup := add_bone(skeleton, "RightUpperArm", chest, Transform3D(Basis.IDENTITY, Vector3(.22, .16, 0)))
	var rlo := add_bone(skeleton, "RightLowerArm", rup, Transform3D(Basis.IDENTITY, Vector3(0, -.28, 0)))
	add_bone(skeleton, "RightHand", rlo, Transform3D(Basis.IDENTITY, Vector3(0, -.24, 0)))
	var lth := add_bone(skeleton, "LeftUpperLeg", hips, Transform3D(Basis.IDENTITY, Vector3(-.09, -.08, 0)))
	var lsh := add_bone(skeleton, "LeftLowerLeg", lth, Transform3D(Basis.IDENTITY, Vector3(0, -.38, 0)))
	add_bone(skeleton, "LeftFoot", lsh, Transform3D(Basis.IDENTITY, Vector3(0, -.38, .04)))
	var rth := add_bone(skeleton, "RightUpperLeg", hips, Transform3D(Basis.IDENTITY, Vector3(.09, -.08, 0)))
	var rsh := add_bone(skeleton, "RightLowerLeg", rth, Transform3D(Basis.IDENTITY, Vector3(0, -.38, 0)))
	add_bone(skeleton, "RightFoot", rsh, Transform3D(Basis.IDENTITY, Vector3(0, -.38, .04)))
	skeleton.reset_bone_poses()
	return {"skeleton": skeleton}

static func mule() -> Dictionary:
	var skeleton := Skeleton3D.new()
	skeleton.name = "MuleRig"
	var root := add_bone(skeleton, "Root", -1, Transform3D.IDENTITY)
	var hips := add_bone(skeleton, "Hips", root, Transform3D(Basis.IDENTITY, Vector3(0, 1.02, -.28)))
	var spine := add_bone(skeleton, "Spine", hips, Transform3D(Basis.IDENTITY, Vector3(0, .04, .34)))
	var chest := add_bone(skeleton, "Chest", spine, Transform3D(Basis.IDENTITY, Vector3(0, .06, .32)))
	var neck := add_bone(skeleton, "Neck", chest, Transform3D(Basis.IDENTITY, Vector3(0, .18, .28)))
	add_bone(skeleton, "Head", neck, Transform3D(Basis.IDENTITY, Vector3(0, .16, .26)))
	add_bone(skeleton, "Tail", hips, Transform3D(Basis.IDENTITY, Vector3(0, .08, -.28)))
	for side in [["Left", -.14], ["Right", .14]]:
		var prefix: String = side[0]
		var x: float = side[1]
		var fup := add_bone(skeleton, prefix+"FrontUpper", chest, Transform3D(Basis.IDENTITY, Vector3(x, -.22, .22)))
		var flo := add_bone(skeleton, prefix+"FrontLower", fup, Transform3D(Basis.IDENTITY, Vector3(0, -.42, 0)))
		add_bone(skeleton, prefix+"FrontHoof", flo, Transform3D(Basis.IDENTITY, Vector3(0, -.40, .02)))
		var hup := add_bone(skeleton, prefix+"HindUpper", hips, Transform3D(Basis.IDENTITY, Vector3(x, -.22, -.18)))
		var hlo := add_bone(skeleton, prefix+"HindLower", hup, Transform3D(Basis.IDENTITY, Vector3(0, -.42, 0)))
		add_bone(skeleton, prefix+"HindHoof", hlo, Transform3D(Basis.IDENTITY, Vector3(0, -.40, .02)))
	skeleton.reset_bone_poses()
	return {"skeleton": skeleton}

static func pose_humanoid(skeleton:Skeleton3D, stride:float, moving:bool, running:bool) -> void:
	if skeleton == null: return
	var swing := sin(stride) * (.18 if moving else .03) * (1.35 if running else 1.)
	var bounce := absf(sin(stride)) * (.035 if moving else .008)
	skeleton.set_bone_pose_position(skeleton.find_bone("Hips"), Vector3(0, .92+bounce, 0))
	skeleton.set_bone_pose_rotation(skeleton.find_bone("Spine"), Quaternion.from_euler(Vector3(.04 if moving else .01, 0, swing*.08)))
	skeleton.set_bone_pose_rotation(skeleton.find_bone("LeftUpperLeg"), Quaternion.from_euler(Vector3(swing, 0, 0)))
	skeleton.set_bone_pose_rotation(skeleton.find_bone("RightUpperLeg"), Quaternion.from_euler(Vector3(-swing, 0, 0)))
	skeleton.set_bone_pose_rotation(skeleton.find_bone("LeftLowerLeg"), Quaternion.from_euler(Vector3(maxf(0., -swing)*.55, 0, 0)))
	skeleton.set_bone_pose_rotation(skeleton.find_bone("RightLowerLeg"), Quaternion.from_euler(Vector3(maxf(0., swing)*.55, 0, 0)))
	skeleton.set_bone_pose_rotation(skeleton.find_bone("LeftUpperArm"), Quaternion.from_euler(Vector3(-swing*.72, 0, -.06)))
	skeleton.set_bone_pose_rotation(skeleton.find_bone("RightUpperArm"), Quaternion.from_euler(Vector3(swing*.72, 0, .06)))
	skeleton.set_bone_pose_rotation(skeleton.find_bone("LeftLowerArm"), Quaternion.from_euler(Vector3(-.18, 0, 0)))
	skeleton.set_bone_pose_rotation(skeleton.find_bone("RightLowerArm"), Quaternion.from_euler(Vector3(-.18, 0, 0)))

static func pose_rider(skeleton:Skeleton3D, gait:float, riding:bool) -> void:
	if skeleton == null: return
	var bounce := absf(sin(gait)) * (.04 if riding else .01)
	skeleton.set_bone_pose_position(skeleton.find_bone("Hips"), Vector3(0, .78 + bounce, .02))
	skeleton.set_bone_pose_rotation(skeleton.find_bone("Spine"), Quaternion.from_euler(Vector3(.12, 0, sin(gait) * .04)))
	skeleton.set_bone_pose_rotation(skeleton.find_bone("LeftUpperLeg"), Quaternion.from_euler(Vector3(1.05, 0, -.42)))
	skeleton.set_bone_pose_rotation(skeleton.find_bone("RightUpperLeg"), Quaternion.from_euler(Vector3(1.05, 0, .42)))
	skeleton.set_bone_pose_rotation(skeleton.find_bone("LeftLowerLeg"), Quaternion.from_euler(Vector3(.55, 0, 0)))
	skeleton.set_bone_pose_rotation(skeleton.find_bone("RightLowerLeg"), Quaternion.from_euler(Vector3(.55, 0, 0)))
	skeleton.set_bone_pose_rotation(skeleton.find_bone("LeftUpperArm"), Quaternion.from_euler(Vector3(-.55, 0, -.18)))
	skeleton.set_bone_pose_rotation(skeleton.find_bone("RightUpperArm"), Quaternion.from_euler(Vector3(-.55, 0, .18)))
	skeleton.set_bone_pose_rotation(skeleton.find_bone("LeftLowerArm"), Quaternion.from_euler(Vector3(-.42, 0, 0)))
	skeleton.set_bone_pose_rotation(skeleton.find_bone("RightLowerArm"), Quaternion.from_euler(Vector3(-.42, 0, 0)))

static func pose_mule(skeleton:Skeleton3D, gait:float, riding:bool, stride:float=1.0) -> void:
	if skeleton == null: return
	var swing := sin(gait) * ((.22 + .16 * stride) if riding else .04)
	var nod := sin(gait*2.) * (.05 if riding else .015)
	skeleton.set_bone_pose_rotation(skeleton.find_bone("Neck"), Quaternion.from_euler(Vector3(nod, 0, 0)))
	skeleton.set_bone_pose_rotation(skeleton.find_bone("Tail"), Quaternion.from_euler(Vector3(.12, sin(gait*.7)*.18, 0)))
	skeleton.set_bone_pose_rotation(skeleton.find_bone("LeftFrontUpper"), Quaternion.from_euler(Vector3(swing, 0, 0)))
	skeleton.set_bone_pose_rotation(skeleton.find_bone("RightFrontUpper"), Quaternion.from_euler(Vector3(-swing, 0, 0)))
	skeleton.set_bone_pose_rotation(skeleton.find_bone("LeftHindUpper"), Quaternion.from_euler(Vector3(-swing, 0, 0)))
	skeleton.set_bone_pose_rotation(skeleton.find_bone("RightHindUpper"), Quaternion.from_euler(Vector3(swing, 0, 0)))
	skeleton.set_bone_pose_rotation(skeleton.find_bone("LeftFrontLower"), Quaternion.from_euler(Vector3(maxf(0., -swing)*.4, 0, 0)))
	skeleton.set_bone_pose_rotation(skeleton.find_bone("RightFrontLower"), Quaternion.from_euler(Vector3(maxf(0., swing)*.4, 0, 0)))
	skeleton.set_bone_pose_rotation(skeleton.find_bone("LeftHindLower"), Quaternion.from_euler(Vector3(maxf(0., swing)*.4, 0, 0)))
	skeleton.set_bone_pose_rotation(skeleton.find_bone("RightHindLower"), Quaternion.from_euler(Vector3(maxf(0., -swing)*.4, 0, 0)))

static func ensure_resident_detail(actor:Node3D) -> void:
	# Named residents already wear lofted robes and sleeves. Extra capsules
	# only fight the cloth, so the near-detail hook stays as a no-op.
	if actor == null:
		return

static func add_fold(slot:BoneAttachment3D, material:Material, at:Vector3, scale3:Vector3) -> void:
	var mesh := CapsuleMesh.new()
	mesh.radius = 1.
	mesh.height = 2.
	mesh.radial_segments = 12
	mesh.rings = 6
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = material
	part.position = at
	part.scale = scale3
	part.set_meta("walker_lod", 1)
	slot.add_child(part)

static func drive_resident(actor:Node3D, t:float, walking:bool) -> void:
	if actor == null or not actor.has_meta("han_rig"): return
	var skeleton: Skeleton3D = actor.get_meta("han_rig")
	if skeleton == null: return
	pose_humanoid(skeleton, t*(6.4 if walking else 1.6), walking, false)
