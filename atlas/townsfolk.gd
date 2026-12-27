extends Node3D

const Places = preload("res://atlas/settlement_catalog.gd")
const CityLayout = preload("res://atlas/city_layout.gd")
const Jobs = preload("res://atlas/city_jobs.gd")
const Workstations = preload("res://atlas/city_workstations.gd")
var people:Array=[]
var foot_traffic=preload("res://atlas/pedestrian_routes.gd").new()
var ball:=SphereMesh.new()
var box:=BoxMesh.new()
const Wardrobe = preload("res://atlas/wardrobe.gd")
const Workwear = preload("res://atlas/resident_workwear.gd")
const ResidentStride = preload("res://atlas/resident_stride.gd")
var settlement_name := ""
var settlement_rank:=Places.Rank.COUNTY
var world_seed := 190
var assignments:Array[Dictionary] = []
var states:Array[Dictionary] = []
var street_residents:Array[Dictionary] = []
const BLOCK_METRES:=160.0
const NEARBY_LIMIT:=14
var city_layout:Dictionary={}
var station_positions:Dictionary={}
var block_homes:Dictionary={}
var visible_homes:Dictionary={}
var local_people:Dictionary={}
var stream_queue:Array[int]=[]
var observer_at:=Vector2.INF
var observer_resident:=-1
var household_count:=0
var core_count:=0
var household_demographics:=PackedInt32Array()
var current_time:=0.
var current_hour:=10.
var wardrobe_cache:=ConfigFile.new()
var mats:Dictionary={}
var land
var duty_lantern:MeshInstance3D
var conversation_index:=-1
var conversation_position:=Vector3.ZERO
var conversation_until:=0.
var conversation_start:=-INF
var conversation_text:=""
var wind:=Vector2(1.6,0.35)
var wetness:=0.

func set_wind(direction:Vector2)->void:
	wind=direction
	Wardrobe.set_wind(direction)

func set_wet(wet:float)->void:
	wetness=clampf(wet,0.,1.)
	Wardrobe.set_wet(wetness)
	preload("res://atlas/resident_head.gd").set_wet(wetness)
	Workwear.set_wet(wetness)

func nearest_eave(at:Vector2)->Vector2:
	var best:=at
	var best_d:=INF
	for site in city_layout.get("sites",[]):
		if not site.has("entrance"): continue
		var door:Vector2=site.entrance
		var dist:=at.distance_squared_to(door)
		if dist<best_d:
			best_d=dist
			best=door
	var court:=Vector2(0.,-23.6 if settlement_rank>=Places.Rank.COUNTY else -25.4)
	var court_d:=at.distance_squared_to(court)
	if court_d<best_d:
		best=court
	return best

# Each row describes a resident who uses the venue as part of daily life.
const STREET_LIFE := {
	"market":[[66,1,"卖菜阿婆","买盐给孙女煮粥","守寡",7,15],
		[9,1,"孩童","跟祖母赶集","幼年",7,15], [27,0,"单身木匠","收工来试几矢投壶","未娶",10,19],
		[10,0,"孩童","在市口看人投壶","幼年",9,18],[25,1,"年轻行商","等相熟的摊主交货","未嫁",8,18],
		[48,0,"走街货郎","逛市补齐下一程的货","已婚",8,17]],
	"tea":[[61,0,"退居老吏","听街坊谈新开的铺子","丧偶",9,17],
		[31,1,"织户东家","歇脚等同伴一道归家","已婚",9,18]],
	"music":[[24,1,"乐伎","在台前候场试曲","未嫁",11,20],
		[38,0,"听曲客","等开场听琴","已婚",12,20]],
	"guesthouse":[[33,1,"常客","与邻座说起外地见闻","已婚",17,2],
		[29,0,"外地过客","来歇脚歇一宿","未娶",17,2]]
}

const SHIFTS = {"摊主":[7,18],"农人":[5,18],"脚夫":[6,20],"渡工":[6,19],"书吏":[8,17]}
const VOICES := [
	["热络爽快","来，近些说。"], ["安静寡言","嗯，我听着。"], ["细致周全","容我想仔细些。"],
	["直率干练","我直说吧。"], ["好奇爱问","咦，原来是你。"], ["温和耐心","别急，慢慢说。"],
	["谨慎自持","有事便在这里说吧。"], ["诙谐随和","哈哈，正巧碰上。"]]
const INTERESTS := [
	["喜欢听故事","要是你听过什么新鲜故事，下回讲给我吧。"],
	["留意草木","我还想去看看门外那株树长了几片新叶。"],
	["喜欢听曲","街上要是有人奏曲，我总想多听一会儿。"],
	["爱琢磨器物","我看见新做的器用，总要多瞧一眼。"],
	["记性好","街上这些来往的人，我见过一次就大都记得。"],
	["爱观天色","我常看看云走得快不快，猜一猜会不会下雨。"],
	["爱看热闹","哪里热闹，我便想站远一点瞧瞧。"],
	["喜欢独处","街上一清静，我才坐得住。"]]

static func life_stage(age:int)->String:
	if age<=2: return "幼儿"
	if age<12: return "孩童"
	if age<18: return "少年"
	return "老人" if age>=60 else "成人"

static func on_shift(role:String,hour:float)->bool:
	var shift:Array=SHIFTS.get(role,[6,19])
	return hour>=shift[0] and hour<shift[1]

func piece(actor:Node3D,mesh:Mesh,material:String,p:Vector3,size3:Vector3)->MeshInstance3D:
	var part=MeshInstance3D.new()
	part.mesh=mesh
	part.material_override=mats[material]
	part.scale=size3
	if actor.has_meta("wrist") and p.y<-.35:
		var wrist:Node3D=actor.get_meta("wrist")
		wrist.add_child(part)
		part.position=p-Vector3(0,Wardrobe.ELBOW_Y+wrist.position.y,0)
	else:
		part.position=p
		actor.add_child(part)
	return part

func prepare_figure_materials()->void:
	if not mats.is_empty(): return
	ball.radial_segments=20
	ball.rings=12
	var colors={"indigo":"#3d5360","reed":"#87735c","madder":"#744d40","hemp":"#9c8c70",
		"skin":"#ba9173","sash":"#584a3a"}
	for k in colors:
		var m=StandardMaterial3D.new()
		m.albedo_color=Color(colors[k])
		m.cull_mode=BaseMaterial3D.CULL_DISABLED
		m.roughness=.92
		mats[k]=m
	var wicker:=ShaderMaterial.new()
	wicker.shader=preload("res://atlas/shop_goods.gdshader")
	wicker.set_shader_parameter("pigment",Color("#b89556"))
	wicker.set_shader_parameter("finish",2)
	mats["wicker"]=wicker

func build(place_name:String,ground,rank:int=-1,seed_value:int=190,layout:Dictionary={})->void:
	land=ground
	world_seed=seed_value
	if rank < 0: rank=Places.tier(place_name)
	settlement_rank=rank
	if layout.is_empty(): layout=CityLayout.make(rank)
	city_layout=layout
	household_count=layout.lots.size()
	core_count=[8,12,17,22,28,34,42][rank]
	settlement_name=place_name
	build_household_demographics()
	for n in household_count:
		var door:Vector2=layout.lots[n].entrance
		var block:=Vector2i((door/BLOCK_METRES).floor())
		if not block_homes.has(block): block_homes[block]=[]
		block_homes[block].append(n)
	prepare_figure_materials()
	if FileAccess.file_exists(Wardrobe.SAVE_PATH): wardrobe_cache.load(Wardrobe.SAVE_PATH)
	for i in core_count:
		var record := assign_resident(i, layout)
		assignments.append(record)
		states.append(snapshot(i,record))
		people.append(dress_actor(i,record))
		if i==4: duty_lantern=record.lantern
	build_street_residents()
	build_landmark_residents()
	build_gate_residents()
	animate(0.)

static func snapshot(i:int,record:Dictionary)->Dictionary:
	var job:Dictionary=record.job
	var person:Dictionary=record.profile
	return {"index":i,"name":person.name,"age":person.age,"sex":person.sex,"relation":person.relation,
		"variant":person.variant,"stage_of_life":life_stage(person.age),"personality":person.personality,
		"voice":person.voice,"interest":person.interest,
		"kin":record.get("kin",-1),"identity":record.identity,"role":job.role,
		"job_id":job.id,"job_title":job.title,"duty":job.duty,"facility_id":record.site.id,
		"workplace":record.site.name,"home":record.home,"work_position":record.work_position,
		"home_position":record.home_position,"shift":job.shift,"product":job.product,"target":job.target}

func outfit_for(i:int,role_override:="")->int:
	var key:=hash([world_seed,settlement_name,i,"衣"])
	var person:=resident_profile(i)
	var role:=role_override
	if role.is_empty():
		if i<assignments.size(): role=assignments[i].job.role
		elif i>=core_count+household_count: role=street_residents[i-core_count-household_count].job.role
	var female:bool=person.variant==1
	var cut:int=[3,2,9,4][key%4] if female else [0,1,5,9][key%4]
	var dye:int=[0,4,5,6,9,2][key%6]
	var edge:int=[0,1,3,6,8][key%5]
	var belt:int=key%2
	if role in ["脚夫","农人","渡工","饼师","木匠","陶工","洒扫人"]: cut=9 if female or key%2 else 0
	elif role in ["摊主","掌柜","行商","走街货郎","年轻行商"]: cut=3 if female else [1,5,8][key%3]
	if person.age<=2: cut=0
	elif person.age<18: cut=[2,3][key%2] if female else [0,9][key%2]
	elif person.age>=65: cut=[2,9][key%2] if female else [0,1][key%2]
	if role in ["郡守","县令","州牧","京县令","乡啬夫","里正","门吏","谒者","门候","里门候","郎卫"]:
		cut=6
		dye=8
		edge=0
		belt=8
	elif role in ["乐伎","琴师"]:
		cut=[4,7][key%2] if female else 1
		dye=8 if person.variant==1 else 0
		belt=6
	var default_outfit:=Wardrobe.encode(PackedInt32Array([cut,dye,0 if key%5 else 1,edge,belt]))
	var old_outfit:=int(wardrobe_cache.get_value(settlement_name,str(i),default_outfit))
	return clampi(int(wardrobe_cache.get_value(wardrobe_section(),str(i),old_outfit)),1,Wardrobe.TOTAL)

func dress_actor(i:int,record:Dictionary)->Array:
	var figure:=make_resident(i,record.job.role,outfit_for(i,record.job.role))
	if record.job.role=="饼师" and record.job.stage==3:
		piece(figure.arms[1],box,"reed",Vector3(0,-.51,-.068),Vector3(.093,.12,.015))
	figure.actor.set_meta("resident_index",i)
	add_child(figure.actor)
	var window_key="opposite_shutter" if record.get("opposite",false) else "guest_shutter"
	if record.get("fixture","")=="shutter" and land.has_meta(window_key):
		record.shutter=land.get_meta(window_key)
		record.shutter.staffed=true
		record.shutter.attendant=i
	if record.job.role=="洒扫人" and record.get("fixture","")=="bench":
		var middle:Vector2=record.site.building
		record.table_y=land.height_at(middle.x,middle.y)+Workstations.GUEST_TABLE_Y
		if land.has_meta("guest_table_material"):record.table_finish=land.get_meta("guest_table_material")
		if record.job.stage==4:
			record.inventory=preload("res://atlas/guest_inventory.gd").new()
			record.inventory.fit(self,figure.actor,record)
	if record.get("fixture","")=="knead" and record.job.role=="饼师":
		var centre:Vector2=record.site.building
		record.board_y=land.height_at(centre.x,centre.y)+Workstations.KNEADING_BOARD_Y
		if record.job.stage!=3:
			record.dough=Workwear.dough(self)
	record.lantern=figure.lantern
	return [figure.actor,record.home_position,record.work_position,figure.legs,figure.arms,record.job.role]

func build_household_demographics()->void:
	var rng:=RandomNumberGenerator.new()
	rng.seed=hash([world_seed,settlement_name,"户籍年龄"])
	household_demographics.resize(household_count)
	# Large cities contain at least one resident of either sex at every age. A
	# seeded shuffle scatters them among the other households and streets.
	for i in household_count:
		if household_count>=200 and i<200:
			household_demographics[i]=i
			continue
		var draw:=rng.randi_range(0,99)
		var age:int
		if draw<24: age=rng.randi_range(1,17)
		elif draw<82: age=rng.randi_range(18,59)
		elif draw<98: age=rng.randi_range(60,79)
		else: age=rng.randi_range(80,100)
		household_demographics[i]=(age-1)*2+rng.randi_range(0,1)
	for i in range(household_count-1,0,-1):
		var j:=rng.randi_range(0,i)
		var demographic:=household_demographics[i]
		household_demographics[i]=household_demographics[j]
		household_demographics[j]=demographic

static func make_profile(full_name:String,sex:int,age:int,key:int,relation:="")->Dictionary:
	if relation.is_empty():
		if age<18:
			relation="幼年" if age<12 else "未成年"
		elif age<23:
			relation="未嫁" if sex else "未娶"
		elif age>=85:
			relation="独居" if key%4==0 else ("守寡" if sex else "丧偶")
		elif age>=55 and key%5==0:
			relation="守寡" if sex else "丧偶"
		else:
			relation=["已婚","已婚","独居","未嫁" if sex else "未娶"][key%4]
	var voice:=posmod(hash([key,"性情"]),VOICES.size())
	var interest:=posmod(hash([key,"喜好"]),INTERESTS.size())
	var personality:="%s · %s"%[VOICES[voice][0],INTERESTS[interest][0]]
	if age<=2: personality=["喜欢看看四周","认生时先躲一躲","听见人声就抬头","安静时爱玩衣角"][key%4]
	return {"name":full_name,"variant":sex,"sex":"女" if sex else "男","relation":relation,"age":age,
		"form":key%5,"hair":(key/43)%4,"tone":(key/31)%6,"voice":voice,"interest":interest,"personality":personality}

func resident_profile(i:int) -> Dictionary:
	if i>=core_count+household_count and i<population_size():
		return street_residents[i-core_count-household_count].profile
	var family := ["陆","李","陈","张","许","石","徐","赵","桑","陶","何","沈","刘","冯","秦","宋"]
	var given := ["宁","仲平","阿蓉","青禾","良","采蘩","元直","阿棠","安","子明","平生","小满","蕙","成","素秋","兰","孟川","景","惠","子初","若华","顺","宛","兴"]
	var salt := hash([world_seed,settlement_name,"姓名"])
	var key := hash([world_seed,settlement_name,i,"人物"])
	var name_index := (salt + i*131) % (family.size()*given.size())
	var full_name:String=family[name_index%family.size()]+given[name_index/family.size()]
	if i>=core_count:
		var stems:=["伯","仲","季","孟","修","怀","文","远","承","思","令","德","元","子","静","嘉"]
		var ends:=["实","芳","衡","桢","岚","谦","舒","允","昭","秀","达","琪","逸","清","瑜","方"]
		var code:=(salt+i*1031)%(family.size()*stems.size()*ends.size())
		full_name=family[code%16]+stems[code/16%16]+ends[code/256%16]
	var sex:=i%2
	var age:=20+key%49
	if i==2: age=39+key%17
	if i>=core_count and i<core_count+household_count:
		var demographic:=household_demographics[i-core_count]
		sex=demographic%2
		age=demographic/2+1
	return make_profile(full_name,sex,age,key)

func build_street_residents()->void:
	for site:Dictionary in city_layout.sites:
		var residents:Array=STREET_LIFE.get(site.id,[])
		if residents.is_empty(): continue
		var origin:Vector2=site.entrance
		var side:=Vector2(cos(site.angle),-sin(site.angle))
		var front:=Vector2(sin(site.angle),cos(site.angle))
		var homes:Array[int]=[]
		if household_count>0: homes=nearby_homes(origin)
		var first:=population_size()
		for slot in residents.size():
			var row:Array=residents[slot]
			var index:=population_size()
			var key:=hash([world_seed,settlement_name,index,"市人"])
			var names:=["桑婶","桑小禾","陆仲木","阿满","许采蘩","沈伯安"] if site.id=="market" else ["陈和","宋春岚"]
			if site.id=="music": names=["秦阿兰","李文谦"]
			if site.id=="guesthouse": names=["陶素秋","张长林"]
			var profile:=make_profile(names[slot],row[1],row[0],key,row[4])
			var house_slot:=0 if site.id=="market" and slot==1 else slot
			var home:Vector2=origin+side*12.
			var home_label:="%s附近住家"%site.name
			if not homes.is_empty():
				var home_index:int=homes[house_slot%homes.size()]
				home=city_layout.lots[home_index].entrance
				home_label="第%d户民居"%(home_index+1)
			var kin:=-1
			if site.id=="market" and slot<2: kin=first+1-slot
			var offsets:=[Vector2(-3.7,1.35),Vector2(-2.35,1.5),Vector2(2.65,1.45),Vector2(3.85,1.55),Vector2(-5.25,.75),Vector2(5.35,.9)]
			var offset:Vector2=offsets[slot]
			var station:=origin+side*offset.x+front*offset.y
			var job:={"id":0,"role":row[2],"title":row[2],"duty":"","shift":"%02d:00–%02d:00"%[row[5],row[6]],
				"product":"","action":row[3],"target":0,"motion":"idle","stage":0,"duty_index":0,"start":row[5],"end":row[6]}
			street_residents.append({"job":job,"profile":profile,"kin":kin,"identity":row[2],"site":site,
				"home":home_label,"home_position":world_point(home),"work_position":world_point(station),"station":station,
				"facing":(front*.55+side*(-.8 if slot%2 else .8)).normalized(),"phase":float(key%23),"lantern":null})

func build_landmark_residents()->void:
	# The landmark camera looks at the core hall, while office desks sit farther north.
	var hall:String=Places.LANDMARKS[settlement_rank]
	var site:={"id":"landmark","name":hall,"building":Vector2(0.,-32.),"entrance":Vector2(0.,-24.),
		"size":Vector2(12.,8.),"angle":0.}
	var rows:Array
	if settlement_rank<=Places.Rank.VILLAGE:
		rows=[[48,0,"里正","在村舍前核对今年的户帖",7,18],
			[36,1,"农妇","来村舍问种子和口粮",7,17],
			[12,0,"孩童","跟着大人在村舍前等候",8,17]]
	elif settlement_rank<Places.Rank.COUNTY:
		rows=[[46,0,"乡啬夫","在乡舍前分派今日差事",8,17],
			[33,1,"农妇","送来里中呈报",8,16],
			[29,0,"脚夫","在院里等候装车",7,18]]
	else:
		rows=[[41,0,"门吏","在廷前核验来人",7,19],
			[35,1,"书吏","抱着户籍簿在阶下候传",8,17],
			[52,0,"谒者","在殿前等候通禀",8,17]]
		if settlement_rank>=Places.Rank.CAPITAL:
			rows.append([27,0,"郎卫","在宫门内巡看院落",6,20])
	var homes:Array[int]=nearby_homes(site.entrance)
	for slot in rows.size():
		var row:Array=rows[slot]
		var index:=population_size()
		var key:=hash([world_seed,settlement_name,index,"地标"])
		var family:=["陆","李","陈","张","许","石","徐","赵"]
		var given:=["宁","仲平","阿蓉","青禾","良","采蘩","元直","阿棠"]
		var full_name:String=family[posmod(key,family.size())]+given[posmod(key/family.size(),given.size())]
		var profile:=make_profile(full_name,int(row[1]),int(row[0]),key)
		var home:Vector2=site.entrance+Vector2(-8. if slot%2==0 else 8.,6.)
		var home_label:="%s附近住家"%hall
		if not homes.is_empty():
			var home_index:int=homes[slot%homes.size()]
			home=city_layout.lots[home_index].entrance
			home_label="第%d户民居"%(home_index+1)
		var station:=Vector2(-3.4+slot*2.3,-23.2-float(slot%2)*1.1)
		if settlement_rank>=Places.Rank.CAPITAL:
			station=Vector2(-4.6+slot*3.1,-19.6-float(slot%2)*.7)
		elif settlement_rank>=Places.Rank.COUNTY:
			station=Vector2(-3.6+slot*2.4,-20.4-float(slot%2)*.6)
		var job:={"id":0,"role":row[2],"title":row[2],"duty":"","shift":"%02d:00–%02d:00"%[row[4],row[5]],
			"product":"","action":row[3],"target":0,"motion":"idle","stage":0,"duty_index":0,"start":row[4],"end":row[5]}
		street_residents.append({"job":job,"profile":profile,"kin":-1,"identity":row[2],"site":site,
			"home":home_label,"home_position":world_point(home),"work_position":world_point(station),"station":station,
			"facing":Vector2(0.,1.),"phase":float(key%23),"lantern":null})

func build_gate_residents()->void:
	var gate_z:=40.1 if settlement_rank<Places.Rank.COUNTY else 45.
	var site:={"id":"gate","name":"南门" if settlement_rank>=Places.Rank.COUNTY else "里门",
		"building":Vector2(0.,gate_z),"entrance":Vector2(0.,gate_z),"size":Vector2(8.,6.),"angle":0.}
	var rows:Array
	if settlement_rank<Places.Rank.COUNTY:
		rows=[[44,0,"里门候","在里门查看来往车仗",6,19],
			[31,1,"行人","挑着菜担要进村",7,18]]
	else:
		rows=[[38,0,"门候","在南门核验过所",6,20],
			[46,1,"脚夫","赶着货担要进城",6,19],
			[29,0,"行人","在城门外等候同伴",7,18]]
	var homes:Array[int]=nearby_homes(site.entrance)
	for slot in rows.size():
		var row:Array=rows[slot]
		var index:=population_size()
		var key:=hash([world_seed,settlement_name,index,"城门"])
		var family:=["陆","李","陈","张","许","石","徐","赵"]
		var given:=["宁","仲平","阿蓉","青禾","良","采蘩","元直","阿棠"]
		var full_name:String=family[posmod(key,family.size())]+given[posmod(key/family.size(),given.size())]
		var profile:=make_profile(full_name,int(row[1]),int(row[0]),key)
		var home:Vector2=site.entrance+Vector2(-10. if slot%2==0 else 10.,-8.)
		var home_label:="%s附近住家"%site.name
		if not homes.is_empty():
			var home_index:int=homes[slot%homes.size()]
			home=city_layout.lots[home_index].entrance
			home_label="第%d户民居"%(home_index+1)
		var station:=Vector2(-4.8+slot*3.4,gate_z+3.6-float(slot%2)*1.4)
		var job:={"id":0,"role":row[2],"title":row[2],"duty":"","shift":"%02d:00–%02d:00"%[row[4],row[5]],
			"product":"","action":row[3],"target":0,"motion":"idle","stage":0,"duty_index":0,"start":row[4],"end":row[5]}
		street_residents.append({"job":job,"profile":profile,"kin":-1,"identity":row[2],"site":site,
			"home":home_label,"home_position":world_point(home),"work_position":world_point(station),"station":station,
			"facing":Vector2(0.,-1.),"phase":float(key%23),"lantern":null})

func wardrobe_section() -> String:
	# The unqualified section remains a read-only fallback for legacy saves.
	return "%s@%d"%[settlement_name,world_seed]

func assign_resident(i:int,layout:Dictionary) -> Dictionary:
	var rng:=RandomNumberGenerator.new()
	rng.seed=hash([world_seed,settlement_name,i,"职所"])
	var site:Dictionary=layout.sites[posmod(i-5,layout.sites.size())]
	var forced:=-1
	var shift:=-1
	if i in [0,1,4]:
		forced=2 if i==4 else i
		shift=6 if i==4 else (7 if i==0 else 2)
		site=layout.sites[0]
		for service:Dictionary in layout.sites:
			if service.id==Jobs.TRADES[forced][1]: site=service
	elif site.id=="guard" and i>=5:
		# The first desk hands off at 13, the second at 20, the night watch at 5.
		shift=1 if (i-5)/layout.sites.size()%2==0 else 4
	if i==3:
		for service:Dictionary in layout.sites:
			if service.id=="guard":
				site=service
				forced=19
				shift=4
				break
	if i==2:
		for service:Dictionary in layout.sites:
			if service.id=="office":
				site=service
				forced=17
				shift=4
				break
	var hall_desk:=-1
	if i>=core_count-4:
		for service:Dictionary in layout.sites:
			if service.id=="guesthouse":
				hall_desk=i-(core_count-4)
				site=service
				forced=Jobs.HALL_TRADE
				break
	var pool:=PackedInt32Array()
	for k in Jobs.TRADES.size():
		if Jobs.TRADES[k][1]==site.id: pool.append(k)
	var trade:int=forced if forced>=0 else pool[rng.randi_range(0,pool.size()-1)]
	var job:=Jobs.assign(trade,rng,shift)
	if site.id=="music" and not station_positions.has(site.id):
		job=Jobs.describe(Jobs.encode(22,0,3,1,5,2))
	if i==2 and site.id=="office":
		job.role=["乡啬夫","乡啬夫","乡啬夫","县令","郡守","州牧","京县令"][settlement_rank]
		job.action="查阅户籍与本地呈报"
	if not station_positions.has(site.id): station_positions[site.id]=[]
	var occupied:Array=station_positions[site.id]
	# Keep the first bread and soup staff on the preparation tables while food
	# is sold; additional staff rotate among the oven, table and serving counter.
	if site.id=="food" and occupied.size()<3:
		var prep:=occupied.size()
		var cook:=11 if prep==1 else 10
		var stage:int=[2,1,3][prep]
		job=Jobs.describe(Jobs.encode(cook,rng.randi_range(0,4),stage,1,5 if prep==2 else 2,rng.randi_range(0,4)))
	elif site.id=="tea" and occupied.size()<3:
		var stage:int=[4,0,2][occupied.size()]
		job=Jobs.describe(Jobs.encode(13,rng.randi_range(0,4),stage,1,2,rng.randi_range(0,4)))
	if hall_desk>=0:
		# A full service shift, a daytime cleaning shift, the late ledger and
		# the manager's closing handover are staffed in every town with a house.
		job=Jobs.describe(Jobs.encode(trade,hall_desk,rng.randi_range(0,4),1 if hall_desk<3 else 2,3,rng.randi_range(0,4)))
	var home:Dictionary=layout.lots[rng.randi_range(0,layout.lots.size()-1)]
	if settlement_rank>=Places.Rank.COUNTY and household_count>0:
		var near:=nearby_homes(site.entrance)
		if not near.is_empty(): home=layout.lots[near[rng.randi_range(0,mini(11,near.size()-1))]]
	var household:=int(str(home.id).trim_prefix("home_"))+1
	var door:Vector2=home.entrance
	var spot:=Workstations.choose(site,job,occupied)
	var station:Vector2=spot.position
	occupied.append(station)
	var commute:=CityLayout.route(layout,door,site.entrance)
	for p:Vector2 in spot.arrival:
		if not p.is_equal_approx(commute[-1]): commute.append(p)
	var duty:=PackedVector2Array([station])
	if job.motion in ["carry","patrol"]:
		var other:Dictionary=layout.sites[(layout.sites.find(site)+1+rng.randi_range(0,layout.sites.size()-2))%layout.sites.size()]
		duty=CityLayout.route(layout,station,other.entrance)
	var profile:=resident_profile(i)
	var standing:String=["本地居户","迁居坊户","寄居客户"][rng.randi_range(0,2)]
	return {"job":job,"profile":profile,"identity":"%s · %s%s"%[standing,job.role,job.duty],"site":site,"station":station,
		"home":"第%d户民居"%household,"home_position":world_point(door),"work_position":world_point(station),
		"commute":path_data(commute),"duty_path":path_data(duty),"facing":spot.facing,"fixture":spot.fixture,"opposite":spot.opposite,
		"look":spot.look,"phase":rng.randf_range(0.0,7.0)}

func height_at(x:float,z:float)->float:
	if land.has_method("street_height_at") and not land.street_surfaces.is_empty():
		return land.street_height_at(x,z)
	return land.height_at(x,z)

func world_point(p:Vector2) -> Vector3:
	return Vector3(p.x,height_at(p.x,p.y),p.y)

static func path_data(points:PackedVector2Array) -> Dictionary:
	var lengths:=PackedFloat32Array([0.0])
	for i in range(1,points.size()): lengths.append(lengths[-1]+points[i].distance_to(points[i-1]))
	return {"points":points,"lengths":lengths,"length":lengths[-1]}

static func along(path:Dictionary,metres:float) -> Vector2:
	var pts:PackedVector2Array=path.points
	if pts.size()<2: return pts[0]
	var lengths:PackedFloat32Array=path.lengths
	var step:=clampi(lengths.bsearch(metres),1,pts.size()-1)
	var weight:=clampf((metres-lengths[step-1])/maxf(.001,lengths[step]-lengths[step-1]),0.,1.)
	return pts[step-1].lerp(pts[step],weight)

func resident_state(i:int) -> Dictionary:
	if i<0 or i>=population_size(): return {}
	if i<states.size(): return states[i].duplicate()
	if local_people.has(i): return local_people[i].state.duplicate()
	var record:=streamed_assignment(i)
	var state:=snapshot(i,record)
	evaluate_resident(record,state,[],current_time,current_hour,null)
	return state

func resident_listing(i:int)->Dictionary:
	if i<0 or i>=population_size(): return {}
	if i<core_count:
		return states[i].duplicate()
	if i>=core_count+household_count: return snapshot(i,streamed_assignment(i))
	return household_assignment(i,true)

func talk_to(i:int,listener_position:Variant=null)->Dictionary:
	var state:=resident_state(i)
	if state.is_empty(): return {"available":false,"name":"","status":"","text":"查无此人。"}
	var reply:={"name":state.name,"status":state.status,"available":false,"text":""}
	if state.status=="休息":
		reply.text="%s这会儿在%s休息。"%[state.name,state.home]
		if state.job_id>0: reply.text+="下一班是%s。"%state.shift
		return reply
	if listener_position is Vector3 and listener_position.distance_to(state.position)>6.:
		reply.text="还隔着一段路，走近%s便可交谈。"%state.name
		return reply
	reply.available=true
	if listener_position is Vector3:
		conversation_index=i
		conversation_position=listener_position
		conversation_start=current_time
		conversation_until=current_time+4.5
	if state.age<=2:
		reply.text=["啊……","唔，唔。","呀！","咿……"][state.voice%4]
		if listener_position is Vector3:conversation_text=reply.text
		return reply
	if state.job_id==0:
		var family:=""
		if state.kin>=0:
			var other:=resident_profile(state.kin)
			family="我和%s一起来的。"%other.name
		reply.text="%s我这会儿%s。"%[family,state.action]
		if state.role=="单身木匠": reply.text="一个人过日子也得有点乐子。我收工就来投壶，今日可要比一场？"
	elif state.status=="赴工":
		reply.text="我正往%s赶，这一班轮我%s。"%[state.workplace,Jobs.describe(state.job_id).action]
	elif state.status=="收工归舍":
		reply.text="刚从%s交班，这会儿要回%s了。"%[state.workplace,state.home]
	elif state.facility_id=="guesthouse":
		var doors:="馆里正开门待客" if Jobs.guesthouse_open(current_hour) else "馆里已经闭门"
		if state.role=="洒扫人": doors="傍晚才迎客，我得先把厅堂整理好"
		reply.text="%s。我是这里的%s，眼下正忙着%s。"%[doors,state.role,state.action]
	else:
		reply.text="我在%s当%s，正%s。%s这班要办%d批，已经办了%d批。"%[
			state.workplace,state.role,state.action,state.product,state.target,state.quantity]
	var greeting:String=VOICES[state.voice][1]
	if state.age<8: greeting=["你来啦！","嗯……","你看！","我知道啦！"][state.voice%4]
	reply.text=greeting+reply.text
	if state.job_id==0: reply.text+=INTERESTS[state.interest][1]
	if listener_position is Vector3:conversation_text=reply.text
	return reply

func population_size()->int:
	return core_count+household_count+street_residents.size()

func neighborhood_residents()->Array[Dictionary]:
	var entries:Array[Dictionary]=[]
	for entry:Dictionary in local_people.values(): entries.append(entry.state.duplicate())
	return entries

func nearby_homes(at:Vector2)->Array[int]:
	var cell:=Vector2i((at/BLOCK_METRES).floor())
	var candidates:Array[int]=[]
	for dz in range(-2,3):
		for dx in range(-2,3):
			for n:int in block_homes.get(cell+Vector2i(dx,dz),[]):
				var door:Vector2=city_layout.lots[n].entrance
				if at.distance_squared_to(door)<300.*300.: candidates.append(n)
	candidates.sort_custom(func(a:int,b:int):
		return at.distance_squared_to(city_layout.lots[a].entrance)<at.distance_squared_to(city_layout.lots[b].entrance))
	return candidates

func set_observer(observer:Vector3,view_distance:float,preferred:int=-1)->void:
	var at:=Vector2(observer.x,observer.z)
	if view_distance>650.:
		if visible_homes.is_empty(): return
		observer_at=Vector2.INF
		observer_resident=-1
		visible_homes.clear()
	else:
		if observer_at.distance_squared_to(at)<32.*32. and preferred==observer_resident: return
		observer_at=at
		observer_resident=preferred
		visible_homes.clear()
		if preferred>=core_count and preferred<population_size(): visible_homes[preferred]=true
		for i in street_residents.size():
			var resident:Dictionary=street_residents[i]
			if at.distance_squared_to(resident.station)<70.*70. and visible_homes.size()<NEARBY_LIMIT:
				visible_homes[core_count+household_count+i]=true
		var near:=nearby_homes(at)
		for n in near:
			if visible_homes.size()>=NEARBY_LIMIT: break
			visible_homes[core_count+n]=true
	stream_queue.clear()
	for id:int in local_people.keys():
		if not visible_homes.has(id):
			local_people[id].figure[0].queue_free()
			local_people.erase(id)
	for id:int in visible_homes:
		if not local_people.has(id): stream_queue.append(id)

func streamed_assignment(id:int)->Dictionary:
	if id>=core_count+household_count: return street_residents[id-core_count-household_count]
	return household_assignment(id)

func household_assignment(id:int,listing_only:=false)->Dictionary:
	var n:=id-core_count
	var home:Dictionary=city_layout.lots[n]
	var door:Vector2=home.entrance
	var person:=resident_profile(id)
	if person.age<18 or person.age>=65:
		return household_life(id,person,home,listing_only)
	var rng:=RandomNumberGenerator.new()
	rng.seed=hash([world_seed,settlement_name,n,"坊民"])
	var nearby:=nearby_homes(door)
	nearby.erase(n)
	var neighbor:Dictionary=home if nearby.is_empty() else city_layout.lots[nearby[rng.randi_range(0,mini(3,nearby.size()-1))]]
	var station:Vector2=neighbor.entrance
	var trade:int=[0,4,7,2,24,8,5,19][posmod(n+int(city_layout.sites.size()),8)]
	var shift:int=6 if trade==2 else (1 if trade==19 else rng.randi_range(0,7))
	var job:=Jobs.assign(trade,rng,shift)
	var number:=int(str(neighbor.id).trim_prefix("home_"))+1
	var workplace:="第%d户门前%s"%[number,"街道" if job.motion in ["carry","patrol"] else "家作"]
	if listing_only:
		return {"index":id,"name":person.name,"role":job.role,"workplace":workplace,
			"age":person.age,"sex":person.sex,"relation":person.relation,"stage_of_life":life_stage(person.age),
			"personality":person.personality}
	var route:=CityLayout.route(city_layout,door,station)
	var return_route:=route.duplicate()
	return_route.reverse()
	return {"job":job,"profile":person,"identity":"坊居人户 · "+job.role+job.duty,
		"home":"第%d户民居"%(n+1),"home_position":world_point(door),"work_position":world_point(station),
		"site":{"id":neighbor.id,"name":workplace},
		"phase":rng.randf_range(0.,45.),"station":station,"facing":(station-Vector2(neighbor.building)).normalized(),
		"commute":path_data(route),"duty_path":path_data(return_route)}

func household_life(id:int,person:Dictionary,home:Dictionary,listing_only:bool)->Dictionary:
	var n:=id-core_count
	var door:Vector2=home.entrance
	var role:=life_stage(person.age)
	if person.age>=65: role="居家长者"
	var place_name:="第%d户门前"%(n+1)
	if listing_only:
		return {"index":id,"name":person.name,"role":role,"workplace":place_name,
			"age":person.age,"sex":person.sex,"relation":person.relation,"stage_of_life":life_stage(person.age),
			"personality":person.personality}
	var activities:Array
	if person.age==1: activities=["在门前坐着看人","坐在门槛边玩衣角","在家门口晒暖"]
	elif person.age<12: activities=["在门口等玩伴","在家门口看行人","在门前数来往的车马"]
	elif person.age<18: activities=["在家门前背新学的字","在门边等家里人","在门边看看来往的人"]
	else: activities=["在家门口晒暖","在门前歇腿","在门边看街坊往来"]
	var action_text:String=activities[posmod(hash([world_seed,settlement_name,n,"起居"]),activities.size())]
	var start_hour:=9 if person.age<=2 or person.age>=85 else 7
	var end_hour:=16 if person.age<=2 or person.age>=85 else 18
	var job:={"id":0,"role":role,"title":role,"duty":"","shift":"%02d:00–%02d:00"%[start_hour,end_hour],
		"product":"","action":action_text,"target":0,"motion":"idle","stage":0,"duty_index":0,"start":start_hour,"end":end_hour}
	var facing:=Vector2(door-home.building).normalized()
	var station:=door+Vector2(facing.y,-facing.x)*1.35
	return {"job":job,"profile":person,"identity":"坊居人户 · "+role,"household_life":true,
		"home":"第%d户民居"%(n+1),"home_position":world_point(door),"work_position":world_point(station),
		"site":{"id":home.id,"name":place_name},"phase":float(n%27),"station":station,"facing":facing,"lantern":null}

func make_resident(i:int,role:String,outfit:int,profile_override:Dictionary={}) -> Dictionary:
	var person := resident_profile(i) if profile_override.is_empty() else profile_override
	var actor := Node3D.new()
	actor.name = role+str(i+1)
	actor.set_meta("kitchen_sleeves",role in ["饼师","庖人"])
	var age:int=person.age
	var female:bool=person.variant==1
	var growth:=clampf((age-1)/17.0,0.0,1.0)
	var elder_fraction:=smoothstep(60.,100.,age)
	var breadth:float = [.94,1.00,1.08,.97,1.03][person.form]
	var stature:float = [.97,1.00,.96,1.045,.93][person.form]
	if female:
		breadth*=lerpf(1.,.91,smoothstep(10.,18.,age))
		stature*=lerpf(1.,.965,smoothstep(10.,18.,age))
	if age<18:
		breadth*=lerpf(.52,1.,growth)
		stature*=lerpf(.445,.64,(age-1)/4.) if age<=5 else lerpf(.64,1.,(age-5)/13.)
	elif age>=60:
		stature*=lerpf(.987,.895,elder_fraction)
		breadth*=lerpf(1.,.94,elder_fraction)
	actor.scale = Vector3(breadth,stature,breadth)
	actor.set_meta("elder_bend",lerpf(.035,.14,elder_fraction) if age>=60 else 0.)
	actor.set_meta("seated",age==1)
	var complexion := Color(["#be9073","#c99979","#af8468","#b48a73","#cd9f82","#a5795d"][person.tone])
	var head := Node3D.new()
	actor.add_child(head)
	head.name="Head"
	actor.set_meta("head",head)
	head.position=Vector3(0,1.523,0)
	var face_scale:=Vector3(1.+.034*(int(person.form)-2),1.,1.)
	if female: face_scale.x*=1.04
	if age<18:
		face_scale*=Vector3(lerpf(.70,1.,growth)/breadth,lerpf(.66,1.,growth)/stature,lerpf(.775,1.,growth)/breadth)
		head.position.y+=.025*(1.-growth)
	head.scale=face_scale
	preload("res://atlas/resident_head.gd").build(head,person,complexion,ball)
	var torso:=MeshInstance3D.new()
	torso.name="Torso"
	var torso_mesh:=CapsuleMesh.new()
	torso_mesh.radius=.086
	torso_mesh.height=.52
	torso_mesh.radial_segments=12
	torso_mesh.rings=6
	torso.mesh=torso_mesh
	torso.material_override=Wardrobe.solid(complexion)
	torso.position=Vector3(0,1.12,0)
	actor.add_child(torso)
	Workwear.dress_worker(actor,head,role,person.form)
	var legs := []
	var arms := []
	for side in [-1,1]:
		var leg := Node3D.new()
		actor.add_child(leg)
		leg.position=Vector3(side*.095,.65,0)
		Wardrobe.mesh_part(leg,Wardrobe.make_trousers(),Wardrobe.dyed_cloth(9 if female else 5,0),Vector3.ZERO,Vector3.ONE).name="Trousers"
		Workwear.attach_shoe(leg,age)
		legs.append(leg)
		var arm := Node3D.new()
		actor.add_child(arm)
		arm.position=Vector3(side*.175,1.318,0)
		arm.scale.y=lerpf(.80,1.,growth)
		Workwear.attach_arm(arm,side,complexion,role=="饼师")
		arm.rotation.z=side*.035
		arms.append(arm)
	Wardrobe.apply(actor,arms,outfit)
	preload("res://atlas/resident_head.gd").shape_figure(actor,arms,legs,person,role)
	if role=="农人" or role=="渡工":
		Workwear.straw_hat(head)
	elif role=="脚夫":
		var cargo_start:=actor.get_child_count()
		var pole=piece(actor,box,"sash",Vector3(-.16,1.37,0),Vector3(.037,.034,1.34))
		var hamper:=preload("res://atlas/shop_fittings.gd").hamper_mesh()
		for side in [-1.,1.]:
			var base:Vector3=pole.position+Vector3(0,-.56,side*.56)
			for hook in [-1.,1.]:
				Wardrobe.band(actor,box,mats.reed,pole.position+Vector3.DOWN*.011+Vector3.BACK*side*.56,
					base+Vector3(hook*.15,.255,0),.013,.013)
			piece(actor,hamper,"wicker",base,Vector3(.35,.27,.36))
			piece(actor,ball,"hemp",base+Vector3.UP*.24,Vector3(.26,.13,.27))
		actor.set_meta("burden",actor.get_children().slice(cargo_start))
	elif role in ["书吏","乡啬夫","县令","郡守","州牧","京县令"]:
		Workwear.clerk_cap(head)
		piece(arms[1],box,"reed",Vector3(.02,-.44,-.09),Vector3(.15,.22,.055))
	elif role=="织工" or role=="绣工":
		piece(arms[1],ball,"hemp",Vector3(0,-.48,-.09),Vector3(.22,.10,.14))
	elif role=="陶工":
		piece(arms[1],ball,"madder",Vector3(0,-.51,-.09),Vector3(.17,.18,.17))
	elif role in ["木匠","鼓师"]:
		piece(arms[1],box,"reed",Vector3(0,-.52,-.075),Vector3(.025,.24,.035))
		piece(arms[1],box,"sash",Vector3(0,-.62,-.10),Vector3(.09,.07,.12))
	elif role in ["学师","仓吏","抄书人","驿使","账房","掌柜"]:
		piece(arms[0],box,"hemp",Vector3(0,-.43,-.095),Vector3(.16,.21,.035))
	elif role in ["茶人","酒家"]:
		piece(arms[1],ball,"madder",Vector3(0,-.50,-.085),Vector3(.143,.103,.132))
		piece(arms[1],box,"madder",Vector3(0,-.50,-.161),Vector3(.04,.033,.091))
	elif role=="药商":
		piece(arms[0],ball,"hemp",Vector3(0,-.46,-.08),Vector3(.21,.055,.21))
	elif role in ["更夫","巡吏"]:
		piece(arms[1],box,"reed",Vector3(0,-.51,-.06),Vector3(.046,.28,.055)).name="DutyStaff"
	elif role=="洒扫人":
		var shaft=piece(arms[1],box,"reed",Vector3(0,-.70,-.07),Vector3(.026,.66,.026))
		var brush=piece(arms[1],ball,"hemp",Vector3(0,-1.03,-.07),Vector3(.20,.19,.06))
		actor.set_meta("simple_broom",[shaft,brush])
	var lantern:MeshInstance3D
	if role in ["更夫","巡吏"]:
		lantern=piece(arms[0],box,"hemp",Vector3(0,-.62,-.08),Vector3(.16,.23,.16))
		var glow:=StandardMaterial3D.new()
		glow.emission_enabled=true
		glow.emission=Color("#ffa553")
		lantern.material_override=glow
		lantern.hide()
		lantern.name="值更灯"
	var bowl:=piece(arms[0],ball,"madder",Vector3(.02,-.46,-.08),Vector3(.13,.055,.13))
	bowl.name="MealBowl"
	actor.set_meta("meal_bowl",bowl)
	bowl.hide()
	return {"actor":actor,"legs":legs,"arms":arms,"lantern":lantern,"bowl":bowl}

func wear(i:int,outfit:int) -> Error:
	if i<0 or i>=population_size() or outfit<1 or outfit>Wardrobe.TOTAL: return ERR_INVALID_PARAMETER
	var config := ConfigFile.new()
	if FileAccess.file_exists(Wardrobe.SAVE_PATH):
		var error := config.load(Wardrobe.SAVE_PATH)
		if error!=OK: return error
	config.set_value(wardrobe_section(),str(i),outfit)
	var saved := config.save(Wardrobe.SAVE_PATH)
	if saved==OK:
		wardrobe_cache=config
		var person:Array=people[i] if i<people.size() else local_people.get(i,{}).get("figure",[])
		if not person.is_empty(): Wardrobe.apply(person[0],person[4],outfit)
	return saved

# The shift uses half a simulated hour for either commute. Limit only the
# close-view clock, so the original route fraction still locates the actor.
static func commute_rate(record:Dictionary,state:Dictionary,at:Vector3,normal:float)->float:
	if state.status not in ["赴工","收工归舍"]:return normal
	var range_sq=state.position.distance_squared_to(at) if at.is_finite() else .0
	if range_sq>=36.*36.:return normal
	var speed=1.21+.07*sin(float(record.phase))
	if state.get("dining",false):speed*=.77
	speed*=1.-.18*smoothstep(50.,78.,float(state.age))
	var rate=minf(normal,.5*speed/maxf(.1,record.commute.length))
	# Ease back to the usual street clock away from an observed commuter.
	return lerpf(rate,normal,smoothstep(16.,36.,sqrt(range_sq)))

func street_rate(watched:int,at:Vector3,normal:float)->float:
	if watched>=0:
		if watched<people.size():return commute_rate(assignments[watched],states[watched],Vector3.INF,normal)
		if local_people.has(watched):
			var local=local_people[watched]
			return commute_rate(local.record,local.state,Vector3.INF,normal)
		return normal
	if not at.is_finite():return normal
	var rate=normal
	for i in people.size():
		rate=minf(rate,commute_rate(assignments[i],states[i],at,normal))
	for local in local_people.values():
		rate=minf(rate,commute_rate(local.record,local.state,at,normal))
	return rate

func animate(t:float,hour:float=10.)->void:
	current_time=t
	current_hour=hour
	var camera:=get_viewport().get_camera_3d() if is_inside_tree() else null
	if not visible_homes.is_empty() and not stream_queue.is_empty():
		var id:=stream_queue[0]
		stream_queue.remove_at(0)
		var record:=streamed_assignment(id)
		local_people[id]={"record":record,"state":snapshot(id,record),"figure":dress_actor(id,record)}
	foot_traffic.build(assignments,local_people,t,hour)
	foot_traffic.pass_player(t,land)
	for i in people.size():
		evaluate_resident(assignments[i],states[i],people[i],t,hour,camera)
	for entry:Dictionary in local_people.values():
		evaluate_resident(entry.record,entry.state,entry.figure,t,hour,camera)

func evaluate_resident(record:Dictionary,state:Dictionary,a:Array,t:float,hour:float,camera:Camera3D)->void:
	var job:Dictionary=record.job
	var phase:=Jobs.shift_phase(job,hour)
	var status:String=phase.status
	var direction:Vector2=record.facing
	var position2:Vector2=record.station
	var action:String=job.action
	var walking:=false
	var look:=Vector2.ZERO
	var visiting:bool=job.id==0
	var domestic:bool=record.get("household_life",false)
	if visiting:
		status=("起居" if domestic else "逛街") if status=="当值" else "休息"
	if status=="赴工" or status=="收工归舍":
		var path:Dictionary=record.commute
		var distance:float=path.length*phase.fraction
		var sign_move:=1. if status=="赴工" else -1.
		if sign_move<0.: distance=path.length-distance
		position2=along(path,distance)
		direction=(along(path,distance+sign_move*.3)-along(path,distance-sign_move*.3)).normalized()
		action="沿街赴工" if sign_move>0. else "沿街归家"
		walking=true
	elif status=="休息":
		position2=Vector2(record.home_position.x,record.home_position.z)
		action="在家安歇"
	var Census = preload("res://atlas/census.gd")
	var eating:bool=Census.eating(hour) and status not in ["休息","当值"] and job.role not in ["摊主","更夫","巡吏"]
	if status=="当值" and job.motion in ["carry","patrol"]:
		var route=foot_traffic.plans.get(state.index)
		if route==null:route=foot_traffic.duty(record,t)
		position2=route.position
		direction=route.direction
		walking=route.walking
		look=route.forward
		if walking: action="巡街" if job.motion=="patrol" else "沿街运送"+str(job.product)
		else: action="驻足查验" if job.motion=="patrol" else "清点交货"
	elif visiting and not eating and not domestic and state.age<60:
		var stroll:=sin((t+record.phase)*.53)
		var tangent:=Vector2(direction.y,-direction.x)
		position2+=tangent*stroll*.53
		if absf(stroll)<.76:
			walking=true
			direction=tangent*signf(cos((t+record.phase)*.53))
	if wetness>=.36 and visiting and not domestic and not Census.eating(hour) and status!="休息":
		var eave:=nearest_eave(position2)
		position2=position2.lerp(eave,clampf((wetness-.28)/.55,0.,.70))
		action="到檐下避雨"
		walking=position2.distance_to(eave)>.45
		if walking: direction=(eave-position2).normalized()
	var point:=world_point(position2)
	var motion:String=job.motion
	var fixture:String=record.get("fixture","")
	if status=="当值" and not walking:
		if fixture=="knead": motion="slice" if job.stage==3 else "knead"
		elif fixture=="basin": motion="rinse"
		elif fixture=="tea": motion="serve" if job.stage==4 else "stir"
		elif fixture=="zither": point.y+=.30-.49
		elif fixture=="drum" and record.site.id=="music": point.y+=.30
	var batch_phase:=fposmod(float(phase.fraction)*int(job.target),1.)
	if status=="当值" and not walking:
		if job.duty_index==3 and batch_phase>.5:
			action="核验"+str(job.product)+"并登记"
			motion="write"
		elif job.duty_index==2 and batch_phase<.25:
			action="示范"+str(job.action)+"并分派工作"
			motion="teach"
	if eating:
		action="正在用"+Census.meal_name(hour)
		# Eating occupies the arms. Plant and swing the legs whenever the
		# original scheduled position has actually moved along the lane.
		walking=walking and point.distance_squared_to(state.get("position",point))>.00000001
		motion="eat"
	if not a.is_empty():
		var actor:Node3D=a[0]
		actor.position=point
		if actor.get_meta("seated",false): actor.position.y-=.36*actor.scale.y
		actor.visible=status!="休息" and (camera==null or point.distance_squared_to(camera.position)<450.*450.)
		if direction.length_squared()>.01: actor.rotation.y=atan2(-direction.x,-direction.y)
		actor.rotation.x=-.075-.035*sin(t*2.) if not walking and motion in ["knead","rinse","slice"] else 0.
		actor.rotation.x-=float(actor.get_meta("elder_bend",0.))
		if record.lantern: record.lantern.visible=status=="当值" and (hour>=19. or hour<6.)
		if actor.visible: gesture(a,job,motion,t+record.phase,walking)
		var dining=actor.visible and motion=="eat" and state.age>=5
		var addressed:bool=actor.visible and state.index==conversation_index and t>=conversation_start and t<conversation_until
		var meal=actor.get_meta("meal_motion") if actor.has_meta("meal_motion") else null
		if dining:
			if not meal:
				meal=preload("res://atlas/resident_meal.gd").new()
				meal.bind(a,record.profile)
				actor.set_meta("meal_motion",meal)
			meal.advance(t+record.phase,record.profile,addressed)
		var reply=actor.get_meta("reply_motion") if actor.has_meta("reply_motion") else null
		if addressed and not reply:
			reply=preload("res://atlas/resident_reply.gd").new()
			actor.set_meta("reply_motion",reply)
		if reply:
			if addressed:reply.say(conversation_text,record.profile.voice,conversation_start)
			reply.follow(t,conversation_until if addressed else t,conversation_position,actor,record.profile.voice,meal.ready_delay if dining else .0)
			if not addressed and (reply.weight==0. or not actor.visible):
				var last_face=actor.get_meta("head").get_node_or_null("Face")
				if last_face:
					Wardrobe.set_motion(last_face,&"lip_round",.0)
					Wardrobe.set_motion(last_face,&"dental",.0)
				actor.remove_meta("reply_motion")
				reply=null
		var stride_driver=actor.get_meta("stride_driver",null) if actor.has_meta("stride_driver") else null
		var radius=32. if stride_driver!=null and stride_driver.enabled else 27.
		var near:bool=actor.visible and camera!=null and point.distance_squared_to(camera.position)<radius*radius
		var can_clean:bool=(job.stage in [2,3] and record.has("table_y")) or (job.stage==1 and fixture=="hall") or record.has("inventory")
		if fixture=="shutter" and is_instance_valid(record.get("shutter")):
			record.shutter.staffed=status=="当值"
			can_clean=true
		var chore:bool=near and status=="当值" and motion=="sweep" and can_clean
		var cleaner=actor.get_meta("housekeeping") if actor.has_meta("housekeeping") else null
		if cleaner and not chore:
			cleaner.stop(stride_driver)
			if cleaner.airing and is_instance_valid(record.get("shutter")):record.shutter.occupied=false
		if near and not actor.get_meta("seated",false) and motion!="play" and (walking or chore or dining or reply!=null or (stride_driver!=null and stride_driver.strength>.001)):
			if stride_driver==null:
				stride_driver=ResidentStride.new()
				stride_driver.fit(a)
				actor.set_meta("stride_driver",stride_driver)
			stride_driver.reply_twist=reply.shoulder if reply and (dining or visiting) else .0
			if chore:
				if not cleaner:
					cleaner=preload("res://atlas/resident_housekeeping.gd").new()
					actor.set_meta("housekeeping",cleaner)
				actor.rotation.x=.0
				cleaner.prepare(actor,record,stride_driver,t,reply)
			stride_driver.drive(a,t,walking,self,look)
		elif stride_driver!=null:stride_driver.relax()
		if a[5]=="脚夫":
			var carrying:bool=actor.visible and motion!="eat" and not actor.get_meta("seated",false)
			var nearby:bool=carrying and camera!=null and point.distance_squared_to(camera.position)<radius*radius
			preload("res://atlas/citizen_load.gd").present(a,t,carrying,nearby,stride_driver,job.product)
		elif a[5] in ["巡吏","更夫"]:
			var on_watch:bool=actor.visible and motion!="eat" and status=="当值"
			var in_view:bool=camera!=null and point.distance_squared_to(camera.position)<radius*radius
			preload("res://atlas/resident_watch.gd").present(a,in_view,on_watch,stride_driver,t)
		if meal:
			meal.set_meal(a,dining,dining and stride_driver!=null and stride_driver.enabled)
			if meal.near:meal.pose(a,t+record.phase,record.profile,stride_driver,reply)
		if a[5]=="洒扫人":
			for tool in actor.get_meta("simple_broom"):
				tool.visible=not chore and motion=="sweep" and job.stage==1 and status=="当值"
			if chore:cleaner.pose(a,stride_driver,t,record)
		if reply and not (meal and meal.near):reply.glance(actor.get_meta("head"))
		var face:MeshInstance3D=actor.get_meta("head").get_node_or_null("Face")
		if face!=null:
			preload("res://atlas/resident_head.gd").express(face,record.profile,false,reply.weight if reply else .0)
			if reply:
				Wardrobe.set_motion(face,&"speech",reply.opening)
				Wardrobe.set_motion(face,&"lip_round",reply.rounded)
				Wardrobe.set_motion(face,&"dental",reply.dental)
		if record.has("board_y"):
			var at_board:bool=actor.visible and status=="当值" and motion in ["knead","slice"]
			var press:=.5+.5*sin((t+float(record.phase))*(1.2+.06*job.target+.12*job.duty_index+.09*job.stage))
			if at_board: Workwear.kneading(a,direction,record.board_y,press,motion=="slice")
			if record.has("dough"):
				var dough:MeshInstance3D=record.dough
				dough.visible=at_board
				if at_board:
					var loaf:Vector2=record.station+direction*(.52+.037*press)
					var thickness:=.091-.032*press
					dough.position=Vector3(loaf.x,record.board_y+thickness*.49,loaf.y)
					dough.rotation.y=actor.rotation.y
					dough.scale=Vector3(.269+.034*press,thickness,.179+.045*press)
		if actor.visible:
			if camera!=null and point.distance_squared_to(camera.position)<21.*21.:
				var head=actor.get_meta("head")
				head.get_meta("nape").follow(head)
				if face!=null:
					var down=meal.downward if meal!=null and meal.near else .0
					if chore:down=.0 if reply and reply.watching else cleaner.eye_down
					var gaze:=Vector3.INF
					if reply and reply.watching:gaze=to_global(conversation_position+Vector3.UP*preload("res://atlas/map_camera.gd").EYE_HEIGHT)
					elif chore:gaze=cleaner.gaze_target(actor,record)
					preload("res://atlas/resident_eyes.gd").present(face,t,reply.eye if reply else .0,down,gaze)
			elif face!=null:
				preload("res://atlas/resident_eyes.gd").release(face)
				var collar=actor.get_node_or_null("Neck")
				if collar and collar.bridge:collar.bridge.disable(collar)
			var at_hand:=camera!=null and point.distance_squared_to(camera.position)<7.5*7.5
			var top:=Vector4.ZERO
			if at_hand and chore and record.has("table_y"):
				# The clerk works inside one bay. The only exposed edge in
				# reach of the wrists is the one facing the worker.
				var toward:=-actor.global_basis.z.normalized()
				var lip:=toward.dot(actor.global_position)+.78-Workstations.GUEST_TABLE_SIZE.y*.5
				top=Vector4(toward.x,toward.z,lip,actor.global_position.y+record.table_y-actor.position.y)
			Wardrobe.sync_sleeves(a[4],t,at_hand,top)
			var stride:=1.15 if walking else 0.
			var work:=0. if walking else (.72 if motion in ["knead","slice","rinse","sweep","strike"] else .18)
			Wardrobe.drive_cloth(actor,a[4],stride,t+float(record.phase),work,a[3])
	# During rest the ledger shows the last completed shift. Heading to work
	# starts the next shift's counter; pausing or seeking the clock is idempotent.
	var done:=floori(phase.fraction*job.target) if status=="当值" else (0 if status=="赴工" else int(job.target))
	state.position=point
	state.dining=eating
	state.action=action
	state.status=status
	state.quantity=done
	state.fixture=fixture
	state.facing=direction
	if record.site.id=="guesthouse": state.open=Jobs.guesthouse_open(hour)

func gesture(person:Array,job:Dictionary,motion:String,t:float,walking:bool)->void:
	var rate:float=1.2+.06*job.target+.12*job.duty_index+.09*job.stage
	var wave:=sin(t*rate)
	var head:Node3D=person[0].get_meta("head")
	var looking_down:=not walking and motion in ["knead","slice","rinse","write","stitch","weave","play","eat"]
	var seated:bool=person[0].get_meta("seated",false)
	head.rotation.z=0.
	head.rotation.x=(-.225+.039*cos(t*rate)) if looking_down else -.035+.022*sin(t*1.6)
	head.rotation.y=.035*sin(t*.74) if looking_down else .11*sin(t*.56)
	for j in 2:
		var step:=sin(t*5.5+j*PI)
		var arm:Node3D=person[4][j]
		var elbow:Node3D=arm.get_meta("elbow")
		var wrist:Node3D=arm.get_meta("wrist")
		elbow.rotation=Vector3(.13,0.,0.)
		wrist.basis=Basis.IDENTITY
		arm.rotation.y=0.
		arm.rotation.z=(-1. if j==0 else 1.)*(.035+.012*wave)
		var leg:Node3D=person[3][j]
		leg.rotation.x=step*.26 if walking else (-1.29 if motion=="play" else .012*(1-2*j))
		leg.position.y=.65+maxf(0.,-step)*.043 if walking else .65
		if seated:
			leg.rotation.x=-1.32
			leg.rotation.y=(2*j-1)*.19
			arm.rotation.x=.14+.10*sin(t*1.9+j)
			elbow.rotation.x=.68
			continue
		if walking and motion!="eat":
			arm.rotation.x=-step*.21
			elbow.rotation.x=.25-.12*step
			continue
		match motion:
			# Hands hang along local -Y and the face looks toward -Z. A positive
			# X pitch reaches forward onto the table; a small Z roll closes the grip.
			"knead":
				# Extend on the downstroke, then lift and fold the dough.
				var press:=.5+.5*sin(t*rate+j*.16)
				arm.rotation.x=.33+.38*press
				elbow.rotation.x=.80-.59*press
				wrist.rotation.x=.58+.16*press
				arm.rotation.z=(1. if j==0 else -1.)*(.18+.045*cos(t*rate))
			"slice":
				arm.rotation.x=.53 if j==0 else .37+.22*wave
				elbow.rotation.x=.47 if j==0 else .72+.38*wave
				wrist.rotation.x=.62 if j==0 else .18-.13*wave
				arm.rotation.z=(1. if j==0 else -1.)*.18
			"rinse":
				arm.rotation.x=.40+.13*sin(t*rate+j*PI)
				elbow.rotation.x=.45+.11*cos(t*rate+j*PI)
				wrist.rotation.x=.33
				arm.rotation.y=.21*cos(t*rate+j*PI)
				arm.rotation.z=(1. if j==0 else -1.)*.20
			"serve":
				arm.rotation.x=.36+.29*(.5+.5*wave) if j==1 else .42
				elbow.rotation.x=.80-.26*(.5+.5*wave) if j==1 else .54
				wrist.rotation.x=-.28+.16*wave if j==1 else .10
				arm.rotation.y=.21*cos(t*rate) if j==1 else -.15
			"strike": arm.rotation.x=.72+.57*wave if j==1 else .39
			"play","weave","stitch":
				arm.rotation.x=.27+.13*sin(t*rate+j*PI)
				elbow.rotation.x=.65+.12*sin(t*rate+j)
			"pour","dip","turn","stir":
				arm.rotation.x=.28+.20*wave if j==1 else .07
				elbow.rotation.x=.57+.20*wave if j==1 else .24
				arm.rotation.y=.14*cos(t*rate+j)
			"write","teach":
				arm.rotation.x=.22+.16*wave if j==1 else .09
				elbow.rotation.x=.62 if j==1 else .31
			"eat":
				arm.rotation.x=.46+.10*sin(t*2.4+j)
				elbow.rotation.x=.92-.18*maxf(sin(t*2.4+j),0.)
				wrist.rotation.x=.28
				arm.rotation.z=(1. if j==0 else -1.)*.16
			"shape","sort":
				arm.rotation.x=.26+.14*sin(t*rate+j*1.4) if j==1 else .13
				elbow.rotation.x=.63 if j==1 else .27
			"sweep":
				arm.rotation.x=.34+.16*wave
				arm.rotation.y=.41*cos(t*rate)
			"host": arm.rotation.x=.31+.42*maxf(wave,0.) if j==1 else .15
			_: arm.rotation.x=.025+.025*sin(t*.91+j)
