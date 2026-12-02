extends RefCounted

var source: int
var target: int
var cavalry_charge := false
var round_no := 1
var friendly: Array[int] = []
var hostile: Array[int] = []
var control_points := [0,0,0]
var last_report := "斥候已回营。观察敌军旗阵，选择一路下达军令。"
var enemy_lane := 0
var done := false
var won := false
var withdrawn := false

func setup(from: int, to: int, attackers: int, defenders: int) -> void:
	source = from
	target = to
	friendly = split_lines(attackers)
	hostile = split_lines(defenders)
	enemy_lane = (target + defenders) % 3

func split_lines(total: int) -> Array[int]:
	var flank := floori(total * 0.30)
	return [flank,total-2*flank,flank]

func clash(lane: int, tactic: int) -> void:
	if done or lane < 0 or lane > 2 or tactic < 0 or tactic > 2: return
	var losses := 0
	var kills := 0
	if tactic == 2:
		var donor := (lane+1)%3
		if friendly[(lane+2)%3] > friendly[donor]: donor = (lane+2)%3
		var moved := floori(friendly[donor]*0.42)
		friendly[donor] -= moved
		friendly[lane] += moved
	for i in 3:
		var attack := float(friendly[i])
		var pressure := float(hostile[i])
		if i == enemy_lane: pressure *= 1.35
		if i == lane:
			if tactic == 0:
				attack *= 2.2 if cavalry_charge else 1.8
				cavalry_charge = false
				pressure *= 1.22
			elif tactic == 1:
				pressure *= 0.52
				attack *= 1.55 if i == enemy_lane else 0.8
		var lost := mini(friendly[i],roundi(pressure*0.16))
		var killed := mini(hostile[i],roundi(attack*0.16))
		losses += lost
		kills += killed
		friendly[i] -= lost
		hostile[i] -= killed
		if attack > pressure*1.05: control_points[i] += 1
		elif pressure > attack*1.05: control_points[i] -= 1
	last_report = "第 %d 轮　我军损兵 %d，敌军损兵 %d。" % [round_no,losses,kills]
	var points := 0
	for p in control_points: points += signi(p)
	if friendly.max() == 0 or hostile.max() == 0 or round_no >= 5:
		done = true
		won = friendly.max() > 0 and (hostile.max()==0 or points>0 or (points==0 and friendly_sum() > enemy_sum()))
		return
	round_no += 1
	enemy_lane = (enemy_lane + (2 if friendly[(enemy_lane+2)%3] < friendly[(enemy_lane+1)%3] else 1))%3

func friendly_sum() -> int: return friendly[0]+friendly[1]+friendly[2]
func enemy_sum() -> int: return hostile[0]+hostile[1]+hostile[2]


