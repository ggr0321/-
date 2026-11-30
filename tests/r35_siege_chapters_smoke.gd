extends SceneTree
const Battle=preload("res://scripts/battle.gd")
func _initialize():
	call_deferred("run")
func run():
	var b=Battle.new()
	b.simulation_mode=true
	b.reset("campaign")
	for w in range(1,101):
		b.wave=w
		assert(b.chapter_info().index==floori((w-1)/10.0)+1)
		var p=b.preview()
		assert(p.lanes.size()==3 and p.count>0)
		assert(p.boss==(floori(w/10.0)-1 if w%10==0 else -1))
		for lane in p.lanes:
			assert(lane.size()==2)
			for d in lane: assert(d.unlock<=w)
	assert(b.enemy_tactic({"id":"m05_5","role":"ghost","boss":false})=="infiltrator")
	assert(b.enemy_tactic({"id":"m00_3","role":"swarm","boss":false})=="explosive")
	b.reset("tutorial")
	assert(b.chapter_info().index==0 and b.limit==15)
	assert(b.enemy_tactic({"id":"m05_1","role":"ghost","boss":false})=="")
	print("R35 chapter and tactic smoke OK")
	quit()
