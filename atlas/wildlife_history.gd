extends RefCounted
## A town owns this dictionary. Scene actors contribute only transitions they perform.
const Field := preload("res://atlas/field_observations.gd")
const DEER := ["门外的角鹿", "门外的大鹿", "门外的小鹿", "林边的大鹿", "林边的小鹿"]
var entries := {}
var hour := -1

func deer_name(index: int) -> String:
	return str(DEER[index]) if index < DEER.size() else "%d号鹿" % (index+1)

func record(species: String, index: int, words: String) -> void:
	if hour < 0: return
	var key := "%s/%d" % [species,index]
	var page: Array = entries.get(key,[])
	for previous: Dictionary in page:
		if previous.hour == hour and previous.text == words: return
	page.append({"hour":hour, "text":words})
	if page.size() > 8: page.pop_front()
	entries[key] = page

func deer_change(i: int, deer: Dictionary, previous: String) -> void:
	var site := "门外草地" if deer.home.x>0. else "林缘"
	match deer.activity:
		"小跑跟群":
			record("鹿",i,"失去母鹿后，它竖着耳朵，小跑着追上前面的一只成年鹿。")
		"随群觅食":
			record("鹿",i,"它跟到成年鹿身旁，慢下来，在近处低头吃草。")
		"小跑寻母":
			record("鹿",i,"它从草丛中抬起头，小跑着去找母鹿。")
		"贴近母鹿":
			record("鹿",i,"它在母鹿跟前停下，仰起了头。")
		"低头嗅幼鹿":
			record("鹿",i,"幼鹿跟了上来。母鹿停下觅食，俯下头嗅它。")
		"躲狼奔逃":
			record("鹿",i,"狼靠到%s，这只鹿抬起颈子，蹬开后腿往外跑。" % site)
		"转身逃开":
			record("鹿",i,"有人走近%s。它刚才还卧着，四蹄一下撑直，才转身跑开。" % site if previous == "卧息反刍" else "人走近%s，它扭头跑开，把方才站的地方空了出来。" % site)
		"卧息反刍":
			record("鹿",i,"它在%s收起四条腿，肚腹贴近地面，脖子也放平了。" % site)
		"低头啃草", "抬头走动":
			if previous == "卧息反刍":
				record("鹿",i,"卧过一阵，它在%s重新立起来，蹄子又开始挪动。" % site)
			elif previous in ["躲狼奔逃","转身逃开","抬头警戒"]:
				record("鹿",i,"在%s停了一会儿，四只蹄子慢下来，头颈也放松了。" % site)

func wolf_change(i: int, wolf: Dictionary, previous: String, prey: int) -> void:
	match wolf.activity:
		"守在窝前":
			record("狼",i,"有人走近狼窝。它起身挡在窝前，竖耳朝脚步声传来的方向看。")
		"循迹搜寻":
			if prey >= 0: record("狼",i,"%s隐进树后。它放慢脚步，朝鹿最后露面的方向搜去。" % deer_name(prey))
		"从侧面包抄":
			if prey >= 0: record("狼",i,"同伴在后面紧追。它向侧面跑开，绕去拦%s。" % deer_name(prey))
		"追赶鹿群":
			if prey >= 0: record("狼",i,"它从林缘加快步子，追的是%s。" % deer_name(prey))
		"低头分食鹿肉":
			if prey >= 0: record("狼",i,"它在%s的%s一侧停住脚步，低头分食。" % [deer_name(prey), "前胸" if i==0 else "后腹"])
		"饱食歇息":
			record("狼",i,"吃过鹿肉，它回到窝口，前腿一曲，伏了下来。")
		"沿林缘巡行":
			if previous == "伏在窝边": record("狼",i,"它离开白天伏着的位置，沿窝外的林缘走了一段。")

func bird_change(i: int, bird: Dictionary, previous: String) -> void:
	var meadow := "西边草甸" if i < 6 else "东边草甸"
	var trunk := Vector3(-24,0,74) if i < 6 else Vector3(32,0,84)
	var twig := "枯树朝%s伸出的那根枝" % Field.compass(bird.perch-trunk)
	match bird.activity:
		"受惊飞起":
			record("草甸鸟",i,"有人走近%s，它拍翅折回，越过刚才落脚的草丛。" % meadow)
		"在枝上警戒":
			record("草甸鸟",i,"它落在%s上。草丛就在下面，它在枝头又等了一阵。" % twig)
		"觅食":
			if previous == "飞回草甸":
				record("草甸鸟",i,"脚步声远了，它才落回%s，低下头，接着在原来那片草里啄食。" % meadow)
			elif previous == "飞行":
				record("草甸鸟",i,"它飞下%s，落在%s，收拢了翅膀。" % [twig,meadow])
		"夜栖":
			record("草甸鸟",i,"天黑后，它在%s上收住两翼，脚一直搭在枝面。" % twig)
		"午歇":
			record("草甸鸟",i,"晌午的%s空了出来。它栖在%s上歇脚。" % [meadow,twig])
