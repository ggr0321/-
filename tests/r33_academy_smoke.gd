extends SceneTree
const Battle=preload("res://scripts/battle.gd")
const Locale=preload("res://scripts/r33_locale.gd")
func _initialize():
	call_deferred("run")
func run():
	var b=Battle.new()
	b.simulation_mode=true
	b.difficulty=2
	var before=b.legacy.duplicate(true)
	b.reset("tutorial")
	assert(b.training and b.mode=="demo" and b.limit==15 and b.difficulty==0)
	assert(b.training_gate()=="" and b.mythic_count()==0)
	b.wave=5
	b.expand(b.desired_size(5))
	assert(b.training_gate()=="mythic" and not b.begin())
	var pos=b.claim_training_lesson()
	assert(pos!=Battle.INVALID and b.board[pos].myth==Battle.TRAINING_RECIPE)
	assert(not b.armed(b.board[pos]) and b.weapons.is_empty())
	assert(b.population().used<=b.population().cap and not b.can_store(pos))
	assert(b.claim_training_lesson()==Battle.INVALID)
	assert(b.begin() and b.battle_mana_max>=30)
	assert(b.board[pos].next_ultimate==1)
	# Fast-forward only the lesson state; not a gameplay or balance validation.
	b.phase="prep"
	b.wave=10
	b.expand(b.desired_size(10))
	assert(b.training_gate()=="ascension" and not b.begin())
	pos=b.claim_training_lesson()
	assert(pos!=Battle.INVALID and b.armed(b.board[pos]))
	assert(b.weapons.has(Battle.TRAINING_RECIPE) and not b.disable_ascension())
	b.legacy.mythics.append("BKQ")
	b.reset("campaign")
	assert(not b.training and b.limit==100 and b.difficulty==2 and b.wave==1)
	assert(b.weapons.is_empty() and b.mythic_count()==0 and b.legacy==before)
	assert(Locale.translate("골드")=="Gold")
	var scene=load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	scene.g.simulation_mode=true
	scene.settings_path="user://r33_academy_smoke_temp.cfg"
	scene.training_completed=false
	scene.dispatch("new","campaign")
	assert(scene.screen=="menu")
	scene.dispatch("settings",null)
	assert(scene.modal=="settings")
	scene.dispatch("language_pick","en")
	scene.master_volume=50
	scene.music_volume=0
	scene.sfx_volume=20
	scene.apply_audio()
	assert(not scene.music.playing)
	assert(scene.save_settings())
	scene.language="ko"
	scene.master_volume=100
	scene.load_settings()
	assert(scene.language=="en" and scene.master_volume==50 and scene.music_volume==0 and scene.sfx_volume==20)
	scene.dispatch("tutorial_start",null)
	assert(scene.g.training and scene.modal=="training_intro")
	scene.g.phase="won"
	assert(not scene.record_training_completion())
	scene.g.training_mythic_claimed=true
	scene.g.training_ascension_claimed=true
	assert(scene.record_training_completion())
	scene.dispatch("new","campaign")
	assert(scene.g.limit==100 and not scene.g.training and scene.g.mythic_count()==0)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(scene.settings_path))
	print("R33 academy/settings state smoke OK; live gameplay still requires QA")
	quit()
