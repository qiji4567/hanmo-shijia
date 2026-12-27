extends SceneTree
const Field=preload("res://atlas/meadow_tracks.gd")
func _initialize():run.call_deferred()
func run():
	var field:=Field.new()
	var spot:=Vector3(9.875,0.,56.375)
	var pixel:=Vector2i(351,41)
	field.tick(.01,12,Vector3.INF)
	for k in 5:
		field.tick(.021,12,spot)
	field.flush()
	assert(is_equal_approx(field.blend,.05) and field.image.get_pixelv(pixel).r>.93)
	if DisplayServer.get_name()!="headless":
		assert(field.earlier.get_image().get_pixelv(pixel).r==0.)
		assert(field.texture.get_image().get_pixelv(pixel).r>.93)
	for k in 4:
		assert(field.tick(.02,12,Vector3.INF)<0.)
		assert(is_equal_approx(field.blend,.05+.2*(k+1)))
	field.tick(.026,12,Vector3.INF)
	field.flush()
	assert(is_equal_approx(field.blend,.11))
	if DisplayServer.get_name()!="headless":
		var old:=field.earlier.get_image().get_pixelv(pixel).r
		assert(old>.93 and field.texture.get_image().get_pixelv(pixel).r<old)
	field.tick(.03,12,Vector3.INF)
	assert(field.recenter(Vector2(1000.,20.)) and field.blend==1.)
	field.flush()
	assert(field.cells.is_empty())
	field.tick(.2,12,spot)
	assert(field.blend==1.)
	field.tick(.02,40,Vector3.INF)
	assert(field.blend==1.)
	field.clear()
	assert(field.blend==1. and field.image.get_pixelv(pixel).r==0.)
	for fps in [15,24,30,60,144]:
		var clock:=Field.new(Rect2(2.,48.,16.,16.))
		clock.tick(0.,12,Vector3.INF)
		var stamps:=0
		var budget:=0.
		for i in 3*fps:
			var eaten:=clock.tick(1./fps,12,spot)
			if eaten>=0.:
				stamps+=1
				budget+=eaten
			if stamps>0:
				var time:float=stamps*Field.INTERVAL+clock.blend*Field.INTERVAL
				assert(absf(time-float(i+1)/fps)<.000001)
		assert(stamps==30 and is_equal_approx(budget,2.1))
		print(fps," Hz samples ",stamps," consumption ",budget," remainder ",clock.pending)
	print("PASS field history, four intermediate render phases, pressure release, place, time and clear resets")
	quit()
