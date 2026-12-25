extends Node3D

const Census = preload("res://atlas/census.gd")
const Places = preload("res://atlas/settlement_catalog.gd")
const COUNTS := [48, 72, 120, 220, 420, 680, 960]

var mesh_near := MultiMeshInstance3D.new()
var mesh_meal := MultiMeshInstance3D.new()
var mesh_far := MultiMeshInstance3D.new()
var mesh_heads := MultiMeshInstance3D.new()
var mesh_hair := MultiMeshInstance3D.new()
var mesh_bowls := MultiMeshInstance3D.new()
var mesh_hens := MultiMeshInstance3D.new()
var spots: Array[Vector3] = []
var headings: Array[float] = []
var eating_now := false
var meal_ready := false
var land

func build(layout:Dictionary, ground, rank:int, seed_value:int) -> void:
	land = ground
	var count:int = COUNTS[clampi(rank, Places.Rank.VILLAGE, Places.Rank.CAPITAL)]
	var body := CapsuleMesh.new()
	body.radius = .15
	body.height = 1.08
	body.radial_segments = 10
	body.rings = 5
	var cloth := StandardMaterial3D.new()
	cloth.albedo_color = Color("#5c4638")
	cloth.roughness = .88
	var meal_body := CapsuleMesh.new()
	meal_body.radius = .16
	meal_body.height = .62
	meal_body.radial_segments = 10
	meal_body.rings = 4
	var far_mesh := CapsuleMesh.new()
	far_mesh.radius = .15
	far_mesh.height = 1.12
	far_mesh.radial_segments = 6
	far_mesh.rings = 2
	var head := SphereMesh.new()
	head.radius = .11
	head.height = .24
	head.radial_segments = 10
	head.rings = 6
	var skin := StandardMaterial3D.new()
	skin.albedo_color = Color("#c49a78")
	skin.roughness = .62
	var hair := SphereMesh.new()
	hair.radius = .118
	hair.height = .20
	hair.radial_segments = 10
	hair.rings = 6
	var locks := StandardMaterial3D.new()
	locks.albedo_color = Color("#1b1410")
	locks.roughness = .72
	var bowl := CylinderMesh.new()
	bowl.top_radius = .13
	bowl.bottom_radius = .10
	bowl.height = .07
	bowl.radial_segments = 8
	var clay := StandardMaterial3D.new()
	clay.albedo_color = Color("#8a5a3a")
	clay.roughness = .7
	var hen := CapsuleMesh.new()
	hen.radius = .07
	hen.height = .22
	hen.radial_segments = 8
	var plume := StandardMaterial3D.new()
	plume.albedo_color = Color("#c4b089")
	setup_people(mesh_near, body, cloth, count, layout, seed_value, true)
	setup_people(mesh_meal, meal_body, cloth, count, layout, seed_value, false)
	setup_layer(mesh_far, far_mesh, cloth, maxi(24, count / 2), layout, seed_value + 17)
	setup_heads(head, skin)
	setup_hair(hair, locks)
	setup_bowls(bowl, clay)
	setup_hens(hen, plume, layout, seed_value)
	mesh_near.visibility_range_end = 118.
	mesh_near.visibility_range_end_margin = 14.
	mesh_meal.visibility_range_end = 118.
	mesh_meal.visibility_range_end_margin = 14.
	mesh_heads.visibility_range_end = 118.
	mesh_heads.visibility_range_end_margin = 14.
	mesh_hair.visibility_range_end = 118.
	mesh_hair.visibility_range_end_margin = 14.
	mesh_bowls.visibility_range_end = 90.
	mesh_hens.visibility_range_end = 70.
	mesh_far.visibility_range_begin = 96.
	mesh_far.visibility_range_begin_margin = 16.
	mesh_far.visibility_range_end = 280.
	mesh_far.visibility_range_end_margin = 24.
	add_child(mesh_near)
	add_child(mesh_meal)
	add_child(mesh_far)
	add_child(mesh_heads)
	add_child(mesh_hair)
	add_child(mesh_bowls)
	add_child(mesh_hens)
	var city_box := AABB(Vector3(-2600, -40, -4200), Vector3(5200, 90, 8400))
	for node in [mesh_near, mesh_meal, mesh_far, mesh_heads, mesh_hair, mesh_bowls, mesh_hens]:
		node.custom_aabb = city_box
		node.extra_cull_margin = 12.
	apply_pose(false)
	hide_crowd_figures()

func ground_at(at:Vector2) -> float:
	if land != null and land.has_method("street_height_at"):
		return float(land.street_height_at(at.x, at.y))
	if land != null and land.has_method("height_at"):
		return float(land.height_at(at.x, at.y))
	return 0.

func gather_anchors(layout:Dictionary) -> Array[Vector2]:
	var anchors: Array[Vector2] = []
	for site in layout.get("sites", []):
		if site.has("entrance"):
			anchors.append(site.entrance)
	if layout.has("gates") and layout.gates.has("south"):
		anchors.append(layout.gates.south)
	if anchors.is_empty():
		anchors.append(Vector2.ZERO)
	return anchors

func pick_spot(i:int, count:int, layout:Dictionary, rng:RandomNumberGenerator) -> Vector2:
	var anchors := gather_anchors(layout)
	var roads:Array = layout.get("roads", [])
	if i < int(count * .62):
		var hub: Vector2 = anchors[i % anchors.size()]
		var market := Vector2.ZERO
		for site in layout.get("sites", []):
			if str(site.get("id", "")) in ["market", "food", "tea"]:
				market = site.entrance
				if i % 3 == 0:
					hub = market
					break
		return hub + Vector2(rng.randf_range(-11., 11.), rng.randf_range(-8., 8.))
	if not roads.is_empty():
		var road:Dictionary = roads[rng.randi_range(0, roads.size() - 1)]
		var t := rng.randf()
		var a:Vector2 = road.a
		var b:Vector2 = road.b
		var along := a.lerp(b, t)
		var dir := (b - a)
		if dir.length_squared() < .01: dir = Vector2.RIGHT
		var side := Vector2(-dir.y, dir.x).normalized() * rng.randf_range(-2.2, 2.2)
		return along + side
	return Vector2(rng.randf_range(-36., 36.), rng.randf_range(-18., 42.))

func setup_people(node:MultiMeshInstance3D, mesh:Mesh, material:Material, count:int, layout:Dictionary, seed_value:int, record:bool) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = count
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + 904
	if record:
		spots.clear()
		headings.clear()
	for i in count:
		var at := pick_spot(i, count, layout, rng)
		var y:float = ground_at(at) + .56
		var yaw := rng.randf() * TAU
		var basis := Basis.from_euler(Vector3(0, yaw, 0))
		mm.set_instance_transform(i, Transform3D(basis, Vector3(at.x, y, at.y)))
		if record:
			spots.append(Vector3(at.x, y, at.y))
			headings.append(yaw)
	node.multimesh = mm
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func setup_layer(node:MultiMeshInstance3D, mesh:Mesh, material:Material, count:int, layout:Dictionary, seed_value:int) -> void:
	setup_people(node, mesh, material, count, layout, seed_value, false)

func setup_heads(mesh:Mesh, material:Material) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = spots.size()
	mesh_heads.multimesh = mm
	mesh_heads.material_override = material
	mesh_heads.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func setup_hair(mesh:Mesh, material:Material) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = spots.size()
	mesh_hair.multimesh = mm
	mesh_hair.material_override = material
	mesh_hair.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func setup_bowls(mesh:Mesh, material:Material) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = spots.size()
	mesh_bowls.multimesh = mm
	mesh_bowls.material_override = material
	mesh_bowls.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func setup_hens(mesh:Mesh, material:Material, layout:Dictionary, seed_value:int) -> void:
	var homes: Array[Vector2] = []
	for site in layout.get("sites", []):
		if str(site.get("id", "")) in ["food", "market"]:
			homes.append(site.entrance)
	if homes.is_empty() and layout.has("gates"):
		homes.append(layout.gates.get("south", Vector2.ZERO))
	var count := 10 if not homes.is_empty() else 0
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = count
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + 41
	for i in count:
		var hub: Vector2 = homes[i % homes.size()]
		var at := hub + Vector2(rng.randf_range(-6.5, 6.5), rng.randf_range(-4.5, 4.5))
		var y:float = ground_at(at) + .12
		var basis := Basis.from_euler(Vector3(PI * .5, rng.randf() * TAU, 0))
		mm.set_instance_transform(i, Transform3D(basis, Vector3(at.x, y, at.y)))
	mesh_hens.multimesh = mm
	mesh_hens.material_override = material
	mesh_hens.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func apply_pose(eating:bool) -> void:
	if mesh_near.multimesh == null: return
	mesh_near.visible = not eating
	mesh_meal.visible = eating
	for i in spots.size():
		var stand := spots[i]
		var sit := Vector3(stand.x, stand.y - .22, stand.z)
		var basis := Basis.from_euler(Vector3(0, headings[i], 0))
		mesh_near.multimesh.set_instance_transform(i, Transform3D(basis, stand))
		if mesh_meal.multimesh != null:
			mesh_meal.multimesh.set_instance_transform(i, Transform3D(basis, sit))
		if mesh_heads.multimesh != null:
			var head_at := (sit + Vector3(0, .38, 0)) if eating else (stand + Vector3(0, .62, 0))
			mesh_heads.multimesh.set_instance_transform(i, Transform3D(basis, head_at))
			if mesh_hair.multimesh != null:
				mesh_hair.multimesh.set_instance_transform(i, Transform3D(basis, head_at + Vector3(0, .035, .012)))
		if mesh_bowls.multimesh != null:
			var bowl_at := sit + Vector3(sin(headings[i]) * .28, -.12, cos(headings[i]) * .28)
			mesh_bowls.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, bowl_at) if eating else Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * .001), bowl_at))
	eating_now = eating
	meal_ready = true

func hide_crowd_figures() -> void:
	for node in [mesh_near, mesh_meal, mesh_far, mesh_heads, mesh_hair, mesh_bowls]:
		node.visible = false

func present(hour:float, camera:Camera3D, _time:float=0., _wind:Vector2=Vector2(1.6,.35), _wet:float=0.) -> void:
	var eating := Census.eating(hour)
	apply_pose(eating)
	hide_crowd_figures()
	if camera == null: return
	visible = camera.global_position.y < 220.
	mesh_hens.visible = visible
	if eating:
		for i in mesh_hens.multimesh.instance_count:
			var t: Transform3D = mesh_hens.multimesh.get_instance_transform(i)
			t.basis = Basis.from_euler(Vector3(PI * .5 + .45, t.basis.get_euler().y, 0))
			mesh_hens.multimesh.set_instance_transform(i, t)
