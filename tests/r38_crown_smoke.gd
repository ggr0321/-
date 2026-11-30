extends SceneTree

const Battle = preload("res://scripts/battle.gd")

func _initialize():
	call_deferred("run")

# Pick a seed for the existing production draw path, without changing its odds.
func seed_for(grade: String) -> int:
	var rng = RandomNumberGenerator.new()
	for candidate in range(200000):
		rng.seed = candidate
		if Battle.summon_grade(rng.randi_range(1,10000)) == grade:
			return candidate
	return -1

func run():
	var scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	scene.g.simulation_mode = true
	var catalog_count := 0
	for group in scene.g.catalog.values():
		for entry in group:
			catalog_count += 1
			var key = "enemy_" + entry.id
			for frame in range(4):
				var tex = scene.tex[key+"_walk"+str(frame)]
				assert(tex != null and tex.resource_path.begins_with("res://assets/r38/enemies/"))
			assert(scene.tex[key] == scene.tex[key+"_walk0"])
	assert(catalog_count == 80)
	assert(scene.tex.ui_menu_art.resource_path.begins_with("res://assets/r38/"))
	for kind in ["panel","button","hover","primary","summon","disabled","mythic","selected","danger"]:
		assert(scene.native_ui.pixel_style(kind).texture == scene.tex["r18_ui_"+kind])
	scene.dispatch("codex",null)
	assert(scene.modal == "codex")
	await process_frame
	scene.dispatch("mythics",null)
	assert(scene.modal == "mythics" and scene.codex_page == 0)
	scene.dispatch("close",null)
	scene.screen = "battle"
	for grade in ["normal","mythic","transcendent"]:
		scene.g.reset("campaign")
		scene.action = "select"
		scene.g.gold = Battle.SUMMON_COST
		var seed_value = seed_for(grade)
		assert(seed_value >= 0)
		scene.g.rng.seed = seed_value
		scene.dispatch("summon_random",null)
		assert(scene.g.reserve.size() == 1 and scene.g.gold == 0)
		var reveal = scene.summon_reveal
		var rare = grade != "normal"
		assert(reveal.active(scene.time) == rare)
		if rare:
			assert(reveal.recipe == scene.g.reserve[0].full.myth)
			assert(reveal.ascended == (grade == "transcendent"))
			assert(not reveal.lesson and not reveal.active(scene.time+reveal.DURATION))
			assert(scene.r37_texture("r37_cutin_"+reveal.recipe+("_asc" if reveal.ascended else "_myth")) != null)
			scene.reduced_fx = grade == "mythic"
			scene.time += 0.8
			await process_frame
		var saved = scene.g.export_run()
		var restored = Battle.new()
		restored.simulation_mode = true
		assert(restored.import_run(saved))
		assert(restored.reserve == scene.g.reserve and restored.gold == 0)
		scene.action = "select"
		scene.dispatch("summon_random",null)
		assert(scene.g.reserve.size() == 1 and scene.g.gold == 0)
	scene.g.reset("tutorial")
	scene.summon_reveal.clear()
	for wave in [5,10]:
		scene.g.wave = wave
		scene.g.expand(scene.g.desired_size(wave))
		scene.dispatch("training_claim",null)
		assert(scene.summon_reveal.recipe == Battle.TRAINING_RECIPE)
		assert(scene.summon_reveal.lesson and scene.summon_reveal.ascended == (wave == 10))
		assert(scene.summon_reveal.active(scene.time))
		scene.time += 0.7
		await process_frame
	print("R38 verified: 80 enemy identities, 320 poses, shared UI, paid summons, save roundtrip and academy reveals")
	scene.queue_free()
	quit()
