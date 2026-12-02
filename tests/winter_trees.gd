extends SceneTree

var failed := false

func check(value:bool, message:String)->void:
	if not value:
		printerr(message)
		failed=true

func _initialize()->void:
	call_deferred("run")

func run()->void:
	var nature=preload("res://atlas/local_nature.gd").new()
	var land=preload("res://atlas/district_land.gd").new()
	root.add_child(nature)
	root.add_child(land)
	nature.rng.seed=190
	nature.vegetation()
	land.woodland(190)
	var needle_tint=nature.needles.get_shader_parameter("season_tint")
	for season in [2,3,0]:
		nature.set_climate(season,{"snow":.07})
		land.set_woodland_season(season)
		var leafed:bool=season!=3
		check(nature.deciduous_crowns.get_child_count()>0,"No local summergreen stands")
		for crown in nature.deciduous_crowns.get_children():
			check(crown.is_visible_in_tree()==leafed,"Local deciduous foliage at wrong season")
		var pine_batches:=0
		for group in nature.get_children():
			if group is MultiMeshInstance3D and group.material_override==nature.needles:
				pine_batches+=1
				check(group.is_visible_in_tree(),"Hidden local pine")
		check(pine_batches>0 and nature.needles.get_shader_parameter("season_tint")==needle_tint,"Evergreen material must keep its needles")
		check(land.leafy_stands.get_child_count()>0 and land.leafy_stands.visible==leafed,"Distant canopy season")
		check(land.winter_stands.get_child_count()>0 and land.winter_stands.visible!=leafed,"Distant winter branches")
	if not failed: print("PASS autumn, winter and spring tree cover across district detail levels")
	quit(int(failed))
