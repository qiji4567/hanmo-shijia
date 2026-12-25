extends "res://framework/atlas_scenario.gd"

const Places = preload("res://atlas/settlement_catalog.gd")
const RoadBook = preload("res://atlas/post_roads.gd")

func _init() -> void:
	cities = Places.CITIES.duplicate(true)
	routes = RoadBook.weave(cities)
	goods = RoadBook.GOODS.duplicate(true)
	weather_stations = ["洛阳", "成都", "建业", "交趾", "武威"]
	overview_places = ["洛阳", "长安", "成都", "建业", "襄阳", "邺", "辽东", "交趾", "武威", "南海", "永昌", "敦煌", "临淄", "谯", "鄄城", "郯", "陇县", "广信", "寿春", "晋阳", "蓟"]
