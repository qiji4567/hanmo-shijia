extends SceneTree
const Ecology=preload("res://atlas/country_ecology.gd")
const Fauna=preload("res://atlas/country_fauna.gd")
const Herd=preload("res://atlas/country_cervids.gd")

class Glade extends "res://tests/country_ecology.gd".TestLand:
	var latitude:=35.
	func to_map(_p:Vector2)->Vector2:return Vector2(26.,(34.-latitude)*2.4)

func _initialize():run.call_deferred()
func run():
	var land:=Glade.new()
	var memory:=Fauna.new()
	var meshes:=[]
	var horns:=[]
	var previous:={}
	for kind in [Herd.SIKA,Herd.ROE,Herd.RED,Herd.SIKA]:
		land.latitude=35. if kind==Herd.SIKA else 45.
		land.uniform_biome="steppe" if kind==Herd.RED else ""
		land.grid_offset=Vector2i(1716,-2302) if kind==Herd.RED else Vector2i.ZERO
		var eco:=Ecology.new()
		root.add_child(eco)
		eco.fauna=memory
		eco.build(land,Vector2i.ZERO,190,null)
		assert(not eco.herd.is_empty())
		var deer:Dictionary=eco.herd[0]
		assert(deer.stag and deer.breed==kind)
		var eye:=Camera3D.new()
		eco.add_child(eye)
		eye.make_current()
		eye.position=deer.body.position+Vector3.UP
		eco.present(0.,0,10.,{},10.,false)
		var rig=deer.rig
		assert(rig.cervid==kind and rig.skin.get_bind_count()==27)
		assert(rig.coat.get_shader_parameter("spots")>0. if kind==0 else rig.coat.get_shader_parameter("spots")==0.)
		if kind==Herd.SIKA and not previous.is_empty():
			assert(previous.id==deer.id and previous.home==deer.home and previous.mesh==rig.animal.mesh)
		else:
			assert(rig.animal.mesh not in meshes)
			meshes.append(rig.animal.mesh)
			horns.append(rig.animal.mesh.get_aabb().end.y)
		if previous.is_empty():previous={"id":deer.id,"home":deer.home,"mesh":rig.animal.mesh}
		eye.position=Vector3(deer.home.x+15.,eco.height(deer.home)+1.6,deer.home.y)
		eco.present(.04,0,10.,{},10.)
		assert((deer.alert>0.)==(kind==Herd.ROE))
		memory.encounters.clear()
		eco.free()
	assert(horns[1]<horns[0] and horns[0]<horns[2])
	print("PASS cervid mesh cache, three silhouettes, alert ranges, unchanged return identity")
	quit()
