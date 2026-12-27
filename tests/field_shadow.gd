extends SceneTree
const LOD=preload("res://atlas/mesh_lod.gd")
func _initialize():
	assert(LOD.shadow_reach(23.,.23,true,false,false)==65.)
	assert(LOD.shadow_reach(23.,.02,true,false,false)>160.)
	assert(LOD.shadow_reach(23.,.23,false,false,false)>160.)
	assert(LOD.shadow_reach(2.,.44,true,true,false)==145.)
	assert(LOD.shadow_reach(2.,.44,true,false,true)==48.)
	for i in 301:
		var radius:=float(i)
		var old:=clampf(140.+radius*.94,160.,1250.)
		var prev:=old
		for j in 41:
			var height:=float(j)*.01
			var distance:=LOD.shadow_reach(radius,height,true,false,false)
			assert(distance>=48. and distance<=old+.0001)
			assert(distance>=radius and distance<=prev+.0001 and prev-distance<13.)
			if i>=115:assert(is_equal_approx(distance,old))
			prev=distance
	print("PASS field shadows cover the subject, horizon, gait, zoom and town views")
	quit()
