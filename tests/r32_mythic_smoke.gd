extends SceneTree
const Battle=preload("res://scripts/battle.gd")
const Mythic=preload("res://scripts/mythic_data.gd")
func _initialize():
	call_deferred("run")
func run():
	var scene=load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	assert(Mythic.RECIPES.size()==50)
	for key in Mythic.RECIPES:
		for prefix in ["mythic_","relic_"]:
			assert(scene.tex.has(prefix+key))
			assert(scene.tex[prefix+key].get_size()==Vector2(80,80))
			assert(scene.tex.has("fx_"+prefix+key))
			for kind in ["idle","walk","attack"]:
				for i in range(4): assert(scene.tex.has(prefix+key+"_"+kind+str(i)))
	for mode in ["nova","pierce","chain","freeze","ward","heal","dragon","gold"]:
		assert(scene.audio.has("r32_"+mode) and scene.audio["r32_"+mode]!=null)
		for i in range(8):
			assert(scene.tex.has("r32_cast_"+mode+"_"+str(i)))
			assert(scene.tex.has("r32_cast_"+mode+"_asc_"+str(i)))
	# Targetless successful healing must still emit a presentation record, without fake damage events.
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
	var mana=b.battle_mana
	assert(b.skill(pos,hero,[],true))
	assert(b.cast_visuals.size()==1 and b.cast_visuals[0].mode=="heal")
	assert(b.cast_visuals[0].target.is_empty() and b.events.is_empty())
	assert(b.battle_mana<mana and b.palace>b.palace_max*0.5)
	assert(not b.skill(pos,hero,[],true) and b.cast_visuals.size()==1)
	b.reset("demo")
	assert(b.cast_visuals.is_empty())
	print("R32 mythic art + cast visual smoke OK")
	quit()
