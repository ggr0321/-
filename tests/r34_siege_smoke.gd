extends SceneTree
const Battle=preload("res://scripts/battle.gd")
func _initialize():
	call_deferred("run")
func run():
	var b=Battle.new()
	b.simulation_mode=true
	b.reset("campaign")
	var grades={"normal":0,"mythic":0,"transcendent":0}
	for i in range(1,10001): grades[Battle.summon_grade(i)]+=1
	assert(grades=={"normal":9949,"mythic":50,"transcendent":1})
	var pos=Vector2i(0,1)
	b.assign(pos,2)
	assert(b.board[pos].side==2 and b.board[pos].manual_side)
	var prod=Vector2i(1,1)
	var before=b.income().gold
	b.raid_production(0,0.5,1000)
	assert(b.board[prod].production_damage>0 and b.income().gold<before)
	assert(b.repair_production(prod) and b.board[prod].production_damage==0.0)
	b.raid_production(0,0.5,50)
	var checkpoint=bytes_to_var(var_to_bytes(b.export_run()))
	var c=Battle.new()
	c.simulation_mode=true
	assert(c.import_run(checkpoint))
	assert(c.board==b.board and c.edges==b.edges and c.rng.state==b.rng.state)
	assert(c.begin())
	c.tick()
	var mid=bytes_to_var(var_to_bytes(c.export_run()))
	var d=Battle.new()
	d.simulation_mode=true
	assert(d.import_run(mid) and d.phase=="battle" and d.clock==c.clock)
	assert(d.pending==c.pending and d.enemies==c.enemies)
	c.tick()
	d.tick()
	assert(d.board==c.board and d.gold==c.gold and d.enemies==c.enemies)
	var bad=mid.duplicate(true)
	bad.version=999
	assert(not d.import_run(bad))
	print("R34 siege/summon/save smoke OK")
	quit()
