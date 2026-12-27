extends SceneTree
const Wildlife=preload("res://atlas/local_wildlife.gd")

func _initialize():run.call_deferred()
func run():
	var w:=Wildlife.new()
	root.add_child(w)
	w.build(190)
	var adult:Dictionary=w.animals[0]
	var calf:Dictionary=w.animals[4]
	var den:=w.WOLF_DEN
	w.animals[3].alive=false
	calf.mother=3
	calf.escort=0
	calf.stage="幼年"
	calf.body.scale=Vector3.ONE*.92
	adult.stage="成年"
	adult.home=den
	adult.body.scale=Vector3.ONE*.90
	for i in 16:
		var ray:=Vector3.RIGHT.rotated(Vector3.UP,TAU*i/16.)
		var across:=ray.cross(Vector3.UP)
		calf.body.position=den+ray*11.
		adult.body.position=den+ray*9.6
		for wolf in w.wolves:wolf.body.position=den
		assert(is_equal_approx(w.family_screen(den,calf),.56))
		assert(is_same(w.choose_quarry(),adult))
		w.wolves[1].body.position=den+ray*8.+across*4.
		var glancing:=w.family_screen(w.wolves[1].body.position,calf)
		assert(glancing>0. and glancing<.01)
		w.wolves[1].body.position=den+ray*9.6+across*4.
		assert(w.family_screen(w.wolves[1].body.position,calf)==0.)
		assert(is_same(w.choose_quarry(),calf))
		w.wolves[1].body.position=den
		adult.body.position+=across*2.
		assert(w.family_screen(den,calf)==0. and is_same(w.choose_quarry(),calf))
		adult.body.position=den+ray*12.
		assert(w.family_screen(den,calf)==0.)
		adult.body.position=den+ray*9.6
		adult.sick=true
		assert(w.family_screen(den,calf)==0.)
		adult.sick=false
		adult.alive=false
		assert(w.family_screen(den,calf)==0. and is_same(w.choose_quarry(),calf))
		adult.alive=true
		assert(calf.mother==3)
	w.free()
	print("PASS orphan cover through 16 bearings, alternate hunter, flank, wrong side, illness and death")
	quit()
