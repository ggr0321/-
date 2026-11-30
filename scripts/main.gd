extends Node2D

const Battle = preload("res://scripts/battle.gd")
const R37Mythic = preload("res://scripts/mythic_data.gd")
const W = 1600
const H = 900
const GOLD = Color("f1cc72")
const NAVY = Color("151d2a")
const BLUE = Color("92d7ff")
const GREEN = Color("a4e7a7")
const MUTED = Color("b3c2da")
const RED = Color("ef8294")
const IVORY = Color("fff9ec")
var g = Battle.new()
var font = SystemFont.new()
var title_font = SystemFont.new()
var r36_damage_font = SystemFont.new()
var r36_cutin_until=0.0
var r36_cutin_ascended=false
var r36_cutin_name=""
var r37_cutin_key=""
var r37_cutin_color=Color.WHITE
var r37_cutin_hero=""
var r37_cutin_seen={}
var r37_paths={}
var r37_cache={}
var r37_cache_order: Array[String]=[]
const R37_CACHE_LIMIT=64
var tex = {}
var hits = []
var screen = "menu"
var modal = ""
var pending_plan = {}
var hint_cache={}
var hint_stamp=""
var tutorial_step=0
var tutorial_steps=[]
var tutorial_active=false

var selected = Vector2i(-1,-1)
var action = "select"
var buy_type = ""
var reserve_index = -1
var fusion = []
var selected_enemy = -1
var codex_page = 0
var wave_page = 0
var report_sort = "damage"
var seed_input: LineEdit
var reserve_page = 0
var active_synergy_page = 0
const SummonReveal = preload("res://scripts/summon_reveal.gd")
var summon_reveal = SummonReveal.new()
var reveal_until = 0.0
var wave_reward_until = 0.0
var wave_reward_text = ""
var reveal_type = ""
var reveal_rank = ""
var reveal_recipe = ""
var reveal_name = ""
var run_saved=false
var save_status=""
var save_clock=0.0
var pending_new=null
const RUN_PATH="user://chess_infinity_run_r34.dat"
var growth_recipe_index = 0
var drag_origin = Battle.INVALID
var drag_start = Vector2.ZERO
var dragging_piece = false
var drag_target = Battle.INVALID
var growth_until = 0.0
var growth_pos = Battle.INVALID
var growth_kind = "merge"
var growth_label = ""
var reduced_fx = false
# R35 geometry-based camera: UI stays fixed and hit boxes use the same projected coordinates.
var field_zoom=1.0
var field_drop=0.0
var field_view="prep"

func camera_target():
	if screen!="battle" or g.phase!="battle": return Vector2(1.0,0.0)
	if g.breached.has(true): return Vector2(0.95,75.0)
	return Vector2(0.68,190.0)

func update_field_camera(delta):
	var goal=camera_target()
	field_view="prep" if screen!="battle" or g.phase!="battle" else ("breach" if g.breached.has(true) else "siege")
	var weight=1.0 if reduced_fx else 1.0-exp(-delta*7.0)
	field_zoom=lerpf(field_zoom,goal.x,weight)
	field_drop=lerpf(field_drop,goal.y,weight)


func growth_flash(pos,kind,label):
	growth_pos=pos
	growth_kind=kind
	growth_label=label
	growth_until=time+0.85

func reward_modal_pending():
	if not g.evolution_choices.is_empty(): return "evolution"
	if not g.run_reward_choices.is_empty(): return "run_reward"
	return ""

var speed = 1.0
var paused = false
var elapsed = 0.0
var time = 0.0
var muted = false
var language="ko"
var master_volume=100
var music_volume=60
var sfx_volume=80
var training_completed=false
var training_prompt_wave=-1
var settings_path="user://chess_infinity_settings_v1.cfg"
const Localize=preload("res://scripts/r33_locale.gd")

func loc(ko,en):
	return en if language=="en" else ko

func localize(value):
	return Localize.translate(str(value)) if language=="en" else str(value)

func load_settings():
	var cfg=ConfigFile.new()
	if cfg.load(settings_path)!=OK: return
	var lang=str(cfg.get_value("settings","language","ko"))
	language=lang if lang in ["ko","en"] else "ko"
	master_volume=clampi(int(cfg.get_value("audio","master",100)),0,100)
	music_volume=clampi(int(cfg.get_value("audio","music",60)),0,100)
	sfx_volume=clampi(int(cfg.get_value("audio","sfx",80)),0,100)
	muted=bool(cfg.get_value("audio","muted",false))
	reduced_fx=bool(cfg.get_value("settings","reduced_fx",false))
	training_completed=bool(cfg.get_value("progress","tutorial_completed",false))

func save_settings():
	var cfg=ConfigFile.new()
	cfg.set_value("settings","language",language)
	cfg.set_value("settings","reduced_fx",reduced_fx)
	cfg.set_value("audio","master",master_volume)
	cfg.set_value("audio","music",music_volume)
	cfg.set_value("audio","sfx",sfx_volume)
	cfg.set_value("audio","muted",muted)
	cfg.set_value("progress","tutorial_completed",training_completed)
	return cfg.save(settings_path)==OK

func apply_audio():
	var master=0.0 if muted else master_volume/100.0
	music.volume_db=-20.0+linear_to_db(maxf(0.0001,master*music_volume/100.0))
	sfx.volume_db=-15.0+linear_to_db(maxf(0.0001,master*sfx_volume/100.0))
	if DisplayServer.get_name()=="headless" or master==0 or music_volume==0: music.stop()
	elif music.stream!=null and not music.playing: music.play()
	if master==0 or sfx_volume==0: sfx.stop()

func record_training_completion():
	if not (g.training and g.phase=="won" and g.training_mythic_claimed and g.training_ascension_claimed): return false
	training_completed=true
	return save_settings()

func training_hint():
	if g.wave<=1: return loc("40G 소환 → 빈 칸에 배치 → 전투 시작","Summon for 40G, deploy, then start battle.")
	if g.wave<=2: return loc("폰 체인으로 골드·인구, 비숍 체인으로 마나 확보","Link pawns for gold/population and bishops for mana.")
	if g.wave==3: return loc("기물 선택 → ↑ 북 / ← 서 / → 동 · 세 전선을 지키세요.","Select a unit → ↑ N / ← W / → E. Defend all three fronts.")
	if g.wave<=4: return loc("3합성·진화 · 성벽 돌파 시 생산 시설 피격에 주의","Merge and evolve. Breaches can damage production facilities.")
	if g.wave<=9: return loc("신화 체험: 마나를 공급하면 천상의 심판을 발동합니다.","Mythic lesson: supply mana for Celestial Judgment.")
	if g.wave<=14: return loc("초월 체험: 전용무기로 강화된 궁극기를 확인하세요.","Transcendence lesson: witness the enhanced ultimate.")
	return loc("최종 시험 · 승리하면 100웨이브 정규 원정 개방","Final trial: win to unlock the 100-wave campaign.")

var native_ui
var ui_scope = ""
var ui_capture = false
var sfx = AudioStreamPlayer.new()
var music = AudioStreamPlayer.new()
var music_res = preload("res://assets/audio/kingdom.wav")
var audio = {}

func _ready():
	get_window().title = "CHESS INFINITY · CROWN OF THE RIFT R38"
	texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	native_ui=$UILayer/RoyalUI
	native_ui.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	native_ui.host=self
	tutorial_steps=JSON.parse_string(FileAccess.get_file_as_string("res://assets/tutorial.json"))
	font.font_names = PackedStringArray(["Malgun Gothic","맑은 고딕","Noto Sans CJK KR","NanumGothic","Arial"])
	font.font_weight = 600
	title_font.font_names = PackedStringArray(["Malgun Gothic","DejaVu Sans","Arial"])
	title_font.font_weight = 700
	r36_damage_font.font_names=PackedStringArray(["Arial","DejaVu Sans","Liberation Sans"])
	r36_damage_font.font_weight=900
	r36_damage_font.font_italic=true
	add_child(sfx)
	add_child(music)
	music.stream=music_res
	music.finished.connect(func():
		if not muted and master_volume>0 and music_volume>0: music.play())
	load_settings()
	run_saved=not read_run().is_empty()
	if not run_saved and (FileAccess.file_exists(RUN_PATH) or FileAccess.file_exists(RUN_PATH+".bak")): save_status=loc("저장 파일을 읽을 수 없습니다.","Unable to read saved expedition.")
	apply_audio()
	for id in ["start","hit","cast","awaken","slot","win","lose","boss"]:
		audio[id]=load("res://assets/audio/"+id+".wav")
	for i in range(12):
		audio["joint_"+str(i)]=load("res://assets/audio/joint_"+str(i)+".wav")
	for mode in ["nova","pierce","chain","freeze","ward","heal","dragon","gold"]:
		audio["r32_"+mode]=load("res://assets/audio/r32_"+mode+".wav")
	var manifest=JSON.parse_string(FileAccess.get_file_as_string("res://assets/texture_manifest.json"))
	for id in manifest:
		if str(id).begins_with("r37_"):
			r37_paths[id]=manifest[id]
		else: tex[id]=load(manifest[id])
	seed_input=LineEdit.new()
	seed_input.position=Vector2(720,438)
	seed_input.size=Vector2(380,38)
	seed_input.placeholder_text="선택: 공유 웨이브 시드 (1~999999)"
	seed_input.max_length=6
	add_child(seed_input)
	queue_redraw()

func sound(id):
	if DisplayServer.get_name()=="headless" or muted or master_volume==0 or sfx_volume==0 or not audio.has(id): return
	sfx.stream=audio[id]
	sfx.play()

func _process(delta):
	time+=delta
	seed_input.visible=false
	if screen=="battle" and g.phase in ["prep","battle"]:
		save_clock+=delta
		if save_clock>=5.0:
			save_clock=0.0
			save_run()
	if screen=="battle" and g.phase=="battle" and not paused and modal=="":
		elapsed+=delta*speed
		if elapsed>=0.48:
			elapsed-=0.48
			var old=g.phase
			var old_joint=g.joint_log.size()
			g.tick()
			if not reduced_fx and g.phase=="battle" and (r36_cutin_until==0.0 or time>=r36_cutin_until+1.0):
				r37_choose_cutin(g.cast_visuals)
			if old!=g.phase:
				if g.phase in ["prep","won"]:
					var mvp=g.wave_mvp()
					wave_reward_text="WAVE %02d CLEAR · %s" % [g.oath_last,"인장 +1" if g.oath_last_success else "왕국 방어 성공"]
					if not mvp.is_empty(): wave_reward_text+=" · MVP "+str(mvp.name)
					wave_reward_until=time+2.2
				sound("lose" if g.phase=="lost" else "win")
				selected=Battle.INVALID
				fusion.clear()
				action="select"
				if g.phase=="won" or g.phase=="lost":
					record_training_completion()
					clear_run_save()
					modal="result"
				else:
					modal=reward_modal_pending()
					save_run()
			elif g.joint_log.size()>old_joint: sound("joint_"+str(g.joint_log.back().fx))
			elif not g.cast_visuals.is_empty(): sound("r32_"+str(g.cast_visuals[0].mode))
			elif not g.events.is_empty() and g.clock%2==0: sound("cast" if g.clock%4==0 else "hit")
	if drag_origin!=Battle.INVALID and (screen!="battle" or g.phase!="prep" or modal!="" or action not in ["select","move"]): clear_drag()
	if screen!="battle" or g.phase!="battle":
		r36_cutin_until=0.0
		r37_cutin_seen.clear()
	update_field_camera(delta)
	queue_redraw()

func txt(value,x,y,fs=20,c=IVORY,width=0,center=false,f=null):
	var ff=font if f==null else f
	var string=localize(value)
	var size=fs
	if width>0:
		while size>10 and ff.get_string_size(string,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x>width: size-=1
	var xx=float(x)
	if center: xx-=ff.get_string_size(string,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x*0.5
	if ui_capture:
		var label_width=maxf(1,ff.get_string_size(string,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x+4)
		native_ui.record("label",ui_scope,Rect2(xx,y-size-4,label_width,size+10),{"text":string,"fs":size,"color":c,"font":ff})
		return
	draw_string(ff,Vector2(xx,y),string,HORIZONTAL_ALIGNMENT_LEFT,-1,size,c)

# 128px editable UI textures, 24px source margins. Corners stay sharp at any HUD size.
func nine_frame(r,key,center_tint=Color.WHITE):
	if not tex.has(key): return
	var t=tex[key]
	var m=minf(18.0,minf(r.size.x,r.size.y)*0.28)
	var sx=[0.0,24.0,104.0,128.0]
	var dx=[0.0,m,r.size.x-m,r.size.x]
	var dy=[0.0,m,r.size.y-m,r.size.y]
	for yy in range(3):
		for xx in range(3):
			var target=Rect2(r.position+Vector2(dx[xx],dy[yy]),Vector2(dx[xx+1]-dx[xx],dy[yy+1]-dy[yy]))
			var source=Rect2(Vector2(sx[xx],sx[yy]),Vector2(sx[xx+1]-sx[xx],sx[yy+1]-sx[yy]))
			draw_texture_rect_region(t,target,source,center_tint if xx==1 and yy==1 else Color.WHITE)

func panel(r,fill=NAVY,stroke=GOLD):
	draw_rect(r.grow(3),Color(0.02,0.03,0.07,0.6))
	draw_rect(r,fill)
	nine_frame(r,"r18_ui_disabled" if stroke==Color("5e6578") or stroke==Color("626a7c") else "r18_ui_panel",Color(1,1,1,0.45))

func button(r,label,id,payload=null,active=true,highlight=false,sub=""):
	label=localize(label)
	sub=localize(sub)
	if ui_capture:
		native_ui.record("button",ui_scope,r,{"label":str(label),"id":id,"payload":payload,"active":active,"highlight":highlight,"sub":str(sub)})
		return
	var hover=r.has_point(get_global_mouse_position())
	var key="r18_ui_disabled" if not active else ("r18_ui_selected" if highlight else ("r18_ui_hover" if hover else "r18_ui_button"))
	nine_frame(r,key)
	if hover and active: draw_rect(r.grow(-4),Color(1,0.94,0.78,0.10))
	var c=IVORY if active else Color("8491a4")
	txt(label,r.get_center().x,r.position.y+r.size.y/2+(7 if sub=="" else -2),20,c,r.size.x-12,true)
	if sub!="": txt(sub,r.get_center().x,r.end.y-10,14,MUTED,r.size.x-10,true)
	if active: hits.append({"r":r,"id":id,"data":payload})

func bar(r,ratio,c):
	draw_rect(r,Color("111729"))
	draw_rect(Rect2(r.position,Vector2(r.size.x*clampf(ratio,0,1),r.size.y)),c)
	draw_rect(r,Color("8e876e"),false,1)

func r37_texture(key):
	if r37_cache.has(key):
		r37_cache_order.erase(key)
		r37_cache_order.append(key)
		return r37_cache[key]
	if not r37_paths.has(key): return null
	var resource=load(r37_paths[key])
	if resource==null: return null
	r37_cache[key]=resource
	r37_cache_order.append(key)
	while r37_cache_order.size()>R37_CACHE_LIMIT:
		r37_cache.erase(r37_cache_order.pop_front())
	return resource

func image_fit(key,r,tint=Color.WHITE):
	var t=tex.get(key)
	if t==null and r37_paths.has(key): t=r37_texture(key)
	if t==null: return
	if ui_capture:
		native_ui.record("image",ui_scope,r,{"texture":t,"tint":tint})
		return
	var s=t.get_size()
	var scale=minf(r.size.x/s.x,r.size.y/s.y)
	var size=s*scale
	draw_texture_rect(t,Rect2(r.get_center()-size/2,size),false,tint)

func sprite(key,foot,height,max_width,tint=Color.WHITE):
	if not tex.has(key) or tex[key]==null: return
	var t=tex[key]
	var s=t.get_size()
	var sc=minf(height/s.y,max_width/s.x)
	var sz=s*sc
	draw_texture_rect(t,Rect2((foot-Vector2(sz.x/2,sz.y)).snapped(Vector2(2,2)),sz.snapped(Vector2(2,2))),false,tint)

func poly(points,col,outline=Color.TRANSPARENT,line=1.0):
	var p=PackedVector2Array(points)
	draw_colored_polygon(p,col)
	if outline.a>0:
		p.append(p[0])
		draw_polyline(p,outline,line,true)

func ellipse(center,rx,ry,color):
	var pts=[]
	for i in range(32):
		var a=TAU*i/32.0
		pts.append(center+Vector2(cos(a)*rx,sin(a)*ry))
	poly(pts,color)

func geom():
	var growth=clampf((g.n-3)/float(Battle.BOARD_CAP-3),0,1)
	var b=$Environment/BoardAnchor
	var board_width=lerpf(550.0,820.0,growth)*b.scale.x*field_zoom
	var base_top=lerpf(205.0,174.0,growth)*b.scale.y
	var base_height=624.0*b.scale.y-base_top
	var top=b.position.y+base_top+field_drop
	return {"top":top,"bottom":top+base_height*field_zoom,"tw":board_width,"bw":board_width,"cx":b.position.x}

func at(u,v):
	var f=geom()
	var width=lerpf(f.tw,f.bw,v)
	return Vector2(f.cx+(u-0.5)*width,lerpf(f.top,f.bottom,v))

func cell(pos): return at((pos.x+0.5)/g.n,(pos.y+0.5)/g.n)

func lane_point(side,depth,offset):
	var end=at(offset,0)-Vector2(0,24) if side==0 else at(0 if side==1 else 1,0.08+offset*0.82)+Vector2(-27 if side==1 else 27,0)
	# Keep spawn and fighting positions inside the central visible strip, clear of HUD panels.
	var start=Vector2(end.x,minf(210.0,end.y-12.0)) if side==0 else Vector2(360 if side==1 else 1220,end.y)
	if depth>1.0: return end.lerp(at(0.5,0.55),(depth-1.0)*2.0)
	return start.lerp(end,depth)

func soldier_foot(pos):
	var origin=cell(pos)
	if g.phase!="battle" or not g.board.has(pos) or g.producers().has(pos): return origin
	var p=g.board[pos]
	var t=clampf(elapsed/0.48,0,1)
	var dest=at(0.5,0.55) if p.get("rally",false) else lane_point(p.side,lerpf(p.prev_depth,p.depth,t),lerpf(p.prev_offset,p.offset,t))
	return origin.lerp(dest,clampf((g.clock+t)/1.5,0,1))

func cell_at(p):
	var f=geom()
	var v=(p.y-f.top)/(f.bottom-f.top)
	if v<0 or v>=1: return Battle.INVALID
	var w=lerpf(f.tw,f.bw,v)
	var u=(p.x-f.cx)/w+0.5
	if u<0 or u>=1: return Battle.INVALID
	return Vector2i(floori(u*g.n),floori(v*g.n))

func enemy_pos(e):
	return lane_point(e.side,lerpf(e.get("prev_progress",e.progress),e.progress,clampf(elapsed/0.48,0,1)),e.offset)

func glow_line(a,b,color,wide=3.0):
	var aa=a.snapped(Vector2(2,2))
	var bb=b.snapped(Vector2(2,2))
	draw_line(aa,bb,Color(color,0.22),wide+4,false)
	draw_line(aa,bb,color,wide,false)

func wall_segment(a,b,level,hp):
	var horizontal=absf(b.x-a.x)>absf(b.y-a.y)
	var start=Vector2(minf(a.x,b.x),minf(a.y,b.y)).snapped(Vector2(2,2))
	var finish=Vector2(maxf(a.x,b.x),maxf(a.y,b.y)).snapped(Vector2(2,2))
	var span=maxf(2.0,finish.x-start.x if horizontal else finish.y-start.y)
	var depth=24.0 if horizontal else 22.0
	var body=Rect2(start-Vector2(0,depth) if horizontal else start-Vector2(depth/2,0),Vector2(span,depth+6) if horizontal else Vector2(depth,span))
	if hp<=0:
		draw_rect(body,Color("423b38"))
		for j in range(0,int(span),16):
			var rubble=start+Vector2(j,-3) if horizontal else start+Vector2(-5,j)
			draw_rect(Rect2(rubble,Vector2(8,6)),Color("a07865"))
		return
	var wood=level==1
	var base=Color("8c6140") if wood else Color("9c9489")
	var highlight=Color("c19a60") if wood else (Color("dfc37d") if level>=6 else Color("d5c7ae"))
	draw_rect(body.grow(2),Color("32313e"))
	draw_rect(body,base)
	if horizontal:
		draw_rect(Rect2(body.position,Vector2(span,7)),highlight)
		draw_rect(Rect2(body.position+Vector2(0,17),Vector2(span,3)),Color("68636c") if not wood else Color("62422e"))
	else:
		draw_rect(Rect2(body.position,Vector2(6,span)),highlight)
		draw_rect(Rect2(body.position+Vector2(depth-5,0),Vector2(5,span)),base.darkened(0.3))
	for j in range(0,int(span),18):
		var length=minf(12.0,span-j)
		if horizontal:
			draw_rect(Rect2(body.position+Vector2(j,-7),Vector2(length,9)),highlight)
			draw_rect(Rect2(body.position+Vector2(j,8),Vector2(2,9)),base.darkened(0.26))
		else:
			draw_rect(Rect2(body.position+Vector2(-4,j),Vector2(9,length)),highlight)
			draw_rect(Rect2(body.position+Vector2(7,j),Vector2(13,2)),base.darkened(0.26))

func portal(pos):
	# Small pixel gates, no full-screen bloom.
	var q=pos.snapped(Vector2(2,2))
	draw_rect(Rect2(q-Vector2(22,28),Vector2(44,34)),Color("333044"))
	draw_rect(Rect2(q-Vector2(18,24),Vector2(36,26)),Color("826aa2"))
	draw_rect(Rect2(q-Vector2(13,18),Vector2(26,20)),Color("44265e"))
	draw_rect(Rect2(q-Vector2(7,12),Vector2(14,14)),Color("a36fe3"))

func refresh_hints():
	if g.phase!="prep" or not g.board.has(selected) or action not in ["link","unlink_pick"]:
		hint_cache={}
		hint_stamp=""
		return
	var stamp=action+str(selected)+str(g.edges)+str(g.board.keys())+str(g.board.values().map(func(p): return p.t))
	if stamp==hint_stamp: return
	hint_stamp=stamp
	hint_cache={}
	if action=="unlink_pick":
		for e in g.edges:
			if e[0]==selected: hint_cache[e[1]]={"state":"existing","added":[]}
			elif e[1]==selected: hint_cache[e[0]]={"state":"existing","added":[]}
	else:
		hint_cache=g.link_hints(selected)
		for target in hint_cache.keys():
			if hint_cache[target].state=="existing": hint_cache.erase(target)

# Draw on top of the board sprites, but route vertical edges beside the pieces
# so a solid line stays visible even when tightly packed in a 16x16 kingdom.
func draw_chain_routes():
	var f=geom()
	var tile_w=f.tw/g.n
	var tile_h=(f.bottom-f.top)/g.n
	for e in g.edges:
		var start=cell(e[0])+Vector2(0,tile_h*0.33)
		var end=cell(e[1])+Vector2(0,tile_h*0.33)
		var focus=e[0]==selected or e[1]==selected
		var removing=focus and action=="unlink_pick"
		var link_color=Color("ff9c91") if removing else (Color("65edff") if focus or selected==Battle.INVALID else Color("479ea9"))
		var width=clampf(48.0/g.n,3.0,8.0)
		if focus: width+=1.5
		var route=PackedVector2Array([start,end])
		var middle=(start+end)/2
		if e[0].x==e[1].x:
			var off=Vector2(tile_w*0.37*(-1 if e[0].x==g.n-1 else 1),0)
			route=PackedVector2Array([start,start+off,end+off,end])
			middle+=off
		draw_polyline(route,Color("172f3b"),width+7,false)
		draw_polyline(route,Color(link_color,0.35 if focus else 0.15),width+10,false)
		draw_polyline(route,link_color,width+2,false)
		draw_polyline(route,Color("f1ffff"),maxf(2.0,width*0.40),false)
		var radius=clampf(width+2,5,10)
		poly([middle+Vector2(0,-radius),middle+Vector2(radius,0),middle+Vector2(0,radius),middle-Vector2(radius,0)],Color("9c403e") if removing else Color("e8ba55"),Color("fff5c2"),2)
		var flow=start.lerp(end,0.5 if reduced_fx else fmod(time*0.8,1.0))
		if route.size()==4: flow.x=middle.x
		draw_circle(flow,maxf(2,width*.48),Color.WHITE)
		for point in [start,end]:
			draw_circle(point,maxf(3,width*.65),Color("172f3b"))
			draw_circle(point,maxf(2,width*.42),link_color)

func draw_world():
	refresh_hints()
	var chapter=g.chapter_info()
	var landscape_tint=Color(0.94,0.96,0.96).lerp(Color(chapter.tint),0.26)
	if tex.has("r21_sky"): draw_texture_rect(tex.r21_sky,Rect2(0,0,W,H),false,landscape_tint)
	elif tex.has("ui_sky"): draw_texture_rect(tex.ui_sky,Rect2(0,0,W,H),false,Color(0.56,0.63,0.74))
	else: draw_rect(Rect2(0,0,W,H),Color("697da3"))
	var a=at(0,0)
	var b=at(1,0)
	var c=at(1,1)
	var d=at(0,1)
	# Pixel meadow: no decorative floating terrace competing with the board.
	var clearing=Rect2(a-Vector2(38,35),c-a+Vector2(76,160))
	draw_rect(clearing,Color("4e6343"))
	draw_rect(clearing,Color("354936"),false,4)
	poly([a+Vector2(-14,-6),b+Vector2(14,-6),c+Vector2(14,10),d+Vector2(-14,10)],Color("393d37"))
	var prod=g.producers()
	for y in range(g.n):
		for x in range(g.n):
			var pos=Vector2i(x,y)
			var p1=at(float(x)/g.n,float(y)/g.n)
			var p2=at(float(x+1)/g.n,float(y)/g.n)
			var p3=at(float(x+1)/g.n,float(y+1)/g.n)
			var p4=at(float(x)/g.n,float(y+1)/g.n)
			var col=Color("809153") if (x+y)%2==0 else Color("586d49")
			if prod.has(pos): col=col.lerp(Color("79ad83"),0.38)
			if selected==pos: col=col.lerp(GOLD,0.65)
			if hint_cache.has(pos):
				var h=hint_cache[pos]
				col=col.lerp(Color("c58cfc") if h.state=="synergy" else (RED if h.state=="existing" else GREEN),0.66)
			if fusion.has(pos): col=col.lerp(Color("c58cfc"),0.65)
			if g.phase=="prep" and not g.board.has(pos) and action in ["deploy","move"]: col=col.lerp(GREEN,0.23)
			var td=g.tile_at(pos)
			if not td.is_empty(): col=col.lerp(Color(td.color),0.25)
			var tile_key="tile_ivory" if (x+y)%2==0 else "tile_navy"
			if tex.has(tile_key):
				draw_polygon(PackedVector2Array([p1,p2,p3,p4]),PackedColorArray([Color.WHITE.lerp(Color(chapter.tint),0.22)]),PackedVector2Array([Vector2.ZERO,Vector2(1,0),Vector2.ONE,Vector2(0,1)]),tex[tile_key])
				if prod.has(pos) or selected==pos or hint_cache.has(pos) or fusion.has(pos) or not td.is_empty() or (g.phase=="prep" and not g.board.has(pos) and action in ["deploy","move"]):
					poly([p1,p2,p3,p4],Color(col,0.83),Color("485a40"),1)
				else: draw_polyline(PackedVector2Array([p1,p2,p3,p4,p1]),Color("485a40"),1,true)
			else: poly([p1,p2,p3,p4],col,Color("b29d73"),1)
			if not td.is_empty():
				var center=(p1+p2+p3+p4)/4
				var occupied=g.board.has(pos)
				var icon_size=clampf((p4.y-p1.y)*(0.56 if occupied else 0.85),13,57)
				var icon_center=p1+Vector2(icon_size*0.54+2,icon_size*0.54+2) if occupied else center
				var icon_rect=Rect2(icon_center-Vector2.ONE*icon_size/2,Vector2.ONE*icon_size)
				image_fit("terrain_"+td.id,icon_rect)
				if selected==pos:
					draw_polyline(PackedVector2Array([p1,p2,p3,p4,p1]),Color(td.color),2)
			if g.n<=5 and g.phase=="prep":
				var mid=(p1+p2+p3+p4)/4
				var tint=Color(0.9,0.75,0.4,0.27)
				draw_line(p1.lerp(mid,0.12),p1.lerp(mid,0.30),tint,1)
				draw_line(p3.lerp(mid,0.12),p3.lerp(mid,0.30),tint,1)
	# Repeat independent pixel wall segments along the three logical attack sides.
	for side in range(3):
		var w=g.walls[side]
		var length=geom().tw if side==0 else geom().bottom-geom().top
		var sections=maxi(1,roundi(length/(155.0 if side==0 else 115.0)))
		for i in range(sections):
			var t1=float(i)/sections
			var t2=float(i+1)/sections
			var aa=at(t1,0) if side==0 else at(0 if side==1 else 1,t1)
			var bb=at(t2,0) if side==0 else at(0 if side==1 else 1,t2)
			if w.hp<=0:
				wall_segment(aa,bb,w.lv,0)
			else:
				var asset="r29_wall_%d_%s" % [clampi(w.lv,1,6),"h" if side==0 else "v"]
				var rr=Rect2(aa-Vector2(3,58),Vector2(bb.x-aa.x+6,65)) if side==0 else Rect2(aa-Vector2(26,5),Vector2(52,bb.y-aa.y+10))
				draw_texture_rect(tex[asset],rr,false)
		if w.hp>0:
			for offset in ([0.0,1.0] if side==0 else [1.0]):
				var q=at(offset,0) if side==0 else at(0 if side==1 else 1,offset)
				sprite("r27_tower",q+Vector2(0,8),86,58)
	var portal_tier=4 if g.preview().boss>=0 else (3 if g.wave>=30 else (2 if g.wave>=10 else 1))
	var portal_key="r34_portal_"+str(portal_tier)
	# Spawn portals move with the lane entrances during combat, not over the fighting space.
	if g.phase=="battle":
		sprite(portal_key,Vector2(geom().cx, minf(210.0,geom().top-36.0)),74,100)
		sprite(portal_key,Vector2(360,(geom().top+geom().bottom)/2),62,72)
		sprite(portal_key,Vector2(1220,(geom().top+geom().bottom)/2),62,72)
	else:
		sprite(portal_key,Vector2(geom().cx,geom().top-30),94,118)
		sprite(portal_key,Vector2(geom().cx-geom().tw/2-43,(geom().top+geom().bottom)/2),78,85)
		sprite(portal_key,Vector2(geom().cx+geom().tw/2+43,(geom().top+geom().bottom)/2),78,85)
	draw_rect(Rect2(d+Vector2(-12,9),Vector2(c.x-d.x+24,108)),Color("827e67"))
	for yy in range(3):
		for xx in range(12):
			var pavement=Vector2(d.x-8+xx*(c.x-d.x+16)/12,d.y+13+yy*33)
			draw_rect(Rect2(pavement,Vector2((c.x-d.x+16)/12-2,31)),Color("b0a38a") if (xx+yy)%2==0 else Color("9b927c"))
	var palace_level=1 if g.n==3 else (2 if g.n==5 else (3 if g.n==8 else (4 if g.n==12 else 5)))
	var palace_texture_key="palace_"+str(palace_level)
	for i in range(g.progression.kingdom_evolutions.size()):
		var ev=g.progression.kingdom_evolutions[i]
		if ev.id==g.kingdom_style:
			palace_texture_key="palace_"+str(2+i%4)
			ellipse(Vector2(800,735),130,8,Color(Color(ev.color),0.55))
			txt(ev.name,800,735,16,Color(ev.color),210,true)
	# Physical castle art progresses with board size; evolution changes its emblem, not the tier.
	palace_texture_key="palace_"+str(palace_level)
	var palace_anchor=$Environment/PalaceAnchor
	var palace_foot=Vector2(palace_anchor.position.x,geom().bottom+83.0*field_zoom)
	sprite(palace_texture_key,palace_foot,(100+palace_level*9)*palace_anchor.scale.y*field_zoom,(135+palace_level*24)*palace_anchor.scale.x*field_zoom)
	
	# Potential links are previews only; the solid cyan edges remain actual production links.
	for target in hint_cache:
		var h=hint_cache[target]
		if h.state=="existing": continue
		var color=Color("d5a3ff") if h.state=="synergy" else Color("a4e7a7")
		draw_dashed_line(cell(selected),cell(target),Color(color,0.65),2.0,8.0,true)
	# Render all board pieces in rear-to-front row order.
	var ordered=g.board.keys()
	ordered.sort_custom(func(p,q): return p.y<q.y or (p.y==q.y and p.x<q.x))
	for pos in ordered:
		var p=g.board[pos]
		var st=g.stats(p)
		var active=not prod.has(pos)
		var deployed=active and g.phase=="battle"
		var foot=soldier_foot(pos) if deployed else cell(pos)+Vector2(0,(geom().bottom-geom().top)/g.n*0.33)
		if deployed:
			draw_arc(cell(pos),12,0,TAU,24,Color(BLUE,0.38),1,true)
		var size=clampf(760.0/g.n,34,76) if deployed else clampf(minf(geom().tw,geom().bottom-geom().top)/g.n*0.98,30,106)
		if p.myth!="": size*=1.20
		var tint=Color.WHITE if p.hp>0 else Color(0.55,0.55,0.65,0.4)
		ellipse(foot,clampf(size*.33,12,29),clampf(size*.12,5,11),Color(0.03,0.06,0.11,0.50))
		if not active:
			draw_arc(foot,size*.29,0,TAU,32,Color("70efff"),3,false)
			var loss=float(p.get("production_damage",0.0))
			if loss>0:
				draw_arc(foot,size*.33,0,TAU,24,RED,3,true)
				bar(Rect2(foot.x-20,foot.y+5,40,5),1.0-loss,RED)
				txt(str(roundi((1-loss)*100))+"%",foot.x,foot.y-42,14,RED,65,true)
		elif g.phase=="prep" and selected==pos:
			var direction=[Vector2.UP,Vector2.LEFT,Vector2.RIGHT][p.side]
			var tip=cell(pos)+direction*clampf(size*.5,16,37)
			var stem=tip-direction*15
			draw_line(stem,tip,GOLD,4,true)
			poly([tip+direction*8,tip+direction.orthogonal()*7,tip-direction.orthogonal()*7],GOLD)
		elif p.lv>=3 or deployed: draw_arc(foot,size*.24,0,TAU,32,BLUE,2,true)
		var piece_texture_key="piece_"+p.t
		if not deployed and p.myth=="" and p.job=="" and not reduced_fx: piece_texture_key+="_idle"+str(int(time*4+pos.x+pos.y)%4)
		if deployed: piece_texture_key="soldier_"+p.t
		if deployed and p.myth=="" and p.hp>0:
			var attacking=false
			for ev in g.events:
				if ev.from==pos: attacking=true
			var anim="attack" if attacking else "walk"
			var frame=mini(3,int(elapsed/0.12)) if attacking else int(time*8)%4
			var direction="back" if p.side==0 else ("left" if p.side==1 else "right")
			piece_texture_key="r17_"+p.t+"_"+direction+"_"+anim+str(frame)
		if deployed and p.job!="" and p.myth=="": piece_texture_key="job_"+p.job
		if p.myth!="": piece_texture_key=("relic_" if g.armed(p) else "mythic_")+p.myth
		if p.myth!="" and p.hp>0:
			if not reduced_fx:
				var attacking=deployed and (g.events.any(func(ev): return ev.from==pos) or g.cast_visuals.any(func(ev): return ev.pos==pos))
				var suffix="_attack"+str(mini(3,int(elapsed/0.12))) if attacking else ("_walk"+str(int(time*8)%4) if deployed else "_idle"+str(int(time*5+pos.x+pos.y)%4))
				if tex.has(piece_texture_key+suffix): piece_texture_key+=suffix
		elif deployed and p.job!="" and p.hp>0:
			var attacking=g.events.any(func(ev): return ev.from==pos)
			piece_texture_key+="_attack"+str(mini(3,int(elapsed/0.12))) if attacking else "_walk"+str(int(time*8)%4)
		sprite(piece_texture_key,foot,size*(1.18 if p.lv>=3 else (0.82 if deployed else 1.0)),size,tint)
		if deployed:
			if modal=="": hits.append({"r":Rect2(foot.x-size*.4,foot.y-size*.8,size*.8,size*.8),"id":"soldier","data":pos})
			if selected==pos: txt("R" if g.is_ranged(p) else "M",foot.x,foot.y-3,12,BLUE if g.is_ranged(p) else GOLD,24,true)
		if selected==pos or (g.phase=="battle" and active and p.myth!=""):
			var ww=clampf(size*.62,24,65)
			bar(Rect2(foot.x-ww/2,foot.y+4,ww,4),p.hp/st.hp,GREEN if active else GOLD)
			txt("Lv.%d %s" % [p.lv,"생산" if not active else Battle.SIDES[p.side]],foot.x,foot.y+18,12,Color("1b2539") if (pos.x+pos.y)%2==0 else IVORY,ww+14,true)
		if g.phase=="prep" and active and p.get("skill_mode","auto")!="auto":
			var mark=foot+Vector2(size*.27,-size*.53)
			draw_circle(mark,8,Color("1b2b3e"))
			draw_arc(mark,8,0,TAU,16,MUTED if p.skill_mode=="off" else Color("c5a0ff"),1.5,true)
			txt("×" if p.skill_mode=="off" else "U",mark.x,mark.y+4,11,IVORY,15,true)
		if g.phase=="prep" and active and p.lv>=3 and p.myth=="" and p.job=="":
			var growth_marker=foot+Vector2(-size*0.29,-size*0.66)
			draw_circle(growth_marker,9,Color("193328"))
			txt("↑",growth_marker.x,growth_marker.y+5,14,GREEN,18,true)
		if selected==pos:
			if g.phase=="prep":
				var corner=at(float(pos.x)/g.n,float(pos.y)/g.n)
				var opposite=at(float(pos.x+1)/g.n,float(pos.y+1)/g.n)
				draw_rect(Rect2(corner+Vector2(2,2),opposite-corner-Vector2(4,4)),Color("fff2b9"),false,3)
			else: draw_arc(foot,size*.38,0,TAU,24,Color("fff2b9"),3,false)
	draw_chain_routes()
	if dragging_piece and g.board.has(drag_origin):
		var pointer=get_local_mouse_position()
		if drag_target!=Battle.INVALID:
			var marker=cell(drag_target)
			var span=Vector2(geom().tw,geom().bottom-geom().top)/g.n
			draw_rect(Rect2(marker-span/2,span),GOLD,false,3)
			var swap=g.board.has(drag_target) and drag_target!=drag_origin
			txt(loc("교환","Swap") if swap else loc("이동","Move"),marker.x,marker.y+span.y*0.41,15,IVORY,span.x,true)
		var unit=g.board[drag_origin]
		var ghost=("relic_" if g.armed(unit) else "mythic_")+unit.myth if unit.myth!="" else ("job_"+unit.job if unit.job!="" else "piece_"+unit.t)
		sprite(ghost,pointer+Vector2(0,14),62,62,Color(1,1,1,0.80))
	if g.phase=="battle":
		for raid in g.production_raids:
			var point=cell(raid.pos)
			draw_arc(point,19+elapsed*45,0,TAU,24,RED,3,true)
			txt(loc("생산 피격!","RAID!"),point.x,point.y-30,18,RED,130,true)
	for target in hint_cache:
		var h=hint_cache[target]
		var pos=cell(target)
		var color=Color("d5a3ff") if h.state=="synergy" else (RED if h.state=="existing" else GREEN)
		draw_arc(pos,clampf(110.0/g.n,8,28),0,TAU,24,color,3,true)
		if h.state=="synergy": txt("✦",pos.x,pos.y-24,20,color,24,true)
	for e in g.enemies:
		var foot=enemy_pos(e)
		var h=64 if e.get("rank","")=="mid" else (96 if e.get("rank","")=="main" else (82 if e.boss else 38))
		var enemy_texture_key="enemy_"+e.id
		ellipse(foot,h*.30,h*.11,Color(0.04,0.03,0.09,0.6))
		var frame=0 if e.freeze>0 or reduced_fx else int(time*7+e.uid)%4
		var animated=enemy_texture_key+"_walk"+str(frame)
		if tex.has(animated): enemy_texture_key=animated
		sprite(enemy_texture_key,foot,h,h,Color("b5eaff") if e.freeze>0 else Color.WHITE)
		if e.get("warning",false):
			draw_arc(foot,h*.55+sin(time*12)*4,0,TAU,32,RED,3,true)
			glow_line(foot,lane_point(e.side,1.0,e.offset),Color(RED,0.6),2)
		if e.get("breach_empowered",false):
			ellipse(foot,h*.50,h*.22,Color("ff512b55"))
			txt("×1.8",foot.x,foot.y-h-25,15,Color("ffac78"),80,true)
		if e.get("enraged",false): draw_arc(foot,h*.37,0,TAU,24,Color("ff7b43"),2,true)
		if e.boss or e.uid==selected_enemy: bar(Rect2(foot.x-h*.35,foot.y-h-7,h*.7,5),e.hp/e.max,RED)
		if e.boss: txt(e.name,foot.x,foot.y-h-12,15,IVORY,140,true)
		else:
			var special_label=g.tactic_name(e,language=="en")
			if special_label!="":
				var special_color=Color("ffb56b") if g.enemy_tactic(e) in ["siege","explosive"] else Color("dbb4ff")
				draw_arc(foot,h*0.36,0,TAU,20,special_color,2,true)
				if selected_enemy==e.uid: txt(special_label,foot.x,foot.y-h-14,14,special_color,120,true)
		if modal=="": hits.append({"r":Rect2(foot.x-h*.5,foot.y-h,h,h),"id":"enemy","data":e.uid})
	for dragon in g.summon:
		var foot=soldier_foot(dragon.pos)+Vector2(sin(time*3+dragon.ttl)*45,-45)
		sprite("dragon_"+dragon.key,foot,65,86)
	if g.phase=="battle":
		# One full effect per successful mythic cast, including targetless healing/wards.
		for cast in g.cast_visuals:
			draw_r32_cast(cast)
		if not reduced_fx and modal=="" and r36_cutin_until>time: draw_r36_cutin()
		var impacts=0
		for ev in g.events.slice(0,22 if reduced_fx else 50):
			var from=soldier_foot(ev.from)-Vector2(0,20)
			var to=enemy_pos(ev.enemy)-Vector2(0,20)
			var color=Color("b6e7ff") if ev.kind=="hit" else (GOLD if ev.kind=="crit" or ev.kind=="ultimate" else Color("e4adff"))
			if (ev.kind=="hit" or ev.kind=="crit") and g.board.has(ev.from):
				if g.is_ranged(g.board[ev.from]):
					var t=clampf(elapsed/0.28,0,1)
					var shot=from.lerp(to,t)
					glow_line(from.lerp(to,maxf(0,t-0.22)),shot,color,2.5)
					draw_circle(shot,3.5,IVORY)
				else:
					var arc_center=to+Vector2(0,-3)
					draw_arc(arc_center,13+elapsed*14,-1.7,1.2,16,Color("ffe0a0"),3,true)
			elif ev.kind!="ultimate":
				glow_line(from,to,Color(color,clampf(1.0-elapsed/0.55,0.2,1.0)),3)
			if ev.kind!="hit" and impacts<(3 if reduced_fx else 9):
				impacts+=1
				var radius=20.0+elapsed*35
				draw_arc(to,radius,0,TAU,24,Color(color,0.65),2,true)
				if not reduced_fx:
					var burst_frame=clampi(int(elapsed/0.08),0,5)
					var extent=44.0 if ev.kind=="ultimate" or ev.kind=="crit" else 30.0
					image_fit("r32_impact_"+str(burst_frame),Rect2(to-Vector2(extent,extent)*0.5,Vector2(extent,extent)))
		# Even in dense waves, show a bounded sample of damage numbers. Skills/crit first.
		var number_events=g.events.duplicate()
		number_events.sort_custom(func(a,b): return int(a.kind!="hit")>int(b.kind!="hit") if (a.kind=="hit")!=(b.kind=="hit") else a.amount>b.amount)
		var used_rects: Array[Rect2]=[]
		for number_event in number_events.slice(0,5 if reduced_fx else 12):
			var number_pos=enemy_pos(number_event.enemy)-Vector2(0,20)
			var special=number_event.kind=="ultimate"
			var crit=number_event.kind=="crit"
			var ascended=special and g.board.has(number_event.from) and g.armed(g.board[number_event.from])
			var number_color=Color("fff0a2") if ascended or crit else (Color("ffe081") if special else (Color("e2b9ff") if number_event.kind!="hit" else IVORY))
			var number_size=44 if ascended else (37 if special else (29 if crit else 18))
			if reduced_fx: number_size=mini(number_size,23)
			var progress=clampf(elapsed/0.48,0.0,1.0)
			if not reduced_fx and (special or crit): number_size=roundi(number_size*(1.0+0.16*sin(progress*PI)))
			var number_text=r36_format_damage(Battle.display_stat(number_event.amount))+("!" if special or crit else "")
			var ff=r36_damage_font if special or crit else font
			var width=ff.get_string_size(number_text,HORIZONTAL_ALIGNMENT_LEFT,-1,number_size).x
			var xx=clampf(number_pos.x-width*0.5,315.0,maxf(315.0,1265.0-width))
			var yy=clampf(number_pos.y-16-progress*38,120.0,748.0)
			var box=Rect2(xx-4,yy-number_size,width+8,number_size+7)
			for attempt in range(5):
				if not used_rects.any(func(other): return other.intersects(box)): break
				box.position.y-=number_size+5
			if box.position.y<88 or used_rects.any(func(other): return other.intersects(box)): continue
			used_rects.append(box)
			var draw_pos=Vector2(box.position.x+4,box.position.y+number_size)
			var alpha=1.0 if progress<0.65 else lerpf(1.0,0.35,(progress-0.65)/0.35)
			draw_string_outline(ff,draw_pos,number_text,HORIZONTAL_ALIGNMENT_LEFT,-1,number_size,6 if special else 4,Color(0.12,0.06,0.15,alpha))
			draw_string(ff,draw_pos,number_text,HORIZONTAL_ALIGNMENT_LEFT,-1,number_size,Color(number_color,alpha))

	# Nonblocking feedback: it never captures clicks or alters simulation time.
	if g.phase=="prep" and growth_until>time and growth_pos!=Battle.INVALID and g.board.has(growth_pos):
		var progress=clampf(1.0-(growth_until-time)/0.85,0,1)
		var origin=cell(growth_pos)
		if not reduced_fx:
			var extent=clampf(105.0+progress*60,100,165)
			image_fit("r29_fx_"+growth_kind+"_"+str(mini(5,int(progress*6))),Rect2(origin-Vector2(extent,extent)*0.5,Vector2(extent,extent)))
		txt(growth_label,origin.x,origin.y-55-progress*20,18,GOLD,245,true)

func focus_panel(r):
	draw_rect(r,Color("111824"))
	nine_frame(r,"r18_ui_panel")

func stage_of(p):
	if g.armed(p): return 4
	if p.myth!="": return 3
	if p.job!="" or p.lv>=3: return 2
	if p.lv>=2: return 1
	return 0

func hud():
	var prep=g.phase=="prep"
	var inc=g.income() if prep else g.last_income
	var pop=g.population() if prep else g.wave_population
	var unit=g.board.get(selected,{})
	var active_rows=g.current_synergy_rows(inc) if prep else []
	var inspected={}
	if not prep:
		for enemy in g.enemies:
			if enemy.uid==selected_enemy: inspected=enemy
	focus_panel(Rect2(0,0,1600,78))
	image_fit("piece_K",Rect2(16,8,48,60))
	txt("CHESS",74,33,23,GOLD,180,false,title_font)
	txt("INFINITY",74,57,23,GOLD,180,false,title_font)
	nine_frame(Rect2(258,9,276,58),"r18_ui_mythic")
	txt("%s %02d / %s" % [loc("학원 WAVE","ACADEMY") if g.training else (loc("다음 WAVE","NEXT WAVE") if prep else "WAVE"),g.wave,str(g.limit) if g.limit>0 else "∞"],396,44,24,IVORY,258,true)
	var heads=[["골드",str(g.gold),548,"gold"],["마나",str(maxi(inc.mana,30) if g.training and g.wave>=5 else inc.mana) if prep else str(g.battle_mana),747,"mana"],["인구","%d/%d" % [pop.used,pop.cap],915,"pop"],["이동",str(g.moves_left()) if prep else "—",1095,"move"]]
	for item in heads:
		nine_frame(Rect2(item[2],9,158,58),"r18_ui_button")
		image_fit("r15_icon_"+item[3],Rect2(item[2]+8,19,31,36))
		txt(item[0],item[2]+47,28,14,MUTED,100)
		txt(item[1],item[2]+47,55,24,RED if item[3]=="pop" and pop.used>=pop.cap else IVORY,105)
	button(Rect2(1270,9,116,58),"×"+str(int(speed)),"speed",null,true)
	button(Rect2(1396,9,184,58),"설정 · 메뉴","more")
	if prep:
		focus_panel(Rect2(15,96,294,260))
		txt(loc("활성 시너지 · %d","Active synergies · %d") % active_rows.size(),162,126,24,GOLD,260,true)
		if active_rows.is_empty(): txt("기물 3개를 연결해 보세요",162,175,17,MUTED,260,true)
		for i in range(mini(3,active_rows.size())):
			var y=140+i*60
			nine_frame(Rect2(26,y,272,55),"r18_ui_button")
			txt(active_rows[i].name,38,y+22,18,GOLD,248)
			txt(active_rows[i].desc,38,y+43,15,GREEN,248)
		button(Rect2(29,324,266,25),"전체 효과 보기","active_synergies")
		var v=g.preview()
		focus_panel(Rect2(15,367,294,130))
		txt(loc("다음 침공 · WAVE %02d","Next invasion · WAVE %02d") % g.wave,30,394,21,GOLD,265)
		txt("보스 1 + 중간보스 2" if v.boss>=0 else loc("일반 적 %d마리","%d regular enemies") % v.count,30,426,22,RED if v.boss>=0 else IVORY,260)
		button(Rect2(29,449,266,37),"적 정보 · 전선 확인","wave_info")
		focus_panel(Rect2(15,509,294,130))
		image_fit("r28_oath_"+g.run_oath,Rect2(27,521,40,40))
		txt(g.oath_name(),77,540,22,GOLD,218)
		txt("인장 %d · %s" % [g.oath_seals,g.oath_medal()],77,561,17,IVORY,218)
		txt(g.oath_goal(),30,591,17,IVORY,263)
		txt(g.oath_current(),30,616,20,GREEN,263)
		if not g.run_rewards.is_empty():
			focus_panel(Rect2(15,649,294,111))
			txt("축복 %d/3 · 유물 %d/3" % [g.reward_count("blessing"),g.reward_count("relic")],29,674,18,GOLD,268)
			for i in range(g.run_rewards.size()): image_fit("r29_reward_"+g.run_rewards[i].id,Rect2(28+i*42,684,38,38))
			button(Rect2(28,728,268,25),"보유 효과 보기","reward_inventory")
	else:
		focus_panel(Rect2(15,96,270,72))
		txt(loc("남은 적 %d","Enemies left %d") % maxi(0,g.wave_enemy_total-g.wave_kills),30,122,22,GOLD,240)
		bar(Rect2(30,141,237,9),float(g.wave_kills)/maxi(1,g.wave_enemy_total),GREEN)
	# Chapter and camera state are separate from the world transform.
	var chapter=g.chapter_info()
	var chapter_title=chapter.en if language=="en" else chapter.ko
	if chapter.index>0: chapter_title="CH. %02d · %s" % [chapter.index,chapter_title]
	if prep:
		focus_panel(Rect2(464,82,672,32))
		txt(chapter_title,800,105,19,GOLD,650,true)
	else:
		focus_panel(Rect2(15,178,270,67))
		txt(chapter_title,150,202,19,GOLD,248,true)
		txt(loc("성벽 붕괴 · 내부 전투","BREACH · INNER DEFENSE") if field_view=="breach" else loc("외곽 전투","OUTER DEFENSE"),150,228,15,RED if field_view=="breach" else IVORY,248,true)
	if prep or not unit.is_empty() or g.phase=="battle":
		focus_panel(Rect2(1276,96,307,171))
		txt(loc("왕궁 · %d / %d","Palace · %d / %d") % [Battle.display_stat(g.palace),Battle.display_stat(g.palace_max)],1290,125,20,GOLD,280)
		bar(Rect2(1290,137,279,8),g.palace/g.palace_max,GREEN)
		for i in range(3):
			var xx=1290+i*94
			var w=g.walls[i]
			var defenders=0
			for bp in g.board:
				if not g.producers().has(bp) and g.board[bp].side==i: defenders+=1
			txt([loc("북 ↑","N ↑"),loc("서 ←","W ←"),loc("동 →","E →")][i]+" · "+str(defenders),xx+44,178,16,RED if w.hp<=0 or defenders==0 else IVORY,88,true)
			bar(Rect2(xx,188,86,7),w.hp/w.max,RED if w.hp<=0 else GREEN)
			if prep: button(Rect2(xx,208,86,47),"Lv.%d" % w.lv,"wall_info",i,true,false,"+%d%%" % (clampi(w.lv-1,0,Battle.WALL_ECON_LEVEL-1)*4))
			else: txt("Lv.%d" % w.lv,xx+43,229,17,MUTED,84,true)
	if not unit.is_empty():
		focus_panel(Rect2(1276,280,307,354))
		var st=g.stats(unit)
		var producer=g.producers().has(selected)
		var portrait="piece_"+unit.t
		if unit.job!="": portrait="job_"+unit.job
		if unit.myth!="": portrait=("relic_" if g.armed(unit) else "mythic_")+unit.myth
		image_fit(portrait,Rect2(1290,291,87,100))
		txt(g.name_of(unit),1385,321,22,GOLD,184)
		txt("Lv.%d · %s" % [unit.lv,["기본","성장","각성","신화","초월"][stage_of(unit)]],1385,353,18,Color("dba5ff") if unit.myth!="" else IVORY,182)
		txt("생산" if producer else "전투",1385,380,16,GREEN if producer else BLUE,182)
		txt("ATK %d · HP %d" % [Battle.display_stat(st.atk),Battle.display_stat(unit.hp)],1291,416,19,IVORY,280)
		txt("방어 %d · 공격속도 %.2f" % [Battle.display_stat(st.def),g.combat_stats(unit).rate],1291,445,17,MUTED,280)
		bar(Rect2(1291,456,278,7),unit.hp/st.hp,GREEN)
		nine_frame(Rect2(1290,475,279,86),"r18_ui_mythic" if unit.myth!="" else "r18_ui_button")
		txt(str(g.weapon_recipe(unit).get("skill",g.mythic_ultimate_role(unit))) if unit.myth!="" else Battle.DATA[unit.t].skill,1301,501,18,GOLD,256)
		txt("마나 %d · %s" % [g.skill_cost(unit,unit.lv>=5),g.skill_mode_name(unit)],1301,530,17,IVORY,254)
		if prep:
			if producer:
				var loss=float(unit.get("production_damage",0.0))
				focus_panel(Rect2(1276,640,307,58))
				button(Rect2(1290,648,279,42),loc("생산 효율 %d%% · 수리 %dG","Output %d%% · repair %dG") % [roundi((1-loss)*100),ceili(loss*30)],"repair_production",null,loss>0 and g.gold>=ceili(loss*30),loss>0)
			else:
				focus_panel(Rect2(1276,640,307,58))
				for i in range(3):
					button(Rect2(1285+i*96,650,92,40),[loc("↑ 북","↑ N"),loc("← 서","← W"),loc("→ 동","→ E")][i],"lane",i,true,unit.side==i)
			button(Rect2(1290,570,134,45),"보관","store_request",null,g.can_store(selected))
			button(Rect2(1432,570,137,45),"상세","unit_details")
		else: button(Rect2(1290,570,279,45),"상세","unit_details")
	elif not inspected.is_empty():
		focus_panel(Rect2(1276,280,307,240))
		image_fit("enemy_"+inspected.id,Rect2(1292,292,76,83))
		txt(inspected.name,1380,323,21,RED,185)
		txt("HP %d / %d" % [Battle.display_stat(inspected.hp),Battle.display_stat(inspected.max)],1290,400,20,IVORY,280)
		bar(Rect2(1290,411,279,8),inspected.hp/inspected.max,RED)
		var special_label=g.tactic_name(inspected,language=="en")
		txt(inspected.skill if special_label=="" else special_label+" · "+inspected.skill,1290,449,17,MUTED,280)
		button(Rect2(1290,468,279,39),"선택 해제","deselect")
	elif prep:
		focus_panel(Rect2(1276,280,307,130))
		txt("기물을 선택하세요",1429,312,22,GOLD,280,true)
		txt("생산 +%dG / +%dM" % [inc.gold,inc.mana],1429,345,22,GREEN,280,true)
		txt("성벽 +%dG / +%dM" % [inc.wall_gold,inc.wall_mana],1429,374,17,MUTED,280,true)
	if prep and not unit.is_empty() and action=="select" and drag_origin==Battle.INVALID:
		# Context menu is confined to the central playfield and disappears in target-pick modes.
		var origin=cell(selected)
		var px=clampf(origin.x+44,320,1094)
		if origin.x>1000: px=clampf(origin.x-174,320,1094)
		var is_producer=g.producers().has(selected)
		var py=clampf(origin.y-95,98,468 if not is_producer else 490)
		focus_panel(Rect2(px,py,166,184 if is_producer else 226))
		button(Rect2(px+8,py+8,150,38),"이동","move",null,g.moves_left()>0)
		button(Rect2(px+8,py+50,150,38),"체인","link",null,true,true)
		var candidates=g.merge_candidates(selected)
		var merge_ready=candidates.board.size()+candidates.reserve.size()>=2
		button(Rect2(px+8,py+92,150,38),"3합성" if merge_ready else "진화","merge_prompt" if merge_ready else "unit_growth",null,true,merge_ready)
		button(Rect2(px+8,py+134,150,38),"체인 해제" if g.producers().has(selected) else "스킬 · "+g.skill_mode_name(unit),"unlink_pick" if g.producers().has(selected) else "skill_mode")
		if not is_producer:
			for i in range(3):
				button(Rect2(px+8+i*51,py+178,48,36),["↑","←","→"][i],"lane",i,true,unit.side==i)
		# Guide describes current status, not a mandatory linear upgrade recipe.
		focus_panel(Rect2(327,678,940,90))
		var visible_recipes=known_recipes(unit.t)
		var first=unit.myth if unit.myth!="" else (visible_recipes.front() if not visible_recipes.is_empty() else "")
		txt(loc("신화 합성 조건 · ","Mythic fusion · ")+recipe_conditions(first),797,703,17,GOLD,913,true)
		var stages=["기본","성장 · 합성","각성 · 진화","신화 합성","초월"]
		for i in range(5):
			var xx=341+i*183
			nine_frame(Rect2(xx,719,170,36),"r18_ui_selected" if i==stage_of(unit) else "r18_ui_button")
			txt(stages[i],xx+85,743,18,GOLD if i==stage_of(unit) else MUTED,165,true)
	if prep and time<wave_reward_until and modal=="":
		focus_panel(Rect2(490,87,620,42))
		txt(wave_reward_text,800,116,22,GOLD,600,true)
	if prep and g.mythic_count()>0:
		button(Rect2(1276,703,307,43),"신화 마나 우선 "+("ON" if g.mythic_priority else "OFF"),"mana_priority",null,true,g.mythic_priority)
	# Short contextual guidance, two primary actions. Never block a normal round with a tutorial modal.
	focus_panel(Rect2(0,775,1600,125))
	if prep:
		if summon_reveal.active(time) and modal=="":
			# Draw all card layers together below the native HUD. It never captures input.
			var was_capturing=ui_capture
			ui_capture=false
			summon_reveal.draw_card(self)
			ui_capture=was_capturing
		elif reveal_until>time and reveal_type!="" and reveal_recipe=="":
			var progress=clampf(1.0-(reveal_until-time)/0.78,0,1)
			focus_panel(Rect2(540,160,520,100))
			if not reduced_fx:
				image_fit("r29_fx_summon_"+str(mini(5,int(progress*6))),Rect2(557,168,86,86))
			image_fit("piece_"+reveal_type,Rect2(566,163,76,88))
			txt(localize(reveal_rank)+" · "+localize(reveal_name)+loc(" 소환!"," summoned!"),650,213,24,GOLD if reveal_rank in ["희귀","초월"] else (Color("e3a2ff") if reveal_rank=="신화" else IVORY),390)
			txt("배치 또는 보관 · 40G",650,237,17,MUTED,390)
		var placing=action=="deploy" and reserve_index>=0 and reserve_index<g.reserve.size()
		var instruction=loc("드래그로 이동 · 기물 위에 놓아 자리 교환", "Drag to move · drop on another piece to swap")
		if placing:
			var drawn=g.reserve[reserve_index]
			image_fit("piece_"+drawn.t,Rect2(20,778,40,40))
			instruction=localize(g.name_of(drawn.full) if drawn.has("full") else Battle.NAMES[drawn.t])+loc(" 획득! 빈 칸을 선택"," acquired! Choose an empty cell")
		elif action=="link": instruction="연결할 기물 선택 · 연결 후 자동 종료"
		elif action=="unlink_pick": instruction="붉게 표시된 연결 대상 선택 · 해제"
		elif action=="move": instruction="이동할 칸을 선택"
		elif action=="fusion": instruction=loc("신화 합성 · 재료 선택 %d / 3","Mythic fusion · select %d / 3") % fusion.size()
		elif selected!=Battle.INVALID and not g.tile_at(selected).is_empty():
			var land=g.tile_at(selected)
			instruction=localize(land.name)+" · "+localize(land.desc)
		elif g.board.has(selected) and g.board[selected].t=="P":
			instruction=loc("폰 체인 ↑ ← → · 연결 폰 한 개당 최대 인구 +4","Pawn links ↑ ← → · +4 capacity per linked pawn")
		elif pop.used>=pop.cap: instruction="인구 가득 참 · 추가 기물은 보관함"
		elif g.wave==2: instruction="폰을 연결하면 골드와 인구가 증가"
		elif g.wave==3: instruction="비숍 체인으로 마나를 확보"
		elif g.wave==4: instruction="같은 기물 3개를 합성해 강화"
		elif g.wave==5: instruction="성벽 강화로 방어와 체인 생산을 동시에 성장"
		if g.training and not placing and action=="select" and selected==Battle.INVALID: instruction=training_hint()
		if save_status!="": txt(save_status,30,770,13,MUTED,280)
		if g.training and g.wave>=5 and action=="select": txt(loc("학습 지원 · 마나 최소 30 / 인구 +8","Training support: min. 30 mana / +8 population"),920,766,15,GOLD,500,true)
		var tx=65 if placing else 24
		txt(instruction,tx,804,21,IVORY,650)
		txt(g.notice,710,804,17,RED if "부족" in g.notice else MUTED,735)
		if action!="select": button(Rect2(1460,780,118,30),"취소","select")
		button(Rect2(24,819,440,67),"랜덤 소환 · 40 G","summon_random",null,g.gold>=Battle.SUMMON_COST and g.reserve.size()<24 and not placing,false,"S")
		button(Rect2(477,819,274,67),loc("보관함 %d/24","Reserve %d/24") % g.reserve.size(),"reserve",null,true,false,"B")
		if g.training and g.training_gate()!="":
			button(Rect2(763,819,324,67),loc("신화·초월 체험","Training lesson"),"training_lesson",null,true,true)
		elif not unit.is_empty() and not placing:
			button(Rect2(763,819,324,67),"기물 성장 · 상세","unit_growth")
		else:
			txt("기물을 선택해 성장 메뉴를 열기",925,860,18,MUTED,310,true)
		button(Rect2(1100,819,478,67),"전투 시작  ▶","start",null,pop.used<=pop.cap and not placing and reward_modal_pending()=="" and g.training_gate()=="",true,"SPACE")
	else:
		txt("WAVE %02d" % g.wave,28,817,30,GOLD,260)
		txt(loc("%d / %d 처치","%d / %d defeated") % [g.wave_kills,g.wave_enemy_total],285,817,27,IVORY,350)
		bar(Rect2(30,843,570,12),float(g.wave_kills)/maxi(1,g.wave_enemy_total),GREEN)
		txt(loc("마나 %d · 스킬 %d회","Mana %d · Casts %d") % [g.battle_mana,g.casts],665,831,23,BLUE,430)
		button(Rect2(1181,790,400,92),"재개 ▶" if paused else "일시 정지 Ⅱ","start",null,g.phase=="battle",true,"SPACE")

func daily_seed():
	var date=Time.get_date_dict_from_system(true)
	return (int(date.year)*10000+int(date.month)*100+int(date.day))%999999+1

func draw_menu():
	if tex.has("ui_menu_art"): draw_texture_rect(tex.ui_menu_art,Rect2(0,0,W,H),false,Color(0.91,0.91,0.96))
	else: draw_rect(Rect2(0,0,W,H),NAVY)
	draw_rect(Rect2(0,0,W,H),Color(0.02,0.04,0.10,0.18))
	focus_panel(Rect2(52,52,630,790))
	image_fit("piece_K",Rect2(311,73,112,112))
	txt("CHESS INFINITY",367,230,57,GOLD,570,true,title_font)
	txt("CROWN OF THE RIFT  /  R38",367,260,20,MUTED,570,true,title_font)
	txt(loc("세 전선을 지켜 왕국을 완성하라.","Defend three fronts. Build your kingdom."),367,292,22,IVORY,570,true)
	button(Rect2(93,310,548,53),loc("저장된 원정 이어하기","Continue saved expedition"),"resume_run",null,run_saved,run_saved)
	button(Rect2(93,373,548,70),loc("왕립 학원 · 튜토리얼 15웨이브","Royal Academy · 15-wave tutorial"),"tutorial_start",null,true,not training_completed,loc("신화 소환 · 초월 체험 · 졸업","Summon a mythic · experience transcendence"))
	button(Rect2(93,451,548,70),loc("정규 원정 · 100웨이브","Campaign · 100 waves"),"new","campaign",training_completed,training_completed,loc("당신만의 신화와 초월을 완성하세요","Build your own mythic and transcendent army") if training_completed else loc("튜토리얼 15웨이브 클리어 후 개방","Unlock by completing the tutorial"))
	button(Rect2(93,530,267,58),loc("무한 모드","Endless"),"new","endless",training_completed)
	button(Rect2(374,530,267,58),loc("일일 시드 도전","Daily challenge"),"daily_run",null,training_completed)
	button(Rect2(93,600,267,54),loc("설정","Settings"),"settings")
	button(Rect2(374,600,267,54),loc("영웅 도감","Hero codex"),"codex")
	button(Rect2(93,666,267,54),loc("난이도","Difficulty")+" · "+localize(g.progression.difficulties[g.difficulty].name),"demo_options")
	button(Rect2(374,666,267,54),loc("왕국의 맹세","Royal oath"),"oath_options")
	button(Rect2(93,732,267,52),loc("게임 방법","How to play"),"help")
	button(Rect2(374,732,267,52),loc("게임 종료","Quit game"),"quit_game")
	txt(loc("왕립 학원 졸업 완료" if training_completed else "첫 원정: 왕립 학원부터 시작", "Academy graduated" if training_completed else "First expedition: begin with the Academy"),367,817,18,GREEN if training_completed else GOLD,560,true)
	focus_panel(Rect2(1030,630,520,196))
	txt(loc("왕국의 성장","Your path to power"),1290,663,25,GOLD,490,true)
	for i in range(3):
		var keys=["piece_Q","mythic_BKQ","relic_BKQ"]
		var labels=[loc("기본 기물","Base piece"),loc("신화","Mythic"),loc("초월","Transcendent")]
		image_fit(keys[i],Rect2(1050+i*165,679,150,105))
		txt(labels[i],1125+i*165,807,19,IVORY,147,true)
		if i<2: txt("→",1204+i*165,750,22,GOLD,34,true)
	if save_status!="": txt(save_status,800,870,16,GOLD,600,true)

func known_recipes(piece_type):
	return g.legacy.mythics.filter(func(key): return key.contains(piece_type))

func recipe_conditions(key):
	if not g.legacy.mythics.has(key) or not Battle.Mythic.RECIPES.has(key): return "???"
	var pieces=[]
	for t in key: pieces.append(localize(Battle.NAMES[t]))
	var conditions=loc("비체인·비신화 Lv.3+","Unlinked non-mythics Lv.3+")+" "+" + ".join(pieces)+"  ·  %d M" % Battle.FUSION_MANA
	if Battle.Mythic.RECIPES[key].get("mythic_only",false): conditions+=loc(" · 신화 난이도"," · Mythic difficulty")
	return localize(Battle.Mythic.RECIPES[key].name)+"  /  "+conditions

func draw_hero_codex():
	var jobs=g.progression.jobs
	var pages=ceili(jobs.size()/4.0)
	codex_page=clampi(codex_page,0,pages-1)
	txt(loc("영웅 도감", "Hero codex"),800,251,32,GOLD,560,true)
	for slot in range(4):
		var index=codex_page*4+slot
		if index>=jobs.size(): break
		var job=jobs[index]
		var x=390+(slot%2)*411
		var y=281+floori(slot/2.0)*165
		var opened=g.unlocked.has(job.id)
		focus_panel(Rect2(x,y,402,153))
		nine_frame(Rect2(x+12,y+15,95,118),"r18_ui_mythic" if opened else "r18_ui_button")
		image_fit("job_"+job.id,Rect2(x+15,y+22,89,102))
		txt(job.name,x+118,y+32,23,IVORY,265)
		txt(job.role+" · "+job.desc,x+118,y+57,16,MUTED,265)
		txt("ATK ×%.2f  ·  HP ×%.2f" % [job.atk,job.hp],x+118,y+84,16,GOLD,265)
		txt(g.job_condition(job),x+118,y+110,15,IVORY,265)
		var status=loc("해금 완료","Unlocked") if opened else loc("잠금 %d/%d","Locked %d/%d") % [mini(g.job_progress(job),job.goal),job.goal]
		txt(status,x+118,y+134,15,GREEN if opened else MUTED,265)
	button(Rect2(402,643,170,44),loc("신화 도감","Mythic codex"),"mythics")
	button(Rect2(595,643,145,44),"이전","codex_prev",null,codex_page>0)
	txt("%d / %d" % [codex_page+1,pages],800,674,19,IVORY,100,true)
	button(Rect2(860,643,145,44),"다음","codex_next",null,codex_page+1<pages)

func draw_modal():
	hits.clear()
	draw_rect(Rect2(0,0,W,H),Color(0.02,0.04,0.09,0.83))
	panel(Rect2(365,188,870,520),Color("17233a"))
	draw_line(Vector2(395,266),Vector2(1205,266),Color("a88b58"),1,true)
	if modal not in ["evolution","run_reward"]: button(Rect2(1166,204,50,40),"×","close")
	if modal=="settings":
		txt(loc("게임 설정","Settings"),800,252,32,GOLD,740,true)
		txt(loc("언어","Language"),420,302,24,IVORY,210)
		button(Rect2(680,278,220,54),"한국어","language_pick","ko",true,language=="ko")
		button(Rect2(922,278,220,54),"English","language_pick","en",true,language=="en")
		var volume_rows=[[loc("전체 음량","Master"),"master",master_volume],[loc("배경 음악","Music"),"music",music_volume],[loc("효과음","Sound effects"),"sfx",sfx_volume]]
		for i in range(3):
			var row=volume_rows[i]
			var yy=354+i*69
			txt(row[0],420,yy+27,22,IVORY,220)
			button(Rect2(681,yy,56,48),"−","volume_change",[row[1],-10],row[2]>0)
			bar(Rect2(750,yy+18,250,12),float(row[2])/100.0,GOLD)
			txt(str(row[2])+"%",875,yy+48,15,MUTED,120,true)
			button(Rect2(1016,yy,56,48),"+","volume_change",[row[1],10],row[2]<100)
		button(Rect2(420,572,345,51),loc("전체 음소거","Mute all")+" · "+("ON" if muted else "OFF"),"sound",null,true,muted)
		button(Rect2(780,572,360,51),loc("연출 간소화","Reduced effects")+" · "+("ON" if reduced_fx else "OFF"),"fx_toggle",null,true,reduced_fx)
		txt(loc("설정은 자동 저장됩니다. 영어는 주요 UI·학습 안내 우선 지원.","Settings auto-save. English covers core UI and tutorial; some text remains Korean."),800,649,16,MUTED,780,true)
		button(Rect2(657,664,286,36),loc("완료","Done"),"close",null,true,true)
	elif modal=="training_lesson":
		var gate=g.training_gate()
		var mythic=gate=="mythic"
		txt(loc("신화 소환 체험" if mythic else "초월 공명 체험","Mythic summoning lesson" if mythic else "Transcendence lesson"),800,252,32,GOLD,740,true)
		image_fit("mythic_BKQ" if mythic else "relic_BKQ",Rect2(695,287,210,210))
		txt(loc("천상의 여제","Celestial Empress"),800,511,28,GOLD,740,true)
		txt(loc("Lv.3 이상 영웅 3명과 마나 10으로 신화 합성","Fuse 3 Lv.3+ heroes using 10 mana.") if mythic else loc("신화 영웅 + 해당 전용무기 = 초월 공명","A mythic hero + matching weapon = transcendence."),800,549,21,IVORY,760,true)
		txt(loc("학습용 확정 체험 · 본편에서는 직접 성장하고 무기를 획득합니다.","Guaranteed practice loan. Earn heroes and weapons in the campaign."),800,581,18,MUTED,770,true)
		button(Rect2(508,611,584,68),loc("신화 영웅 체험 소환" if mythic else "전용무기 장착 · 초월 체험","Summon training mythic" if mythic else "Equip weapon · transcend"),"training_claim",null,true,true)
	elif modal=="training_intro":
		txt(loc("왕립 학원에 오신 것을 환영합니다","Welcome to the Royal Academy"),800,252,32,GOLD,740,true)
		var lessons=[["piece_Q",loc("W1~4 · 소환과 체인","W1–4 · Summon & link")],["mythic_BKQ",loc("W5 · 신화 체험","W5 · Mythic lesson")],["relic_BKQ",loc("W10 · 초월 체험","W10 · Transcendence")]]
		for i in range(3):
			image_fit(lessons[i][0],Rect2(430+i*260,298,220,185))
			txt(lessons[i][1],540+i*260,510,20,GOLD,245,true)
		txt(loc("15웨이브를 클리어하면 정규 원정 100웨이브가 열립니다.","Clear all 15 waves to unlock the 100-wave campaign."),800,554,21,IVORY,780,true)
		txt(loc("체험 기물·전용무기·보상은 본편으로 이전되지 않습니다.","Practice heroes, weapons and rewards never carry over."),800,582,18,MUTED,780,true)
		button(Rect2(570,612,460,64),loc("첫 소환 시작","Begin training"),"close",null,true,true)
	elif modal=="run_reward":
		var is_relic=g.run_reward_kind=="relic"
		txt("보스 유물 선택" if is_relic else "왕국 축복 선택",800,252,32,GOLD,740,true)
		for i in range(g.run_reward_choices.size()):
			var item=g.run_reward_choices[i]
			var x=405+i*267
			panel(Rect2(x,286,245,286),Color("26354e"),Color(item.color))
			image_fit("r29_reward_"+item.id,Rect2(x+58,305,129,129))
			txt(item.name,x+122,480,25,Color(item.color),230,true)
			txt(item.desc,x+122,521,19,IVORY,230,true)
			button(Rect2(x,581,245,56),"선택하기","reward_pick",item.id,true,true)
		txt("이번 원정만 유지 · 기존 전용무기와 별개",745,664,17,MUTED,660,true)
		button(Rect2(1055,645,150,37),"건너뛰기","reward_pick","skip")
	elif modal=="reward_inventory":
		txt("이번 원정의 축복과 유물",800,252,30,GOLD,740,true)
		for i in range(g.run_rewards.size()):
			var item=g.run_rewards[i]
			var xx=410+(i%2)*394
			var yy=288+int(i/2)*115
			image_fit("r29_reward_"+item.id,Rect2(xx,yy,68,68))
			txt(item.name,xx+80,yy+27,21,Color(item.color),293)
			txt(item.desc,xx+80,yy+55,17,IVORY,293)
		if g.run_rewards.is_empty(): txt("획득한 축복이나 유물이 없습니다.",800,430,22,MUTED,700,true)
	elif modal=="more":
		txt("일시 정지 · 왕국 메뉴",800,252,32,GOLD,740,true)
		var entries=[["게임 방법","help"],["전투 분석","report"],["전술 / 편성","tactics"],["신화 합성","fusion"],["신화 / 초월","formation"],["활성 시너지","active_synergies"],["도감","codex"],["고급 메뉴","advanced"],["설정","settings"],["연출: "+("간소" if reduced_fx else "전체"),"fx_toggle"],["메인 메뉴","menu_confirm"]]
		for i in range(entries.size()):
			var entry=entries[i]
			button(Rect2(408+(i%3)*265,282+int(i/3)*88,252,72),entry[0],entry[1],null,entry[1]!="fusion" or g.phase=="prep")
	elif modal=="advanced":
		txt("고급 전략",800,252,32,GOLD,740,true)
		var entries=[["체인 도감","synergy"],["신화 도감","mythics"],["특수 타일","tiles"],["도전 과제","challenges"],["공략 복사","share"],["학습 안내","tutorial"],["소환 확률","summon_odds"],["시작 캐릭터","starters"],["전술 교리","doctrine"],["합동 궁극기","joint"],["전용무기","weapons"],["이전","more"]]
		for i in range(entries.size()):
			button(Rect2(400+(i%3)*270,285+int(i/3)*87,260,69),entries[i][0],entries[i][1])
	elif modal=="oath_options":
		txt("왕국의 맹세",800,252,32,GOLD,740,true)
		var oath_labels=["황금 · 생산 체인","철벽 · 왕궁 무피해","군단 · 전투 병력"]
		for i in range(3):
			var oath=Battle.OATHS[i]
			var xx=410+i*262
			image_fit("r28_oath_"+oath,Rect2(xx+82,302,88,88))
			button(Rect2(xx,405,250,68),oath_labels[i],"oath_pick",oath,true,g.chosen_oath==oath)
			var key="demo:%d:%s" % [g.difficulty,oath]
			txt("15웨이브 최고 %d개" % int(g.legacy.oath_records.get(key,0)),xx+125,508,17,MUTED,245,true)
		txt("매 웨이브 목표 달성 시 인장 +1 · 경제 보너스 없음",800,560,21,IVORY,760,true)
		button(Rect2(590,595,420,60),"확인","close",null,true,true)
	elif modal=="demo_options":
		txt("원정 난이도",800,252,32,GOLD,740,true)
		for i in range(5):
			button(Rect2(410+i*158,330,150,105),g.progression.difficulties[i].name,"difficulty",i,true,g.difficulty==i)
		txt("처음이라면 이야기 또는 일반을 추천합니다.",800,500,23,IVORY,740,true)
		button(Rect2(590,572,420,70),"확인","close",null,true,true)
	elif modal=="walls":
		txt("성벽 강화 · 방어와 생산",800,252,32,GOLD,740,true)
		var wall_inc=g.income()
		var economy=g.wall_economy()
		txt("현재 성벽 생산 보너스 +%d G / +%d M · 기본 생산 +%d%%" % [wall_inc.wall_gold,wall_inc.wall_mana,roundi(economy.rate*100)],800,298,20,GREEN,780,true)
		for i in range(3):
			var w=g.walls[i]
			var x=415+i*260
			var next_inc=g.income(i)
			var next_rate=clampi(w.lv-1,0,Battle.WALL_ECON_LEVEL-1)*4
			txt(Battle.SIDES[i]+"쪽  Lv.%d" % w.lv,x+120,334,25,GOLD,230,true)
			bar(Rect2(x,347,240,12),w.hp/w.max,GREEN if w.hp>0 else RED)
			txt("%d / %d" % [Battle.display_stat(w.hp),Battle.display_stat(w.max)],x+120,384,20,IVORY,240,true)
			txt("생산 +%d%%" % next_rate,x+120,410,18,GREEN,240,true)
			var benefit="다음 생산 +%dG / +%dM" % [next_inc.gold-wall_inc.gold,next_inc.mana-wall_inc.mana]
			if w.lv>=Battle.WALL_ECON_LEVEL: benefit="경제 최대 · 방어만 강화"
			elif wall_inc.count==0: benefit="체인 연결 시 생산 보너스"
			button(Rect2(x,425,240,70),"강화 · %d G" % (20+w.lv*15),"wall",i,g.phase=="prep" and g.gold>=20+w.lv*15 and w.lv<20,false,benefit)
			button(Rect2(x,505,240,58),"수리","repair",i,g.phase=="prep" and g.gold>=12 and w.hp<w.max,false,"12 G")
		txt("성벽 Lv.6까지 경제 성장 · 이후 방어 강화만 적용",800,600,19,MUTED,780,true)
		txt("생산 체인 필요 · 두 강화 단계마다 +1 M",800,628,18,GREEN,780,true)
		txt(loc("성벽 붕괴: 돌파 적 ×1.8 · 생산 시설 피격 및 생산 감소","Breach: enemies ×1.8 · production facilities raided"),800,660,18,RED,750,true)
	elif modal=="summon_odds":
		txt("무작위 소환 · 40 G",800,252,32,GOLD,740,true)
		for i in range(6):
			var t=Battle.TYPES[i]
			var xx=415+(i%3)*260
			var yy=285+int(i/3)*155
			focus_panel(Rect2(xx,yy,250,145))
			image_fit("piece_"+t,Rect2(xx+12,yy+8,100,126))
			txt(Battle.NAMES[t],xx+122,yy+52,23,IVORY,115)
			txt((str(Battle.SUMMON_WEIGHTS[i])+"%" if g.training else "%.4f%%" % (Battle.SUMMON_WEIGHTS[i]*0.9949)),xx+122,yy+88,20,GOLD,115)
		txt(loc("학원: 기본 기물만 무작위 소환 · W5/W10 확정 체험","Academy: normal summons only · guaranteed lessons W5/W10") if g.training else loc("신화 Lv.5 0.50% · 초월 Lv.5 0.01% · 나머지 99.49%","Mythic Lv.5 0.50% · Transcendent Lv.5 0.01% · normal 99.49%"),800,630,19,GOLD,770,true)
		txt(loc("초월 직접 소환은 전용무기를 지급하며 활성 초월 1명 제한 유지","Direct transcend grants matching weapon; one active transcendent"),800,660,17,MUTED,770,true)
	elif modal=="merge_prompt" and g.board.has(selected):
		var target=g.board[selected]
		var candidates=g.merge_candidates(selected)
		var reserve_used=mini(2,candidates.reserve.size())
		var valid=candidates.reserve.size()+candidates.board.size()>=2
		txt("동일 기물 3합성",800,252,32,GOLD,740,true)
		for i in range(3):
			image_fit("piece_"+target.t,Rect2(470+i*170,302,130,140))
			txt("Lv.%d" % target.lv,535+i*170,465,24,IVORY,130,true)
		txt("보관함 %d개 · 다른 배치 기물 %d개 소비" % [reserve_used,2-reserve_used],800,515,23,IVORY,740,true)
		txt("선택한 기물 위치 유지 · 생산 체인 보호 · 추가 비용 없음",800,555,20,GREEN,750,true)
		button(Rect2(435,604,350,60),"취소","close")
		button(Rect2(815,604,350,60),"Lv.%d 합성" % (target.lv+1),"merge_confirm",null,valid,true)
	elif modal=="unit_growth" and g.board.has(selected):
		var u=g.board[selected]
		txt(g.name_of(u)+" · 성장",800,252,32,GOLD,740,true)
		image_fit(("relic_" if g.armed(u) else "mythic_")+u.myth if u.myth!="" else ("job_"+u.job if u.job!="" else "piece_"+u.t),Rect2(425,300,230,220))
		txt("현재 Lv.%d" % u.lv,720,334,29,IVORY,450)
		var gc=15+u.lv*12
		var mc=4 if u.lv==2 or u.lv==4 else 0
		button(Rect2(700,370,450,75),"레벨 강화","upgrade",null,u.lv<10 and g.gold>=gc and g.mana>=mc,true,"%d G / %d M" % [gc,mc])
		if g.producers().has(selected) and u.lv<10:
			var current=g.income()
			var next=g.income(-1,selected)
			txt(loc("강화 후 웨이브 생산", "Wave income after upgrade"),538,550,18,GOLD,255,true)
			txt("%d → %d G  /  %d → %d M" % [current.gold,next.gold,current.mana,next.mana],538,580,19,IVORY,265,true)
		var job_hint="기본 직업 Lv.3 · 특수 직업 도감 해금"
		if u.lv<3: job_hint="Lv.3 이상 필요"
		elif g.producers().has(selected): job_hint="생산 체인 연결 해제 필요"
		elif u.myth!="": job_hint="신화 영웅은 직업 진화 불가"
		elif u.job!="": job_hint="Lv.7 전문화 선택"
		button(Rect2(700,465,450,75),"직업 진화 / 특성","jobs",null,true,false,job_hint)
		button(Rect2(700,550,450,64),"신화 합성","fusion",null,u.lv>=3 and u.myth=="" and not g.producers().has(selected))
		if u.myth!="":
			var weapon_text="???"
			if g.legacy.mythics.has(u.myth):
				weapon_text=g.progression.weapons[u.myth].name+loc(" 장착 · 전투 배치 · 활성 초월 최대 1명"," equipped · deploy for combat · one active")
			txt(loc("초월 조건 · ","Transcendence · ")+weapon_text,800,665,18,GOLD,800,true)
		else:
			var known=known_recipes(u.t)
			growth_recipe_index=clampi(growth_recipe_index,0,maxi(0,known.size()-1))
			var key=known[growth_recipe_index] if not known.is_empty() else ""
			txt(loc("신화 합성 조건 · ","Mythic fusion · ")+recipe_conditions(key),800,665,18,GOLD,659,true)
			if known.size()>1:
				button(Rect2(382,638,76,47),"‹","growth_recipe_prev",null,growth_recipe_index>0)
				button(Rect2(1142,638,76,47),"›","growth_recipe_next",null,growth_recipe_index+1<known.size())
	elif modal=="unit_details" and g.board.has(selected):
		var u=g.board[selected]
		var st=g.stats(u)
		var cs=g.combat_stats(u)
		txt(g.name_of(u)+" · 상세 정보",800,252,32,GOLD,740,true)
		txt("공격 %d · 방어 %d · HP %d" % [Battle.display_stat(st.atk),Battle.display_stat(st.def),Battle.display_stat(st.hp)],800,326,26,IVORY,760,true)
		txt("공격 속도 %.2f · 스킬 %d M · 궁극기 %d M / %.2f초" % [cs.rate,g.skill_cost(u,false),g.skill_cost(u,true),g.ultimate_ticks(u)*Battle.STEP_TIME],800,369,20,MUTED,750,true)
		for i in range(3): button(Rect2(450+i*235,405,220,65),Battle.SIDES[i]+"쪽 전선","lane",i,g.phase=="prep" and not g.producers().has(selected),u.side==i)
		button(Rect2(450,490,340,65),"전체 연결 해제","unlink",null,g.phase=="prep" and g.producers().has(selected))
		button(Rect2(810,490,340,65),"보관함으로 이동","store_request",null,g.can_store(selected),false,"이동 1회")
		var tile=g.tile_at(selected)
		if not tile.is_empty(): txt(tile.name+" · "+tile.desc,800,580,19,GREEN,740,true)
		button(Rect2(600,605,400,60),"닫기","close")
	elif modal=="tutorial":
		var lesson=tutorial_steps[tutorial_step]
		txt("왕립 학원 · %d / 10" % (tutorial_step+1),800,252,29,GOLD,740,true)
		txt(lesson[0],800,320,38,IVORY,760,true)
		bar(Rect2(425,350,750,9),(tutorial_step+1)/10.0,GOLD)
		txt(lesson[1],800,411,24,IVORY,750,true)
		txt(lesson[2],800,466,21,GREEN,750,true)
		var live=g.current_synergy_rows()
		var inc=g.income()
		var pop=g.population()
		txt("현재 생산 %d G / %d M · 인구 %d/%d · 시너지 %d종" % [inc.gold,inc.mana,pop.used,pop.cap,live.size()],800,532,20,GREEN,750,true)
		txt("활성: "+("없음" if live.is_empty() else live[0].name)+(" 외 %d종" % (live.size()-1) if live.size()>1 else ""),800,565,20,GOLD,740,true)
		button(Rect2(415,627,170,50),"이전","tutorial_prev",null,tutorial_step>0)
		button(Rect2(600,627,400,50),"게임에서 연습","close",null,true,true)
		button(Rect2(1015,627,170,50),"완료" if tutorial_step==9 else "다음","tutorial_next")
	elif modal=="plan":
		var a=pending_plan.before
		var b=pending_plan.after
		txt("배치 전략 미리보기",800,250,32,GOLD,740,true)
		var rows=[["보유 골드","gold"],["웨이브 골드 생산","income_gold"],["웨이브 마나 생산","income_mana"],["사용 인구","used"],["최대 인구","cap"],["남은 이동","moves"],["다음 이동 타일 보너스","tile_moves"]]
		for i in range(rows.size()):
			var k=rows[i][1]
			var delta=int(b[k])-int(a[k])
			txt(rows[i][0],410,292+i*35,19,IVORY,320)
			txt("%d → %d (%s%d)" % [a[k],b[k],"+" if delta>=0 else "",delta],925,292+i*35,20,GOLD if delta!=0 else MUTED,350,true)
		var added=b.synergies.filter(func(x): return not a.synergies.has(x))
		var lost=a.synergies.filter(func(x): return not b.synergies.has(x))
		txt("활성: "+(" / ".join(added) if not added.is_empty() else "변화 없음"),410,555,16,GREEN,780)
		txt("해제: "+(" / ".join(lost) if not lost.is_empty() else "변화 없음"),410,580,16,RED,780)
		txt(pending_plan.reason if not pending_plan.ok else ("인구수 초과 · 웨이브 시작 전 조정 필요" if b.used>b.cap else "확정 전에는 자원과 이동 횟수가 차감되지 않습니다."),800,610,17,RED if not pending_plan.ok or b.used>b.cap else MUTED,780,true)
		button(Rect2(450,645,320,45),"취소","close")
		button(Rect2(830,645,320,45),"확정","plan_commit",null,pending_plan.ok,true)
	elif modal=="evolution":
		txt("보스 클리어 · 왕국의 진화",800,255,32,GOLD,740,true)
		for i in range(g.evolution_choices.size()):
			var d=g.evolution_choices[i]
			var x=405+i*267
			panel(Rect2(x,290,245,275),Color("26354e"),Color(d.color))
			image_fit("palace_"+str(2+g.progression.kingdom_evolutions.find(d)%4),Rect2(x+25,310,195,132))
			txt(d.name,x+122,477,24,Color(d.color),230,true)
			txt(d.desc,x+122,516,17,IVORY,225,true)
			button(Rect2(x,580,245,60),"진화 선택","evolution_pick",d.id)
		txt("이번 원정 동안 유지 · 반복 선택 가능",800,665,18,MUTED,740,true)
	elif modal=="report":
		var report=g.last_report
		var rows=report.get("rows",[]).duplicate()
		rows.sort_custom(func(a,b): return a.get(report_sort,0)>b.get(report_sort,0))
		txt("웨이브 %s · 전투 분석" % str(report.get("wave","-")),800,250,31,GOLD,740,true)
		for i in range(5):
			button(Rect2(410+i*152,270,145,35),["피해량","회복량","탱킹량","스킬","마나"][i],"report_sort",["damage","heal","tank","casts","mana"][i])
		for i in range(codex_page*7,mini(rows.size(),codex_page*7+7)):
			var r=rows[i]
			txt("%s · %s | 피해 %d · 회복 %d · 피격 %d · 스킬 %d · %d M" % [r.name,Battle.SIDES[r.side],Battle.display_stat(r.damage),Battle.display_stat(r.heal),Battle.display_stat(r.tank),r.casts,r.get("mana",0)],410,340+(i-codex_page*7)*40,19,IVORY,780)
		if rows.is_empty(): txt("완료한 전투의 기록이 여기에 표시됩니다.",800,435,21,MUTED,740,true)
		else: txt("전투 마나 사용 %d / %d M" % [report.get("mana_spent",0),report.get("mana_budget",0)],800,620,20,BLUE,750,true)
		button(Rect2(410,645,140,40),"이전","codex_prev",null,codex_page>0)
		button(Rect2(560,645,140,40),"다음","codex_next",null,(codex_page+1)*7<rows.size())
		button(Rect2(900,645,270,40),"공략 복사","share")
	elif modal=="formation":
		txt("신화 편성 · %d/3 · 초월 최대 1" % g.mythic_count(),800,250,29,GOLD,740,true)
		var f=g.formation()
		txt("왕관의 계승: 초월 궁극기 +40% / 신화 2명 ATK +15%, HP +10%" if f=="crown" else ("삼위일체: 신화 3명 ATK +20%, HP +15%" if f=="trinity" else "전투용 신화 3명 배치 시 편성 시너지 발동"),800,284,17,IVORY,790,true)
		var names=g.mythic_synergies().map(func(d): return d.name)
		txt("추가 시너지: "+(" / ".join(names) if not names.is_empty() else "없음"),800,305,15,GREEN,780,true)
		var row=0
		for pos in g.board:
			var u=g.board[pos]
			if u.myth=="": continue
			var y=322+row*91
			image_fit(("relic_" if g.armed(u) else "mythic_")+u.myth,Rect2(410,y,76,76))
			txt(g.name_of(u)+" · "+Battle.SIDES[u.side]+"쪽",496,y+26,21,GOLD,460)
			var is_prod=g.producers().has(pos)
			var tr=g.mythic_traits(u)
			txt(g.progression.race_names[tr.race]+" · "+g.progression.role_names[tr.role]+(" · 생산 중" if is_prod else (" · 무기 보유" if g.weapons.has(u.myth) else " · 무기 미보유")),496,y+53,17,MUTED,450)
			button(Rect2(970,y+12,200,52),"현재 초월" if g.armed(u) else "초월 지정","ascend",pos,g.phase=="prep" and not is_prod and g.weapons.has(u.myth),g.armed(u))
			row+=1
		button(Rect2(410,645,240,40),"초월 해제","unascend",null,g.phase=="prep")
		button(Rect2(660,645,160,40),"신화 시너지","myth_synergy")
		button(Rect2(830,645,165,40),"전용무기","weapons")
		button(Rect2(1005,645,170,40),"신화 도감","mythics")
	elif modal=="myth_synergy":
		txt("신화 조합 도감 · %d/30 발견" % g.legacy.mythic_synergies.size(),800,250,29,GOLD,740,true)
		var rows=g.progression.mythic_synergies
		var active=g.mythic_synergies().map(func(d): return d.id)
		for i in range(codex_page*5,mini(rows.size(),codex_page*5+5)):
			var d=rows[i]
			var y=294+(i-codex_page*5)*65
			var known=g.legacy.mythic_synergies.has(d.id) or active.has(d.id)
			txt(d.name if known else "미발견 시너지",410,y+15,21,GREEN if active.has(d.id) else GOLD,700)
			txt(d.condition+" · "+g.synergy_text(d) if known else ("종족 조합" if d.kind=="race" else "역할 조합")+" · 신화 전투 병력 3명 필요",410,y+42,17,MUTED,760)
		button(Rect2(410,645,140,40),"이전","codex_prev",null,codex_page>0)
		button(Rect2(560,645,140,40),"다음","codex_next",null,(codex_page+1)*5<rows.size())
		button(Rect2(905,645,270,40),"편성 돌아가기","formation")
	elif modal=="doctrine":
		txt("전선별 전투 교리",800,250,30,GOLD,740,true)
		var rows=g.progression.doctrines
		for i in range(3):
			var j=0
			for k in range(rows.size()):
				if rows[k].id==g.doctrines[i]: j=k
			var d=rows[j]
			var y=300+i*100
			txt(Battle.SIDES[i]+"쪽 · "+d.name,800,y,23,GOLD,650,true)
			txt(d.desc,800,y+30,17,IVORY,650,true)
			button(Rect2(410,y-20,70,60),"‹","doctrine_set",[i,rows[(j+11)%12].id],g.phase=="prep")
			button(Rect2(1120,y-20,70,60),"›","doctrine_set",[i,rows[(j+1)%12].id],g.phase=="prep")
		button(Rect2(410,645,240,40),"전술 돌아가기","tactics")
		button(Rect2(905,645,270,40),"합동 궁극기","joint")
	elif modal=="joint":
		var active=g.joint_options()
		var rows=g.progression.joint_skills
		txt("신화 합동 궁극기 · %d개 조합 준비" % active.size(),800,250,27,GOLD,740,true)
		txt("같은 전선 · 6틱 이내 궁극기 2회 · 전선당 1회",800,283,17,MUTED,740,true)
		for i in range(codex_page*5,mini(rows.size(),codex_page*5+5)):
			var d=rows[i]
			var y=320+(i-codex_page*5)*58
			txt(d.name+" · "+Battle.Mythic.RECIPES[d.pair[0]].name+" + "+Battle.Mythic.RECIPES[d.pair[1]].name,410,y,19,GREEN if active.has(d) else GOLD,780)
			txt(d.mode+" · "+("편성 충족" if active.has(d) else "미편성"),410,y+24,15,MUTED,740)
		button(Rect2(410,645,140,40),"이전","codex_prev",null,codex_page>0)
		button(Rect2(560,645,140,40),"다음","codex_next",null,(codex_page+1)*5<rows.size())
		button(Rect2(905,645,270,40),"전술 돌아가기","tactics")
	elif modal=="tactics":
		txt("3면 전술 배치",800,250,30,GOLD,740,true)
		var v=g.preview()
		var rows=g.lane_summary()
		var th=g.lane_threat()
		for i in range(3):
			var x=405+i*263
			var d=rows[i]
			panel(Rect2(x,280,251,235),Color("202e46"))
			txt(Battle.SIDES[i]+"쪽 · "+("주 보스" if v.boss>=0 and i==v.boss_side else ("중간보스" if v.boss>=0 else "일반 침공")),x+125,310,21,GOLD,240,true)
			txt("위협 지수 %d%%" % roundi(100*th[i]/maxf(1,th.max())),x+125,343,17,MUTED,240,true)
			txt("병력 %d · 신화 %d" % [d.total,d.myth],x+125,375,20,IVORY,240,true)
			txt("탱커 %d · 딜러 %d" % [d.tank,d.dps],x+125,408,17,IVORY,240,true)
			txt("힐러 %d · 제어 %d" % [d.support,d.control],x+125,437,17,IVORY,240,true)
			txt("근접 %d · 원거리 %d" % [d.melee,d.ranged],x+125,466,17,BLUE,240,true)
			txt("근접 병력 부족" if d.melee==0 else "전방 병력 확보",x+125,494,16,RED if d.melee==0 else GREEN,240,true)
		for i in range(3): button(Rect2(405+i*263,535,251,52),["균형 방어","주 보스 집중","성벽 방어"][i],"auto_tactic",["balanced","boss","guard"][i],g.phase=="prep",g.tactic==["balanced","boss","guard"][i])
		txt("체스판 위치·생산 체인·인구수 유지 / 전투 전선만 변경",800,615,16,MUTED,780,true)
		button(Rect2(410,645,230,40),"이전 편성 복원","undo_tactic",null,g.phase=="prep" and not g.tactic_undo.is_empty())
		button(Rect2(655,645,235,40),"전투 교리","doctrine")
		button(Rect2(905,645,270,40),"웨이브 예고","wave_info")
	elif modal=="mythics":
		button(Rect2(402,644,150,40),loc("영웅 도감","Hero codex"),"codex")
		txt("신화 도감 · %d/50 발견" % g.legacy.mythics.size(),800,250,29,GOLD,740,true)
		var keys=Battle.Mythic.RECIPES.keys()
		for i in range(codex_page*5,mini(keys.size(),codex_page*5+5)):
			var k=keys[i]
			var d=Battle.Mythic.RECIPES[k]
			var y=285+(i-codex_page*5)*64
			var known=g.legacy.mythics.has(k)
			panel(Rect2(395,y-2,810,61),Color("29243f") if known else Color("1d2638"))
			if known: image_fit("mythic_"+k,Rect2(410,y,55,55))
			txt(d.name if known else "???",480,y+22,22,GOLD,450)
			txt(recipe_conditions(k),480,y+47,16,MUTED,690)
		button(Rect2(585,645,140,40),"이전","codex_prev",null,codex_page>0)
		button(Rect2(880,645,140,40),"다음","codex_next",null,(codex_page+1)*5<keys.size())
	elif modal=="weapons":
		txt("신화 전용무기 · %d/50 발견" % g.legacy.weapons.size(),800,250,32,GOLD,740,true)
		var keys=g.progression.weapons.keys()
		for i in range(codex_page*5,mini(keys.size(),codex_page*5+5)):
			var k=keys[i]
			var y=278+(i-codex_page*5)*70
			image_fit("relic_"+k,Rect2(402,y,65,65))
			txt(g.progression.weapons[k].name,480,y+22,20,GOLD,690)
			txt(("이번 원정 보유 · " if g.weapons.has(k) else ("도감 발견 · " if g.legacy.weapons.has(k) else "미발견 · "))+g.progression.weapons[k].skill,480,y+49,16,MUTED,690)
		button(Rect2(585,645,140,40),"이전","codex_prev",null,codex_page>0)
		button(Rect2(880,645,140,40),"다음","codex_next",null,(codex_page+1)*5<keys.size())
	elif modal=="store_confirm" and g.board.has(selected):
		txt("생산 기물 보관",800,252,32,GOLD,740,true)
		txt("연결된 체인이 해제되어 자원·인구수가 감소할 수 있습니다.",800,390,23,IVORY,760,true)
		txt("이동 1회 소비 · 레벨과 직업은 유지됩니다.",800,447,20,MUTED,740,true)
		button(Rect2(450,565,330,70),"취소","close")
		button(Rect2(820,565,330,70),"보관 확정","store",null,g.can_store(selected),true)
	elif modal=="active_synergies":
		var rows=g.current_synergy_rows()
		var syn=g.active_buffs if g.phase=="battle" else g.chain_synergies()
		var maxpage=maxi(0,ceili(rows.size()/4.0)-1)
		active_synergy_page=clampi(active_synergy_page,0,maxpage)
		txt("현재 활성 시너지 · %d종" % rows.size(),800,250,32,GOLD,740,true)
		var inc=g.last_income if g.phase=="battle" else g.income()
		txt("웨이브 생산 %d G / %d M · 스킬 비용 -%d M" % [inc.gold,inc.mana,syn.get("discount",0)],800,301,22,IVORY,750,true)
		txt("체인 합산: 관통 +%d · 치명타 +%d%%p · 스킬 피해 +%d%%" % [Battle.display_stat(syn.get("pierce",0)),roundi(syn.get("crit",0)*100),roundi(syn.get("spell",0)*100)],800,333,18,GREEN,750,true)
		txt("공속 +%d%% · 성벽 피해 -%d%% · 골드 +%d%% · 마나 +%d%%" % [roundi(syn.get("rate",0)*100),roundi(minf(0.65,syn.get("guard",0))*100),roundi((syn.get("gold",0)+syn.get("tier",0))*100),roundi((syn.get("mana",0)+syn.get("tier",0))*100)],800,359,17,MUTED,750,true)
		if rows.is_empty(): txt("활성 시너지 없음 · 유효한 3기물 체인을 만들어 보세요.",800,450,22,MUTED,750,true)
		for i in range(active_synergy_page*4,mini(rows.size(),active_synergy_page*4+4)):
			var row=rows[i]
			var y=383+(i-active_synergy_page*4)*58
			panel(Rect2(400,y,800,54),Color("24334d"))
			txt(row.name,418,y+22,21,GOLD,765)
			txt(row.desc,418,y+44,17,IVORY,765)
		button(Rect2(585,644,135,43),"이전","active_synergy_prev",null,active_synergy_page>0)
		txt("%d / %d" % [active_synergy_page+1,maxpage+1],800,674,19,IVORY,115,true)
		button(Rect2(880,644,135,43),"다음","active_synergy_next",null,active_synergy_page<maxpage)
	elif modal=="tiles":
		txt("특수 타일 도감 · 6종",800,250,32,GOLD,740,true)
		for i in range(g.progression.tiles.size()):
			var td=g.progression.tiles[i]
			var x=410+(i%2)*405
			var y=305+int(i/2)*103
			panel(Rect2(x-10,y-20,390,88),Color("24334d"))
			image_fit("terrain_"+td.id,Rect2(x-1,y-10,65,65))
			txt(td.name,x+77,y+9,23,GOLD,290)
			txt(td.desc,x+77,y+40,17,IVORY,286)
		txt("확장 시 새 칸 약 1/6에 생성 · 기존 타일 유지",800,680,18,MUTED,700,true)
	elif modal=="codex" or modal=="jobs" or modal=="synergy":
		if modal=="synergy":
			txt("체인 시너지",800,250,33,GOLD,750,true)
			var rows=[]
			for t in Battle.TYPES:
				var d=g.progression.same[t].duplicate()
				d.condition=Battle.NAMES[t]+" 동종 3연결"
				d.key=t+t+t
				rows.append(d)
			for d in g.progression.mixed:
				var row=d.duplicate()
				row.condition=d.key+" 연속 연결 (세 기물)"
				rows.append(row)
			for i in range(codex_page*5,mini(rows.size(),codex_page*5+5)):
				var d=rows[i]
				var y=282+(i-codex_page*5)*67
				var known=g.legacy.recipes.has(d.key) or g.chain_synergies().get("keys",[]).has(d.key)
				txt(d.name if known else "미발견 시너지",415,y+22,22,IVORY,345)
				txt(d.desc if known else "연결 후 웨이브 클리어",780,y+22,18,GOLD,400)
				txt(d.condition,415,y+48,16,MUTED,745)
			txt("동종 3/5/8/12/16: 추가 생산 +0/10/20/35/50% (최고 단계만)",800,632,15,MUTED,750,true)
			button(Rect2(585,644,135,43),"이전","codex_prev",null,codex_page>0)
			button(Rect2(880,644,135,43),"다음","codex_next",null,codex_page<ceili(rows.size()/5.0)-1)
		else:
			if modal=="codex":
				draw_hero_codex()
				return
			txt("직업 진화 · Lv.3",800,250,32,GOLD,780,true)
			if g.board.has(selected) and g.board[selected].job!="":
				var u=g.board[selected]
				var j=g.job_data(u.job)
				txt(j.name,800,330,30,GOLD,740,true)
				txt("Lv.3 직업 각성 → Lv.5 궁극기 → Lv.7 특성 선택",800,373,22,IVORY,740,true)
				button(Rect2(465,425,320,112),"위력 전문화","choose_talent","power",u.lv>=7 and u.talent=="" and not g.producers().has(selected),u.talent=="power","스킬 피해 +20%")
				button(Rect2(815,425,320,112),"집중 전문화","choose_talent","focus",u.lv>=7 and u.talent=="" and not g.producers().has(selected),u.talent=="focus","스킬 마나 -1 · 최소 1")
				txt("선택 완료 · 이번 원정 유지" if u.talent!="" else "Lv.7부터 하나만 선택 가능",800,582,20,MUTED,740,true)
				return
			var list=g.progression.jobs.filter(func(j): return g.board.has(selected) and j.t==g.board[selected].t)
			var maxpage=maxi(0,ceili(list.size()/4.0)-1)
			codex_page=clampi(codex_page,0,maxpage)
			for i in range(codex_page*4,mini(list.size(),codex_page*4+4)):
				var j=list[i]
				var y=278+(i-codex_page*4)*84
				panel(Rect2(385,y-2,825,80),Color("24334d"))
				image_fit("job_"+j.id,Rect2(395,y,63,70))
				var opened=g.unlocked.has(j.id)
				txt(j.name+" · "+j.role,465,y+22,20,GOLD if opened else MUTED,550)
				txt(g.job_condition(j),465,y+49,17,IVORY,550)
				var reason=g.job_block_reason(selected,j.id)
				var status="진화 가능" if reason=="" else reason
				if not opened: status+=" · %d/%d" % [mini(g.job_progress(j),j.goal),j.goal]
				txt(status+" · "+j.desc,465,y+70,14,GREEN if opened else MUTED,550)
				button(Rect2(1030,y+8,170,60),"진화","choose_job",j.id,reason=="",true)
			button(Rect2(585,644,135,43),"이전","codex_prev",null,codex_page>0)
			txt("%d / %d" % [codex_page+1,maxpage+1],800,674,19,IVORY,100,true)
			button(Rect2(880,644,135,43),"다음","codex_next",null,codex_page<maxpage)
	elif modal=="starters" or modal=="challenges":
		var starter_mode=modal=="starters"
		var rows=g.progression.starters if starter_mode else g.progression.challenges
		var maxpage=ceili(rows.size()/4.0)-1
		codex_page=clampi(codex_page,0,maxpage)
		txt("시작 캐릭터 · %d/30" % g.legacy.starters.size() if starter_mode else "도전 과제 · %d/100" % g.legacy.challenges.size(),800,250,32,GOLD,780,true)
		for i in range(codex_page*4,mini(rows.size(),codex_page*4+4)):
			var row=rows[i]
			var y=278+(i-codex_page*4)*84
			panel(Rect2(385,y-2,825,80),Color("24334d"))
			if starter_mode:
				image_fit("hero_"+row.t,Rect2(395,y,63,70))
				var opened=g.legacy.starters.has(row.id)
				txt(row.name+" · "+Battle.NAMES[row.t],465,y+22,20,GOLD if opened else MUTED,550)
				txt(row.desc,465,y+46,16,IVORY,550)
				var req="기본" if row.unlock=="" else row.unlock
				for ch in g.progression.challenges:
					if ch.id==row.unlock: req=ch.desc
				txt("해금: "+req,465,y+67,15,MUTED,550)
				button(Rect2(1030,y+8,170,60),"선택됨" if g.chosen_starter==row.id else ("선택" if opened else "잠금"),"starter_pick",row.id,opened and screen=="menu",g.chosen_starter==row.id)
			else:
				var opened=g.legacy.challenges.has(row.id)
				txt(row.name,415,y+21,20,GOLD if opened else MUTED,500)
				txt(row.desc+" · %d/%d" % [mini(g.legacy.records.get(row.metric,0),row.goal),row.goal],415,y+47,17,IVORY,745)
				txt(("완료 · " if opened else "미완료 · ")+row.reward,415,y+70,15,GREEN if opened else MUTED,745)
		button(Rect2(585,644,135,43),"이전","codex_prev",null,codex_page>0)
		txt("%d / %d" % [codex_page+1,maxpage+1],800,674,19,IVORY,100,true)
		button(Rect2(880,644,135,43),"다음","codex_next",null,codex_page<maxpage)
	elif modal=="slot":
		txt("ROYAL FORTUNE",800,252,38,GOLD,750,true,title_font)
		txt("웨이브당 첫 회 무료 · 동일 기물 중복 시 레벨 증가",800,289,20,MUTED,800,true)
		if g.reels.is_empty():
			for i in range(3):
				panel(Rect2(475+i*230,318,190,222),Color("25334c"))
				txt("?",570+i*230,459,82,GOLD,150,true,title_font)
			var cost=[0,12,20][mini(g.rolls,2)]
			button(Rect2(587,565,426,75),"무료 슬롯" if g.rolls==0 else "슬롯 돌리기 · %d G" % cost,"roll",null,g.rolls<3 and g.gold>=cost,true)
		else:
			for i in range(3):
				var t=g.reels[i]
				var copies=g.reels.count(t)
				var r=Rect2(475+i*230,318,190,222)
				panel(r,Color("374157") if copies>1 else Color("25334c"))
				if Battle.TYPES.has(t): image_fit("piece_"+t,Rect2(r.position+Vector2(28,16),Vector2(134,128)))
				else: txt(t,r.get_center().x,r.position.y+114,70,GOLD,130,true,title_font)
				var label=Battle.NAMES.get(t,"골드" if t=="G" else "마나")
				button(Rect2(r.position+Vector2(10,151),Vector2(170,57)),label+" "+("Lv."+str(copies) if Battle.TYPES.has(t) else "+"+str(copies*(20 if t=="G" else 10))),"claim",i,true,copies>=2)
			txt("보상 하나를 선택하세요.",800,594,22,GOLD,600,true)
	elif modal=="reserve":
		txt("기물 보관함",800,252,34,GOLD,750,true)
		if g.reserve.is_empty(): txt("보관함이 비어 있습니다.",800,425,23,MUTED,600,true)
		var maxpage=maxi(0,ceili(g.reserve.size()/18.0)-1)
		reserve_page=clampi(reserve_page,0,maxpage)
		for i in range(reserve_page*18,mini(g.reserve.size(),reserve_page*18+18)):
			var p=g.reserve[i]
			var local_i=i-reserve_page*18
			var x=404+(local_i%6)*132
			var y=285+int(local_i/6)*112
			var ready=g.can_redeploy(i)
			var name=g.name_of(p.full) if p.has("full") else Battle.NAMES[p.t]
			var rare=p.get("summon_grade","")
			button(Rect2(x,y,124,96),name+" Lv."+str(p.lv),"deploy",i,ready,rare!="",loc("초월 · 전용무기","Transcendent") if rare=="transcendent" else (loc("신화","Mythic") if p.get("full",{}).get("myth","")!="" else loc("선택 후 빈 칸","Choose empty cell")))
		button(Rect2(585,644,135,43),"이전","reserve_prev",null,reserve_page>0)
		txt("%d / %d" % [reserve_page+1,maxpage+1],800,674,19,IVORY,115,true)
		button(Rect2(880,644,135,43),"다음","reserve_next",null,reserve_page<maxpage)
	elif modal=="wave_info":
		var v=g.preview()
		txt("WAVE %d · %s · SEED %d" % [g.wave,g.progression.difficulties[g.difficulty].name,g.run_seed],800,250,27,GOLD,740,true)
		for i in range(3):
			var x=400+i*270
			panel(Rect2(x,275,255,300),Color("202e46"))
			txt(Battle.SIDES[i]+"쪽",x+127,306,23,GOLD,240,true)
			if v.boss>=0:
				var d=g.catalog.bosses[v.boss] if i==v.boss_side else {}
				for mb in v.midbosses:
					if mb.side==i: d=mb.data
				var st=g.enemy_stats(d)
				txt("주 보스" if i==v.boss_side else "중간보스",x+127,333,21,RED if i==v.boss_side else GOLD,240,true)
				image_fit("enemy_"+d.id,Rect2(x+70,340,115,115))
				txt(d.name.trim_prefix("중간보스 · "),x+127,475,19,IVORY,238,true)
				txt("HP %d · ATK %d · DEF %d" % [Battle.display_stat(st.hp),Battle.display_stat(st.atk),Battle.display_stat(st.def)],x+127,500,14,MUTED,240,true)
				txt("물리 %d%% · 마법 %d%%" % [st.physical,st.magic],x+127,523,14,MUTED,240,true)
				txt(d.skill,x+127,548,16,GOLD,240,true)
				txt("일반: "+v.lanes[i][0].name+" / "+v.lanes[i][1].name,x+127,568,12,MUTED,240,true)
			else:
				for j in range(2):
					var d=v.lanes[i][j]
					var st=g.enemy_stats(d)
					var y=318+j*115
					image_fit("enemy_"+d.id,Rect2(x+8,y,55,55))
					txt(d.name,x+67,y+20,17,IVORY,178)
					txt("HP %d / ATK %d / DEF %d" % [Battle.display_stat(st.hp),Battle.display_stat(st.atk),Battle.display_stat(st.def)],x+10,y+72,15,MUTED,235)
					var special_label=g.tactic_name(d,language=="en")
					txt(special_label if special_label!="" else "물리 %d%% / 마법 %d%% / %s" % [st.physical,st.magic,st.element],x+10,y+94,14,GOLD if special_label!="" else MUTED,235)
		if v.boss>=0:
			txt("주 보스 1 + 중간보스 2 · 세 전선 동시 출현",800,615,23,GOLD,750,true)
		elif v.secret:
			var d=g.secret_data(v)
			var st=g.enemy_stats(d)
			txt("%s · %s쪽 · HP %d" % [d.name,Battle.SIDES[v.boss_side],Battle.display_stat(st.hp)],800,615,21,GOLD,750,true)
		else: txt("일반 침공",800,615,21,GOLD,750,true)
		txt("총 일반 적 %d · %s" % [v.count,"전용무기 확정" if v.secret or (g.mode=="demo" and v.boss>=0 and g.wave<g.limit) else "각 전선 2종 교대 출현"],800,659,17,MUTED,740,true)
	elif modal=="help":
		txt("게임 방법",800,251,35,GOLD,780,true)
		var lines=["1. 40G 무작위 소환 후 빈 체스칸에 배치합니다.","2. 기물 선택 → 체인 → 이동 방향상 도달 가능한 아군.","3. 생산 기물은 레벨마다 기본 생산 +50%. 연결 폰 한 개당 인구 +4.","4. 독립 기물은 전선에 출격: 폰/나이트/킹 근접, 룩/비숍/퀸 원거리.","5. 동일 기물 연결 +35%; 이번 체인 마나만 스킬에 사용합니다.","6. 강화 Lv.3 각성 / Lv.5 궁극기 / 영웅 3명 합성 (10M).", "7. 폰 위·좌·우 1칸 · 룩 직선 · 비숍 대각 · 나이트 L · 퀸 직선/대각 · 킹 1칸.","8. 드래그 이동·자리 교환은 각각 이동 1회. 관련 체인은 해제됩니다.","9. 성벽을 강화하면 연결된 체인의 골드·마나 생산이 증가합니다."]
		for i in range(lines.size()): txt(lines[i],405,308+i*43,20,IVORY,790)
	elif modal=="menu_confirm":
		txt(loc("원정을 저장하고 메뉴로 이동할까요?","Save expedition and return to menu?"),800,335,30,GOLD,760,true)
		txt(loc("현재 웨이브와 전투 상태를 자동 저장합니다.","Your current wave and battle state will be saved."),800,384,20,MUTED,750,true)
		button(Rect2(515,480,260,76),"메인 메뉴","leave",null,true,true)
		button(Rect2(825,480,260,76),"계속 플레이","close")
	elif modal=="replace_run":
		txt(loc("새 원정으로 교체할까요?","Replace your saved expedition?"),800,335,30,GOLD,760,true)
		txt(loc("새 원정을 시작하면 기존 이어하기 기록이 덮어쓰기됩니다.","Starting a new expedition replaces the current save."),800,384,20,MUTED,750,true)
		button(Rect2(515,480,260,76),loc("새 원정 시작","Start new"),"confirm_new",null,true,true)
		button(Rect2(825,480,260,76),loc("취소","Cancel"),"close")
	elif modal=="result":
		txt(loc("왕립 학원 졸업!","ACADEMY GRADUATED") if g.training and g.phase=="won" else ("KINGDOM SAVED" if g.phase=="won" else "KINGDOM FALLEN"),800,330,43,GOLD,780,true,title_font)
		txt(loc("웨이브 %d · 처치 %d · 최고 콤보 %d","Wave %d · Kills %d · Best combo %d") % [g.wave,g.kills,g.peak_combo],800,403,24,IVORY,780,true)
		txt("%s · 인장 %d · 등급 %s · 최고 %d" % [g.oath_name(),g.oath_seals,g.oath_medal(),g.oath_record()],800,447,20,GOLD,780,true)
		var best=g.wave_mvp()
		var mvp_text=" · MVP "+str(best.name) if not best.is_empty() else ""
		txt(loc("학습 보상은 본편으로 이전되지 않습니다.","Training rewards do not carry over.") if g.training else ("신규 해금 %d종 · 시드 %d%s" % [g.new_unlocks.size()+g.legacy_new.size(),g.run_seed,mvp_text]),800,476,18,MUTED,780,true)
		if g.training and g.phase=="won":
			button(Rect2(402,500,522,67),loc("정규 원정 시작 · 100웨이브","Begin campaign · 100 waves"),"new","campaign",true,true)
		else:
			button(Rect2(402,500,255,67),loc("다시 도전","Retry"),"new","tutorial" if g.training else g.mode,true,true)
		if not (g.training and g.phase=="won"): button(Rect2(673,500,255,67),"같은 시드 재도전","retry_seed")
		button(Rect2(944,500,255,67),"메인 메뉴","leave")
		button(Rect2(515,590,260,56),"전투 분석","report")
		button(Rect2(825,590,260,56),"공략 복사","share")

func _draw():
	hits.clear()
	if native_ui == null: return
	native_ui.begin_frame()
	ui_capture=false
	if screen=="menu":
		ui_scope="Menu"
		ui_capture=modal==""
		draw_menu()
	else:
		draw_world()
		ui_scope="HUD"
		ui_capture=modal==""
		hud()
	ui_capture=false
	if screen=="battle" and g.phase=="battle" and not g.joint_log.is_empty() and g.clock-g.joint_log.back().tick<4 and modal=="":
		draw_joint_fx(g.joint_log.back())
		panel(Rect2(445,180,410,52),Color("49365d"))
		txt("합동 궁극기 · "+g.joint_log.back().name,650,214,23,GOLD,390,true)
	if screen=="battle" and g.phase=="prep" and modal=="":
		modal=reward_modal_pending()
		if modal=="" and g.training_gate()!="" and action=="select" and training_prompt_wave!=g.wave:
			training_prompt_wave=g.wave
			modal="training_lesson"
	if screen=="battle" and g.phase in ["won","lost"] and modal=="": modal="result"
	if modal!="":
		# A newly raised modal can hide active HUD controls in the same render pass.
		native_ui.begin_frame()
		ui_scope="Popup"
		ui_capture=true
		draw_modal()
		ui_capture=false
	native_ui.finish_frame()

func open_plan(kind,a,b):
	pending_plan=g.planning_preview(kind,a,b)
	pending_plan.kind=kind
	pending_plan.a=a
	pending_plan.b=b
	modal="plan"

func commit_plan():
	if modal!="plan" or pending_plan.is_empty() or not pending_plan.ok: return
	var q=pending_plan
	var ok=false
	match q.kind:
		"buy": ok=g.buy(q.a,q.b)
		"move": ok=g.move(q.a,q.b)
		"link": ok=g.toggle_link(q.a,q.b)
		"link_add": ok=g.add_link(q.a,q.b)
		"link_remove": ok=g.remove_link(q.a,q.b)
	if ok and q.kind in ["buy","move"]: selected=q.b
	if q.kind in ["move","link_add","link_remove","link"]: action="select"
	if ok: save_run()
	pending_plan={}
	modal=""

func perform_link_action(kind,source,target):
	var preview=g.planning_preview(kind,source,target)
	if not preview.ok:
		g.notice=preview.reason
		return
	if preview.after.cap<preview.before.cap or preview.after.income_gold<preview.before.income_gold or preview.after.income_mana<preview.before.income_mana or preview.before.synergies.any(func(x): return not preview.after.synergies.has(x)):
		open_plan(kind,source,target)
	else:
		var done=g.add_link(source,target) if kind=="link_add" else g.remove_link(source,target)
		if done:
			action="select"
			sound("slot")

func dispatch(id,data):
	match id:
		"tutorial_start": dispatch("new","tutorial")
		"resume_run":
			var data_run=read_run()
			if not data_run.is_empty() and g.import_run(data_run):
				summon_reveal.clear()
				reveal_until=0.0
				screen="battle"
				selected=Battle.INVALID
				selected_enemy=-1
				action="select"
				reserve_index=-1
				fusion.clear()
				training_prompt_wave=-1
				paused=g.phase=="battle"
				elapsed=0.0
				modal=reward_modal_pending()
				if g.phase=="prep" and modal=="" and not g.reels.is_empty(): modal="slot"
				apply_audio()
			else: save_status=loc("저장 파일을 읽을 수 없습니다.","Unable to read saved expedition.")
		"confirm_new":
			var next=pending_new
			pending_new=null
			clear_run_save()
			modal=""
			dispatch("new",next)
		"repair_production": g.repair_production(selected)
		"settings": modal="settings"
		"language_pick":
			if data in ["ko","en"]:
				language=data
				save_settings()
		"volume_change":
			match data[0]:
				"master": master_volume=clampi(master_volume+int(data[1]),0,100)
				"music": music_volume=clampi(music_volume+int(data[1]),0,100)
				"sfx": sfx_volume=clampi(sfx_volume+int(data[1]),0,100)
			apply_audio()
			save_settings()
			if data[0]=="sfx": sound("slot")
		"training_lesson":
			if g.training_gate()!="": modal="training_lesson"
		"training_claim":
			var gate=g.training_gate()
			var pos=g.claim_training_lesson()
			if pos!=Battle.INVALID:
				selected=pos
				action="select"
				summon_reveal.show(g.board[pos].myth, gate=="ascension", true, time)
				growth_flash(pos,"ascend" if gate=="ascension" else "summon",loc("초월 공명!","Transcendence!") if gate=="ascension" else loc("신화 소환!","Mythic summon!"))
				sound("awaken")
				modal=""
			else:
				modal=""
				action="select"
		"tutorial": modal="tutorial"
		"reward_inventory": modal="reward_inventory"
		"fx_toggle":
			reduced_fx=not reduced_fx
			save_settings()
		"reward_pick":
			if modal=="run_reward" and g.choose_run_reward(data):
				if data!="skip": sound("awaken")
				modal=reward_modal_pending()
		"more": modal="more"
		"advanced", "demo_options", "oath_options": modal=id
		"oath_pick":
			if screen=="menu" and data in Battle.OATHS: g.chosen_oath=data
		"daily_run":
			if not training_completed: return
			dispatch("new",["demo",daily_seed()])
		"retry_seed":
			var retry_mode="tutorial" if g.training else g.mode
			var retry_seed=g.run_seed
			dispatch("new",[retry_mode,retry_seed])
		"wall_info": modal="walls"
		"quit_game":
			if screen!="battle" or g.phase not in ["prep","battle"] or save_run(): get_tree().quit()
		"deselect":
			selected=Battle.INVALID
			selected_enemy=-1
			action="select"
		"summon_odds": modal="summon_odds"
		"growth_recipe_prev": growth_recipe_index=maxi(0,growth_recipe_index-1)
		"growth_recipe_next": growth_recipe_index+=1
		"unit_growth", "unit_details":
			growth_recipe_index=0
			if g.board.has(selected): modal=id
		"quick_formation":
			g.auto_formation("balanced")
		"skill_mode":
			g.cycle_skill_mode(selected)
		"mana_priority":
			if g.phase=="prep": g.mythic_priority=not g.mythic_priority
		"merge_prompt":
			if g.phase=="prep" and g.board.has(selected): modal="merge_prompt"
		"merge_confirm":
			if g.merge_three(selected):
				growth_flash(selected,"merge","3합성 성공!")
				action="select"
				reserve_index=-1
				sound("awaken")
			modal=""
		"summon_random":
			if action=="deploy": return
			var draw_index=g.random_summon()
			if draw_index>=0:
				reserve_index=draw_index
				reveal_type=g.reserve[draw_index].t
				var drawn=g.reserve[draw_index]
				var grade=drawn.get("summon_grade","")
				reveal_recipe=drawn.get("full",{}).get("myth","")
				reveal_name=g.name_of(drawn.full) if reveal_recipe!="" else Battle.NAMES[reveal_type]
				reveal_rank="초월" if grade=="transcendent" else ("신화" if grade=="mythic" else ("희귀" if reveal_type in ["Q","K"] else ("일반" if reveal_type=="P" else "고급")))
				summon_reveal.clear()
				if reveal_recipe!="":
					summon_reveal.show(reveal_recipe, grade=="transcendent", false, time)
				reveal_until=time+0.78
				var pop=g.population()
				if g.board.size()>=g.n*g.n or (pop.used+(4 if reveal_recipe!="" else int(g.progression.population.costs[drawn.t]))>pop.cap or (reveal_recipe!="" and g.mythic_count()>=3)):
					action="select"
					reserve_index=-1
					var reason="빈 칸 부족" if g.board.size()>=g.n*g.n else ("신화 배치 한도" if reveal_recipe!="" and g.mythic_count()>=3 else "인구수 부족")
					g.notice=reason+" · "+reveal_name+" 보관함에 저장"
				else: action="deploy"
				selected=Battle.INVALID
				sound("awaken" if reveal_recipe!="" else "slot")
		"tutorial_prev": tutorial_step=maxi(0,tutorial_step-1)
		"tutorial_next":
			if tutorial_step==9:
				tutorial_active=false
				modal=""
			else: tutorial_step+=1
		"plan_commit": commit_plan()
		"evolution_pick":
			if g.choose_evolution(data):
				sound("awaken")
				modal=reward_modal_pending()
		"new":
			var target_mode=data[0] if data is Array else data
			if target_mode in ["campaign","endless","demo"] and not training_completed: return
			if screen=="menu" and run_saved:
				pending_new=data
				modal="replace_run"
				return
			tutorial_active=false
			tutorial_step=0
			training_prompt_wave=-1
			var requested_mode=data[0] if data is Array else data
			if requested_mode in ["campaign","endless","demo"] and not training_completed: return
			g.next_seed=int(data[1]) if data is Array else (clampi(seed_input.text.to_int(),0,999999) if screen=="menu" else 0)
			g.reset(requested_mode if requested_mode in ["campaign","endless","demo","tutorial"] else "campaign")
			wave_reward_until=0.0
			wave_reward_text=""
			growth_until=0.0
			growth_pos=Battle.INVALID
			speed=1.0
			summon_reveal.clear()
			reveal_until=0.0
			screen="battle"
			modal=""
			selected=Battle.INVALID
			selected_enemy=-1
			action="select"
			buy_type=""
			reserve_index=-1
			fusion.clear()
			paused=false
			elapsed=0
			apply_audio()
			if g.training: modal="training_intro"
			save_run()
		"difficulty": g.difficulty=int(data)
		"report", "weapons", "formation", "mythics", "myth_synergy", "tactics", "doctrine", "joint":
			codex_page=0
			modal=id
		"doctrine_set": g.set_doctrine(data[0],data[1])
		"auto_tactic": g.auto_formation(data)
		"undo_tactic": g.undo_formation()
		"ascend":
			if g.select_ascension(data):
				growth_flash(data,"ascend","초월 공명!")
				sound("awaken")
				modal=""
		"unascend":
			g.disable_ascension()
		"report_sort":
			report_sort=data
			codex_page=0
		"share":
			DisplayServer.clipboard_set(g.last_build if modal=="report" and g.last_build!="" else g.build_share())
			g.notice="공략 텍스트를 클립보드에 복사했습니다."
		"help": modal="help"
		"tiles": modal="tiles"
		"codex", "jobs", "synergy", "starters", "challenges":
			codex_page=0
			modal=id
		"codex_prev": codex_page=maxi(0,codex_page-1)
		"codex_next": codex_page+=1
		"starter_pick":
			if screen=="menu" and g.legacy.starters.has(data): g.chosen_starter=data
		"active_synergies":
			active_synergy_page=0
			modal="active_synergies"
		"active_synergy_prev": active_synergy_page=maxi(0,active_synergy_page-1)
		"active_synergy_next": active_synergy_page+=1
		"store_request":
			if g.can_store(selected):
				if g.producers().has(selected): modal="store_confirm"
				else: dispatch("store",null)
		"store":
			modal=""
			if g.store_unit(selected):
				selected=Battle.INVALID
				reserve_index=-1
				action="select"
				fusion.clear()
				modal=""
		"choose_job":
			if g.choose_job(selected,data):
				growth_flash(selected,"merge","직업 진화!")
				sound("awaken")
				modal=""
		"choose_talent":
			if g.choose_talent(selected,data): modal=""
		"wave_info":
			wave_page=0
			modal="wave_info"
		"wave_prev": wave_page=maxi(0,wave_page-1)
		"wave_next": wave_page+=1
		"close":
			if modal not in ["evolution","run_reward"]:
				if modal=="plan":
					pending_plan={}
					action="select"
				modal=""
		"leave":
			if g.phase in ["prep","battle"] and not save_run():
				g.notice=save_status
				return
			g.end_training()
			screen="menu"
			modal=""
			apply_audio()
		"menu_confirm": modal="menu_confirm"
		"speed": speed=1 if speed>=3 else speed+1
		"pause": paused=not paused
		"sound":
			muted=not muted
			apply_audio()
			save_settings()
		"buy":
			action="buy"
			buy_type=data
		"link":
			if g.phase=="prep" and g.board.has(selected): action="link" if action!="link" else "select"
		"unlink_pick":
			if g.phase=="prep" and g.producers().has(selected):
				if action=="unlink_pick": action="select"
				else:
					var neighbors=[]
					for edge in g.edges:
						if edge[0]==selected: neighbors.append(edge[1])
						elif edge[1]==selected: neighbors.append(edge[0])
					if neighbors.size()==1:
						action="select"
						perform_link_action("link_remove",selected,neighbors[0])
					else: action="unlink_pick"
		"move":
			if g.phase=="prep" and g.board.has(selected): action="move" if action!="move" else "select"
		"select":
			action="select"
			fusion.clear()
		"unlink":
			g.unlink_all(selected)
			action="select"
			modal=""
		"upgrade":
			if g.upgrade(selected):
				growth_flash(selected,"merge","성장 성공!")
				sound("awaken")
		"lane": g.assign(selected,data)
		"wall":
			if g.wall_upgrade(data): sound("awaken")
		"repair": g.repair(data)
		"slot": modal="slot"
		"roll":
			if g.roll(): sound("slot")
		"claim":
			if g.claim(data): sound("slot")
			modal=""
		"reserve":
			reserve_page=0
			modal="reserve"
		"reserve_prev": reserve_page=maxi(0,reserve_page-1)
		"reserve_next": reserve_page+=1
		"deploy":
			if not g.can_redeploy(data): return
			reserve_index=data
			action="deploy"
			modal=""
		"fusion":
			modal=""
			action="fusion"
			fusion.clear()
		"soldier":
			selected=data
			selected_enemy=-1
		"enemy":
			selected_enemy=data
			selected=Battle.INVALID
		"start":
			if g.phase=="prep":
				if action=="deploy":
					g.notice="배치를 완료하거나 취소해 주세요"
					return
				if reward_modal_pending()!="": modal=reward_modal_pending()
				elif not g.reels.is_empty(): modal="slot"
				elif g.training_gate()!="": modal="training_lesson"
				elif g.begin():
					sound("start")
					action="select"
					paused=false
					elapsed=0
			else: paused=not paused
	if screen=="battle" and g.phase in ["prep","battle"] and id in ["summon_random","training_claim","start","lane","repair_production","wall","repair","reward_pick","evolution_pick","store","merge_confirm","upgrade","ascend","unascend","plan_commit","choose_job","choose_talent","auto_tactic","undo_tactic"]: save_run()
	queue_redraw()

func clear_drag():
	drag_origin=Battle.INVALID
	drag_target=Battle.INVALID
	dragging_piece=false

func request_board_move(source,target):
	if source==target or not g.inside(target) or screen!="battle" or g.phase!="prep" or modal!="": return
	var preview=g.planning_preview("move",source,target)
	if not preview.ok:
		g.notice=preview.reason
		return
	var before=preview.before
	var after=preview.after
	if after.income_gold<before.income_gold or after.income_mana<before.income_mana or after.cap<before.cap or before.synergies.any(func(x): return not after.synergies.has(x)):
		pending_plan=preview
		pending_plan.kind="move"
		pending_plan.a=source
		pending_plan.b=target
		modal="plan"
	elif g.move(source,target):
		selected=target
		action="select"
		save_run()

# A drag starts only on an unhandled board press. Capture its release even over a HUD button.
func _input(event):
	if drag_origin==Battle.INVALID: return
	if event is InputEventMouseMotion:
		var pointer=make_input_local(event).position
		if pointer.distance_to(drag_start)>=8: dragging_piece=true
		if dragging_piece:
			drag_target=cell_at(pointer)
			get_viewport().set_input_as_handled()
			queue_redraw()
	elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and not event.pressed:
		var source=drag_origin
		var pointer=make_input_local(event).position
		var target=cell_at(pointer)
		var moved=dragging_piece or pointer.distance_to(drag_start)>=8
		clear_drag()
		if moved:
			get_viewport().set_input_as_handled()
			request_board_move(source,target)
		queue_redraw()
	elif (event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_RIGHT) or (event is InputEventKey and event.keycode==KEY_ESCAPE):
		clear_drag()

func _unhandled_input(event):
	if event is InputEventKey and event.pressed and not event.echo and modal=="" and screen=="battle":
		if event.keycode==KEY_SPACE:
			dispatch("start",null)
			return
		if g.phase=="prep" and event.keycode==KEY_S:
			dispatch("summon_random",null)
			return
		if g.phase=="prep" and event.keycode==KEY_B:
			dispatch("reserve",null)
			return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_ESCAPE:
		if modal!="" and modal not in ["evolution","run_reward"]:
			if modal=="plan":
				pending_plan={}
				action="select"
			modal=""
		elif modal in ["evolution","run_reward"]: return
		elif screen=="battle" and action!="select":
			action="select"
			fusion.clear()
		elif screen=="battle": modal="menu_confirm"
		return
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_RIGHT and modal=="" and screen=="battle":
		action="select"
		fusion.clear()
		return
	if not (event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT): return
	var mouse=make_input_local(event).position
	for h in range(hits.size()-1,-1,-1):
		if hits[h].r.has_point(mouse):
			dispatch(hits[h].id,hits[h].data)
			return
	if screen!="battle" or modal!="": return
	var pos=cell_at(mouse)
	if pos==Battle.INVALID: return
	if g.phase!="prep":
		if g.board.has(pos):
			selected=pos
			selected_enemy=-1
		return
	match action:
		"buy":
			open_plan("buy",buy_type,pos)
		"deploy":
			if g.deploy(reserve_index,pos):
				selected=pos
				reserve_index=-1
				action="select"
				g.notice="배치 완료 · 기물을 선택해 체인 또는 진화"
		"link", "unlink_pick":
			if selected==pos:
				action="select"
			elif g.board.has(selected) and g.board.has(pos):
				perform_link_action("link_add" if action=="link" else "link_remove",selected,pos)
		"move":
			if pos==selected: action="select"
			else:
				request_board_move(selected,pos)
		"fusion":
			if not g.board.has(pos) or g.board[pos].lv<3 or g.board[pos].myth!="": return
			if fusion.has(pos): fusion.erase(pos)
			else: fusion.append(pos)
			if fusion.size()==3:
				if g.fuse(fusion):
					selected=fusion[0]
					growth_flash(selected,"ascend","신화 각성!")
					sound("awaken")
				fusion.clear()
				action="select"
		_:
			selected=pos
			if g.board.has(pos):
				drag_origin=pos
				drag_start=mouse
	if screen=="battle" and g.phase=="prep": save_run()
	queue_redraw()


func draw_joint_fx(j):
	var t=clampf((g.clock-j.tick+elapsed/0.48)/4.0,0,1)
	var c=Color(Color(j.color),maxf(0.0,(1.0-t)*0.9))
	var center=lane_point(j.side,0.65,0.5)
	var fx=int(j.fx)
	for i in range(3):
		var radius=30+130*t+i*22
		var pts=PackedVector2Array()
		for k in range(49):
			var a=TAU*k/48.0
			pts.append(center+Vector2(cos(a)*radius,sin(a)*radius*0.55))
		draw_polyline(pts,c,3,true)
	var count=8+fx%4*4
	for i in range(count):
		var a=TAU*i/count+t*(2 if fx%2 else -2)
		var rr=40+t*160
		var aa=center+Vector2(cos(a)*rr,sin(a)*rr*0.55)
		var bb=center+Vector2(cos(a)*(rr+35),sin(a)*(rr+35)*0.55)
		glow_line(aa,bb,c,2+fx%3)
		if fx%3==1: glow_line(aa-Vector2(0,95*(1-t)),aa,c,4)
		if fx%3==2: glow_line(center,bb,c,2)

# R36: display-only presentation, no changes to combat numbers or simulation state.
func r36_format_damage(value):
	var digits=str(value)
	var out=""
	for i in range(digits.length()):
		if i>0 and (digits.length()-i)%3==0: out+=","
		out+=digits.substr(i,1)
	return out

# R37: selection and display are visual only; prioritize unseen heroes, then ascended.
func r37_choose_cutin(casts):
	var best={}
	var best_score=-100000
	for cast in casts:
		var rank="asc" if cast.ascended else "myth"
		var id=str(cast.key)+"_"+rank
		if not r37_paths.has("r37_cutin_"+id): continue
		var score=-100*int(r37_cutin_seen.get(id,0))+(10 if cast.ascended else 0)
		if score>best_score:
			best=cast
			best_score=score
	if best.is_empty(): return
	var rank="asc" if best.ascended else "myth"
	r37_cutin_key=str(best.key)+"_"+rank
	r37_cutin_seen[r37_cutin_key]=r37_cutin_seen.get(r37_cutin_key,0)+1
	r36_cutin_until=time+1.15
	r36_cutin_ascended=best.ascended
	r36_cutin_name=best.skill
	r37_cutin_color=Color(best.color)
	r37_cutin_hero=localize(R37Mythic.RECIPES.get(best.key,{}).get("name",best.key))

func draw_r36_cutin():
	var p=clampf(1.0-(r36_cutin_until-time)/1.15,0.0,1.0)
	var fade=minf(1.0,minf(p*8.0,(1.0-p)*5.0))
	var slide=(1.0-minf(1.0,p*5.0))*48.0
	var tint=GOLD if r36_cutin_ascended else r37_cutin_color
	image_fit("r37_cutin_"+r37_cutin_key,Rect2(315-slide,88,350,294),Color(1.0,1.0,1.0,fade*0.88))
	var r=Rect2(620,97,565,86)
	draw_rect(r,Color(0.06,0.025,0.12,fade*0.88))
	draw_rect(r,Color(tint,fade*0.92),false,3)
	draw_rect(r.grow(-5),Color(GOLD,fade*0.6),false,1)
	for x in [r.position.x,r.end.x]:
		var center=Vector2(x,r.get_center().y)
		poly([center+Vector2(0,-12),center+Vector2(9,0),center+Vector2(0,12),center+Vector2(-9,0)],Color(tint,fade),Color(GOLD,fade),2)
	txt(r36_cutin_name,r.get_center().x,147,34,Color(GOLD,fade),r.size.x-34,true,title_font)
	txt(r37_cutin_hero+" · "+loc("초월 궁극기","TRANSCENDENT ULTIMATE" ) if r36_cutin_ascended else r37_cutin_hero+" · "+loc("신화 궁극기","MYTHIC ULTIMATE"),r.get_center().x,170,15,Color(1.0,0.93,0.82,fade),r.size.x-30,true)

# R32: cast visualization runs only after successful simulation casts. It never changes damage or target count.
func draw_r32_cast(cast):
	var progress=clampf(elapsed/0.48,0.0,1.0)
	var origin=soldier_foot(cast.pos)-Vector2(0,22)
	var target=origin if cast.target.is_empty() else enemy_pos(cast.target)-Vector2(0,16)
	var center=origin if cast.mode in ["heal","ward","dragon"] else target
	var tint=Color(cast.color)
	var scale=1.25 if cast.ascended else 1.0
	var extent=(100.0+progress*112.0)*scale
	if reduced_fx:
		draw_arc(center,30.0+progress*28.0,0,TAU,28,Color(tint,0.5*(1.0-progress)),2,true)
		return
	var frame=clampi(int(progress*8),0,7)
	var key="r37_fx_"+str(cast.key)+("_asc_" if cast.ascended else "_myth_")+str(frame)
	var sigil_size=72.0*scale
	image_fit("fx_"+("relic_" if cast.ascended else "mythic_")+cast.key,Rect2(origin-Vector2(sigil_size,sigil_size)*0.5,Vector2(sigil_size,sigil_size)),Color(1,1,1,0.70*(1.0-progress)))
	image_fit(key,Rect2(center-Vector2(extent,extent)*0.5,Vector2(extent,extent)))
	# Directed effects retain the actual cast path, while support never invents damage targets.
	if cast.mode=="pierce" and not cast.target.is_empty():
		mythic_effect(cast.mode,origin,target,tint,progress,cast.ascended)
	# Highlight a bounded set of actual struck targets, never invent enemy locations.
	var visual_targets=cast.get("targets",[])
	if cast.mode in ["chain","pierce","nova","freeze","gold"] and not visual_targets.is_empty():
		var previous=origin
		for i in range(mini(visual_targets.size(),5)):
			var impact=enemy_pos(visual_targets[i])-Vector2(0,16)
			var hit_size=(58.0+progress*34.0)*scale
			image_fit(key,Rect2(impact-Vector2(hit_size,hit_size)*0.5,Vector2(hit_size,hit_size)),Color(1,1,1,0.8))
			if cast.mode=="chain" and progress<0.82:
				mythic_effect("chain",previous,impact,tint,progress,cast.ascended)
				previous=impact
	if cast.mode in ["heal","ward","dragon"]:
		mythic_effect(cast.mode,origin,origin,tint,progress,cast.ascended)
	if cast.mode=="nova" and not cast.target.is_empty():
		var circle_size=154.0*scale
		image_fit("r36_circle_"+str(frame),Rect2(origin-Vector2(circle_size,circle_size)*0.5,Vector2(circle_size,circle_size)))
		if progress>0.12 and progress<0.76:
			var fade=sin(clampf((progress-0.12)/0.64,0.0,1.0)*PI)
			var direction=(target-origin).normalized()
			var normal=Vector2(-direction.y,direction.x)
			for offset in [-1.0,0.0,1.0]:
				var start=origin+normal*offset*7.0*scale
				var finish=target+normal*offset*13.0*scale
				draw_line(start,finish,Color(tint,fade*0.22),26.0*scale,true)
				draw_line(start,finish,Color(tint.lerp(GOLD,0.5),fade*0.76),8.0*scale,true)
				draw_line(start,finish,Color(1.0,1.0,0.89,fade),2.8*scale,true)
			var burst=128.0*scale
			image_fit("r36_star_"+str(frame),Rect2(target-Vector2(burst,burst)*0.5,Vector2(burst,burst)))
	if progress<0.75:
		txt(cast.skill,origin.x,origin.y-38-progress*18,20 if cast.ascended else 17,GOLD if cast.ascended else tint,220,true)

# Visual effects only: distinct spell families, source-specific sigils, and enhanced ascended scale.
func mythic_effect(mode,origin,target,tint,progress,ascended):
	var col=Color(tint,0.8*(1.0-progress))
	var r=(35.0+progress*75.0)*(1.35 if ascended else 1.0)
	match mode:
		"freeze":
			for i in range(6):
				var dir=Vector2.from_angle(TAU*i/6.0)
				var p=target+dir*r*0.55
				poly([p-dir*6,p+Vector2(-7,4),p+dir*r*0.45,p+Vector2(7,4)],Color(col,0.36),col,1.5)
		"pierce":
			var end=target+(target-origin).normalized()*r
			glow_line(origin,end,col,9.0 if ascended else 5.0)
		"chain":
			var previous=origin
			for i in range(1,8):
				var next=origin.lerp(target,float(i)/7.0)+Vector2(0,sin(i*3.0+progress*16.0)*13.0 if i<7 else 0.0)
				glow_line(previous,next,col,3.0)
				previous=next
		"ward","heal":
			for i in range(3):
				draw_arc(origin,r+i*9,PI,TAU,40,col,2,true)
			if mode=="heal":
				for i in range(6):
					var p=origin+Vector2.from_angle(i*TAU/6.0)*r*0.8
					draw_line(p-Vector2(5,0),p+Vector2(5,0),col,2,true)
					draw_line(p-Vector2(0,5),p+Vector2(0,5),col,2,true)
		"dragon":
			for i in range(3):
				draw_arc(target,r+i*11,progress*TAU+i,progress*TAU+i+PI*1.4,40,col,3,true)
		"gold":
			for i in range(8):
				var p=target+Vector2.from_angle(i*TAU/8.0)*r
				draw_circle(p,4.5,col)
		_:
			for i in range(8):
				var p=target+Vector2.from_angle(i*TAU/8.0)*r
				glow_line(p-Vector2(14,48)*(1.0-progress),p,col,2.5)

func read_run():
	for path in [RUN_PATH,RUN_PATH+".bak"]:
		if not FileAccess.file_exists(path): continue
		var f=FileAccess.open(path,FileAccess.READ)
		if f==null or f.get_length()>16000000: continue
		var data=f.get_var(false)
		f.close()
		if g.valid_run(data): return data
	return {}

func save_run():
	if g.simulation_mode: return true
	if screen!="battle" or g.phase not in ["prep","battle"]: return false
	var data=g.export_run()
	if not g.valid_run(data):
		save_status=loc("저장 상태 검사 실패","Save validation failed")
		return false
	var tmp=RUN_PATH+".tmp"
	var f=FileAccess.open(tmp,FileAccess.WRITE)
	if f==null:
		save_status=loc("저장 파일 쓰기 실패","Save write failed")
		return false
	f.store_var(data,false)
	f.flush()
	var error=f.get_error()
	f.close()
	if error!=OK:
		save_status=loc("저장 파일 쓰기 실패","Save write failed")
		return false
	var check=FileAccess.open(tmp,FileAccess.READ)
	if check==null: return false
	var saved=check.get_var(false)
	check.close()
	if not g.valid_run(saved): return false
	var dest=ProjectSettings.globalize_path(RUN_PATH)
	var backup=dest+".bak"
	if FileAccess.file_exists(RUN_PATH):
		# Keep the last valid checkpoint as backup. Do not rotate a corrupt primary over it.
		var old=FileAccess.open(RUN_PATH,FileAccess.READ)
		var old_valid=false
		if old!=null:
			if old.get_length()<=16000000: old_valid=g.valid_run(old.get_var(false))
			old.close()
		if old_valid:
			if FileAccess.file_exists(RUN_PATH+".bak"): DirAccess.remove_absolute(backup)
			if DirAccess.rename_absolute(dest,backup)!=OK: return false
		else: DirAccess.remove_absolute(dest)
	if DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp),dest)!=OK:
		save_status=loc("저장 교체 실패 · 백업 유지","Save replacement failed · backup retained")
		return false
	run_saved=true
	save_status=loc("원정 자동 저장 완료","Expedition saved")
	return true

func clear_run_save():
	if g.simulation_mode: return
	for path in [RUN_PATH,RUN_PATH+".bak",RUN_PATH+".tmp"]:
		if FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	run_saved=false
	save_status=""

func _notification(what):
	if what==NOTIFICATION_WM_WINDOW_FOCUS_OUT: clear_drag()
	if what==NOTIFICATION_WM_CLOSE_REQUEST and screen=="battle" and g.phase in ["prep","battle"]: save_run()
