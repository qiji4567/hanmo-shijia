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
	var walker_person := {"age": 28, "variant": 0, "hair": 1, "tone": 1, "form": 1, "voice": 5}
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
	Wardrobe.apply(figure, arms, Wardrobe.encode(PackedInt32Array([6, 5, 0, 3, 1])))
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

func present(moving: bool, dt: float, facing: float, running: bool = false) -> void:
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
