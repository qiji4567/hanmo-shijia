extends SceneTree
const Ecology=preload("res://atlas/country_ecology.gd")
const Fauna=preload("res://atlas/country_fauna.gd")
const Mosaic=preload("res://tests/country_ecology.gd")

func _initialize():run.call_deferred()

func run():
	var normal:=watch(false)
	var reverse:=watch(true)
	assert(normal==reverse)
	assert(watch(false,true)==normal and watch(true,true)==normal)
	print("PASS staggered one-hop warning, no alarm loop, restore, order independence")
	quit()

func watch(reverse:bool,road:=false) -> Array:
	var eco:=Ecology.new()
	root.add_child(eco)
	eco.fauna=Fauna.new()
	eco.build(Mosaic.TestLand.new(),Vector2i.ZERO,190,null)
	assert(eco.herd.size()==3)
	var animals:Array=eco.herd.duplicate()
	var lead:Dictionary=animals[0]
	var lateral:Vector2=lead.home.direction_to(animals[1].home)
	var pos:Vector2=lead.home-lateral*10.7+lead.dir*3.
	var cam:=Camera3D.new()
	eco.add_child(cam)
	cam.position=Vector3(pos.x,eco.height(pos)+1.68,pos.y)
	cam.make_current()
	if reverse:eco.herd.reverse()
	var frames:=[-1,-1,-1]
	for f in 210:
		var hour:=10.+f/480.
		if road:hour=10.+mini(f,31)/86400.+maxi(0,f-31)/480.
		eco.present(1./24.,0,hour,{},hour,f<32)
		if f==7:
			var memory:=Fauna.new()
			assert(memory.restore(eco.fauna.snapshot(),190,hour))
			eco.fauna=memory
		for i in 3:
			var a:Dictionary=animals[i]
			if a.alert>0. and frames[i]<0:frames[i]=f
			if i>0:assert(not a.direct)
			if f>175:assert(a.alert==0.)
	print("Road ",road," reversed ",reverse," alarm frames ",frames)
	assert(frames==[0,10,16])
	for a in animals:assert(eco.fauna.encounters[a.id].last==10.+31./(86400. if road else 480.))
	eco.free()
	return frames
