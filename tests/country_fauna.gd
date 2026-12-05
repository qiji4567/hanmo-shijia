extends SceneTree

const Fauna = preload("res://atlas/country_fauna.gd")
const Ecology = preload("res://atlas/country_ecology.gd")
const Mosaic = preload("res://tests/country_ecology.gd")
const Journal = preload("res://atlas/field_journal.gd")
const Field = preload("res://atlas/field_observations.gd")

func _initialize() -> void: call_deferred("run")

func tile(ground, memory:Fauna,cell:Vector2i) -> Ecology:
	var eco := Ecology.new()
	root.add_child(eco)
	eco.position = Vector3(cell.x*512.,0.,cell.y*512.)
	eco.fauna = memory
	eco.build(ground,cell,190,null)
	return eco

func run() -> void:
	var land := Mosaic.TestLand.new()
	var memory := Fauna.new()
	var eco := tile(land,memory,Vector2i.ZERO)
	assert(not eco.herd.is_empty() and not eco.birds.is_empty() and not eco.fish.is_empty())
	var bird: Dictionary = eco.birds[0]
	var id: String = bird.id
	var hour: float = 10.92-bird.clock_offset
	eco.present(0.,0,10.92,{},hour)
	assert(bird.activity=="沿浅岸啄食")
	var eye := Camera3D.new()
	eco.add_child(eye)
	eye.position = Vector3(bird.feeding.x,eco.height(bird.feeding)+1.7,bird.feeding.y)
	eye.make_current()
	eco.present(.2,0,10.92,{},hour)
	assert(bird.activity=="受惊飞起" and memory.encounters.has(id))
	var original: Vector3 = bird.body.position
	var saved := memory.snapshot()
	var restored := Fauna.new()
	assert(restored.restore(saved,190,hour))
	var corrupt := saved.duplicate(true)
	corrupt[id].last = hour+1.
	assert(not restored.restore(corrupt,190,hour) and restored.snapshot()==saved)
	assert(not restored.restore(saved,191,hour))
	assert(restored.last_meal(id,"水鸟",hour+.1,bird.clock_offset)==hour)
	eye.free()
	eco.free()
	# Reload the same absolute cell using a different floating origin.
	var shifted := Vector2i(1,-1)
	land.grid_offset = -shifted
	land.centre = Vector2(shifted)*512.
	eco = tile(land,restored,shifted)
	bird = eco.birds[0]
	eco.present(0.,0,10.92,{},hour)
	assert(bird.id==id and bird.activity=="受惊飞起" and original.is_equal_approx(bird.body.position))
	eco.present(0.,0,11.14,{},hour+.22)
	assert(bird.activity=="落回浅岸补食")
	var record := Field.specimen("country/190/0/0","animal","水鸟",0,"水岸",bird.activity,bird.body.position)
	record.life_events = restored.life_events(bird,hour+.22)
	assert(record.life_events.any(func(e): return "补上" in e.text))
	var journal := Journal.new()
	journal.encounter(record,floori(hour+.22))
	assert(Journal.new().restore(journal.snapshot(),floori(hour+.22)))
	var later := hour+24.*180.+12.
	eco.present(0.,2,22.92,{},later)
	assert(bird.activity=="收翅歇在岸边" and eco.herd[0].activity=="卧息反刍")
	assert(restored.last_meal(id,"水鸟",later,bird.clock_offset)>later-5.)
	assert(not eco.fish[0].body.visible and not eco.fish[0].ring.visible)
	# Empty terrain needs no per-frame or per-day saved record.
	assert(restored.snapshot()==saved and Fauna.new().restore({},190,later))
	eco.free()
	print("PASS stable deer, birds and fish, delayed feeding after disturbance, orbit reload, six months offscreen and journal/save validation")
	quit()
