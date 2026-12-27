extends SceneTree
const Speech=preload("res://atlas/resident_speech.gd")
const Folk=preload("res://atlas/townsfolk.gd")

func _initialize():
	var seq=Speech.new()
	seq.prepare("慢，乌衣啊发。",5)
	assert(seq.symbols.size()>860)
	assert(seq.poses[1]==Vector3.ZERO and seq.poses[2].x>.38)
	assert(seq.poses[6].y>.9 and seq.poses[9].y<-.6)
	assert(seq.poses[12].x>.37 and seq.poses[14].z>.9)
	assert(seq.times[4]-seq.times[3]>.13 and seq.times[17]-seq.times[16]>.24)
	assert(seq.sample(-.01)==Vector3.ZERO and seq.sample(seq.duration)==Vector3.ZERO)
	var variants:={}
	var peak:=.0
	for voice in Folk.VOICES.size():
		for line in [Folk.VOICES[voice][1],"白米饭，八碗。收换布巾！","嗯…唔，呀。","已办了13批","𠮷"]:
			seq.prepare(line,voice)
			var previous=Vector3.ZERO
			for i in range(1,ceili(seq.duration*120.)+1):
				var now=seq.sample(i/120.)
				assert(now.is_finite() and now.x>=.0 and now.x<=.6 and absf(now.y)<=1. and now.z<=1.)
				peak=maxf(peak,now.distance_to(previous))
				previous=now
			for j in seq.times.size():
				assert(seq.sample(seq.times[j]).distance_to(seq.poses[j])<.0001)
			if line==Folk.VOICES[voice][1]:variants[hash(seq.poses)]=true
	assert(variants.size()==Folk.VOICES.size() and peak<.5)
	print("Characters ",seq.symbols.size()-10," greetings ",variants.size()," sample delta at 120 Hz ",peak)
	print("PASS lip closures, rounded and spread vowels, dental contact, punctuation and silent endpoints")
	quit()
