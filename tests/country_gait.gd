extends SceneTree
const Road=preload("res://tools/country_study.gd")
const Wardrobe=preload("res://atlas/wardrobe.gd")
func _initialize():run.call_deferred()

func run():
	var atlas=load("res://atlas/atlas.tscn").instantiate()
	root.add_child(atlas)
	var study=Road.new()
	study.open(atlas,"country_walk")
	atlas.set_process(false)
	var country=atlas.country
	var actor=country.walker_body
	var drape
	var walk_phase=0.
	var support=0
	var change=0.
	var old_hour=atlas.atmosphere_time
	for frame in 144:
		study.frame(frame)
		atlas._process(1./24.)
		assert(country.on_foot and country.third_person)
		assert(actor.gait.enabled and country.transport.along_road(country.center))
		if frame==0:
			drape=actor.gait.drape
			assert(drape.cut==Wardrobe.ROAD_CUT and drape.bottom>.4)
			for leg in actor.legs:
				var wrap=leg.get_node("LegWrap")
				assert(wrap.is_visible_in_tree() and wrap.skin==actor.gait.bindings)
				assert(wrap.get_node(wrap.skeleton)==leg.get_node("Stride"))
		else:
			assert(actor.gait.drape==drape)
			change+=absf(wrapf(actor.gait.phase-walk_phase,-1.,1.))
		walk_phase=actor.gait.phase
		support=actor.gait.contacts
	assert(absf(atlas.atmosphere_time-old_hour-6./3600.)<.00001)
	assert(study.gaze_peak>.77 and study.turn_peak>.13 and study.looking>23)
	assert(absf(study.last_yaw)<.002 and study.rate_peak<3.2)
	assert(change>14. and change<15. and support>65)
	var point=actor.position
	country.toggle_third_person()
	assert(not actor.visible and not actor.gait.enabled and not actor.previous.is_finite())
	assert(country.camera.position.distance_to(point+Vector3.UP*1.68)<.0001)
	country.toggle_third_person()
	atlas._process(1./24.)
	assert(actor.gait.restarts==2 and actor.position.distance_to(point)<.001)
	assert(actor.gear.swing.length()<.01)
	country.toggle_foot()
	assert(not country.on_foot and not actor.visible and not actor.gait.enabled)
	print("PASS country road gait, live traffic clock, fitted leg wraps, camera and return to map")
	quit()
