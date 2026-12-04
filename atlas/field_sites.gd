extends Node3D

# Search locally around each named region for a cell with the requested cover.
# The final inspection uses exactly the same coordinates and terrain seed.
const REGIONS := [
	["河西沙地",97.7,40.6,"arid"], ["羌塘高原",90.4,33.4,"highland"],
	["秦岭山林",108.3,33.8,"woodland"], ["淮北田野",116.4,33.6,"plain"],
	["洞庭水岸",112.8,29.3,"shore"], ["太湖水面",120.1,31.2,"fresh"],
	["黄海海域",123.8,35.6,"sea"],
	["东北虎豹林区",131.15,43.55,"woodland"],
]
var points:Array[Vector3] = []
var titles:Array[String] = []

func build(atlas, relief, font:Font) -> void:
	for region in REGIONS:
		var anchor := Vector2((float(region[1])-103.)*2.8,(34.-float(region[2]))*2.4)
		var found := locate(atlas,anchor,region[3])
		if not found.is_finite(): continue
		var marker := Label3D.new()
		marker.text = "◆ "+str(region[0])
		marker.font = font
		marker.font_size = 24
		marker.pixel_size = .00083
		marker.fixed_size = true
		marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		marker.no_depth_test = true
		marker.outline_size = 5
		marker.modulate = Color("#fff2ae")
		marker.outline_modulate = Color("#17392e")
		marker.render_priority = 10
		marker.outline_render_priority = 9
		marker.position = Vector3(found.x,relief.elevation(found.x,found.y)+.18,found.y)
		add_child(marker)
		points.append(marker.position)
		titles.append(region[0])

func locate(atlas, origin:Vector2, kind:String) -> Vector2:
	for ring in 31:
		var samples := maxi(1,ring*8)
		for i in samples:
			var p := origin+Vector2.from_angle(TAU*i/samples)*ring*.037
			var actual:String = atlas.sample(p)
			if kind in ["sea","fresh"]:
				if actual != "water": continue
				var local:Vector2 = atlas.landscape.from_map(p)
				if atlas.landscape.is_marine(local.x,local.y) != (kind == "sea"): continue
			elif actual != kind:
				continue
			return p
	return Vector2.INF

func pick(camera:Camera3D, pixel:Vector2) -> int:
	var nearest := -1
	var best := INF
	for i in points.size():
		var point:=to_global(points[i])
		if camera.is_position_behind(point): continue
		var delta := (camera.unproject_position(point)-pixel).abs()
		if delta.x > 41. or delta.y > 12.: continue
		var distance := delta.length_squared()
		if distance < best:
			best = distance
			nearest = i
	return nearest

func overlaps_city(camera:Camera3D,city:Label3D) -> bool:
	var position_on_map := camera.unproject_position(city.global_position)
	var city_half_width := maxf(20.,10.*city.text.length())
	for coordinate in points:
		var point:=to_global(coordinate)
		if camera.is_position_behind(point): continue
		var delta := (camera.unproject_position(point)-position_on_map).abs()
		if delta.x < 40.+city_half_width and delta.y < 18.: return true
	return false
