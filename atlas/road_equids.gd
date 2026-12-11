extends RefCounted

const COATS := ["青","枣","乌","栗","花","灰"]
const MARKS := ["星","耳","蹄","额","鬃","尾"]

static func name_for(id: String, kind: String) -> String:
	var n := absi(id.hash())
	return COATS[n%COATS.size()]+MARKS[floori(float(n)/COATS.size())%MARKS.size()]+("马" if kind=="马车" else "驴")

# These are local-time care periods. The road service keeps its distance
# fixed throughout them, including when a road is closed.
static func duty(hour: float, moving: bool, stopped: bool) -> String:
	if moving: return "挽车"
	if hour>=20. or hour<5.: return "宿歇"
	if hour<5.5: return "饮水"
	if hour<6.: return "吃草料"
	if hour>=12. and hour<12.25: return "饮水"
	if hour>=12.25 and hour<13.: return "嚼草歇脚"
	if hour>=18. and hour<18.5: return "饮水"
	if hour>=18.5: return "卸轭吃草"
	return "随车歇脚" if stopped else "立等装卸"

static func driver_duty(hour: float, moving: bool, walking: bool, held: bool) -> String:
	if hour>=21. or hour<5.: return "夜宿"
	if hour<6.: return "收拾行装" if walking else "喂饮、备车"
	if hour>=12. and hour<13.: return "吃干粮歇晌" if walking else "先照料牲口，再歇晌吃饭"
	if hour>=18.: return "落脚吃饭" if walking else "解套喂饮，安顿车辆"
	if held: return "等路开通"
	if moving: return "步行赶路" if walking else "执缰赶车"
	return "歇脚" if walking else "查车交货"
