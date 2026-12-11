extends SceneTree

const Save = preload("res://campaign_save.gd")
var failed := false
var atlas_requests := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		printerr("FAIL ",message)

func press(ui: Node, title: String) -> bool:
	for item in ui.find_children("*","Button",true,false):
		if item.text == title and not item.disabled:
			item.pressed.emit()
			return true
	check(false,"找不到可用按钮 " + title)
	return false

func run() -> void:
	var ui = load("res://main.tscn").instantiate()
	var test_file := "user://test_grain_ui_%s.save" % OS.get_process_id()
	ui.campaign_slot = Save.new(test_file)
	ui.embedded = true
	ui.atlas_requested.connect(func(): atlas_requests += 1)
	root.add_child(ui)
	press(ui,"一州粮道")
	check(ui.grain_view and ui.playing, "粮道可选开局")
	press(ui,"绕送陈留")
	press(ui,"推进一月")
	var cargo_save: Dictionary = ui.world.grain_campaign.duplicate(true)
	press(ui,"存档")
	press(ui,"召回粮队")
	check(ui.world.grain_campaign != cargo_save, "可中途折返")
	press(ui,"读档")
	check(ui.world.grain_campaign == cargo_save and ui.world.month == 1, "实际按钮恢复途中账簿、时辰和运单")
	press(ui,"全国地图")
	check(atlas_requests == 1 and ui.world.month == 1, "返回上层地图保留战役")
	press(ui,"推进一月")
	check(ui.world.month == 2, "恢复后继续在途运单")
	press(ui,"军政与出征")
	press(ui,"许县 · 曹操")
	press(ui,"出征")
	check(ui.planning, "粮道也可召集军议")
	press(ui,"取消")
	press(ui,"粮道账簿")
	check(ui.grain_view, "军议后重开账簿")

	# Start from an original faction and play a battle using map buttons alone.
	press(ui,"选择开局")
	press(ui,"继续当前战役")
	check(ui.world.month == 2 and ui.grain_view, "返回选局可续原局")
	press(ui,"选择开局")
	press(ui,"曹操　·　许县")
	press(ui,"出征")
	press(ui,"陈留 · 独立")
	press(ui,"发兵")
	press(ui,"休养")
	check(ui.world.battle != null, "普通战役可进入会战")
	press(ui,"集中突击")
	if ui.world.battle != null:
		var troops: Array = ui.world.battle.friendly.duplicate()
		var round_no: int = ui.world.battle.round_no
		press(ui,"存档")
		press(ui,"撤回余部")
		press(ui,"收兵回图")
		press(ui,"读档")
		check(ui.world.battle != null, "重开会战")
		if ui.world.battle != null:
			check(ui.world.battle.friendly == troops and ui.world.battle.round_no == round_no, "恢复实际交战轮次与兵力")
			press(ui,"撤回余部")
			press(ui,"收兵回图")
		check(ui.world.army.is_empty() and ui.world.battle == null,"读档后的战役可以正常收兵")
	for suffix in ["",".bak",".tmp"]:
		if FileAccess.file_exists(test_file + suffix):
			DirAccess.remove_absolute(test_file + suffix)
	if not failed:
		print("PASS campaign menu, grain routes, in-transit save, council, battle save and atlas navigation")
	quit(1 if failed else 0)
