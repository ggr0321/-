extends SceneTree
const Mythic=preload("res://scripts/mythic_data.gd")
const Battle=preload("res://scripts/battle.gd")
func _initialize():
	call_deferred("run")
func run():
	var host=load("res://scenes/main.tscn").instantiate()
	root.add_child(host)
	await process_frame
	assert(Mythic.RECIPES.size()==50)
	assert(host.r37_paths.size()==900)
	for key in Mythic.RECIPES:
		var rec=Mythic.RECIPES[key]
		for asc in [false,true]:
			var rank="asc" if asc else "myth"
			var id="r37_cutin_"+key+"_"+rank
			assert(host.r37_texture(id).get_size()==Vector2(384,300))
			for i in range(8):
				var fx="r37_fx_"+key+"_"+rank+"_"+str(i)
				assert(host.r37_paths.has(fx) and ResourceLoader.exists(host.r37_paths[fx]))
				if i==3: assert(host.r37_texture(fx).get_size()==Vector2(192,192))
			host.r37_choose_cutin([{"key":key,"ascended":asc,"color":rec.color,"skill":rec.skill}])
			assert(host.r37_cutin_key==key+"_"+rank)
	assert(host.r37_cache.size()<=64)
	var b=Battle.new()
	b.simulation_mode=true
	b.reset("demo")
	b.board.clear()
	b.edges.clear()
	var pos=Vector2i(1,1)
	var hero=b.unit("K",5,0)
	hero.myth="KPP"
	hero.hp=b.stats(hero).hp
	b.board[pos]=hero
	b.phase="battle"
	b.clock=20
	b.palace=b.palace_max*0.5
	b.battle_mana=100
	assert(b.skill(pos,hero,[],true))
	assert(b.cast_visuals.size()==1 and b.cast_visuals[0].targets.is_empty())
	assert(b.events.is_empty())
	print("R37 cut-in, FX keys, cache and support smoke OK")
	host.queue_free()
	quit()
