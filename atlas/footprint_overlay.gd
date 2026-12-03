extends Control

var atlas
var font:Font

func _ready()->void:
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)

func project_step(location:Vector2)->Vector2:
	var camera:Camera3D
	var point:Vector3
	if atlas.district!=null:
		var district=atlas.district
		var town:Array=atlas.scenario.cities[atlas.district_index]
		var local:=Vector2((location.x-float(town[1]))*cos(deg_to_rad(town[2])),float(town[2])-location.y)*111195.
		if not district.walk_bounds.has_point(local): return Vector2.INF
		point=Vector3(local.x,district.walk_height(local.x,local.y)+.35,local.y)
		camera=district.camera
	elif atlas.country!=null:
		var country=atlas.country
		var local:Vector2=country.land.from_map(atlas.map_point(location))
		var reach:float=maxf(500.,country.radius*2.)
		if local.distance_squared_to(country.center)>reach*reach: return Vector2.INF
		point=Vector3(local.x,country.land.height_at(local.x,local.y)-country.land.curve_drop(local,country.center)+.35,local.y)
		camera=country.camera
	else:
		var p:Vector2=atlas.map_point(location)
		if absf(p.x)>84. or absf(p.y)>48.: return Vector2.INF
		point=atlas.relief.lonlat(location.x,location.y)+Vector3.UP*.06
		camera=atlas.cam
	if camera.is_position_behind(point): return Vector2.INF
	return camera.unproject_position(point)

func _draw()->void:
	if not atlas or atlas.footprints.is_empty() or atlas.planet!=null: return
	if atlas.district!=null and atlas.district.on_foot: return
	if atlas.country!=null and atlas.district==null and atlas.country.on_foot: return
	var viewport_area:=Rect2(Vector2.ZERO,size)
	var last_visible:=Vector2.INF
	for path in atlas.footprints:
		var prev:=Vector2.INF
		var stride:=maxi(1,ceili(path.size()/180.))
		for i in range(0,path.size()+stride-1,stride):
			var p:=project_step(path[mini(i,path.size()-1)])
			if p.is_finite() and viewport_area.has_point(p):
				if prev.is_finite() and prev.distance_squared_to(p)>1.: draw_line(prev,p,Color("#ffce79"),2.0,true)
				last_visible=p
			prev=p
	if last_visible.is_finite():
		draw_circle(last_visible,3.,Color("#ffce79"))
		var pos:=last_visible+Vector2(8,-6)
		var caption:="足迹 %.0f 米"%(atlas.foot_km*1000.) if atlas.foot_km<1. else "足迹 %.2f 公里"%atlas.foot_km
		draw_string_outline(font,pos,caption,HORIZONTAL_ALIGNMENT_LEFT,-1,13,3,Color("#15201c"))
		draw_string(font,pos,caption,HORIZONTAL_ALIGNMENT_LEFT,-1,13,Color("#ffe2a6"))
