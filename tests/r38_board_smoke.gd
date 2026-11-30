extends SceneTree
const Battle=preload("res://scripts/battle.gd")
func _initialize():
	call_deferred("run")

func pointer_button(pos, pressed):
	var event=InputEventMouseButton.new()
	event.position=pos
	event.global_position=pos
	event.button_index=MOUSE_BUTTON_LEFT
	event.pressed=pressed
	return event

func run():
	var host=load("res://scenes/main.tscn").instantiate()
	root.add_child(host)
	await process_frame
	var b=host.g
	b.simulation_mode=true
	for mode in ["campaign","endless","tutorial"]:
		b.reset(mode)
		for wave in range(1,120):
			b.expand(b.desired_size(wave))
			assert(b.n<=10)
		assert(b.n==10)
		b.expand(16)
		assert(b.n==10)
	for size in [12,16]:
		b.reset("campaign")
		b.n=size
		b.board.clear()
		b.edges.clear()
		var corner=Vector2i(size-1,size-1)
		b.board[corner]=b.unit("P",2,0)
		b.board[corner+Vector2i.LEFT]=b.unit("P",2,0)
		assert(b.add_link(corner,corner+Vector2i.LEFT))
		var saved=b.export_run()
		assert(b.import_run(saved) and b.n==size and b.edges.size()==1 and b.board.has(corner))
		b.expand(b.desired_size(100))
		assert(b.n==size and b.board.size()==2)
	b.reset("campaign")
	b.expand(5)
	b.board.clear()
	b.edges.clear()
	b.tiles.clear()
	var a=Vector2i(1,2)
	var c=Vector2i(2,2)
	b.board[a]=b.unit("P",1,0)
	b.board[c]=b.unit("P",1,0)
	b.board[a+Vector2i.UP]=b.unit("B",1,0)
	b.board[a+Vector2i.DOWN]=b.unit("N",1,0)
	assert(b.legal_link(a,c) and b.legal_link(c,a) and b.legal_link(a,a+Vector2i.UP))
	assert(not b.legal_link(a,a+Vector2i.DOWN))
	var pop=b.population()
	assert(b.add_link(a,c))
	assert(b.population().cap==pop.cap+8)
	assert(b.add_link(a,a+Vector2i.UP))
	assert(b.population().cap==pop.cap+8)
	b.gold=999
	b.mana=100
	b.tiles[a]="gold"
	var before=b.income()
	var preview=b.income(-1,a)
	assert(b.board[a].lv==1 and b.upgrade(a))
	assert(b.income()==preview and preview.gold>before.gold)
	for tile in b.progression.tiles:
		assert(host.tex["terrain_"+tile.id].get_size()==Vector2(96,96))
	assert(not b.legacy.mythics.has("BKQ") and host.recipe_conditions("BKQ")=="???")
	b.legacy.mythics.append("BKQ")
	var info=host.recipe_conditions("BKQ")
	assert("Lv.3" in info and "10 M" in info and "비숍" in info and "퀸" in info and "킹" in info)
	b.edges.clear()
	host.screen="battle"
	host.modal=""
	host.action="select"
	var moving=b.board[a].hero_id
	var swapped=b.board[c].hero_id
	var moves=b.moves_used
	host._unhandled_input(pointer_button(host.cell(a),true))
	var motion=InputEventMouseMotion.new()
	motion.position=host.cell(c)
	host._input(motion)
	assert(host.dragging_piece and host.drag_target==c)
	host._input(pointer_button(host.cell(c),false))
	assert(b.board[a].hero_id==swapped and b.board[c].hero_id==moving and b.moves_used==moves+1)
	var empty=Vector2i(3,2)
	host._unhandled_input(pointer_button(host.cell(c),true))
	host._input(pointer_button(host.cell(empty),false))
	assert(b.board[empty].hero_id==moving and not b.board.has(c))
	host._unhandled_input(pointer_button(host.cell(empty),true))
	host._input(pointer_button(Vector2(-10,-10),false))
	assert(b.board[empty].hero_id==moving and not host.dragging_piece)
	b.moves_used=0
	assert(b.add_link(a,a+Vector2i.UP))
	host.request_board_move(a,c)
	assert(host.modal=="plan" and b.board.has(a) and not b.board.has(c) and b.moves_used==0)
	host.dispatch("close",null)
	assert(b.edges.size()==1)
	assert(b.begin())
	host.request_board_move(a,c)
	assert(b.board.has(a) and b.moves_used==0)
	print("R38 board OK: fresh/legacy boards, economy previews, six icons, secret recipes, pawn links/capacity, drag/swap/cancel")
	host.queue_free()
	quit()
