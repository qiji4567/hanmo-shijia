extends RefCounted
## A recipe is one posted assignment. Its output, operation, responsibility,
## hours and quota affect the resident's work cycle.
const TOTAL := 100000
const FACILITIES := {"market":"市肆","workshop":"作坊","food":"饼肆","tea":"茶肆",
	"office":"官署","guard":"巡舍","school":"学舍","music":"乐坊","guesthouse":"曲巷客馆（妓馆）"}
# Five goods or services and five operations specific to each trade.
const TRADES := [
	["脚夫","market","carry",["粮袋","布匹","陶瓮","盐包","竹筐"],["领货","分堆","挑运","交货","收空筐"]],
	["摊主","market","sell",["粟米","豆菽","干果","鲜蔬","灯油"],["验货","称量","摆货","交付","记账"]],
	["更夫","guard","patrol",["街口值守","坊巷巡更","市肆守夜","仓门巡查","更筹交接"],["清点更筹","巡行","查验灯火","报更","交接"]],
	["农人","market","sort",["粟穗","黍粒","豆荚","麦种","菜种"],["除杂","脱粒","扬净","晒干","装袋"]],
	["织工","workshop","weave",["麻布","葛布","素绢","绦带","帛幅"],["整经","牵线","投梭","打纬","卷布"]],
	["绣工","workshop","stitch",["衣缘","锦囊","巾帕","袖口","帐缘"],["描样","分线","牵绷","行针","锁边"]],
	["陶工","workshop","shape",["陶碗","陶罐","陶盆","陶瓮","灯盏"],["揉泥","盘筑","修坯","晾坯","装窑"]],
	["木匠","workshop","strike",["小案","板凳","木箱","木框","几架"],["划线","锯料","刨平","制榫","装配"]],
	["篾匠","workshop","weave",["竹筐","笸箩","竹席","提篮","簸箕"],["破竹","起篾","编底","穿帮","收口"]],
	["染工","workshop","dip",["青布","赭布","黄绢","浅绛帛","靛色麻线"],["浸润","调缸","翻染","漂洗","晾晒"]],
	["饼师","food","shape",["麦饼","蒸饼","豆饼","胡饼","粟饼"],["筛粉","和面","揉面","切分面剂","看火"]],
	["庖人","food","stir",["菜羹","豆羹","粟粥","麦饭","葵羹"],["拣料","淘洗","量水","调火","分食"]],
	["馆务","guesthouse","host",["清洁房舍","门厅接待","夜间账册","经营交班","灯火值房"],["洒扫","迎客","核账","交接","巡查"]],
	["茶人","tea","pour",["清茶","姜茶","橘皮茶","枣茶","茶汤"],["拣叶","炙茶","碾末","煎煮","奉盏"]],
	["酒家","food","pour",["黍酒","粟酒","稻酒","清酿","浊醪"],["验曲","蒸粮","下曲","滤醅","封瓮"]],
	["药商","market","sort",["陈皮","甘草","干姜","桂皮","枣实"],["辨货","去杂","切片","晾干","分包"]],
	["仓吏","office","write",["入仓券","出仓券","储粮簿","盘仓簿","调拨簿"],["点验","计量","校数","记簿","封存"]],
	["书吏","office","write",["户籍简","田亩簿","徭役簿","过所","往来牍"],["理简","录文","校读","编联","封检"]],
	["驿使","office","carry",["公牍","回执","传符","报簿","路引"],["领件","核符","递送","交接","回报"]],
	["巡吏","guard","patrol",["市道巡查","桥头巡查","城门值守","坊门交更","夜市巡视"],["点名","巡行","问询","登簿","交班"]],
	["学师","school","teach",["识字课","算筹课","诵读课","习礼课","写简课"],["备简","示范","分授","听答","订正"]],
	["抄书人","school","write",["识字简","算例","学规","诗篇","训诂简"],["择简","抄录","校勘","排序","编卷"]],
	["琴师","music","play",["迎客曲","送别曲","宴席曲","独奏曲","合乐曲"],["调弦","试音","合拍","演奏","收器"]],
	["鼓师","music","strike",["迎宾节拍","舞乐节拍","合奏节拍","收场节拍","行进节拍"],["紧皮","试槌","定拍","击奏","收槌"]],
	["行商","market","carry",["盐包","麻线","漆器","绢帛","茶饼"],["验样","配货","议价","交货","收讫"]]
]
const DUTIES := ["习作","独作","领作","验收"]
const RESPONSIBILITIES := ["跟随熟手练习工序","独立完成班内工作","为同伴示范并分派工作","逐批核验并登记交班"]
const LOADS := [4,8,12,16,24]
const SHIFTS := ["清早短班","晨班","早长班","午前班","中班","午后班","晚班","轮值长班"]
const DAY_HOURS := [[5,11],[6,14],[7,18],[8,15],[9,17],[12,19],[14,21],[6,20]]
const WATCH_HOURS := [[3,9],[5,13],[7,15],[9,17],[13,21],[16,0],[20,5],[0,8]]
const GUEST_HOURS_TEXT := "17:00–次日02:00"
const HALL_TRADE := 12
const HALL_ROLES := ["洒扫人","接待人","账房","掌柜","值房人"]
const HALL_MOTIONS := ["sweep","host","write","teach","sort"]
const HALL_ACTIONS := [
	["开窗通风","洒扫门厅","擦拭几案","收换布巾","清点用具"],
	["门前招呼","迎客入座","登记到访","照应厅堂","送客出门"],
	["验收钱串","记入夜账","核对账筹","编联账简","封账交班"],
	["安排当值","检查房舍","核点物料","听取交班","结清开销"],
	["修剪灯芯","分发灯油","点亮廊灯","巡查廊道","清点灯具"]]
const HALL_HOURS := [
	[[6,10],[7,12],[8,14],[9,15],[10,16],[11,16],[12,17],[8,16]],
	[[17,20],[17,22],[17,0],[17,2],[18,23],[19,1],[20,2],[22,2]],
	[[17,22],[18,0],[19,1],[20,3],[21,2],[22,3],[23,4],[0,4]],
	[[13,19],[14,21],[15,0],[15,3],[16,23],[17,1],[18,2],[20,3]],
	[[14,19],[15,21],[16,0],[16,3],[17,22],[18,1],[20,2],[21,3]]]

static func guesthouse_open(hour:float)->bool:
	var local:=fposmod(hour,24.)
	return local>=17. or local<2.

static func encode(trade:int, product:int, stage:int, duty:int, shift:int, load:int) -> int:
	return 1 + (((((trade*5 + product)*5 + stage)*4 + duty)*8 + shift)*5 + load)

static func describe(id:int) -> Dictionary:
	if id < 1 or id > TOTAL: return {}
	var n := id-1
	var load := n%5
	var shift := n/5%8
	var duty := n/40%4
	var stage := n/160%5
	var product := n/800%5
	var trade := n/4000
	var record:Array = TRADES[trade]
	var schedule:Array = WATCH_HOURS[shift] if record[2]=="patrol" else DAY_HOURS[shift]
	var role:String=record[0]
	var action:String=record[4][stage]
	var motion:String=record[2]
	if trade==HALL_TRADE:
		schedule=HALL_HOURS[product][shift]
		role=HALL_ROLES[product]
		action=HALL_ACTIONS[product][stage]
		motion=HALL_MOTIONS[product]
	var hours := "%02d:00–%02d:00"%[schedule[0],schedule[1]]
	var shift_name:String=("跨夜班 " if schedule[1]<=schedule[0] else "日内班 ") if trade==HALL_TRADE or record[2]=="patrol" else SHIFTS[shift]+" "
	var title := "%s · %s%s · %s"%[role,record[3][product],action,DUTIES[duty]]
	return {"id":id,"title":title,"role":role,"facility_id":record[1],"workplace":FACILITIES[record[1]],
		"product":record[3][product],"action":action,"motion":motion,"duty":DUTIES[duty],"responsibility":RESPONSIBILITIES[duty],
		"stage":stage,"duty_index":duty,"shift":shift_name+hours,"start":schedule[0],"end":schedule[1],
		"target":LOADS[load],"trade_index":trade}

static func assign(trade:int, rng:RandomNumberGenerator, shift:int=-1) -> Dictionary:
	return describe(encode(trade,rng.randi_range(0,4),rng.randi_range(0,4),rng.randi_range(0,3),
		rng.randi_range(0,7) if shift<0 else shift,rng.randi_range(0,4)))

static func shift_phase(job:Dictionary, hour:float) -> Dictionary:
	var span := fposmod(float(job.end)-float(job.start),24.0)
	var since := fposmod(hour-float(job.start),24.0)
	if since < span: return {"status":"当值","fraction":since/span}
	if since < span+.5: return {"status":"收工归舍","fraction":(since-span)*2.0}
	if since >= 23.5: return {"status":"赴工","fraction":(since-23.5)*2.0}
	return {"status":"休息","fraction":1.0}
