extends SceneTree

const GroundWeather = preload("res://atlas/ground_weather.gd")
const MapCamera = preload("res://atlas/map_camera.gd")
const JIANGNAN := Vector2(118.6232711,31.9502610)

var failed := false

func _initialize()->void:
	call_deferred("run")

func check(ok:bool,message:String)->void:
	if not ok:
		failed=true
		printerr(message)

func run()->void:
	GroundWeather.sound_enabled=false
	var atlas=preload("res://atlas/atlas.tscn").instantiate()
	root.add_child(atlas)
	atlas.automatic=false
	atlas.set_process(false)
	atlas.open_planet()
	var globe=atlas.planet
	globe.focus=JIANGNAN
	var action:Button
	for button:Button in globe.find_children("*","Button",true,false):
		if button.text=="俯冲到地面":
			action=button
			break
	check(action!=null,"The globe needs a dive action")
	if action!=null: action.pressed.emit()
	if atlas.country==null:
		quit(1)
		return
	var country=atlas.country
	check(country.diving and absf(country.camera_altitude()-MapCamera.MAX_ALTITUDE)<15.,"A globe dive must start at flight altitude")
	var local:Dictionary=country.weather.duplicate(true)
	local.merge({"cloud":.96,"precip":.85,"humidity":.84,"wetness":.9,"temp":18.,"kind":2},true)
	country.present(0.,local,0,12.,false,"雨")
	var layers=country.flight_weather
	check(layers.clouds.visible and not layers.drops.visible and not country.rain.emitting,"From above, the cloud volume is visible without local rain")
	check(layers.layer_base<layers.rain_ceiling and layers.rain_ceiling<layers.layer_top,"The rain ceiling must sit inside the cloud layer")
	var top:float=layers.layer_top
	var bottom:float=layers.layer_base
	var passed_cloud := false
	var passed_rain := false
	var previous_height:float=country.dive_height
	for step in 310:
		if not country.diving: break
		country.present(.044,local,0,12.,false,"雨")
		var height:float=country.camera.position.y
		if height<top and height>bottom: passed_cloud=true
		if height<bottom and country.camera_altitude()>200. and layers.drops.visible and not country.rain.emitting:
			passed_rain=true
		check(country.dive_height<=previous_height,"Descent height must decrease continuously")
		previous_height=country.dive_height
	check(passed_cloud and passed_rain,"Dive must cross the cloud interior and reach airborne precipitation before ground rain")
	check(not country.diving and country.on_foot and country.rain.emitting and not layers.drops.visible,"Landing must hand off to local ground rain")
	check(atlas.player_location().distance_to(JIANGNAN)<.0003,"Descent must retain the selected geographic location")
	country.toggle_foot(false)
	country.start_dive()
	country.present(.05,local,0,12.,false,"雨")
	var radius:float=country.view_radius
	country.zoom(false,root.get_visible_rect().size*.5)
	check(not country.diving and country.radius>radius,"The wheel must cancel the dive and resume normal zoom")
	atlas.free()
	if not failed: print("PASS globe dive, fixed weather layers, airborne to ground rain and manual takeover")
	quit(1 if failed else 0)
