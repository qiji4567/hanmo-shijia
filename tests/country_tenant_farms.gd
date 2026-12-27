extends SceneTree

const Settlements = preload("res://atlas/country_settlement.gd")
const Life = preload("res://atlas/country_life.gd")
const Farms = preload("res://atlas/regional_farms.gd")

class Plain:
	func height_at(_x: float, _z: float) -> float: return 2.
	func habitat_at(_x: float, _z: float) -> String: return "plain"

func _initialize() -> void: call_deferred("run")

func run() -> void:
	var terrain := Plain.new()
	var yard := Settlements.new()
	var folk := Life.new()
	root.add_child(yard)
	root.add_child(folk)
	yard.build(terrain,Vector2i.ZERO,190)
	folk.build(terrain,Vector2i.ZERO,190,yard)
	assert(yard.parcels.size()>=3 and not yard.houses.is_empty())
	var place := "东桥田舍"
	var book := Farms.new()
	# One real house with multiple strips and two distinct adult workers.
	book.setup([[place,112.29,34.,0]],{place:{"position":Vector2.ZERO,"altitude":2.}},"",190,[yard.parcels.size()])
	var w := {"temp":18.,"kind":0,"wetness":.5,"precip":0.}
	assert(book.work_shift(place,9.,0,0,0,w)=="播下种谷")
	for i in yard.parcels.size(): yard.set_plot_farm(i,book.plot_view(place,i))
	assert(yard.parcels[0].stand.visible and not yard.parcels[1].stand.visible)
	assert(yard.parcels[0].material.get_shader_parameter("crop_stage")==1)
	assert(yard.parcels[1].material.get_shader_parameter("crop_stage")==0)
	folk.bind_farm(book,place,yard)
	folk.sync_farm(10)
	folk.present(0.,0,10.,w)
	var seen := {}
	for worker in folk.people:
		if not worker.has("worker_id"): continue
		assert(worker.actor.visible and not seen.has(worker.worker_id))
		seen[worker.worker_id] = worker.actor
		var i: int = worker.actor.get_meta("household_plot")
		var p: Vector3 = worker.actor.position
		var parcel := yard.parcels[i]
		assert(Rect2(parcel.center-parcel.size*.5,parcel.size).has_point(Vector2(p.x,p.z)))
		assert(book.plot_view(place,i).worker_name==worker.worker_name)
	assert(seen.size()==2 and folk.people.size()==6)
	# The close model belongs to this tenant, including a terrain-aware
	# hoe. Restore the original prop transform when switching to coarse LOD.
	var camera:=Camera3D.new()
	root.add_child(camera)
	var current=folk.people[0]
	camera.global_position=current.actor.global_position+Vector3(2.,1.65,2.)
	camera.look_at(current.actor.global_position+Vector3.UP)
	camera.current=true
	for tick in 36:folk.present(1./30.,0,10.,w)
	assert(current.detailed and current.detail.activity=="hoe")
	assert(current.detail.ground_height.is_valid())
	var hand:Vector3=current.hoe.to_local(current.detail.palm(1))
	assert(absf(hand.x)<.015 and absf(hand.y+.49)<.015)
	camera.global_position+=Vector3(45.,0.,0.)
	folk.present(1./30.,0,10.,w)
	assert(not current.detailed and current.hoe.transform.is_equal_approx(Transform3D.IDENTITY))
	camera.free()
	var before: Vector3 = folk.people[0].actor.position
	folk.sync_farm(15)
	folk.present(.1,0,15.,w)
	assert(before.distance_to(folk.people[0].actor.position)<.16)
	for tick in 1800: folk.present(.1,0,15.,w)
	for id: String in seen:
		var actor: Node3D = seen[id]
		var target := book.worker_plot(place,id,15)
		assert(actor.get_meta("household_plot")==target)
		assert(Rect2(yard.parcels[target].center-yard.parcels[target].size*.5,yard.parcels[target].size).has_point(Vector2(actor.position.x,actor.position.z)))
	var reaper: Dictionary = folk.people[0]
	yard.set_plot_farm(reaper.actor.get_meta("household_plot"),{"crop":"粟","stage":"ripe"})
	folk.present(.1,2,15.,w)
	assert(reaper.activity=="收割" and reaper.sickle.visible and not reaper.hoe.visible)
	camera=Camera3D.new()
	root.add_child(camera)
	camera.global_position=reaper.actor.global_position+Vector3(1.7,1.3,1.)
	camera.make_current()
	for frame in 32:
		folk.present(1./24.,2,15.,w)
		assert(reaper.detailed and reaper.detail.activity=="reap")
		assert(reaper.sickle.global_position.distance_to(reaper.detail.sickle_grip())<.001)
	camera.position+=Vector3.RIGHT*70.
	folk.present(.05,2,15.,w)
	assert(not reaper.detailed and reaper.sickle.position.is_equal_approx(Vector3.DOWN*.49))
	camera.free()
	folk.sync_farm(22)
	for tick in 2400: folk.present(.1,0,22.,w)
	for actor in seen.values():
		assert(not actor.visible and actor.position.distance_to(yard.houses[0].facade*Vector3(Life.DOOR_X,.24,1.62))<.1)
	folk.free()
	yard.free()
	print("PASS independent rural crop meshes, actual tenant homes, shared shifts, walking between strips and return through the same threshold")
	quit()
