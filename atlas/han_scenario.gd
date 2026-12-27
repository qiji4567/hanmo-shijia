extends "res://framework/atlas_scenario.gd"

const Places = preload("res://atlas/settlement_catalog.gd")
const RoadBook = preload("res://atlas/post_roads.gd")

func _init(legacy := false) -> void:
	cities = Places.CITIES.duplicate(true)
	goods = RoadBook.GOODS.duplicate(true)
	weather_stations = ["洛阳", "成都", "建业", "交趾", "武威"]
	overview_places = ["洛阳", "长安", "成都", "建业", "襄阳", "邺", "辽东", "交趾", "武威", "南海", "永昌", "敦煌", "临淄", "谯", "鄄城", "郯", "陇县", "广信", "寿春", "晋阳", "蓟"]
	if legacy:
		# Preserve the original scenario signature and route indices for existing saves.
		cities.resize(30)
		cities[16][3] = Places.Rank.COUNTY
		cities[26] = ["河津镇",112.69,34.82,Places.Rank.TOWN]
		routes = RoadBook.ROADS.slice(0,32).duplicate(true)
		overview_places.resize(12)
	else:
		routes = RoadBook.weave(cities)
