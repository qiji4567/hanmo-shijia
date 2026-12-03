extends SceneTree

const Jobs = preload("res://atlas/city_jobs.gd")
const Folk = preload("res://atlas/townsfolk.gd")
const Layout = preload("res://atlas/city_layout.gd")
var failed := false

func check(ok:bool,message:String) -> void:
	if not ok:
		failed=true
		printerr(message)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var distinct := {}
	for id in range(1,Jobs.TOTAL+1):
		var j:=Jobs.describe(id)
		# Omit the ID and title: every recipe must differ by a work parameter.
		var key:="%s/%s/%s/%s/%s/%d/%d/%d"%[j.role,j.workplace,j.product,j.action,j.duty,j.start,j.end,j.target]
		if distinct.has(key):
			check(false,"重复岗位 "+str(id))
			break
		distinct[key]=true
	check(distinct.size()==100000 and Jobs.TRADES.size()==25,"岗位配方数")
	check(Jobs.describe(0).is_empty() and Jobs.describe(100001).is_empty(),"超出目录的岗位编号")
	var ground:=preload("res://atlas/district_land.gd").new()
	var layout:=Layout.make(3)
	ground.build(801,100,layout)
	var site_ids:={}
	for site:Dictionary in layout.sites: site_ids[site.id]=true
	var town:=Folk.new()
	root.add_child(town)
	town.build("许县",ground,3,801,layout)
	var names:={}
	for i in town.people.size():
		var person:=town.resident_state(i)
		names[person.name]=true
		check(site_ids.has(person.facility_id),"岗位必须有对应的实景设施")
		check(not person.home.is_empty() and person.home_position.is_finite(),"住宅入口")
	check(names.size()==town.people.size(),"聚落内重名")
	var trader:=town.resident_state(1)
	var id:int=trader.job_id
	town.animate(4.,6.75)
	var approaching:=town.resident_state(1)
	check(approaching.status=="赴工" and town.people[1][0].visible,"开班前沿街赴工")
	check(approaching.position.distance_to(approaching.work_position)>.5,"通勤路径")
	town.animate(12.,10.)
	trader=town.resident_state(1)
	check(trader.position.is_equal_approx(trader.work_position) and trader.status=="当值","摊主必须到场")
	town.animate(13.,18.25)
	check(town.resident_state(1).status=="收工归舍","下班归舍")
	town.animate(17.,23.)
	trader=town.resident_state(1)
	check(trader.status=="休息" and not town.people[1][0].visible and trader.position==trader.home_position,"居家安歇")
	check(town.resident_state(4).status=="当值" and town.duty_lantern.visible,"跨午夜夜巡")
	town.animate(120.,1.)
	var guard:=town.resident_state(4)
	town.animate(126.,1.)
	check(guard.job_id==town.resident_state(4).job_id and guard.position.distance_to(town.resident_state(4).position)>.6,"夜巡必须移动")
	for hour in 24:
		town.animate(0.,float(hour))
		var covered:=false
		for i in town.people.size():
			var s:=town.resident_state(i)
			if s.facility_id=="guard" and s.status=="当值": covered=true
		check(covered,"巡更交班出现空档 "+str(hour))
	check(site_ids.has("guesthouse") and site_ids.has("music"),"曲巷客馆和倡乐舍应独立设点")
	for village_rank in [0,1]:
		check(not Layout.make(village_rank).sites.any(func(site):return site.id=="guesthouse"),"市镇以下不设曲巷客馆")
	check(Layout.make(2).sites.any(func(site):return site.id=="guesthouse"),"市镇起设曲巷客馆")
	var desk:=town.core_count-3
	var accountant:=town.core_count-2
	var cleaner:=town.core_count-4
	var hall_staff:={}
	for i in range(cleaner,town.core_count):
		var s:=town.resident_state(i)
		hall_staff[s.role]=true
		check(s.facility_id=="guesthouse" and s.age>=18,"馆内设独立成年值勤人员")
	check(hall_staff.size()==4,"清扫、接待、夜账和经营分工")
	town.animate(0.,10.)
	check(town.resident_state(cleaner).status=="当值" and not town.resident_state(cleaner).open,"闭门时准备厅堂")
	for hour in [16.99,17.,23.9,1.99,2.,3.]:
		town.animate(0.,hour)
		var open:bool=hour>=17. or hour<2.
		check(town.resident_state(desk).open==open and (town.resident_state(desk).status=="当值")==open,"接待与营业时间一致")
	town.animate(0.,2.25)
	var booking:=town.resident_state(accountant)
	check(booking.status=="当值" and not booking.open and town.resident_state(desk).status=="收工归舍","闭馆后夜账交班")
	var dialogue:=town.talk_to(accountant,booking.position)
	check(dialogue.available and "闭门" in dialogue.text and booking.action in dialogue.text,"交谈能读当前事务")
	check(not town.talk_to(accountant,booking.position+Vector3(9.,0.,0.)).available,"远处居民需先接近")
	check(not town.talk_to(cleaner).available,"不唤醒休息居民")
	var name_before:String=trader.name
	town.free()
	for seed_value in [801,802]:
		town=Folk.new()
		root.add_child(town)
		town.build("许县",ground,3,seed_value,layout)
		var again:=town.resident_state(1)
		if seed_value==801: check(again.job_id==id and again.name==name_before,"读取同一世界的居民身份")
		else: check(again.job_id!=id or again.name!=name_before,"更换种子应改变居民身份")
		town.free()
	layout=Layout.make(6)
	town=Folk.new()
	root.add_child(town)
	town.build("洛阳",ground,6,801,layout)
	check(town.population_size()==town.people.size()+layout.lots.size()+town.street_residents.size() and town.population_size()>1000,
		"按住宅登记外坊人口并收录市井居民")
	var used:={}
	var food_tasks:={}
	for i in town.people.size():
		var record:Dictionary=town.assignments[i]
		var p:Vector2=record.station
		var site:String=record.site.id
		if not used.has(site): used[site]=[]
		for other:Vector2 in used[site]: check(p.distance_to(other)>=.90,"同一工作场所工位不得重合")
		used[site].append(p)
		check(record.facing.dot(p.direction_to(record.look))>.99,"固定工位面向对应器具")
		if site=="food": food_tasks[record.job.action]=record.fixture
	check(food_tasks.get("揉面")=="knead" and food_tasks.get("淘洗")=="basin" and food_tasks.get("切分面剂")=="knead",
		"午间备餐有独立揉面、切分、淘洗工序")
	for hour in [10.,13.]:
		town.animate(5.,hour)
		for i in town.people.size():
			var s:=town.resident_state(i)
			if s.status!="当值" or s.action not in ["揉面","淘洗","切分面剂","奉盏"]: continue
			check(town.people[i][4][0].rotation.x>0. and town.people[i][4][1].rotation.x>0.,"操作者双臂应朝台面伸出")
	for i in town.people.size():
		var record:Dictionary=town.assignments[i]
		if not record.has("dough"): continue
		var job:Dictionary=record.job
		var rate:float=1.2+.06*job.target+.12*job.duty_index+.09*job.stage
		var press:=fposmod(PI*.5/rate-float(record.phase),TAU/rate)
		town.animate(press,13.)
		var dough:MeshInstance3D=record.dough
		check(dough.visible,"饼师当值时案上应有工作面团")
		var pressed:=dough.scale.y
		for arm:Node3D in town.people[i][4]:
			var wrist:Node3D=arm.get_meta("wrist")
			var tip:=wrist.to_global(Vector3(0.,-.12,0.))
			check(absf(tip.y-(dough.global_position.y+pressed*.5))<.025,"指尖应接触面团上表面")
			check(tip.y>=record.board_y,"按面不应穿案板")
		town.animate(press+PI/rate,13.)
		check(dough.scale.y>pressed+.025,"撤手后面团回弹")
	var outer:Vector2=layout.lots[0].entrance
	town.set_observer(Vector3(outer.x,0,outer.y),30.)
	for frame in 16: town.animate(frame,10.)
	var snapshot:=town.neighborhood_residents()
	check(not snapshot.is_empty() and snapshot.size()<=town.NEARBY_LIMIT,"外坊实景居民分级加载")
	var visible:=false
	for entry:Dictionary in snapshot:
		check(town.local_people[entry.index].figure[0].position==entry.position,"坊民可见位置与档案一致")
		if entry.status=="当值": visible=true
	check(visible,"非核心街巷应有白天当值的本坊居民")
	var saved:Dictionary=snapshot[0]
	for idx in [0,saved.index,town.population_size()-1]:
		var listing:=town.resident_listing(idx)
		var full:=town.resident_state(idx)
		check(listing.name==full.name and listing.role==full.role and listing.workplace==full.workplace,
			"检索字段与现场岗位一致")
	town.set_observer(Vector3.ZERO,3000.)
	check(town.neighborhood_residents().is_empty(),"远景卸载高精居民")
	check(town.resident_state(saved.index).name==saved.name,"离开街坊仍可按编号查询同一居民")
	town.set_observer(Vector3(outer.x,0,outer.y),30.)
	for frame in 16: town.animate(frame,23.)
	var night_count:=0
	for entry:Dictionary in town.neighborhood_residents():
		if entry.status=="当值" and entry.role=="更夫": night_count+=1
	check(night_count>0,"外坊夜巡")
	# Exercise the old and new formats in memory, preserving player saves.
	town.wardrobe_cache=ConfigFile.new()
	town.wardrobe_cache.set_value("洛阳","1",12345)
	check(town.outfit_for(1)==12345,"旧存档按城与原居民下标读取")
	town.wardrobe_cache.set_value(town.wardrobe_section(),"1",98765)
	check(town.outfit_for(1)==98765,"当前世界优先使用本世界换装")
	town.world_seed+=1
	check(town.outfit_for(1)==12345,"其他世界的新衣着不能串档")
	town.free()
	ground.free()
	if not failed: print("PASS 100000 work assignments, seeded residents, scheduled commutes, shop duty and overnight patrols")
	quit(1 if failed else 0)
