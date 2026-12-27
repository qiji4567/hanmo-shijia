extends SceneTree

const LocalNature = preload("res://atlas/local_nature.gd")
const Country = preload("res://atlas/country_ecology.gd")
const Farm = preload("res://atlas/country_settlement.gd")
const TestLand = preload("res://tests/country_ecology.gd").TestLand
const WIND := Vector2(-3.5,6.2)

func _initialize()->void:
	call_deferred("run")

func run()->void:
	var nature:=LocalNature.new()
	root.add_child(nature)
	nature.rng.seed=190
	nature.vegetation()
	nature.meadow_and_stone()
	nature.meadow_floor(190)
	nature.set_climate(0,{"wind":WIND,"snow":.02})
	for mat in [nature.bark,nature.willow_bark,nature.canopy,nature.willow_leaf,nature.needles,nature.evergreen_leaf,nature.meadow]:
		assert(mat.get_shader_parameter("plant_wind")==WIND)
	assert(nature.blossoms.is_visible_in_tree() and nature.blossoms.get_child_count()>0)
	for flower:Vector3 in nature.field_plants.plants["野花"]:
		assert(nature.beds.clear_at(Vector2(flower.x,flower.z),.38))
	# Exercise an overlap spanning zero and the cell border. The second
	# clump must keep its coordinates and index when the first one moves.
	var beds:=preload("res://atlas/meadow_floor.gd").RockBeds.new()
	beds.add([Transform3D(Basis.IDENTITY,Vector3(-.1,0.,3.95))])
	var safe:=Transform3D(Basis.IDENTITY,Vector3(5.,0.,6.))
	var clumps:=[Transform3D(Basis.IDENTITY,Vector3(.2,0.,4.1)),safe]
	assert(not beds.clear_at(Vector2(.2,4.1),.7))
	beds.relocate(clumps,func(_p:Vector2): return true)
	assert(clumps.size()==2 and clumps[1]==safe)
	assert(beds.clear_at(Vector2(clumps[0].origin.x,clumps[0].origin.z),.7))
	var willow:=nature.willow(975)
	for mesh:Mesh in willow:
		var arrays:=mesh.surface_get_arrays(0)
		var weights:PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV2]
		var vertices:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
		assert(weights.size()==vertices.size())
		var peak:=0.
		for i in weights.size():
			assert(weights[i].x>=0. and weights[i].x<=1.)
			if mesh==willow[0] and vertices[i].y<0.: assert(weights[i].x==0.)
			peak=maxf(peak,weights[i].x)
		assert(peak>.85)
	# Neither the near nor the distant rig may drop the trunk at ground level.
	var pine:=preload("res://atlas/botany.gd").new().tree(true,815)
	var far:=preload("res://atlas/botany.gd").new().distant_trunk()
	assert(pine[0].get_aabb().position.y<0. and far.get_aabb().position.y<0.)
	var sprays:PackedVector3Array=pine[1].get_faces()
	assert(sprays.size()>0 and sprays.size()<6200)
	var distant:=preload("res://atlas/botany.gd").new().distant_tree(true)
	assert(distant.get_faces().size()==180)
	var uvs:PackedVector2Array=pine[1].surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
	var near_tags:PackedVector2Array=pine[1].surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2]
	var far_tags:PackedVector2Array=distant.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2]
	assert(near_tags.size()==sprays.size() and far_tags.size()==180)
	for tag in near_tags: assert(tag.x==0. and tag.y< -1.)
	for tag in far_tags: assert(tag.y>=0.)
	for uv in uvs:
		if uv.y<.04: assert(absf(uv.x-.75)<.01,"Each near cluster must end in one pointed tip")
	for i in range(0,sprays.size(),3):
		for j in 3:
			var span:=sprays[i+j].distance_to(sprays[i+(j+1)%3])
			assert(span<.5,"A single needle spray spans several metres")
	nature.set_climate(2,{"wind":Vector2.ZERO})
	assert(not nature.blossoms.visible and nature.deciduous_crowns.visible)
	assert(nature.willow_leaf.get_shader_parameter("plant_wind")==Vector2.ZERO)
	nature.free()

	var land:=TestLand.new()
	var camera:=Camera3D.new()
	root.add_child(camera)
	camera.position=Vector3(55,3,55)
	camera.current=true
	var settlement:=Farm.new()
	root.add_child(settlement)
	settlement.build(land,Vector2i.ZERO,190)
	settlement.set_conditions(0,.3,0.,WIND)
	assert(settlement.material.get_shader_parameter("plant_wind")==WIND)
	for parcel in settlement.parcels: assert(parcel.material.get_shader_parameter("plant_wind")==WIND)
	var eco:=Country.new()
	root.add_child(eco)
	eco.build(land,Vector2i.ZERO,190,settlement)
	eco.present(0.,0,10.,{"wind":WIND})
	for mat in [eco.bark_material,eco.leaf_material,eco.pine_material,eco.grass_material,eco.reed_material,eco.flower_material]:
		assert(mat.get_shader_parameter("plant_wind")==WIND)
	var cell:Node3D=eco.grass_cells[Vector2i(3,3)]
	assert(cell!=null and cell.has_node("Blossoms") and cell.get_node("Blossoms").visible)
	# Changing the wind alone must not require a season/rain/snow key change.
	eco.present(0.,0,10.,{"wind":-WIND})
	assert(eco.leaf_material.get_shader_parameter("plant_wind")==-WIND)
	eco.present(0.,3,10.,{"wind":Vector2.ZERO,"snow":.6})
	assert(not eco.deciduous.visible and not eco.flowers.visible and not cell.get_node("Blossoms").visible)
	assert(eco.reed_material.get_shader_parameter("dormancy")==1.)
	print("PASS live district, farm and tile winds, willow weights, pine tips/LOD, stone clearance, seasonal blooms")
	quit()
