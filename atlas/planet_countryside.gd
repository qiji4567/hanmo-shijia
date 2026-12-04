extends "res://atlas/country.gd"

var vegetation = preload("res://atlas/planet_vegetation.gd").new()
var fauna_elapsed := 0.

# Global terrain uses the same walking, boating, sky and terrain renderer.
# Campaign settlements are tied to the national map.
func _init()->void:
	land.free()
	land=preload("res://atlas/planet_land.gd").new()
	add_child(vegetation)

func build_ui(font:Font)->void:
	super.build_ui(font)
	village_button.hide()
	enter_button.hide()
	for node in controls.find_children("*","Button",true,false):
		if node.text=="返回舆图": node.text="返回地球"

func update_tiles()->void:
	vegetation.update_view(land, center, view_radius, seed_value, last_season, weather)

func collect_wildlife(candidates:Dictionary) -> void:
	for specimens in vegetation.fauna.values():
		add_specimens(candidates,specimens)

func has_wildlife() -> bool:
	for specimens in vegetation.fauna.values():
		for specimen in specimens:
			if specimen.body.visible: return true
	return false

func move_target(dest:Vector2)->void:
	stop_dive()
	observed=null
	subject_height=.3
	var p:Vector2=land.to_map(dest)
	var longitude:=wrapf(103.+p.x/2.8,-180.,180.)
	var latitude:=34.-p.y/2.4
	var regional:=Vector2((longitude-103.)*2.8,p.y)
	# Match land_from_planet: non-Chinese chapter sites keep global terrain inside the
	# rectangular campaign frame so local walks do not drop chapter wildlife.
	if absf(regional.x)<83.9 and absf(regional.y)<47.9:
		var chapter:Dictionary = preload("res://atlas/ecosystem_chapters.gd").site_near(Vector2(longitude,latitude), 1.25)
		if chapter.is_empty() or chapter.has("field_region"):
			crossed_atlas_border.emit(regional)
			return
	target=dest
	if on_foot:
		sailing=land.is_marine(dest.x,dest.y)
		if sailing and not boat.mesh: build_boat()
		boat.visible=sailing

func update_help() -> void:
	super.update_help()
	if observed == null or observed_kind == "":
		return
	var extra: String = vegetation.observation_extra(observed_kind)
	if extra != "":
		help.text += "\n" + extra

func present(dt:float,local:Dictionary,season:int,hour:float,running:bool,sky_name:String)->void:
	if center.length_squared()>32000.*32000.:
		var target_map:Vector2=land.to_map(target)
		var center_map:Vector2=land.to_map(center)
		var forward:Vector2=Vector2(-sin(heading),-cos(heading))
		var look_map:Vector2=land.to_map(center+forward*1000.)
		land.set_anchor(center_map)
		target=land.from_map(target_map)
		center=Vector2.ZERO
		var new_forward:Vector2=land.from_map(look_map)
		heading=atan2(-new_forward.x,-new_forward.y)
	super.present(dt,local,season,hour,running,sky_name)
	fauna_elapsed += dt
	vegetation.present_fauna(land,fauna_elapsed,season*6+3,hour,float(local.get("precip",0.)),camera,dt)
	if observed != null:
		update_help()
	var p:Vector2=land.to_map(center)
	var lon:=wrapf(103.+p.x/2.8,-180,180)
	var lat:=34.-p.y/2.4
	status.text="%s　%s %.3f°　%s %.3f°　·　当地 %02d 时　·　%s %d°C"%[
		surface_caption(local),"东经" if lon>=0 else "西经",absf(lon),"北纬" if lat>=0 else "南纬",absf(lat),floori(hour),sky_name,roundi(local.temp)]
	if on_foot: status.text+="　·　"+("行舟" if sailing else "徒步")
	status.text+="　·　视高 "+MapCamera.altitude_text(camera_altitude())

func surface_caption(local:Dictionary) -> String:
	var biome:String = land.habitat_at(center.x,center.y)
	if local.climate=="极地冰原" and biome!="water": return "冰原"
	if biome=="plain" and str(local.climate).ends_with("草原"): return "草原"
	if biome=="arid" and local.climate=="干旱沙漠": return "沙漠"
	return super.surface_caption(local)
