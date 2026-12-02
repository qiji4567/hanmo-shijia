extends RefCounted

const NAMES = ["许县","汝南","陈留","颍川","谯县","寿春","梁国","下邳"]
const FACTIONS = ["曹操","袁术"]
var owner := [0,1,-1,-1,-1,-1,-1,-1]
var soldiers := [850,830,390,430,360,520,460,620]
var fields := [3,3,2,2,3,4,2,3]
var stores := [1400,1400,700,800,800,1100,600,900]
var month := 0
var player := 0
var child_age := 14
var training := 0
var appointed := false
var married := false
var births := 0
var marriage_month := -1
var log_text := "点选己方城池治理，或选择邻城出征。每月可下达一道政令。"

var battle
const ROADS = [[0,2],[0,3],[0,4],[1,3],[1,5],[2,4],[2,6],[3,4],[3,5],[4,6],[5,7],[6,7]]
const POS = [Vector2(175,220),Vector2(755,368),Vector2(310,108),Vector2(436,326),Vector2(580,190),Vector2(976,310),Vector2(826,100),Vector2(1066,150)]

func adjacent(a: int,b: int) -> bool:
	return [a,b] in ROADS or [b,a] in ROADS

const LEADERS = ["沈衡","沈澜","沈峤"]
const TALENTS = ["筹粮 · 行军少耗两成","转运 · 己城可就地补粮","轻骑 · 首次突击更强"]
var merits := [0,0,0]
var army := {}

func monthly_ration(force: int, leader: int) -> int:
	return ceili(force * (0.24 if leader == 0 else 0.30))

func dispatch(route: Array, leader: int, percent: int, months: int) -> String:
	if finished() or battle != null or not army.is_empty(): return "已有军务待结算，或战局已结束。"
	if route.size() < 2 or leader < 0 or leader >= LEADERS.size(): return "请选主将和行军路线。"
	if percent not in [40,60,80] or months not in [1,2,3]: return "兵粮编制无效。"
	var seen := {}
	for i in route.size():
		var city = route[i]
		if typeof(city)!=TYPE_INT or city<0 or city>=owner.size() or seen.has(city): return "路线无效。"
		seen[city]=true
		if i>0 and not adjacent(route[i-1],city): return "两城之间没有直接道路。"
		if i<route.size()-1 and owner[city]!=player: return "中转城须由己方控制。"
	if owner[route.back()]==player: return "请选择外城作为目标。"
	var origin: int=route.front()
	var force := floori(soldiers[origin]*percent/100.0)
	var grain := monthly_ration(force,leader)*months
	if force<100 or soldiers[origin]-force<50: return "至少出动百人，城内须留五十人。"
	if stores[origin]<grain: return "府库不足以装载所选口粮。"
	soldiers[origin]-=force
	stores[origin]-=grain
	army={"route":route.duplicate(),"step":0,"leader":leader,"force":force,"grain":grain,"origin":origin}
	log_text="%s自%s领军出发。下个月推进一段道路。" % [LEADERS[leader],NAMES[origin]]
	return ""

func recover_army(force: int, grain: int) -> void:
	for i in range(int(army.step),-1,-1):
		var city: int=army.route[i]
		if owner[city]==player:
			soldiers[city]+=force
			stores[city]+=grain
			return
	var fallback := capital(player)
	if fallback>=0:
		soldiers[fallback]+=force
		stores[fallback]+=grain

func march() -> void:
	if army.is_empty() or battle!=null: return
	var here: int=army.route[army.step]
	var dest: int=army.route[army.step+1]
	var need := monthly_ration(army.force,army.leader)
	if army.leader==1 and owner[here]==player:
		var topup := mini(stores[here],maxi(0,need-int(army.grain)))
		stores[here]-=topup
		army.grain+=topup
	if army.grain<need or (army.step+1<army.route.size()-1 and owner[dest]!=player):
		recover_army(army.force,army.grain)
		army.clear()
		log_text+="　粮秣不足或前路失守，军团撤回。"
		return
	army.grain-=need
	army.step+=1
	log_text+="　%s行至%s。" % [LEADERS[army.leader],NAMES[dest]]
	if army.step==army.route.size()-1:
		if owner[dest]==player:
			recover_army(army.force,army.grain)
			army.clear()
			return
		battle=preload("res://battle.gd").new()
		battle.setup(army.origin,dest,army.force,soldiers[dest])
		battle.cavalry_charge=army.leader==2

func finish_battle() -> void:
	if battle==null or not battle.done: return
	var city: int=battle.target
	var leader: int=army.leader
	if battle.won:
		owner[city]=player
		soldiers[city]=battle.friendly_sum()
		stores[city]+=army.grain
		merits[leader]+=1
	else:
		soldiers[city]=battle.enemy_sum()
		recover_army(battle.friendly_sum(),army.grain)
	log_text="%s领军%s，余兵 %d，累计攻城功 %d。" % [LEADERS[leader],"得胜" if battle.won else "撤回",battle.friendly_sum(),merits[leader]]
	battle=null
	army.clear()


func finished() -> bool:
	return (owner.count(player) == 0 and army.is_empty()) or owner.count(player) == owner.size()

func capital(side: int) -> int:
	var best := -1
	for i in owner.size():
		if owner[i] == side and (best < 0 or soldiers[i] > soldiers[best]):
			best = i
	return best

func invade(source: int,target: int) -> void:
	var force := int(soldiers[source]*0.68)
	soldiers[source] -= force
	stores[source] -= 180
	if force > soldiers[target]:
		soldiers[target] = maxi(1,force-int(soldiers[target]*0.65))
		owner[target] = owner[source]
		log_text += "　%s攻取%s。" % [NAMES[source],NAMES[target]]
	else:
		soldiers[target] -= int(force*0.55)
		soldiers[source] += int(force*0.28)
		log_text += "　%s守住城池。" % NAMES[target]

func act(order: String, city: int) -> void:
	if finished() or battle != null: return
	var own: bool = owner[city] == player
	log_text = ""
	match order:
		"垦田","募兵","授业","任官","联姻":
			if not own:
				log_text = "请先选择己方城池。"
				return
			var price := 220 if order == "募兵" else 120
			if stores[city] < price:
				log_text = "本城粮食不足，可休养一月。"
				return
			if order == "任官" and (appointed or child_age < 18):
				log_text = "子女成年后可首次任官。"
				return
			if order == "联姻" and (married or child_age < 18):
				log_text = "子女成年且尚未婚配时可议婚。"
				return
			stores[city] -= price
			match order:
				"垦田": fields[city] += 1
				"募兵": soldiers[city] += 230
				"授业": training += 1
				"任官": appointed = true
				"联姻":
					married = true
					marriage_month = month
			log_text = "%s已执行%s。" % [NAMES[city],order]
		"出征":
			log_text="请先在军议中配置路线。"
			return
		_: log_text = "诸城休养。"
	next_month()

func next_month() -> void:
	month += 1
	if month % 12 == 0: child_age += 1
	if married and births == 0 and month - marriage_month >= 10:
		births += 1
		log_text += "　族中新添后嗣。"
	for i in owner.size():
		if owner[i] >= 0:
			var bonus := 12*training if appointed and owner[i] == player else 0
			stores[i] += maxi(0,fields[i]*48+bonus-int(soldiers[i]/25.0))
	resolve_ai()
	march()

func resolve_ai() -> void:
	var enemy := capital(1-player)
	if enemy < 0 or finished(): return
	if month % 4 == 0:
		for target in owner.size():
			if adjacent(enemy,target) and owner[target] != 1-player and soldiers[target] < soldiers[enemy]*0.60 and stores[enemy] >= 180:
				invade(enemy,target)
				return
	if stores[enemy] >= 200 and soldiers[enemy] < 1600:
		soldiers[enemy] += 65
		stores[enemy] -= 100




