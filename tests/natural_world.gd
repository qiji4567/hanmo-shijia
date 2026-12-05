extends SceneTree

const World = preload("res://atlas/natural_world.gd")
const Land = preload("res://atlas/country_land.gd")
const Relief = preload("res://atlas/relief.gd")

func _initialize() -> void:
	var relief := Relief.new()
	relief.source_heights = FileAccess.get_file_as_bytes("res://atlas/elevation_i16.bin")
	var land := Land.new()
	land.setup(relief, Vector2.ZERO, 190)
	var clear := {"kind":0, "temp":12., "snow":0., "wetness":0.}
	var site_titles := ["黄河 · 河面", "长江 · 河面", "草原", "高寒山地", "干旱地表", "湖面"]
	var sites := World.sites()
	for i in sites.size():
		var report := World.observe(land, sites[i].position, clear)
		print(sites[i].title, " → ", report.title)
		assert(report.title == site_titles[i], sites[i].title)
		assert(titles(report.entries).has("青海湖裸鲤") == (sites[i].title == "青海湖 · 湖面"))

	var tributary := World.observe(land, Vector2(31.4, 8.2), clear)
	assert(tributary.title == "河面" and tributary.river.is_empty())
	var missed_shore := World.observe(land, sites[0].position + Vector2(1., 0.), clear)
	assert(missed_shore.river.is_empty())
	var ocean := World.observe(land, Vector2(65., 12.), {"kind":4, "temp":-2., "snow":.8})
	assert(ocean.title == "海面" and not titles(ocean.entries).has("雪地"))
	var flakes := World.weather_entries({"kind":4, "temp":0., "snow":.42, "snow_aggregate":.8}, false)
	assert(titles(flakes) == ["落雪", "雪地"] and flakes[0].text.contains("雪片"))
	var melt := World.weather_entries({"kind":0, "temp":4., "snow":.42}, false)
	assert(titles(melt) == ["雪地消融"])
	var dew := World.weather_entries({"kind":0, "temp":9., "dew":.6}, false)
	assert(titles(dew) == ["露水"])
	land.free()
	print("PASS local natural observations match named rivers, habitats and weather")
	quit()

func titles(entries: Array) -> Array:
	return entries.map(func(entry: Dictionary): return entry.title)
