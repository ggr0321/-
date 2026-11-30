extends SceneTree
var host
var output: String

func _initialize():
	call_deferred("run")

func capture(filename):
	for i in range(3): await process_frame
	await RenderingServer.frame_post_draw
	var image=root.get_texture().get_image()
	assert(image != null and not image.is_empty())
	assert(image.save_png(output.path_join(filename+".png")) == OK)

func run():
	output=ProjectSettings.globalize_path("res://dist/screens")
	assert(DirAccess.make_dir_recursive_absolute(output) == OK)
	host=load("res://scenes/main.tscn").instantiate()
	host.muted=true
	root.add_child(host)
	await process_frame
	host.g.simulation_mode=true
	host.language="ko"
	await capture("01-menu")
	host.dispatch("codex",null)
	await capture("02-codex")
	host.dispatch("close",null)
	host.g.reset("campaign")
	host.screen="battle"
	host.g.expand(10)
	host.g.wave=15
	host.selected=host.g.board.keys()[0]
	await capture("03-board")
	host.selected=host.Battle.INVALID
	host.summon_reveal.show("BKQ",true,true,host.time-1)
	await capture("04-transcendence")
	host.summon_reveal.clear()
	host.g.wave=20
	assert(host.g.begin())
	host.paused=true
	for i in range(4): host.g.tick()
	host.field_zoom=0.68
	host.field_drop=190
	await capture("05-battle")
	host.queue_free()
	await process_frame
	await process_frame
	quit()
