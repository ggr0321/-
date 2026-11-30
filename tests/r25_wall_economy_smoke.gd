extends SceneTree
const Battle=preload("res://scripts/battle.gd")
func _initialize():
	call_deferred("run")
func run():
	var b=Battle.new()
	b.simulation_mode=true
	b.reset("demo")
	var base=b.income()
	assert(base.count>0 and base.wall_gold==0 and base.wall_mana==0)
	var prev=b.income(0)
	assert(prev.gold>base.gold and b.walls[0].lv==1)
	var gold_before=b.gold
	assert(b.wall_upgrade(0))
	assert(b.gold==gold_before-35 and b.walls[0].lv==2)
	assert(b.income()==prev)
	assert(b.wall_upgrade(1))
	assert(b.wall_economy().steps==2 and b.wall_economy().mana==1)
	assert(b.income().mana>=base.mana+1)
	assert(b.income().count==base.count)
	assert(b.current_synergy_rows().any(func(row): return row.name=="왕국 기반 시설"))
	var with_walls=b.income()
	b.walls[0].hp=0
	assert(b.income()==with_walls)
	assert(b.repair(0) and b.income()==with_walls)
	var saved_edges=b.edges.duplicate(true)
	b.edges.clear()
	assert(b.income().gold==0 and b.income().mana==0)
	b.edges=saved_edges
	b.gold=100000
	for side in range(3):
		while b.walls[side].lv<6:
			assert(b.wall_upgrade(side))
	var capped=b.income()
	assert(b.wall_economy().steps==15 and is_equal_approx(b.wall_economy().rate,0.6))
	assert(b.wall_economy().gold==45 and b.wall_economy().mana==7)
	assert(b.wall_upgrade(0) and b.income()==capped)
	assert(b.income(1)==capped)
	gold_before=b.gold
	assert(b.begin())
	assert(b.gold==gold_before+capped.gold)
	assert(b.battle_mana_max==capped.mana)
	assert(b.last_income==capped)
	assert(not b.wall_upgrade(0))
	b.reset("demo")
	assert(b.wall_economy().steps==0 and b.income().wall_gold==0)
	print("R25 wall economy smoke OK")
	quit()
