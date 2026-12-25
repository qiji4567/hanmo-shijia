extends Node3D

const Workstations = preload("res://atlas/city_workstations.gd")

func build(layout:Dictionary, land, town_name:String, rank:int) -> void:
	name = "SliceDetail"
	var stone := mat(Color("#8d8476"), .86)
	var timber := mat(Color("#5c4634"), .78)
	var vermillion := mat(Color("#8d3428"), .7)
	var tile := mat(Color("#3f3a36"), .82)
	var bronze := mat(Color("#7a6844"), .42, .55)
	var cloth := [mat(Color("#c9b48a"), .8), mat(Color("#3d4f6a"), .78), mat(Color("#8a3d32"), .76)]
	var clay := mat(Color("#8a5a3c"), .84)
	var fire := mat(Color("#c45a28"), .55)
	fire.emission_enabled = true
	fire.emission = Color("#ff8a3a")
	fire.emission_energy_multiplier = 1.4
	var south: Vector2 = layout.gates.get("south", Vector2(0, 45))
	var ground := 0.
	if land != null:
		ground = land.height_at(south.x, south.y)
	if layout.get("walled", rank >= 3):
		add_gate(Vector3(south.x, ground, south.y), stone, timber, vermillion, tile, bronze, rank >= 3, rank)
	elif rank < 3:
		var village_z := 40.1
		var village_y := 0.
		if land != null:
			village_y = land.height_at(0., village_z)
		add_village_gate(Vector3(0., village_y, village_z), stone, timber)
	if layout.has("sites"):
		for site: Dictionary in layout.sites:
			if site.id == "market":
				add_market_front(site, land, timber, cloth, clay)
			elif site.id == "food":
				add_bakery_stove(site, land, clay, timber, fire, stone)
	# Street stalls already stand at x≈±11. Add nearer cloth folds and hanging weights.
	if rank >= 3:
		for i in 4:
			var x := 11. + i * 7.5
			add_stall_front(Vector3(x, land.height_at(x, .2) if land != null else 0., .2), timber, cloth[i % 3], clay)
			add_stall_front(Vector3(-x, land.height_at(-x, .2) if land != null else 0., .2), timber, cloth[(i + 1) % 3], clay)

func mat(color:Color, roughness:float, metallic:float=0.) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = metallic
	return material

func piece(mesh:Mesh, material:Material, at:Vector3, scale3:Vector3, lod:int, parent:Node3D=self) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.position = at
	node.scale = scale3
	node.set_meta("slice_lod", lod)
	parent.add_child(node)
	return node

func box() -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = Vector3.ONE
	return mesh

func cyl(radial:int=16) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = .5
	mesh.bottom_radius = .5
	mesh.height = 1.
	mesh.radial_segments = radial
	return mesh

func sphere(radial:int=14, rings:int=8) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = .5
	mesh.height = 1.
	mesh.radial_segments = radial
	mesh.rings = rings
	return mesh

func add_gate(at:Vector3, stone:Material, timber:Material, vermillion:Material, tile:Material, bronze:Material, ceremonial:bool, rank:int=6) -> void:
	var gate := Node3D.new()
	gate.name = "SouthGateDetail"
	gate.position = at
	add_child(gate)
	var capital := rank >= 6
	var stockade := rank < 3
	var passage := 3.15 if stockade else 3.42
	var pier_z := 3.4 if stockade else 6.35
	var leaf_h := 3.4 if stockade else (7.4 if rank >= 5 else 6.2)
	piece(box(), stone, Vector3(0, .07, pier_z + .2), Vector3(7.2 if not stockade else 5.8, .12, .48), 0, gate)
	for side in [-1., 1.]:
		piece(box(), timber, Vector3(side * passage, leaf_h * .52, pier_z), Vector3(.18, leaf_h, .22), 0, gate)
		piece(box(), timber, Vector3(side * passage, leaf_h * .52, -pier_z), Vector3(.18, leaf_h, .22), 1, gate)
		if not stockade:
			for row in 5:
				for col in 4:
					piece(cyl(10), bronze, Vector3(side * (passage - .14), 1.15 + row * 1.25, pier_z + .13), Vector3(.09, .09, .09), 0, gate)
			if capital:
				piece(box(), timber, Vector3(side * 9.35, leaf_h * .52, pier_z), Vector3(.16, leaf_h, .2), 1, gate)
	piece(box(), timber, Vector3(0, leaf_h + .15, pier_z + .27), Vector3(7.6 if not stockade else 6.2, .34, .36), 0, gate)
	piece(box(), timber, Vector3(0, leaf_h + .15, -pier_z - .27), Vector3(7.6 if not stockade else 6.2, .34, .36), 1, gate)
	if ceremonial:
		var que_x := 19.6 if capital else (12.4 if rank >= 5 else 10.2)
		var footing := Color("#8a8070")
		var base := mat(footing, .88)
		for side in [-1., 1.]:
			piece(box(), base, Vector3(side * que_x, .38, 8.4 if capital else 7.2), Vector3(4.6 if capital else 3.8, .42, 3.8), 2, gate)
			piece(box(), timber, Vector3(side * que_x, 7.4 if capital else 6.2, 8.4 if capital else 7.2), Vector3(3.2, .28, 2.8), 1, gate)

func add_village_gate(at:Vector3, stone:Material, timber:Material) -> void:
	var gate := Node3D.new()
	gate.name = "VillageGateDetail"
	gate.position = at
	add_child(gate)
	piece(box(), stone, Vector3(0, .08, 1.55), Vector3(5.4, .12, .42), 0, gate)
	for side in [-1., 1.]:
		piece(box(), timber, Vector3(side * 2.28, 2.55, 1.42), Vector3(.16, 4.8, .18), 0, gate)
		piece(box(), timber, Vector3(side * 2.18, 2.35, .55), Vector3(.1, 3.9, 1.05), 1, gate)
	piece(box(), timber, Vector3(0, 5.45, 1.48), Vector3(5.1, .28, .28), 0, gate)

func add_market_front(site:Dictionary, land, timber:Material, cloth:Array, clay:Material) -> void:
	var outward := Vector2(sin(site.angle), cos(site.angle))
	var front: Vector2 = site.building + outward * (site.size.y * .5 + .2)
	var y: float = land.height_at(front.x, front.y) if land != null else 0.
	var shop := Node3D.new()
	shop.position = Vector3(front.x, y, front.y)
	shop.rotation.y = site.angle
	add_child(shop)
	piece(box(), timber, Vector3(0, 2.55, .15), Vector3(site.size.x * .72, .12, .18), 1, shop)
	for i in 5:
		piece(box(), cloth[i % cloth.size()], Vector3(-1.6 + i * .8, 2.15, .28), Vector3(.62, .7, .03), 0, shop)
	piece(box(), timber, Vector3(0, .78, .55), Vector3(site.size.x * .55, .1, .72), 1, shop)
	for j in 4:
		piece(cyl(14), clay, Vector3(-1.1 + j * .7, .98, .52), Vector3(.28, .22, .28), 0, shop)

func add_stall_front(at:Vector3, timber:Material, cloth:Material, clay:Material) -> void:
	var stall := Node3D.new()
	stall.position = at
	add_child(stall)
	piece(box(), cloth, Vector3(0, 2.42, .95), Vector3(3.6, .04, 1.5), 1, stall)
	piece(box(), cloth, Vector3(0, 2.18, 1.55), Vector3(3.4, .42, .03), 0, stall)
	piece(box(), timber, Vector3(0, .82, .38), Vector3(3.1, .08, .9), 1, stall)
	for j in 3:
		piece(sphere(12, 7), clay, Vector3(-.9 + j * .9, 1.02, .4), Vector3(.28, .18, .28), 0, stall)
		piece(box(), cloth, Vector3(-1.1 + j * 1.1, 1.55, 1.62), Vector3(.28, .55, .02), 0, stall)

func add_bakery_stove(site:Dictionary, land, clay:Material, timber:Material, fire:Material, stone:Material) -> void:
	var oven: Vector2 = Workstations.world(site, Workstations.fixtures(site).oven)
	var y: float = land.height_at(oven.x, oven.y) if land != null else 0.
	var stove := Node3D.new()
	stove.name = "BakeryStoveDetail"
	stove.position = Vector3(oven.x, y, oven.y)
	stove.rotation.y = site.angle
	add_child(stove)
	piece(cyl(20), clay, Vector3(0, .42, 0), Vector3(1.15, .84, 1.15), 1, stove)
	piece(cyl(18), stone, Vector3(0, .88, 0), Vector3(1.22, .1, 1.22), 1, stove)
	piece(box(), clay, Vector3(0, .38, .52), Vector3(.46, .32, .12), 0, stove)
	piece(box(), fire, Vector3(0, .38, .58), Vector3(.34, .22, .04), 0, stove)
	for i in 8:
		var a := TAU * i / 8.
		piece(box(), clay, Vector3(cos(a) * .52, .42, sin(a) * .52), Vector3(.16, .18, .1), 0, stove)
	piece(cyl(16), clay, Vector3(-.42, 1.55, -.18), Vector3(.28, 1.3, .28), 1, stove)
	piece(cyl(14), stone, Vector3(-.42, 2.22, -.18), Vector3(.34, .1, .34), 0, stove)
	piece(box(), timber, Vector3(.62, .72, .15), Vector3(.7, .08, .55), 1, stove)
	piece(sphere(12, 7), clay, Vector3(.62, .86, .15), Vector3(.22, .12, .22), 0, stove)
