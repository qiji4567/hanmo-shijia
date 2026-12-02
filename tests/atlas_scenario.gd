extends SceneTree

const Scenario = preload("res://framework/atlas_scenario.gd")
const Example = preload("res://examples/river_valley/atlas.tscn")

var failed := false

func check(condition: bool, message: String) -> void:
	if not condition:
		printerr("FAIL ", message)
		failed = true

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var input := Scenario.new()
	input.cities = [["孤村", 112.0, 34.0, 0]]
	check(input.validation_error().is_empty(), "允许没有驿路的单个聚落")
	input.routes = [["孤村", "不存在的目的地"]]
	check(not input.validation_error().is_empty(), "应当报告未知的驿路端点")
	input.routes = []
	input.goods = {"孤村": ["远城", "山货"]}
	check(not input.validation_error().is_empty(), "应当报告不可达的乡货目的地")

	var atlas = Example.instantiate()
	root.add_child(atlas)
	atlas.automatic = false
	check(atlas.place_picker.item_count == 4 and atlas.report_labels.size() == 3, "下拉框和天候站来自配置")
	check(atlas.place_picker.get_item_text(1) == "村落 · 青溪村", "聚落标签应采用自定义等级")
	atlas.visit(0)
	check(atlas.district.town_rank == 0 and atlas.district.viewpoint.get_item_text(1) == "村集", "村集布局")
	check(atlas.district.land.ground_material.get_shader_parameter("walled") == false, "自定义村落不设城墙")
	check("茶叶" in atlas.district.quote_label.text, "应当读取本场景的货物")
	atlas.start_journey("石桥镇")
	check(not atlas.trip.is_empty(), "应当从示例村进入驿路")
	if not atlas.trip.is_empty():
		var hours: int = atlas.trip.hours
		for tick in hours:
			if atlas.trip.is_empty(): break
			atlas.progress_journey(1.0)
	check(atlas.district != null and atlas.district.town_name == "石桥镇" and atlas.district.town_rank == 2, "应当抵达自定义市镇")
	check(atlas.roads.received.get("石桥镇", 0) == 1, "应当按自定义货单入仓")
	atlas.return_to_map()
	atlas.regenerate()
	check(atlas.roads.received.is_empty() and atlas.roads.sites.size() == 3, "重新生成后保留聚落和驿路并重置库存")
	if not failed: print("PASS custom atlas, settlement ranks, roads, cargo and reset")
	quit(1 if failed else 0)
