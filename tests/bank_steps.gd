extends SceneTree

const Nature=preload("res://atlas/local_nature.gd")
func _initialize():run.call_deferred()

func pressure(field,position:Vector3)->float:
	var key:=Vector2i((Vector2(position.x,position.z)-field.area.position)*field.PIXELS)
	return field.image.get_pixelv(key).r

func run():
	var scene:=Nature.new()
	root.add_child(scene)
	scene.meadow.shader=preload("res://atlas/local_grass.gdshader")
	scene.soil=ShaderMaterial.new()
	scene.soil.shader=preload("res://atlas/district_ground.gdshader")
	scene.wildlife={"history":{"hour":10}}
	var bank:=Vector3(495.875,-1.116,-44.625)
	var pasture:=Vector3(12.125,0.,53.375)
	scene.tracks.stamp(pasture,.46,.82,.77)
	var bite:=scene.tracks.cropped(pasture)
	for fps in [15,24,60]:
		var track=scene.verge
		track.clear()
		var dt:float=1./fps
		var best:=0.
		var fading:=false
		var phases:=0
		for f in 4*fps:
			var gap:=clampf((float(f)/fps-.8)*1.9,-1.4,3.)
			scene.press_verge(dt,bank+Vector3.FORWARD*gap)
			var p:=pressure(track,bank)
			if best>.6 and p<best-.12:fading=true
			best=maxf(best,p)
			if p>.5 and track.blend>0. and track.blend<1.:phases+=1
		print(fps," Hz peak ",best," recovered ",pressure(track,bank)," intermediate ",phases)
		assert(best>.78 and fading and pressure(track,bank)==0. and phases>0)
		assert(track.image.get_size()==Vector2i(64,64))
		assert(scene.tracks.cropped(pasture)==bite and not scene.tracks.area.has_point(Vector2(bank.x,bank.z)))
		scene.press_verge(.14,bank)
		var stamped:=pressure(track,bank)
		var old:Vector2=track.area.position
		scene.press_verge(.01,bank+Vector3.RIGHT*5.)
		assert(track.area.position!=old and pressure(track,bank)==stamped)
		assert(scene.meadow.get_shader_parameter("verge_origin")==track.area.position)
		assert(scene.soil.get_shader_parameter("verge_origin")==track.area.position)
		scene.press_verge(.13,bank+Vector3.RIGHT*67.)
		assert(track.cells.size()<26 and not track.texture_dirty)
		scene.press_verge(3.,Vector3.INF)
		assert(track.cells.is_empty() and not track.previous.is_finite())
	scene.free()
	print("PASS village bank steps, pressure recovery, moving patch, unchanged grazed clearing")
	quit()
