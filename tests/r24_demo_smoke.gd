extends SceneTree
const Battle=preload("res://scripts/battle.gd")
const Mythic=preload("res://scripts/mythic_data.gd")
func _initialize():
	call_deferred("run")
func run():
	var b=Battle.new()
	b.simulation_mode=true
	b.reset("demo")
	assert(b.limit==15)
	for diff in range(5):
		b.difficulty=diff
		for w in range(1,16):
			b.wave=w
			var v=b.preview()
			assert(v.count>=3 and v.count<=2000)
			if w%5==0: assert(v.boss>=0 and v.midbosses.size()==2)
			else: assert(v.boss==-1)
	assert(b.desired_size(1)==3 and b.desired_size(3)==5 and b.desired_size(6)==8 and b.desired_size(9)==10 and b.desired_size(12)==10)
	b.difficulty=1
	b.reset("demo")
	for key in Mythic.RECIPES:
		var u=b.unit(Mythic.RECIPES[key].base,5,0)
		u.myth=key
		assert(b.mythic_ultimate_role(u)!="일반")
		assert(b.skill_cost(u,true)<=8)
		b.weapons=[key]
		b.ascended_id=u.hero_id
		assert(b.skill_cost(u,true)<=9)
	b.reset("demo")
	# Healing: no target needed, full health does not spend mana.
	var pos=Vector2i(0,1)
	var healer=b.unit("B",5,1)
	healer.myth="BPP"
	b.board[pos]=healer
	healer.hp=b.stats(healer).hp
	b.phase="battle"
	b.clock=8
	b.battle_mana=50
	var mana_before=b.battle_mana
	assert(not b.skill(pos,healer,[],true))
	assert(b.battle_mana==mana_before and healer.next_ultimate==8)
	b.palace-=60
	var hp_before=b.palace
	assert(b.skill(pos,healer,[],true))
	assert(b.palace>hp_before and b.battle_mana<mana_before)
	# Full board may still summon to reserve, but deployment remains prohibited.
	b.reset("demo")
	for y in range(b.n):
		for x in range(b.n):
			var a=Vector2i(x,y)
			if not b.board.has(a): b.board[a]=b.unit("P",1,0)
	var idx=b.random_summon()
	assert(idx>=0 and not b.deploy(idx,Vector2i(0,0)))
	assert(b.reserve.size()==1)
	print("R24 demo smoke OK")
	quit()
