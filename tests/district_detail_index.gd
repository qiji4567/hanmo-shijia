extends SceneTree
const LOD=preload("res://atlas/mesh_lod.gd")
class Place extends Node3D:
	var radius:=16.
	var on_foot:=false

func _initialize():run.call_deferred()

func run():
	var a:=Place.new()
	var b:=Place.new()
	root.add_child(a)
	root.add_child(b)
	var eye:=Camera3D.new()
	root.add_child(eye)
	var shell:=MultiMeshInstance3D.new()
	shell.set_meta("city_shell",true)
	a.add_child(shell)
	var grass:=MultiMeshInstance3D.new()
	grass.visibility_range_end=36.
	a.add_child(grass)
	var trim:=MeshInstance3D.new()
	trim.set_meta("slice_lod",0)
	a.add_child(trim)
	LOD.present(a,true,eye)
	LOD.present(b,false,eye)
	assert(trim.visible and not shell.has_meta("runtime_lod"))
	assert(grass.visibility_range_end==36.)
	var horse:=MeshInstance3D.new()
	a.add_child(horse)
	horse.set_meta("walker_lod",1)
	var carts:=MultiMeshInstance3D.new()
	a.add_child(carts)
	eye.position.x=30.
	LOD.present(a,true,eye)
	assert(carts.visibility_range_end==LOD.MULTI_END and not trim.visible and horse.visible)
	var index=a.get_meta("district_detail_index")
	assert(index.watched.size()==2 and index.batches.size()==2)
	eye.position.x=14.
	LOD.present(a,true,eye)
	assert(not trim.visible)
	eye.position.x=10.
	LOD.present(a,true,eye)
	assert(trim.visible)
	a.radius=210.
	LOD.present(a,false,eye)
	assert(carts.has_meta("runtime_lod"))
	a.radius=250.
	LOD.present(a,false,eye)
	assert(not carts.has_meta("runtime_lod") and carts.visibility_range_end==0.)
	horse.reparent(b)
	carts.reparent(b)
	eye.position.x=70.
	LOD.present(a,true,eye)
	assert(horse.visible and index.watched.size()==1)
	LOD.present(b,true,eye)
	assert(not horse.visible and carts.has_meta("runtime_lod"))
	horse.free()
	carts.free()
	LOD.present(b,true,eye)
	assert(b.get_meta("district_detail_index").watched.is_empty())
	root.remove_child(a)
	assert(not a.has_meta("district_detail_index"))
	root.add_child(a)
	LOD.present(a,true,eye)
	assert(not trim.visible)
	a.free()
	b.free()
	eye.free()
	print("PASS district LOD insertion, late tags, reparenting, removal, hysteresis, authored grass ranges and shell")
	quit()
