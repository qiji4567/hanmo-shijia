extends SceneTree

const Carp = preload("res://atlas/river_carp.gd")
const Ecology = preload("res://atlas/country_ecology.gd")
const Mosaic = preload("res://tests/country_ecology.gd")
const Fauna = preload("res://atlas/country_fauna.gd")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var a := Carp.new()
	var b := Carp.new()
	root.add_child(a)
	root.add_child(b)
	a.build(false)
	b.build(true)
	assert(a.mesh!=b.mesh and a.scale.y>b.scale.y and a.material_override!=b.material_override)
	for fish in [a,b]:
		assert(fish.spine.get_bone_count()==11 and fish.skin.get_bind_count()==11)
		var mesh: Array = fish.mesh.surface_get_arrays(0)
		var ids: PackedInt32Array = mesh[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = mesh[Mesh.ARRAY_WEIGHTS]
		assert(ids.size()==mesh[Mesh.ARRAY_VERTEX].size()*4)
		var weighted := {}
		var blended := 0
		for i in range(0,ids.size(),4):
			assert(absf(weights[i]+weights[i+1]-1.)<.0001)
			for j in 2:
				if weights[i+j]>.001: weighted[ids[i+j]]=true
			if minf(weights[i],weights[i+1])>.001: blended+=1
		assert(weighted.size()==11 and blended>140)
		fish.stroke(.31,0.,1.)
		var jaw:float=fish.spine.get_bone_pose_rotation(8).get_angle()
		var gill:float=fish.spine.get_bone_pose_rotation(10).get_angle()
		fish.stroke(.52,0.,1.)
		assert(jaw>.34 and fish.spine.get_bone_pose_rotation(8).get_angle()<.14)
		assert(fish.spine.get_bone_pose_rotation(10).get_angle()>gill+.09)
		assert(fish.spine.get_bone_pose_rotation(9).is_equal_approx(fish.spine.get_bone_pose_rotation(10).inverse()))
		fish.stroke(.19,.6,1.)
		var tail:Quaternion = fish.spine.get_bone_pose_rotation(4)
		var fin:Quaternion = fish.spine.get_bone_pose_rotation(5)
		fish.stroke(.36,.6,1.)
		assert(tail.angle_to(fish.spine.get_bone_pose_rotation(4))>.1)
		assert(fin.angle_to(fish.spine.get_bone_pose_rotation(5))>.1)
		var dir := Vector2.from_angle(1.3)
		fish.swim(Vector3.ZERO,dir,.34,14.,.68,false)
		var p:Vector3 = fish.position
		var heading:Vector3 = fish.transform.basis.x.normalized()
		fish.swim(Vector3.ZERO,dir,.341,14.,.68,false)
		assert(heading.dot(p.direction_to(fish.position))>.99)
		fish.free()
	check_tile()
	print("PASS 11 weighted fish joints, jaw and gill phase lag, independent fin stroke, species, facing, water entry, retreat, observation and reload")
	quit()

func check_tile() -> void:
	var eco := Ecology.new()
	root.add_child(eco)
	var land := Mosaic.TestLand.new()
	var memory := Fauna.new()
	eco.fauna = memory
	eco.build(land,Vector2i.ZERO,190,null)
	var fish:Dictionary = eco.fish[0]
	var id:String = fish.id
	var anchor:Vector3 = fish.ring.position
	assert(fish.ring.get_meta("animal_id")==id)
	if eco.fish.size()>1: assert(fish.ring.material_override!=eco.fish[1].ring.material_override)
	var hour:float = (140.+.5-fish.phase)/20.
	eco.present(0.,0,7.,{},hour,false)
	var pose:Transform3D = fish.body.transform
	var tail:Quaternion = fish.body.spine.get_bone_pose_rotation(4)
	assert(fish.activity=="破水翻身" and fish.body.visible and fish.ring.visible)
	assert(pose.origin.y>anchor.y)
	assert(absf(fish.ring.material_override.get_shader_parameter("beat")-.5)<.0001)
	eco.present(0.,0,7.,{},hour+.05,false)
	assert(fish.activity=="涟漪未散" and not fish.body.visible and fish.ring.visible)
	eco.present(0.,0,7.,{},hour+.2,false)
	assert(not fish.ring.visible and not fish.body.visible)
	eco.free()
	eco = Ecology.new()
	root.add_child(eco)
	eco.fauna = memory
	eco.build(land,Vector2i.ZERO,190,null)
	eco.present(0.,0,7.,{},hour,false)
	fish = eco.fish[0]
	assert(fish.id==id and fish.body.transform.is_equal_approx(pose))
	assert(fish.body.spine.get_bone_pose_rotation(4).is_equal_approx(tail))
	var eye := Camera3D.new()
	eco.add_child(eye)
	eye.position = anchor+Vector3.UP
	eye.make_current()
	eco.present(.1,0,7.,{},hour,true)
	assert(memory.encounters.has(id) and fish.activity=="受惊潜入深水")
	assert(not fish.body.visible and not fish.ring.visible and fish.body.position.y<anchor.y-.5)
	var restored := Fauna.new()
	assert(restored.restore(memory.snapshot(),190,hour) and restored.alarm(id,fish.species,hour)>0.)
	eco.free()
