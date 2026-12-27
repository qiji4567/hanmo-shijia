extends RefCounted
## All coordinates here are metres in the building frame. The open front is +Z.
const Shutter=preload("res://atlas/guest_shutter.gd")
const KNEADING_BOARD_Y:=1.002
const GUEST_TABLE_Y:=.60
const GUEST_TABLE_SIZE:=Vector2(2.65,.51)

static func fixtures(site:Dictionary)->Dictionary:
	var w:float=site.size.x
	var d:float=site.size.y
	match site.id:
		"food": return {"oven":Vector2(-.29*w,-.15*d),"counter":Vector2(.22*w,d*.5-1.10),
			"knead":Vector2(-.25*w,.15*d),"basin":Vector2(.26*w,-.21*d)}
		"tea": return {"left_table":Vector2(-.27*w,.60),"right_table":Vector2(.27*w,.60),"jar":Vector2(.37*w,-d*.5+1.1)}
		"market": return {"left":Vector2(-.28*w,.6),"right":Vector2(.28*w,.6)}
		"workshop": return {"bench":Vector2(-.22*w,-.60),"timber":Vector2(.30*w,-.65)}
		"office": return {"desk":Vector2(0.,-d*.5+1.52)}
		"guesthouse": return {"desk":Vector2(.24*w,-.88),"bench":Vector2(-.29*w,.95),
			"shutter":Vector2(w*.5-Shutter.INSET,Shutter.Z),
			"opposite":Vector2(-w*.5+Shutter.INSET,Shutter.OTHER_Z)}
		"music": return {"zither":Vector2(-.5,-.165*d),"drum":Vector2(w*.21,-.17*d)}
		"guard": return {"drum":Vector2(-.31*w,-.4)}
		"school": return {"left":Vector2(-.24*w,.45),"right":Vector2(.24*w,.45)}
	return {}

static func world(site:Dictionary,local:Vector2)->Vector2:
	return Vector2(site.building)+local.rotated(-float(site.angle))

static func bench_slots(out:Array[Dictionary],center:Vector2,tag:String,offsets:Array,side:float=1.)->void:
	for offset:float in offsets:
		var target:=center+Vector2(offset,0.)
		out.append({"station":target+Vector2(0.,side*.78),"look":target,"tag":tag})

static func choose(site:Dictionary,job:Dictionary,taken:Array)->Dictionary:
	var f:=fixtures(site)
	var slots:Array[Dictionary]=[]
	var w:float=site.size.x
	var d:float=site.size.y
	var role:String=job.role
	if job.motion in ["patrol","carry"]:
		# An outdoor route starts on the street, clear of stationary staff.
		bench_slots(slots,Vector2(0,d*.5+1.35),"street",[-2.6,2.6,-1.35,1.35,-3.9,3.9])
	else:
		match site.id:
			"food":
				if role=="饼师" and job.stage<4:
					bench_slots(slots,f.knead,"knead",[.54,-.54],-1.)
				if (role=="庖人" and job.stage<=2) or (role=="酒家" and job.stage in [0,2,3]):
					bench_slots(slots,f.basin,"basin",[0],-1.)
					bench_slots(slots,f.basin,"basin",[0])
				if (role=="饼师" and job.stage==4) or (role=="庖人" and job.stage==3) or (role=="酒家" and job.stage==1):
					slots.append({"station":f.oven+Vector2(0,1.52),"look":f.oven,"tag":"oven"})
					slots.append({"station":f.oven+Vector2(-1.38,.65),"look":f.oven,"tag":"oven"})
					slots.append({"station":f.oven+Vector2(1.38,.65),"look":f.oven,"tag":"oven"})
				bench_slots(slots,f.counter,"counter",[0,-1.,1.],-1.)
				bench_slots(slots,f.knead,"knead",[-.54,.54])
			"tea":
				for table in [f.left_table,f.right_table]:
					# The stools are in front of the tea table. Serve from behind.
					bench_slots(slots,table,"tea",[-.54,.54],-1.)
				slots.append({"station":f.jar+Vector2(0,.86),"look":f.jar,"tag":"jar"})
			"guesthouse":
				if role in ["账房","掌柜"]: bench_slots(slots,f.desk,"desk",[-.61,.61])
				if role=="洒扫人" and job.stage==0:
					slots.append({"station":f.shutter-Vector2.RIGHT*Shutter.STANCE,"look":f.shutter,"tag":"shutter"})
					slots.append({"station":f.opposite+Vector2.RIGHT*Shutter.STANCE,"look":f.opposite,"tag":"shutter","opposite":true})
				if role=="洒扫人" and job.stage==1:
					# The inbound stroke must clear the tables and door posts.
					bench_slots(slots,Vector2(.0,d*.5-.86),"hall",[.0,1.92,-1.92],-1.)
				if role in ["洒扫人","值房人"]:
					bench_slots(slots,f.bench,"bench",[-.71,.71])
					bench_slots(slots,f.bench-Vector2(.0,1.75),"bench",[-.71,.71])
				bench_slots(slots,Vector2(0,d*.5-.52),"reception",[-1.25,1.25,0,-3.,3.],-1.)
				bench_slots(slots,f.desk,"desk",[-.61,.61],-1.)
			"market","school":
				for table in [f.left,f.right]:
					bench_slots(slots,table,"counter",[0,-1.,1.],-1. if site.id=="market" else 1.)
			"workshop","office":
				var bench:Vector2=f.desk if site.id=="office" else f.bench
				bench_slots(slots,bench,"desk",[0,-1.12,1.12],-1.)
				bench_slots(slots,bench,"desk",[0,-1.12,1.12])
			"music":
				if role=="鼓师": bench_slots(slots,f.drum,"drum",[0])
				bench_slots(slots,f.zither,"zither",[-.58,.58],-1.)
				bench_slots(slots,f.drum,"drum",[0],-1.)
	for row in 4:
		bench_slots(slots,Vector2(0,d*.5+1.4+row*1.25),"frontage",[-.43*w,.43*w,-.30*w,.30*w,-1.2,1.2,0])
	for spot:Dictionary in slots:
		var p:Vector2=world(site,spot.station)
		var clear:=true
		for other:Vector2 in taken:
			if other.distance_squared_to(p)<.90*.90:
				clear=false
				break
		if clear:
			var look:=world(site,spot.look)
			var arrival:=PackedVector2Array([site.entrance])
			if spot.station.y < d*.5:
				var aisle:=0.
				if site.id=="office" and spot.station.y<f.desk.y: aisle=-w*.30
				elif spot.tag=="shutter": aisle=spot.station.x
				elif spot.tag=="oven" and spot.station.x<f.oven.x-1.: aisle=spot.station.x
				if aisle!=0.: arrival.append(world(site,Vector2(aisle,d*.5+.6)))
				arrival.append(world(site,Vector2(aisle,spot.station.y)))
			arrival.append(p)
			return {"position":p,"facing":p.direction_to(look),"look":look,"arrival":arrival,
				"fixture":spot.tag,"opposite":spot.get("opposite",false)}
	return {}
