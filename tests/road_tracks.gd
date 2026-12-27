extends SceneTree
const Roads=preload("res://atlas/country_roads.gd")
const Layout=preload("res://atlas/road_layout.gd")
const Party=preload("res://atlas/road_party.gd")
var grade="官马路"
func road_class(_a,_b):return grade
func from_map(p):return p
func height_at(x,y):return x*.01-y*.015
func habitat_at(x,_z):return "water" if x>0. else "grass"
func water_height_at(_x,_z):return 6.
func _initialize():run.call_deferred()
func run():
	var checked=0
	for road_type in ["大马路","官马路","民马路"]:
		grade=road_type
		for axis in [Vector2(.8,.6),Vector2(-.6,.8),Vector2.RIGHT]:
			var layout=Layout.new()
			var road=Roads.new()
			root.add_child(road)
			var a=-axis*65.
			layout.routes.append({"a":"甲","b":"乙","points":PackedVector2Array([a,-a])})
			road.setup(self,self,layout)
			road.redraw(Vector2.ZERO)
			var mat=road.material_override
			assert(mat.get_shader_parameter("lane")==Roads.LANE)
			assert(absf(mat.get_shader_parameter("half_axle")-.61)<.0001)
			assert(absf(mat.get_shader_parameter("small_axle")-.61*Party.DONKEY_SCALE)<.0001)
			var data=road.mesh.surface_get_arrays(0)
			var kinds={}
			for i in data[Mesh.ARRAY_VERTEX].size():
				var v=data[Mesh.ARRAY_VERTEX][i]
				var uv=data[Mesh.ARRAY_TEX_UV][i]
				var type=data[Mesh.ARRAY_TEX_UV2][i].x
				var pos=a+axis*uv.y+axis.orthogonal()*uv.x
				assert(pos.distance_to(Vector2(v.x,v.z))<.001)
				assert(absf(road.surface_y(pos)-v.y)<.001)
				kinds[roundi(type)]=true
				checked+=1
			assert(kinds.has(-1) and kinds.has(0) and kinds.has(2))
			road.free()
	print("PASS ",checked," road vertices, 3 widths, both cart gauges, verge and timber bridge")
	quit()
