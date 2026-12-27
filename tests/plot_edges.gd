extends SceneTree
const Farm=preload("res://atlas/district_farmsteads.gd")
const Soil=preload("res://atlas/disaster_scenery.gd")
func _initialize():
	var tested:=0
	for count in [1,6,9,13,24,30]:
		for i in count:
			var center=Farm.center_of(i)
			for side in [Vector2.RIGHT,Vector2.LEFT,Vector2.UP,Vector2.DOWN]:
				var width=10. if side.x else 8.5
				for k in 51:
					var at=center+side*(width-1.25+.05*k)
					assert(Farm.at_point(at,count)==i)
					assert(Farm.near_bank(at,count))
					assert(is_equal_approx(Farm.lift(at,count),Soil.bank_lift(at,center)))
					tested+=1
			assert(is_equal_approx(Farm.lift(center,count),.11))
			assert(not Farm.near_bank(center,count))
			assert(Farm.lift(center+Vector2.RIGHT*13.,count)==0.)
		for invalid in [Farm.center_of(count),Soil.MILLET_PLOT+Vector2(28,0),Soil.MILLET_PLOT+Vector2(0,-22)]:
			assert(Farm.at_point(invalid,count)==-1)
			assert(Farm.lift(invalid,count)==0.)
	print("PASS ",tested," samples across rows and incomplete boundaries, empty lots level")
	quit()
