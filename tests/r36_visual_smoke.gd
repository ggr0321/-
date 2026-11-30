extends SceneTree
func _initialize():
	call_deferred("run")
func run():
	var scene=load("res://scenes/main.tscn")
	assert(scene!=null)
	var host=scene.instantiate()
	root.add_child(host)
	await process_frame
	assert(host.r36_format_damage(52840)=="52,840")
	assert(host.r36_format_damage(1000000)=="1,000,000")
	assert(host.r36_format_damage(0)=="0")
	for k in ["P","R","N","B","Q","K"]:
		var t=host.tex["piece_"+k]
		assert(t!=null and t.get_size()==Vector2(64,72))
	for k in ["r36_cutin_BKQ","r36_icon_dice","r36_icon_chest","r36_icon_swords","r36_icon_settings"]:
		assert(host.tex.has(k) and host.tex[k]!=null)
	for i in range(8):
		assert(host.tex["r36_circle_"+str(i)]!=null)
		assert(host.tex["r36_star_"+str(i)]!=null)
	print("R36 UI textures and damage format smoke OK")
	host.queue_free()
	quit()
