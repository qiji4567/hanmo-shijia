extends SceneTree
const Poultry = preload("res://atlas/village_poultry.gd")
const Field = preload("res://atlas/field_observations.gd")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var state:={}
	var yard:=Poultry.new()
	root.add_child(yard)
	yard.position=Vector3(9,.7,-32)
	yard.build(state,190,10)
	assert(Poultry.valid_state(state,10))
	var subjects:=yard.subjects("柳溪村","何家屋侧")
	assert(subjects.size()==7 and subjects[0].role=="公鸡" and subjects[1].role=="母鸡")
	assert(subjects[4].role=="雏鸡" and subjects[4].dam==1 and subjects[4].sire==0)
	var hen_point:=Field.position_of(subjects[1])
	assert(hen_point.distance_to(yard.global_position)<4.)
	for i in range(4,7):
		assert(Field.position_of(subjects[i]).distance_to(hen_point)<.7)
	var start:=float(yard.actors[0].get_node("Left").rotation.z)
	for i in 20: yard.present(1./30.,10.,10.)
	assert(absf(float(yard.actors[0].get_node("Left").rotation.z)-start)>.01)
	yard.present(0.,20.,20.)
	assert("栖木" in yard.activities[0] and "母鸡翅下" in yard.activities[4])
	assert(yard.actors[0].position.y>.4 and yard.actors[4].position.y<.1)
	var no_rooster:=state.duplicate(true)
	no_rooster.birds[0].died=0
	Poultry.advance(no_rooster,39)
	assert(no_rooster.birds.size()==7 and no_rooster.clutch.laid.is_empty())
	var single_sex:=Poultry.new()
	root.add_child(single_sex)
	single_sex.build(no_rooster,190,39*24+12)
	for day in range(39,43):
		single_sex.present(0.,day*24.+12.,12.)
		if single_sex.household_eggs.get_child_count()>0: break
	assert(single_sex.household_eggs.get_child_count()>0 and no_rooster.clutch.laid.is_empty())
	single_sex.present(0.,no_rooster.day*24.+17.,17.)
	assert(single_sex.household_eggs.get_child_count()==0)
	single_sex.free()
	yard.present(0.,24.+9.,9.)
	assert(state.clutch.laid==[1] and state.clutch.dam==2 and state.clutch.sire==0)
	assert(yard.shell_group.get_child_count()==1 and "产蛋" in yard.activities[2])
	yard.present(0.,5*24.+12.,12.)
	assert(state.clutch.set_day==5 and state.clutch.laid.size()==5)
	assert(yard.shell_group.get_child_count()==5 and "抱卵" in yard.activities[2])
	var stepped:=bytes_to_var(var_to_bytes(state)) as Dictionary
	for day in range(6,26):
		Poultry.advance(stepped,day)
		assert(stepped.birds.size()==7 and Poultry.valid_state(stepped,day*24))
	yard.present(0.,25*24.+12.,12.)
	assert(stepped==state)
	yard.present(0.,26*24.+12.,12.)
	assert(state.birds.size()==12 and yard.shell_group.get_child_count()==0)
	var newborns:=yard.subjects("柳溪村","何家屋侧")
	assert(newborns[7].age_days==0 and newborns[7].sire==0 and newborns[7].dam==2)
	assert("跟着" in newborns[7].activity and newborns[7].id=="柳溪村/家鸡/7")
	Poultry.advance(stepped,26)
	assert(stepped==state)
	var bad:=state.duplicate(true)
	bad.birds[7].sire=7
	assert(not Poultry.valid_state(bad,26*24))
	assert(not Poultry.valid_state(state,25*24))
	yard.present(0.,55*24.+12.,12.)
	assert(yard.actors.size()==Poultry.CAPACITY)
	assert(yard.subjects("柳溪村","何家屋侧")[4].role=="童鸡")
	yard.present(0.,190*24.+12.,12.)
	var grown:=yard.subjects("柳溪村","何家屋侧")[7]
	assert(grown.role in ["公鸡","母鸡"] and grown.id==newborns[7].id)
	for day in range(27,2801):
		Poultry.advance(stepped,day)
		assert(Poultry.valid_state(stepped,day*24))
	yard.present(0.,2800*24.+12.,12.)
	assert(stepped==state and state.birds[0].died>=0 and not yard.actors.has(0))
	yard.free()
	print("PASS poultry growth, egg laying, brooding, fertile hatching, chick care, roosting, aging, identity, validation and calendar catch-up")
	quit()
