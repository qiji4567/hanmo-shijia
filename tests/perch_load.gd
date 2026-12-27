extends SceneTree
const Perch=preload("res://atlas/meadow_perch.gd")
const Birds=preload("res://atlas/meadow_raptors.gd")
func _initialize():run.call_deferred()
func run():
	var a:=Birds.new()
	root.add_child(a)
	a.bind({},10)
	var p:=a.perch
	for hz:int in [15,24,60]:
		p.advance(0.,0.,true)
		var peak:=0.
		assert(is_equal_approx(p.high.y,-.034))
		for i in hz*2:
			p.advance(float(i)/hz,1./hz,false)
			peak=maxf(peak,p.high.y)
		print(hz," Hz rebound ",peak)
		assert(peak>.007 and peak<.025 and absf(p.high.y)<.0001)
		p.advance(0.,0.,false)
		for i in hz*2:p.advance(float(i)/hz,1./hz,true)
		assert(absf(p.high.y+.034)<.0001)
	p.weather(Vector2(-7.,2.),.32,.5,Color("#7e6d38"))
	a.animate(0.,0.,23.,23,Vector3.INF)
	for i in 48:
		a.animate(i/24.,1./24.,23.,23,Vector3.INF)
		assert(a.hawk.body.position.is_equal_approx(Birds.PERCH+p.high))
		for sparrow in a.flock:assert(sparrow.body.position.is_equal_approx(sparrow.roost+p.hedge))
		assert(p.high.is_equal_approx(p.bark.get_shader_parameter("perch_move")))
		assert(p.hedge.is_equal_approx(p.leaves.get_shader_parameter("hedge_move")))
		assert(p.high.y<-.034 and p.high.x<0. and p.hedge.z>0.)
	a.free()
	print("PASS wind direction, loaded claw contact, snow and damped rebound at three rates")
	quit()
