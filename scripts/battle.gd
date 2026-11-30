extends RefCounted

const Mythic = preload("res://scripts/mythic_data.gd")
const TYPES = ["P","R","B","N","Q","K"]
const NAMES = {"P":"폰","R":"룩","B":"비숍","N":"나이트","Q":"퀸","K":"킹"}
const HERO = {"P":"황금 군주","R":"태양의 수호자","B":"별빛 현자","N":"천둥 기사","Q":"별의 여왕","K":"영원의 왕"}
const DATA = {
	"P":{"hp":100,"atk":18,"def":10,"cost":25,"gold":8,"mana":2,"skill":"방패 강타","ult":"황금 군단","color":"d2c085"},
	"R":{"hp":180,"atk":27,"def":30,"cost":50,"gold":5,"mana":3,"skill":"관통 포격","ult":"태양포","color":"82cbff"},
	"B":{"hp":85,"atk":24,"def":8,"cost":45,"gold":4,"mana":7,"skill":"별빛 폭발","ult":"유성우","color":"c498ff"},
	"N":{"hp":135,"atk":29,"def":16,"cost":45,"gold":6,"mana":4,"skill":"연쇄 돌격","ult":"천둥 폭풍","color":"85dafa"},
	"Q":{"hp":105,"atk":42,"def":12,"cost":85,"gold":9,"mana":8,"skill":"왕실 심판","ult":"초신성","color":"f5a7d7"},
	"K":{"hp":220,"atk":22,"def":40,"cost":95,"gold":7,"mana":6,"skill":"왕의 보호","ult":"신성한 성역","color":"ffd478"}
}
const ROLES = {"P":"방패 보병","R":"공성 사수","B":"마법 사제","N":"돌격 기사","Q":"왕실 마법사","K":"수호 기사"}
const RANGED = ["R","B","Q"]
const COST_MANA = {"P":1,"R":2,"B":2,"N":2,"Q":3,"K":2}
const ULT_MANA = {"P":2,"R":3,"B":4,"N":3,"Q":5,"K":4}
const STAT_DISPLAY_SCALE = 10
const MANA_INCOME_SCALE = 0.40
# R25: investment in walls amplifies existing production, not passive income.
const WALL_ECON_LEVEL = 6
const WALL_ECON_RATE = 0.04
const WALL_ECON_GOLD = 3
const FUSION_MANA = 10
const BOARD_CAP = 10
const PRODUCTION_LEVEL_GAIN = 0.50
const SAME_BONUS = 0.35
const SUMMON_COST = 40
const SUMMON_WEIGHTS = [36,17,17,18,7,5]
# 10,000 equally likely outcomes; special grades are mutually exclusive.
const MYTHIC_ROLL = 50
const TRANSCEND_ROLL = 1
var production_raid_hits = 0
var production_raid_loss = 0.0
var production_raids = []

const DEFAULT_JOBS = ["vanguard","sniper","cleric","assassin","starwitch","guardian"]
const SIDES = ["북","서","동"]
const INVALID = Vector2i(-1,-1)
var tiles = {}
var tile_cursor = 0
var difficulty = 1
var run_seed = 1
var next_seed = 0
var weapons = []
var hero_serial = 0
var ascended_id = -1
var ascension_disabled = false
var wave_formation = ""
var wave_mythic_synergies = []
var breached = [false,false,false]
var evolution_levels = {}
var evolution_choices = []
var kingdom_style = ""
var doctrines = ["standard","standard","standard"]
var wave_doctrines = []
var joint_casts = {}
var joint_used = []
var joint_log = []
var tactic = "manual"
var tactic_undo = {}
var battle_report = {}
var last_report = {}
var last_build = ""
var secret_cleared = 0
var last_drop = ""
var n = 3
var moves_used = 0
var move_tile_credit = 0
var wave = 1
var mode = "campaign"
var limit = 15
var phase = "prep"
var gold = 120
var mana = 6 # persistent preparation reserve only
var battle_mana = 0
var battle_mana_max = 0
var mana_released = 0
var mythic_priority = true
const MANA_PULSES = 5
const MANA_PULSE_TICKS = 4
var mana_spent = 0
var casts = 0
var palace = 250.0
var palace_max = 250.0
var board = {}
var edges = []
var walls = []
var enemies = []
var pending = []
var catalog = {}
var rng = RandomNumberGenerator.new()
var simulation_mode=false
# R33 tutorial uses demo curves but never persists loaned rewards or discoveries.
var training=false
var training_mythic_claimed=false
var training_ascension_claimed=false
var training_legacy_snapshot={}
var training_unlocked_snapshot=[]
var training_previous_difficulty=1
const TRAINING_RECIPE="BKQ"

func end_training():
	if not training: return
	legacy=training_legacy_snapshot.duplicate(true)
	unlocked=training_unlocked_snapshot.duplicate()
	difficulty=training_previous_difficulty
	training=false

func training_gate():
	if not training or phase!="prep": return ""
	if wave>=5 and not training_mythic_claimed: return "mythic"
	if wave>=10 and not training_ascension_claimed: return "ascension"
	return ""

# Guaranteed loan, not a normal random summon. Keep existing units in reserve if a swap is necessary.
func training_loan():
	for pos in board:
		if board[pos].myth==TRAINING_RECIPE and not producers().has(pos): return pos
	var prod=producers()
	var candidates=[]
	if mythic_count()<3:
		for y in range(n):
			for x in range(n):
				var pos=Vector2i(x,y)
				if not board.has(pos): candidates.append(pos)
	for pos in board:
		if not prod.has(pos) and (mythic_count()<3 or board[pos].myth!=""): candidates.append(pos)
	for pos in board:
		if prod.has(pos) and (mythic_count()<3 or board[pos].myth!=""): candidates.append(pos)
	for pos in candidates:
		var old_board=board.duplicate(true)
		var old_edges=edges.duplicate(true)
		var old_serial=hero_serial
		var displaced=board.get(pos,{})
		if not displaced.is_empty():
			clear_links(pos)
			board.erase(pos)
		var hero=unit(Mythic.RECIPES[TRAINING_RECIPE].base,5,default_side(pos))
		hero.myth=TRAINING_RECIPE
		hero.skill_mode="ultimate"
		board[pos]=hero
		if population().used>population().cap or mythic_count()>3:
			board=old_board
			edges=old_edges
			hero_serial=old_serial
			continue
		if not displaced.is_empty(): reserve.append({"t":displaced.t,"lv":displaced.lv,"full":displaced.duplicate(true)})
		prune()
		return pos
	return INVALID

func claim_training_lesson():
	var gate=training_gate()
	if gate=="": return INVALID
	var pos=training_loan()
	if pos==INVALID:
		notice="체험 기물을 배치할 공간을 확보하세요."
		return INVALID
	if gate=="mythic":
		training_mythic_claimed=true
		notice="튜토리얼 전용 신화 소환 · 천상의 여제"
	else:
		if not weapons.has(TRAINING_RECIPE): weapons.append(TRAINING_RECIPE)
		select_ascension(pos)
		training_ascension_claimed=armed(board[pos])
		notice="튜토리얼 전용 초월 공명 · 전용무기 장착"
	return pos

var clock = 0
var kills = 0
var normal_kills = 0
var wave_kills = 0
var wave_enemy_total = 0
var combo = 0
var peak_combo = 0
var events = []
# Visual-only cast records: also covers support casts with no damage target.
var cast_visuals = []
var notice = "기물을 선택해 체인을 연결하거나 방어 전선을 지정하세요."
var last_income = {"gold":0,"mana":0,"count":0,"longest":0,"same":0}
var rolls = 0
var reels = []
var reserve = []
var wards = [0,0,0]
var summon = []
var uid = 0
var progression = {}
var unlocked = []
var run_unlocked = []
var new_unlocks = []
var run_kills = {}
var run_casts = {}
var run_chains = {}
var active_buffs = {}
const LEGACY_PATH = "user://legion_legacy_v2.json"
var legacy = {"recipes":[],"challenges":[],"starters":["royal"],"records":{},"title":"","weapons":[],"mythics":[],"mythic_synergies":[],"oath_records":{}}
var chosen_starter = "royal"
var run_starter = "royal"
var run_recipes = []
var run_metrics = {}
var wall_hit = false
const OATHS = ["economy", "citadel", "vanguard"]
var chosen_oath = "economy"
var run_oath = "economy"
var oath_seals = 0
var oath_last = -1
var oath_last_success = false
var oath_palace_hit = false

func oath_name():
	return {"economy":"황금의 맹세", "citadel":"철벽의 맹세", "vanguard":"군단의 맹세"}.get(run_oath,"황금의 맹세")

func oath_goal():
	match run_oath:
		"citadel": return "왕궁 피해 없이 승리"
		"vanguard": return "전투 기물 %d개 이상으로 승리" % oath_target()
		_: return "생산 기물 %d개 이상으로 승리" % oath_target()

func oath_target():
	if run_oath=="vanguard": return 4 if wave<=5 else (5 if wave<=10 else 6)
	return 3 if wave<=5 else (4 if wave<=10 else 5)

func oath_current():
	var prod=producers()
	if run_oath=="citadel": return "왕궁 무피해" if phase!="battle" or not oath_palace_hit else "왕궁 피해 발생"
	var value=board.size()-prod.size() if run_oath=="vanguard" else prod.size()
	return "%d / %d" % [value,oath_target()]

func oath_key():
	return "%s:%d:%s" % [mode,difficulty,run_oath]

func oath_record():
	return int(legacy.get("oath_records",{}).get(oath_key(),0))

func oath_medal():
	return "금" if oath_seals>=10 else ("은" if oath_seals>=6 else ("동" if oath_seals>=3 else "도전 중"))

func award_oath():
	if oath_last==wave: return
	oath_last=wave
	match run_oath:
		"citadel": oath_last_success=not oath_palace_hit
		"vanguard": oath_last_success=board.size()-int(last_income.count)>=oath_target()
		_: oath_last_success=int(last_income.count)>=oath_target()
	if oath_last_success: oath_seals+=1
	legacy.oath_records[oath_key()]=maxi(oath_record(),oath_seals)

var wave_population = {}
var legacy_new = []
const SAVE_PATH = "user://legion_codex_v1.json"
const STEP_TIME = 0.48
# R29: limited, seed-stable run rewards. Never alter the summoning RNG or permanent stats.
const RUN_REWARDS = {
	"blessing": [
		{"id":"sun","name":"태양의 축복","desc":"기물 공격력 +6%","stat":"atk","value":0.06,"color":"f9c767"},
		{"id":"moon","name":"달의 축복","desc":"기물 최대 체력 +8%","stat":"hp","value":0.08,"color":"a3c9ff"},
		{"id":"mint","name":"황금의 축복","desc":"생산 체인이 있을 때 +3G","stat":"gold","value":3,"color":"f1c769"},
		{"id":"spring","name":"별빛의 축복","desc":"생산 체인이 있을 때 +1M","stat":"mana","value":1,"color":"6ee9ef"},
		{"id":"hawk","name":"매의 축복","desc":"기본 공격 치명타 +3%p","stat":"crit","value":0.03,"color":"e7a3fa"},
		{"id":"fort","name":"성채의 축복","desc":"성벽·왕궁 피해 감소 +5%p","stat":"guard","value":0.05,"color":"9ee2b5"}
	],
	"relic": [
		{"id":"blade","name":"태양왕의 검","desc":"기물 공격력 +8%","stat":"atk","value":0.08,"color":"ffd16c"},
		{"id":"heart","name":"여왕의 심장","desc":"기물 최대 체력 +10%","stat":"hp","value":0.10,"color":"f398b7"},
		{"id":"coin","name":"왕실 주화","desc":"생산 체인이 있을 때 +5G","stat":"gold","value":5,"color":"f5c44e"},
		{"id":"orb","name":"천상의 오브","desc":"생산 체인이 있을 때 +2M","stat":"mana","value":2,"color":"78e4ff"},
		{"id":"feather","name":"성역의 깃털","desc":"기본 공격 치명타 +4%p","stat":"crit","value":0.04,"color":"bfa3ff"},
		{"id":"shield","name":"수호왕의 방패","desc":"성벽·왕궁 피해 감소 +7%p","stat":"guard","value":0.07,"color":"8fdfb5"}
	]
}
var run_rewards_enabled=true
var run_rewards=[]
var run_reward_choices=[]
var run_reward_kind=""
var run_reward_offer_wave=-1

func reward_bonus(stat):
	var result=0.0
	for reward in run_rewards:
		if reward.stat==stat: result+=float(reward.value)
	return result

func reward_count(kind):
	var result=0
	for reward in run_rewards:
		if reward.kind==kind: result+=1
	return result

func offer_run_reward(kind,completed_wave):
	if not run_rewards_enabled or not RUN_REWARDS.has(kind) or run_reward_offer_wave==completed_wave or not run_reward_choices.is_empty() or reward_count(kind)>=3: return false
	var pool=[]
	for item in RUN_REWARDS[kind]:
		if not run_rewards.any(func(r): return r.id==item.id): pool.append(item)
	if pool.is_empty(): return false
	run_reward_kind=kind
	run_reward_offer_wave=completed_wave
	for i in range(mini(3,pool.size())):
		var idx=plan_rand(2900+completed_wave*19+i+(100 if kind=="relic" else 0),pool.size())
		run_reward_choices.append(pool.pop_at(idx).duplicate())
	return true

func choose_run_reward(id):
	if phase!="prep" or run_reward_choices.is_empty(): return false
	if id=="skip":
		run_reward_choices.clear()
		run_reward_kind=""
		return true
	for candidate in run_reward_choices:
		if candidate.id!=id: continue
		var reward=candidate.duplicate()
		reward["kind"]=run_reward_kind
		if reward_count(run_reward_kind)>=3 or run_rewards.any(func(r): return r.id==id): return false
		run_rewards.append(reward)
		run_reward_choices.clear()
		run_reward_kind=""
		notice=reward.name+" 획득 · "+reward.desc
		return true
	return false

func wave_mvp():
	var best={}
	for row in last_report.get("rows",[]):
		if best.is_empty() or row.damage>best.damage: best=row
	return best



func _init():
	rng.randomize()
	catalog = JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemy_catalog.json"))
	progression = JSON.parse_string(FileAccess.get_file_as_string("res://assets/progression.json"))
	load_codex()
	load_legacy()
	reset("campaign")

func reset(which):
	end_training()
	training=which=="tutorial"
	training_mythic_claimed=false
	training_ascension_claimed=false
	if training:
		training_previous_difficulty=difficulty
		training_legacy_snapshot=legacy.duplicate(true)
		training_unlocked_snapshot=unlocked.duplicate()
		difficulty=0
		which="demo"
	run_seed=next_seed if next_seed>0 else rng.randi_range(1,999999)
	next_seed=0
	rng.seed=run_seed
	weapons.clear()
	hero_serial=0
	ascended_id=-1
	ascension_disabled=false
	wave_formation=""
	wave_mythic_synergies=[]
	breached=[false,false,false]
	evolution_levels.clear()
	evolution_choices.clear()
	kingdom_style=""
	doctrines=["standard","standard","standard"]
	wave_doctrines=[]
	joint_casts.clear()
	joint_used.clear()
	joint_log.clear()
	tactic="manual"
	tactic_undo.clear()
	battle_report.clear()
	last_report.clear()
	last_build=""
	last_drop=""
	secret_cleared=0
	for job_id in DEFAULT_JOBS:
		if not unlocked.has(job_id): unlocked.append(job_id)
	run_unlocked = unlocked.duplicate()
	run_starter = chosen_starter if not training and legacy.starters.has(chosen_starter) else "royal"
	run_recipes = []
	run_metrics = {"wave":0,"kills":0,"casts":0,"gold":0,"mana":0,"pop":0,"chain":0,"recipes":0,"nomana":0,"nowall":0,"nomana_streak":0,"nowall_streak":0}
	legacy_new = []
	wall_hit = false
	production_raid_hits=0
	production_raid_loss=0.0
	production_raids.clear()
	wave_population = {}
	new_unlocks.clear()
	run_kills.clear()
	run_casts.clear()
	run_chains.clear()
	active_buffs = {}
	mode = which
	run_oath=chosen_oath if chosen_oath in OATHS else "economy"
	oath_seals=0
	oath_last=-1
	oath_last_success=false
	oath_palace_hit=false
	run_rewards.clear()
	run_reward_choices.clear()
	run_reward_kind=""
	run_reward_offer_wave=-1
	limit = 15 if mode == "demo" else (100 if mode == "campaign" else 0)
	n = 3
	moves_used = 0
	move_tile_credit = 0
	wave = 1
	phase = "prep"
	gold = 120
	mana = 6
	battle_mana = 0
	battle_mana_max = 0
	mana_released = 0
	mythic_priority = true
	mana_spent = 0
	casts = 0
	palace_max = 250.0
	palace = palace_max
	board.clear()
	tiles.clear()
	tile_cursor=0
	edges.clear()
	walls.clear()
	for i in range(3):
		walls.append({"lv":1,"hp":180.0,"max":180.0,"def":10.0})
	enemies.clear()
	pending.clear()
	reserve.clear()
	reels.clear()
	summon.clear()
	wards = [0,0,0]
	uid = 0
	clock = 0
	kills = 0
	normal_kills = 0
	wave_kills = 0
	wave_enemy_total = 0
	combo = 0
	peak_combo = 0
	rolls = 0
	events.clear()
	cast_visuals.clear()
	last_income = {"gold":0,"mana":0,"count":0,"longest":0,"same":0}
	board[Vector2i(1,2)] = unit("P",1,0)
	board[Vector2i(1,1)] = unit("P",1,0)
	board[Vector2i(1,0)] = unit(starter_data(run_starter).get("t","R"),1,0)
	board[Vector2i(2,0)] = unit("K",1,0)
	edges.append([Vector2i(1,2),Vector2i(1,1)])
	board[Vector2i(0,1)] = unit("N",1,1)
	board[Vector2i(2,1)] = unit("B",1,2)
	notice = "생산 폰 2개와 전투 병력 4개로 시작합니다."

func unit(t,lv,side):
	hero_serial+=1
	var p = {"hero_id":hero_serial,"t":t,"lv":lv,"side":side,"xp":0,"hp":0.0,"dead":0,"stun":0,"myth":"","job":"","talent":"","depth":1.0,"offset":0.5,"prev_depth":1.0,"prev_offset":0.5,"cooldown":0.0,"tile":"","silence":0,"skill_mode":"auto","next_ultimate":8,"production_damage":0.0,"raided_this_wave":false,"manual_side":false}
	p.hp = stats(p).hp
	return p

func stats(p):
	var d = DATA[p.t]
	var factor = 1.0 + (p.lv-1)*0.32
	var myth = 1.5 if p.myth != "" else 1.0
	var fb=formation_bonus(p)
	var j=job_data(p.get("job",""))
	var t=tile_data(p.get("tile",""))
	var dc=doctrine(p.side)
	return {"hp":roundi(d.hp*factor*myth*fb.hp*(1.0+0.10*evolution_levels.get("life",0))*j.get("hp",1.0)*(1+t.get("hp",0.0))*(1+dc.get("hp",0.0))*(1.0+reward_bonus("hp"))),"atk":roundi(d.atk*factor*myth*fb.atk*(1.0+0.08*evolution_levels.get("war",0))*j.get("atk",1.0)*(1+t.get("atk",0.0))*(1+dc.get("atk",0.0)+dc.get("ranged_atk" if is_ranged(p) else "melee_atk",0.0))*(1.0+reward_bonus("atk"))),"def":roundi(d.def+(p.lv-1)*4+(10 if p.myth != "" else 0)+fb.get("armor",0)+j.get("armor",0)+t.get("armor",0)+dc.get("armor",0))}

func name_of(p):
	if p.myth != "": return Mythic.RECIPES[p.myth].name+(" · 초월" if armed(p) else "")
	if p.get("job","")!="": return job_data(p.job).get("name",NAMES[p.t])
	return HERO[p.t] if p.lv >= 3 else NAMES[p.t]

func is_ranged(p):
	return RANGED.has(p.t)

func reach(p):
	return 0.15 if is_ranged(p) else (0.60 if p.t=="N" else 0.75)

func ultimate_ticks(p):
	if p.myth=="": return 8
	var profile=Mythic.ULTIMATE_PROFILES.get(p.myth,{"ticks":8,"mana":4})
	return int(profile.ticks)+(2 if armed(p) else 0)

func skill_cost(p,ultimate):
	var buff=active_buffs if phase=="battle" else chain_synergies()
	var base_cost=ULT_MANA[p.t] if ultimate else COST_MANA[p.t]
	if ultimate and p.myth!="":
		base_cost=int(Mythic.ULTIMATE_PROFILES.get(p.myth,{"mana":base_cost}).mana)+(1 if armed(p) else 0)
	return maxi(1,base_cost-int(buff.get("discount",0))-(1 if p.get("talent","")=="focus" else 0)-int(tile_data(p.get("tile","")).get("discount",0))-int(doctrine(p.side).get("discount",0)))

func ultimate_remaining(p):
	return maxi(0,int(p.get("next_ultimate",8))-clock) if phase=="battle" else ultimate_ticks(p)

func same_members():
	var out={}
	for e in edges:
		if board.has(e[0]) and board.has(e[1]) and board[e[0]].t==board[e[1]].t:
			out[e[0]]=true
			out[e[1]]=true
	return out

func inside(pos):
	return pos.x>=0 and pos.y>=0 and pos.x<n and pos.y<n

func default_side(pos):
	var d = [pos.y,pos.x,n-1-pos.x]
	return d.find(d.min())

# Fantasy friendly-target rule: movement geometry only. No captures/castling/en passant.
# Pawns link one cell forward or sideways. Sliding pieces cannot pass occupied cells.
func legal_link(a,b):
	if a==b or not board.has(a) or not board.has(b): return false
	if training and (board[a].get("myth","")==TRAINING_RECIPE or board[b].get("myth","")==TRAINING_RECIPE): return false
	var delta = b-a
	var x = absi(delta.x)
	var y = absi(delta.y)
	var t = board[a].t
	if t == "P": return delta == Vector2i.UP or (y == 0 and x == 1)
	if t == "N": return (x==1 and y==2) or (x==2 and y==1)
	if t == "K": return maxi(x,y)==1
	var orth = (x==0 or y==0)
	var diag = x==y
	if not ((t=="R" and orth) or (t=="B" and diag) or (t=="Q" and (orth or diag))): return false
	var step = Vector2i(signi(delta.x),signi(delta.y))
	var cur = a+step
	while cur != b:
		if board.has(cur): return false
		cur += step
	return true

func toggle_link(a,b):
	if phase!="prep": return false
	for i in range(edges.size()):
		if edges[i][0]==a and edges[i][1]==b:
			var before_pop=population()
			var removed=edges.pop_at(i)
			if not population_allows(before_pop,true):
				edges.insert(i,removed)
				notice="인구수 부족 · 체인을 해제할 수 없습니다"
				return false
			ensure_ascension()
			notice = "체인 해제"
			return true
	if not legal_link(a,b):
		notice = "이 기물의 이동 방향으로는 연결할 수 없습니다."
		return false
	# Reciprocal edges are unnecessary: endpoints already belong to one network.
	for e in edges:
		if e[0]==b and e[1]==a:
			notice = "이미 반대 방향의 체인이 있습니다."
			return false
	edges.append([a,b])
	ensure_ascension()
	notice = "체인 연결 완료 · 두 기물은 생산 전용입니다."
	return true

# Explicit add/remove actions: never accidentally toggle an existing link off.
func edge_between(a,b):
	for e in edges:
		if (e[0]==a and e[1]==b) or (e[0]==b and e[1]==a): return e
	return []

func add_link(a,b):
	if not edge_between(a,b).is_empty():
		notice="이미 연결된 기물입니다 · 해제 버튼을 사용하세요"
		return false
	return toggle_link(a,b)

func remove_link(a,b):
	var e=edge_between(a,b)
	if e.is_empty():
		notice="연결된 기물을 선택하세요"
		return false
	return toggle_link(e[0],e[1])

func prune():
	var valid = []
	for e in edges:
		if legal_link(e[0],e[1]): valid.append(e)
	edges = valid
	sync_tiles()

func clear_links(pos):
	if phase != "prep": return
	var valid = []
	for e in edges:
		if e[0]!=pos and e[1]!=pos: valid.append(e)
	edges = valid

func unlink_all(pos):
	if phase!="prep" or not board.has(pos): return false
	var before_pop=population()
	var old_edges=edges
	clear_links(pos)
	if not population_allows(before_pop,true):
		edges=old_edges
		notice="인구수 부족 · 체인을 해제할 수 없습니다"
		return false
	ensure_ascension()
	notice="체인 해제 완료"
	return true

func producers():
	var out = {}
	for e in edges:
		out[e[0]] = true
		out[e[1]] = true
	return out

func wall_economy(next_side=-1):
	var steps=0
	for i in range(walls.size()):
		var level=int(walls[i].lv)
		if i==next_side and level<20: level+=1
		steps+=clampi(level-1,0,WALL_ECON_LEVEL-1)
	return {"steps":steps,"rate":steps*WALL_ECON_RATE,"gold":steps*WALL_ECON_GOLD,"mana":floori(steps/2.0)}

func income(next_wall_side=-1, upgrade_preview=INVALID):
	var all = producers()
	var visited = {}
	var matching=same_members()
	var total = {"gold":0,"mana":0,"count":all.size(),"longest":0,"same":matching.size()}
	for root in all.keys():
		if visited.has(root): continue
		var todo = [root]
		visited[root] = true
		var members = []
		while not todo.is_empty():
			var a = todo.pop_back()
			members.append(a)
			for e in edges:
				var b = INVALID
				if e[0]==a: b=e[1]
				elif e[1]==a: b=e[0]
				if b!=INVALID and not visited.has(b):
					visited[b]=true
					todo.append(b)
		var g=0.0
		var m=0.0
		for a in members:
			var p=board[a]
			var d=DATA[p.t]
			var level = p.lv + (1 if a==upgrade_preview and p.lv<10 else 0)
			var multiplier = 1.0+(level-1)*PRODUCTION_LEVEL_GAIN
			if p.myth!="": multiplier *= 1.5
			if matching.has(a): multiplier *= 1.0+SAME_BONUS
			multiplier *= 1.0-clampf(float(p.get("production_damage",0.0)),0.0,1.0)
			var t=tile_at(a)
			g += d.gold*multiplier*(1+t.get("gold",0.0))
			m += d.mana*multiplier*(1+t.get("mana",0.0))
		var bonus=1.0+minf(1.5,(members.size()-2)*0.12)
		total.gold += roundi(g*bonus)
		total.mana += roundi(m*bonus)
		total.longest = maxi(total.longest,members.size())
	var syn=chain_synergies()
	total.gold=roundi(total.gold*(1.0+syn.gold+syn.tier)*(1.0+0.12*evolution_levels.get("gold",0)))
	total.mana=roundi(total.mana*(1.0+syn.mana+syn.tier)*(1.0+0.12*evolution_levels.get("mana",0))*MANA_INCOME_SCALE)
	var economy=wall_economy(next_wall_side)
	total["wall_gold"]=0
	total["wall_mana"]=0
	if total.count>0:
		var condition=0.0
		for pos in all: condition+=1.0-clampf(float(board[pos].get("production_damage",0.0)),0.0,1.0)
		condition/=float(total.count)
		total.wall_gold=roundi(total.gold*economy.rate)+roundi(economy.gold*condition)
		total.wall_mana=roundi(total.mana*economy.rate)+roundi(economy.mana*condition)
		total.gold+=total.wall_gold
		total.mana+=total.wall_mana
		# Flat run bonuses apply after wall bonus and only with an active production chain.
		total.gold+=roundi(reward_bonus("gold")*condition)
		total.mana+=roundi(reward_bonus("mana")*condition)
	return total

func population_allows(before, recovery=false):
	var pop=population()
	return pop.used<=pop.cap or (recovery and before.used>before.cap and pop.used-pop.cap<before.used-before.cap)

func population_notice():
	return "더 이상 배치할 수 없습니다 · 인구수 부족 (폰 체인 또는 보관함을 이용하세요)"

func placement_allowed(pos,t,is_myth=false):
	if not inside(pos) or board.has(pos): return false
	var original_board=board
	var original_edges=edges
	board=board.duplicate()
	board[pos]={"t":t,"myth":"test" if is_myth else ""}
	edges=edges.filter(func(e): return legal_link(e[0],e[1]))
	var pop=population()
	board=original_board
	edges=original_edges
	return pop.used<=pop.cap

func buy(t,pos):
	if phase!="prep" or not TYPES.has(t) or not inside(pos) or board.has(pos): return false
	if not placement_allowed(pos,t):
		notice=population_notice()
		return false
	var cost=DATA[t].cost
	if gold<cost:
		notice="골드가 부족합니다."
		return false
	gold-=cost
	board[pos]=unit(t,1,default_side(pos))
	prune()
	return true

# R19: one random piece, paid on reveal, stored safely until placed.
static func summon_grade(value):
	if value<=TRANSCEND_ROLL: return "transcendent"
	if value<=TRANSCEND_ROLL+MYTHIC_ROLL: return "mythic"
	return "normal"

func random_summon():
	if phase!="prep" or gold<SUMMON_COST or reserve.size()>=24: return -1
	var grade=summon_grade(rng.randi_range(1,10000)) if not training else "normal"
	if grade!="normal":
		var recipes=[]
		for key in Mythic.RECIPES:
			if not Mythic.RECIPES[key].get("mythic_only",false) or difficulty==4: recipes.append(key)
		if not recipes.is_empty():
			var key=recipes[rng.randi_range(0,recipes.size()-1)]
			var hero=unit(Mythic.RECIPES[key].base,5,0)
			hero.myth=key
			hero.hp=stats(hero).hp
			gold-=SUMMON_COST
			reserve.append({"t":hero.t,"lv":hero.lv,"full":hero,"summon_grade":grade})
			notice=("초월 직접 소환!" if grade=="transcendent" else "신화 직접 소환!")+" · "+name_of(hero)
			return reserve.size()-1
	var roll_value=rng.randi_range(1,100)
	var type_index=0
	while type_index<SUMMON_WEIGHTS.size()-1 and roll_value>SUMMON_WEIGHTS[type_index]:
		roll_value-=SUMMON_WEIGHTS[type_index]
		type_index+=1
	var result_type=TYPES[type_index]
	gold-=SUMMON_COST
	reserve.append({"t":result_type,"lv":1})
	notice= NAMES[result_type]+" 소환 완료 · 빈 칸에 배치하세요."
	return reserve.size()-1

func move_tile_potential():
	var prod=producers()
	var result=0
	for pos in board:
		var t=tile_at(pos)
		if t.get("moves",0)>0 and (not prod.has(pos) if t.get("combat_only",false) else prod.has(pos)):
			result+=int(t.moves)
	return mini(2,result)

func move_limit():
	return maxi(1,int({3:2,5:3,8:4,10:6,12:5,16:6}.get(n,2))+int(progression.difficulties[difficulty].get("moves",0))+move_tile_credit+mini(2,int(evolution_levels.get("planning",0))))

func planning_snapshot():
	var inc=income()
	var pop=population()
	var syn=chain_synergies()
	var labels=syn.names.duplicate()
	var fmt=formation()
	if fmt!="": labels.append("왕관의 계승" if fmt=="crown" else "신화 삼위일체")
	for d in mythic_synergies(): labels.append(d.name)
	return {"gold":gold,"income_gold":inc.gold,"income_mana":inc.mana,"used":pop.used,"cap":pop.cap,"moves":moves_left(),"tile_moves":move_tile_potential(),"synergies":labels}

# Run exactly the normal action on isolated board/link state, then restore.
func planning_preview(kind,a,b):
	var before=planning_snapshot()
	var old_board=board
	var old_edges=edges
	var old_gold=gold
	var old_used=moves_used
	var old_serial=hero_serial
	var old_asc=ascended_id
	var old_notice=notice
	board=board.duplicate(true)
	edges=edges.duplicate(true)
	var ok=false
	match kind:
		"buy": ok=buy(a,b)
		"move": ok=move(a,b)
		"link": ok=toggle_link(a,b)
		"link_add": ok=add_link(a,b)
		"link_remove": ok=remove_link(a,b)
	var after=planning_snapshot() if ok else before
	var reason=notice if ok else (notice if notice!=old_notice else "배치 공간, 이동 방향 또는 비용을 확인하세요.")
	board=old_board
	edges=old_edges
	gold=old_gold
	moves_used=old_used
	hero_serial=old_serial
	ascended_id=old_asc
	notice=old_notice
	return {"ok":ok,"before":before,"after":after,"reason":reason}


func moves_left():
	return maxi(0,move_limit()-moves_used)

func spend_move(cost):
	if phase!="prep" or moves_left()<cost:
		notice="이동 횟수 부족 · 필요 %d회 / 남은 %d회" % [cost,moves_left()]
		return false
	moves_used+=cost
	return true

func move(a,b):
	if phase!="prep" or not board.has(a) or not inside(b) or a==b: return false
	var before_pop=population()
	var old_board=board.duplicate(true)
	var old_edges=edges.duplicate(true)
	var old_moves=moves_used
	if not spend_move(1): return false
	# Moving existing pieces consumes budget; links must be rebuilt.
	clear_links(a)
	clear_links(b)
	var p=board[a]
	if board.has(b): board[a]=board[b]
	else: board.erase(a)
	board[b]=p
	prune()
	if not population_allows(before_pop,true):
		board=old_board
		edges=old_edges
		moves_used=old_moves
		notice="인구수 부족 · 이동으로 체인을 해제할 수 없습니다"
		return false
	ensure_ascension()
	notice="재배치 완료 · 관련 체인은 해제되었습니다."
	return true

func upgrade(pos):
	if phase!="prep" or not board.has(pos): return false
	var p=board[pos]
	if p.lv>=10: return false
	var cost=15+p.lv*12
	var mc=4 if p.lv==2 or p.lv==4 else 0
	if gold<cost or mana<mc:
		notice="강화 비용 부족: %d G / %d M" % [cost,mc]
		return false
	var prior=income() if producers().has(pos) else {}
	gold-=cost
	mana-=mc
	p.lv+=1
	p.xp=0
	p.hp=stats(p).hp
	notice="%s Lv.%d" % [name_of(p),p.lv]
	if not prior.is_empty():
		var current=income()
		notice+=" · 웨이브 생산 +%d G / +%d M" % [current.gold-prior.gold,current.mana-prior.mana]
	return true

func assign(pos,side):
	if phase=="prep" and board.has(pos) and not producers().has(pos) and side>=0 and side<3:
		board[pos].side=side
		board[pos].manual_side=true
		tactic="manual"
		notice=SIDES[side]+"쪽 방어 고정"

func wall_upgrade(side):
	if phase!="prep" or side<0 or side>=walls.size(): return false
	var w=walls[side]
	var cost=20+w.lv*15
	if w.lv>=20 or gold<cost:
		notice="성벽 최대 레벨" if w.lv>=20 else "성벽 강화 골드 부족"
		return false
	var before=income()
	gold-=cost
	w.lv+=1
	w.max+=100+w.lv*5
	w.def+=5
	w.hp=w.max
	var after=income()
	notice="%s쪽 성벽 Lv.%d · 생산 +%d G / +%d M" % [SIDES[side],w.lv,after.gold-before.gold,after.mana-before.mana]
	return true

func repair(side):
	if phase!="prep" or gold<12: return false
	if walls[side].hp>=walls[side].max: return false
	gold-=12
	walls[side].hp=minf(walls[side].max,walls[side].hp+maxf(90.0,walls[side].max*0.20))
	return true

func expand(size):
	size=mini(size,BOARD_CAP)
	if size<=n: return
	var dx=floori((size-n)/2.0)
	var offset=Vector2i(dx,size-n)
	var nb={}
	for a in board: nb[a+offset]=board[a]
	for e in edges:
		e[0]+=offset
		e[1]+=offset
	board=nb
	var old_n=n
	var moved={}
	for a in tiles: moved[a+offset]=tiles[a]
	tiles=moved
	n=size
	var old_max=palace_max
	palace_max=250.0+roundi((n-3)*65.0)+100*evolution_levels.get("palace",0)
	palace=minf(palace_max,palace+palace_max-old_max)
	for y in range(n):
		for x in range(n):
			var pos=Vector2i(x,y)
			if x>=offset.x and x<offset.x+old_n and y>=offset.y and y<offset.y+old_n: continue
			if (x+2*y)%6==0:
				tiles[pos]=progression.tiles[tile_cursor%progression.tiles.size()].id
				tile_cursor+=1
	prune()

func desired_size(w):
	var marks=[3,6,9] if mode=="demo" else [5,10,15]
	var sizes=[5,8,BOARD_CAP]
	var result=3
	for i in range(marks.size()):
		if w>=marks[i]: result=sizes[i]
	return result

func roll():
	if phase!="prep" or rolls>=3 or not reels.is_empty(): return false
	var cost=[0,12,20][rolls]
	if gold<cost: return false
	gold-=cost
	rolls+=1
	var weights=[20,16,15,15,7,5,14,8]
	for i in range(3):
		var v=rng.randi_range(1,100)
		var j=0
		while j<weights.size()-1 and v>weights[j]:
			v-=weights[j]
			j+=1
		reels.append((TYPES+["G","M"])[j])
	return true

func claim(index):
	if phase!="prep" or index<0 or index>=reels.size(): return false
	var t=reels[index]
	var copies=reels.count(t)
	if t=="G": gold+=20*copies
	elif t=="M": mana+=4*copies
	else: reserve.append({"t":t,"lv":copies})
	reels.clear()
	return true

func deploy(index,pos):
	if phase!="prep" or not inside(pos) or board.has(pos) or index<0 or index>=reserve.size(): return false
	var p=reserve[index]
	if not can_redeploy(index):
		notice="보관함에 해당 기물이 없습니다"
		return false
	if p.get("full",{}).get("myth","")!="" and mythic_count()>=3:
		notice="신화 배치 최대 3명"
		return false
	if not placement_allowed(pos,p.t,p.get("full",{}).get("myth","")!=""):
		notice=population_notice()+" · 소환 기물은 보관함에 유지"
		return false
	board[pos]=p.full if p.has("full") else unit(p.t,p.lv,default_side(pos))
	if not board[pos].get("manual_side",false): board[pos].side=default_side(pos)
	if p.get("summon_grade","")=="transcendent":
		var recipe=board[pos].myth
		if not weapons.has(recipe): weapons.append(recipe)
		if not legacy.weapons.has(recipe): legacy.weapons.append(recipe)
		if ascended_id<0: select_ascension(pos)
		else: notice="초월 전용무기 획득 · 기존 초월 1명 제한 유지"
	if board[pos].myth!="" and not legacy.mythics.has(board[pos].myth): legacy.mythics.append(board[pos].myth)
	if board[pos].myth!="": save_legacy()
	reserve.remove_at(index)
	prune()
	ensure_ascension()
	return true

func merge_eligible(p,t,lv):
	return p.t==t and p.lv==lv and p.get("myth","")=="" and p.get("job","")=="" and p.get("talent","")==""

func merge_candidates(pos):
	var result={"board":[],"reserve":[]}
	if phase!="prep" or not board.has(pos): return result
	var p=board[pos]
	var prod=producers()
	if prod.has(pos) or p.lv>=10 or not merge_eligible(p,p.t,p.lv): return result
	for i in range(reserve.size()):
		var r=reserve[i]
		if can_redeploy(i) and merge_eligible(r.get("full",r),p.t,p.lv): result.reserve.append(i)
	var positions=board.keys()
	positions.sort_custom(func(a,b): return a.y<b.y if a.y!=b.y else a.x<b.x)
	for a in positions:
		if a!=pos and not prod.has(a) and merge_eligible(board[a],p.t,p.lv): result.board.append(a)
	return result

func merge_three(pos):
	var candidates=merge_candidates(pos)
	if candidates.reserve.size()+candidates.board.size()<2: return false
	var take_reserve=mini(2,candidates.reserve.size())
	var take_board=2-take_reserve
	for i in range(take_board): board.erase(candidates.board[i])
	for i in range(take_reserve-1,-1,-1): reserve.remove_at(candidates.reserve[i])
	var p=board[pos]
	p.lv+=1
	p.xp=0
	p.hp=stats(p).hp
	prune()
	ensure_ascension()
	notice=name_of(p)+" · 3기물 합성 Lv."+str(p.lv)
	return true

func fuse(positions):
	if phase!="prep" or positions.size()!=3 or mana<FUSION_MANA: return false
	if mythic_count()>=3:
		notice="신화 배치 최대 3명 · 보관 후 합성"
		return false
	var types=[]
	var unique={}
	for pos in positions:
		if unique.has(pos) or not board.has(pos) or board[pos].lv<3 or board[pos].myth!="" or producers().has(pos): return false
		unique[pos]=true
		types.append(board[pos].t)
	var key=Mythic.key_for(types)
	if not Mythic.RECIPES.has(key):
		notice="등록되지 않은 합성입니다. 재료는 보존됩니다."
		return false
	if Mythic.RECIPES[key].get("mythic_only",false) and difficulty!=4:
		notice="신화 난이도 전용 합성 · 재료 보존"
		return false
	var pop=population()
	var removed_pop=0
	for pos in positions: removed_pop+=int(progression.population.costs[board[pos].t])
	if pop.used-removed_pop+4>pop.cap:
		notice="인구수 부족 · 신화 합성 재료는 보존됩니다"
		return false
	mana-=FUSION_MANA
	var first=positions[0]
	var side=board[first].side
	var mode_before=board[first].get("skill_mode","auto")
	for pos in positions:
		clear_links(pos)
		board.erase(pos)
	var p=unit(Mythic.RECIPES[key].base,5,side)
	p.myth=key
	p.skill_mode=mode_before
	p.hp=stats(p).hp
	board[first]=p
	ensure_ascension()
	sync_tiles()
	if not legacy.mythics.has(key):
		legacy.mythics.append(key)
		save_legacy()
	notice="신화 각성: "+name_of(p)
	return true

# R35: campaign chapters reuse the existing catalog and ten boss encounters.
const CHAPTERS = [
	{"ko":"첫 침공","en":"First Invasion","roles":["swarm","rush"],"tint":"9eb477"},
	{"ko":"철갑의 군단","en":"Iron Legion","roles":["armor","siege"],"tint":"c6b7a5"},
	{"ko":"차원의 균열","en":"Dimensional Rift","roles":["ghost","rush"],"tint":"b29cdb"},
	{"ko":"혼돈의 마법","en":"Arcane Chaos","roles":["ranged","healer"],"tint":"a4a5df"},
	{"ko":"거신의 진군","en":"Titan March","roles":["armor","shield"],"tint":"c7ae89"},
	{"ko":"얼어붙은 왕국","en":"Frozen Realm","roles":["frost","ranged"],"tint":"a6d9f1"},
	{"ko":"피의 저주","en":"Blood Curse","roles":["healer","pack"],"tint":"daa0a1"},
	{"ko":"심연의 공성전","en":"Abyssal Siege","roles":["siege","ghost"],"tint":"b5a2b1"},
	{"ko":"삼두룡의 전쟁","en":"War of Three Dragons","roles":["pack","swarm"],"tint":"e1b176"},
	{"ko":"무한의 종말","en":"Infinite Doom","roles":["siege","ranged"],"tint":"caa5ec"}
]

func chapter_info():
	if mode=="demo": return {"index":0,"ko":"왕립 학원" if training else "학습 원정","en":"Royal Academy" if training else "Training","roles":[],"tint":"ffffff"}
	if mode=="endless": return {"index":0,"ko":"무한 침공","en":"Endless Invasion","roles":[],"tint":"ffffff"}
	var idx=clampi(floori((wave-1)/10.0),0,9)
	var chapter=CHAPTERS[idx].duplicate(true)
	chapter.index=idx+1
	return chapter

func chapter_enemy(pool,role,salt):
	var choices=pool.filter(func(d): return d.role==role)
	if choices.is_empty(): return pool[plan_rand(salt,pool.size())]
	var newest=choices[0]
	for d in choices:
		if d.unlock>newest.unlock: newest=d
	return newest

# Only normal campaign/endless enemies gain these tactics. Academy rules remain unchanged.
func enemy_tactic(e):
	if mode=="demo" or e.get("boss",false) or not str(e.get("id","")).begins_with("m"): return ""
	match e.role:
		"siege": return "siege"
		"ghost": return "infiltrator"
		"ranged": return "disruptor"
		"swarm":
			if wave>=41: return "explosive"
	return ""

func tactic_name(e,english=false):
	var names={"siege":["공성","Siege"],"infiltrator":["침투","Infiltrator"],"disruptor":["생산 교란","Disruptor"],"explosive":["자폭","Explosive"]}
	return names.get(enemy_tactic(e),["",""])[1 if english else 0]

func difficulty_scale(v):
	return 1.0+(v-1.0)*minf(1.0,wave/15.0) if v>1.0 else v

func enemy_stats(d):
	var eff=wave*1.35 if mode=="demo" else wave
	var df=progression.difficulties[difficulty]
	var hp_relief=1.0
	var atk_relief=1.0
	if mode!="demo" and difficulty>=3 and wave<=20 and str(d.id).begins_with("b"):
		var ramp=clampf((wave-10)/10.0,0.0,1.0)
		hp_relief=lerpf(0.80,1.0,ramp)
		atk_relief=lerpf(0.88,1.0,ramp)
	if mode=="demo" and str(d.id).begins_with("b") and wave<=10:
		hp_relief*=lerpf(0.72,0.90,(wave-5)/5.0 if wave>=5 else 0.0)
		atk_relief*=0.82
	var normal=d.get("base","")=="normal" or str(d.id).begins_with("m")
	if normal:
		hp_relief*=0.60
		atk_relief*=0.65
	if training:
		hp_relief*=0.70
		atk_relief*=0.55
	return {"hp":roundi((32+eff*2.2+eff*eff*0.018)*float(d.hp)*(1.0-minf(0.25,wave*0.0025) if difficulty==0 else 1.0)*difficulty_scale(df.hp)*hp_relief),"atk":maxi(1,roundi((5+eff*0.38)*float(d.atk)*difficulty_scale(df.atk)*atk_relief)),"def":roundi((float(d.armor)*5+eff*0.25)*difficulty_scale(df.armor)),"physical":d.get("physical",0),"magic":d.get("magic",0),"element":d.get("element","neutral")}

func make_enemy(d,side,boss):
	uid+=1
	var st=enemy_stats(d)
	var hp=st.hp
	var atk=st.atk
	return {"uid":uid,"id":d.id,"name":d.name,"role":d.role,"skill":d.get("skill",d.desc),"hp":float(hp),"max":float(hp),"atk":float(atk),"def":st.def,"speed":0.065+float(d.spd)*0.025,"side":side,"progress":0.0,"offset":rng.randf_range(0.12,0.88),"boss":boss,"period":int(d.get("period",5)),"shield":3 if d.role=="shield" else 0,"freeze":0,"prev_progress":0.0,"prev_offset":0.5,"cooldown":0.0,"killer":"","physical":st.physical,"magic":st.magic,"element":st.element,"age":0,"boss_cd":int(d.get("period",6)),"warning":false,"enraged":false}

func preview():
	var count=mini(2000,5+floori(wave*1.3+pow(wave,1.45)*0.22))
	if mode=="demo": count=5+roundi(wave*2.0+pow(wave,1.35)*0.45)
	var eligible=[]
	var eff=wave*3 if mode=="demo" else wave
	for d in catalog.monsters:
		if d.unlock<=eff: eligible.append(d)
	if eligible.is_empty() or (wave==1 and difficulty<=1): eligible=[catalog.monsters[0]]
	var newest=eligible[eligible.size()-1]
	var boss_index=-1
	if mode=="demo" and wave%5==0: boss_index=mini(2,int(wave/5)-1)
	elif mode!="demo" and wave%10==0: boss_index=(int(wave/10)-1)%10
	var horde=lerpf(1.6,2.0,clampf((wave-1)/float(14 if mode=="demo" else 99),0.0,1.0))
	count=mini(2000,maxi(3,roundi(count*difficulty_scale(progression.difficulties[difficulty].count)*horde)))
	var lanes=[]
	for i in range(3):
		var options=[]
		for j in range(2): options.append(eligible[plan_rand(10+i*3+j,eligible.size())])
		if mode=="campaign" and wave>1:
			var roles=chapter_info().roles
			options[0]=chapter_enemy(eligible,roles[(i+wave)%roles.size()],10+i*3)
		lanes.append(options)
	var secret=wave>=(3 if mode=="demo" else 6) and boss_index<0 and plan_rand(91,100)<8
	return {"count":count,"eligible":eligible,"newest":newest,"boss":boss_index,"lanes":lanes,"boss_side":plan_rand(90,3),"midbosses":midboss_plan(boss_index,plan_rand(90,3)),"secret":secret,"secret_boss":plan_rand(92,catalog.hidden_bosses.size() if difficulty==4 else 10)}

func begin():
	if training_gate()!="":
		notice="먼저 이번 웨이브의 신화·초월 체험을 완료하세요."
		return false
	if phase!="prep" or not reels.is_empty() or not evolution_choices.is_empty() or not run_reward_choices.is_empty(): return false
	if mythic_count()>3:
		notice="신화 배치 최대 3명"
		return false
	ensure_ascension()
	wave_formation=formation()
	wave_mythic_synergies=mythic_synergies()
	wave_population=population()
	if wave_population.used>wave_population.cap:
		notice="인구수 초과 %d/%d · 폰 연결 또는 병력 보관" % [wave_population.used,wave_population.cap]
		return false
	wave_doctrines=doctrines.duplicate()
	joint_casts.clear()
	joint_used.clear()
	joint_log.clear()
	wall_hit=false
	production_raids.clear()
	for p in board.values(): p.raided_this_wave=false
	breached=[walls[0].hp<=0,walls[1].hp<=0,walls[2].hp<=0]
	battle_report.clear()
	last_drop=""
	sync_tiles()
	active_buffs=chain_synergies()
	last_income=income()
	oath_palace_hit=false
	gold+=last_income.gold
	battle_mana_max=maxi(last_income.mana,30) if training and wave>=5 else last_income.mana
	mana_released=ceili(battle_mana_max*0.60)
	battle_mana=mana_released
	mana_spent=0
	casts=0
	for a in board:
		var p=board[a]
		p.home_side=p.side
		p.rally=false
		p.hp=stats(p).hp
		p.dead=0
		p.stun=0
		p.silence=0
		p.depth=1.12 if is_ranged(p) else 0.94
		p.offset=clampf((a.x+0.5)/n if p.side==0 else (a.y+0.5)/n,0.06,0.94)
		p.prev_depth=p.depth
		p.prev_offset=p.offset
		p.cooldown=0.0
		p.next_ultimate=1 if training and p.myth==TRAINING_RECIPE else 8
	if tactic!="manual": arrange_deployment()
	tactic_undo.clear()
	enemies.clear()
	pending.clear()
	summon.clear()
	cast_visuals.clear()
	events.clear()
	wards=[0,0,0]
	clock=0
	combo=0
	var v=preview()
	# Boss trio enters together; normal enemies follow.
	if v.boss>=0:
		var main=make_enemy(catalog.bosses[v.boss],v.boss_side,true)
		main.rank="main"
		pending.append(main)
		for mb in v.midbosses:
			var mid=make_enemy(mb.data,mb.side,true)
			mid.rank="mid"
			pending.append(mid)
	if v.secret:
		var guardian=secret_data(v)
		var hidden=make_enemy(guardian,v.boss_side,true)
		hidden.rank="hidden"
		pending.append(hidden)
	for i in range(v.count):
		var d=v.lanes[i%3][int(i/3)%2]
		pending.append(make_enemy(d,i%3,false))
	wave_kills=0
	wave_enemy_total=pending.size()
	phase="battle"
	notice="생산 +%d G / +%d M · 세 방향 침공 시작" % [last_income.gold,last_income.mana]
	return true

static func display_stat(value):
	return roundi(float(value)*STAT_DISPLAY_SCALE)

func damage(raw,armor):
	return maxf(1.0,raw*100.0/(100.0+maxf(0.0,armor)))

func strike(pos,e,raw,pierce=0.0,kind="hit"):
	if e.hp<=0: return
	var t=board[pos].t if board.has(pos) else "R"
	var profile=attack_profile(t,kind)
	var dealt=damage(raw,e.def-pierce+0.0-active_buffs.get("pierce",0)-doctrine(board[pos].side if board.has(pos) else e.side).get("pierce",0))*resist_multiplier(e,profile)
	if board.has(pos) and kind=="hit" and rng.randf()<combat_stats(board[pos]).crit:
		dealt*=1.6
		kind="crit"
	if e.shield>0:
		e.shield-=1
		dealt*=0.35
	if board.has(pos): record_stat(pos,"damage",minf(e.hp,dealt))
	e.hp-=dealt
	if e.hp<=0 and board.has(pos): e.killer=board[pos].t
	combo+=1
	peak_combo=maxi(peak_combo,combo)
	if events.size()<90: events.append({"from":pos,"enemy":e.duplicate(),"kind":kind,"amount":dealt})

func lane_enemies(side,min_progress=0.15):
	var out=[]
	for e in enemies:
		if e.hp>0 and e.side==side and e.progress>=min_progress: out.append(e)
	out.sort_custom(func(a,b): return a.progress>b.progress)
	return out

func hit_wall(side,raw):
	if raw>0: wall_hit=true
	var w=walls[side]
	raw*=1.0-minf(0.65,active_buffs.get("guard",0.0)+doctrine(side).get("guard",0.0)+reward_bonus("guard"))
	if wards[side]>0: raw*=0.45
	if not breached[side] and w.hp>0:
		var dealt=damage(raw,w.def)
		w.hp=maxf(0.0,w.hp-dealt)
		if w.hp<=0:
			breached[side]=true
			notice=SIDES[side]+"쪽 성벽 붕괴 · 돌파 광폭화!"
	else:
		if raw>0: oath_palace_hit=true
		palace-=raw

func raid_production(side,offset,raw):
	var target=INVALID
	var best=1e20
	var prod=producers()
	for pos in prod:
		var p=board[pos]
		if float(p.get("production_damage",0.0))>=1.0: continue
		var depth=float(pos.y) if side==0 else (float(pos.x) if side==1 else float(n-1-pos.x))
		var across=(float(pos.x)+0.5)/n if side==0 else (float(pos.y)+0.5)/n
		var score=depth+absf(across-offset)*n*0.75
		if score<best:
			best=score
			target=pos
	if target==INVALID: return
	var p=board[target]
	var old=float(p.get("production_damage",0.0))
	var delta=clampf(damage(raw*0.75,stats(p).def)/maxf(1,stats(p).hp),0.0,1.0-old)
	p.production_damage=old+delta
	p.raided_this_wave=true
	production_raid_hits+=1
	production_raid_loss+=delta
	if production_raids.size()<12: production_raids.append({"pos":target,"side":side,"damage":delta})
	notice=SIDES[side]+"쪽 생산 시설 피격 · 생산 효율 %d%%" % roundi((1.0-p.production_damage)*100)

func repair_production(pos):
	if phase!="prep" or not board.has(pos) or not producers().has(pos): return false
	var p=board[pos]
	var loss=float(p.get("production_damage",0.0))
	if loss<=0: return false
	var cost=maxi(1,ceili(loss*30.0))
	if gold<cost:
		notice="수리 골드 부족"
		return false
	gold-=cost
	p.production_damage=0.0
	p.raided_this_wave=false
	notice="생산 시설 복구 완료"
	return true

func living_defenders(side,prod):
	var out=[]
	for pos in board:
		var p=board[pos]
		if not prod.has(pos) and p.side==side and p.hp>0 and not p.get("rally",false): out.append(pos)
	out.sort_custom(func(a,b):
		if is_ranged(board[a])!=is_ranged(board[b]): return not is_ranged(board[a])
		return stats(board[a]).def>stats(board[b]).def)
	return out

# A fixed per-wave budget, not infinite regeneration. 60% immediately; rest in 5 pulses.
func release_wave_mana():
	var initial=ceili(battle_mana_max*0.60)
	var pulses=mini(MANA_PULSES,int(clock/MANA_PULSE_TICKS))
	var target=initial+int((battle_mana_max-initial)*pulses/float(MANA_PULSES))
	var added=maxi(0,target-mana_released)
	mana_released+=added
	battle_mana+=added

func skill_mode_name(p):
	return {"auto":"자동","ultimate":"궁극기만","off":"평타만"}.get(p.get("skill_mode","auto"),"자동")

func cycle_skill_mode(pos):
	if phase!="prep" or not board.has(pos) or producers().has(pos): return false
	var p=board[pos]
	var modes=["auto","ultimate","off"] if p.lv>=5 else ["auto","off"]
	var i=modes.find(p.get("skill_mode","auto"))
	p.skill_mode=modes[(i+1)%modes.size()]
	notice=name_of(p)+" · "+skill_mode_name(p)
	return true

func skill_allowed(pos,p,ultimate):
	if phase!="battle" or not board.has(pos) or producers().has(pos) or p.hp<=0 or p.get("silence",0)>0 or p.get("stun",0)>0 or p.get("rally",false): return false
	var mode=p.get("skill_mode","auto")
	if mode=="off" or (mode=="ultimate" and not ultimate): return false
	return not ultimate or (p.lv>=5 and clock>=int(p.get("next_ultimate",8)))

# Reserve enough for one upcoming ultimate per active mythic; never reserve for OFF/production units.
func mythic_mana_floor():
	if not mythic_priority: return 0
	var prod=producers()
	var total=0
	for pos in board:
		var p=board[pos]
		if not prod.has(pos) and p.myth!="" and p.hp>0 and p.lv>=5 and p.get("skill_mode","auto")!="off":
			total+=skill_cost(p,true)
	return total

func spell_rank(pos):
	var p=board[pos]
	return 2 if armed(p) else (1 if p.myth!="" else 0)

func support_ultimate_needed(p):
	if p.get("myth","")=="": return false
	var role=Mythic.RECIPES[p.myth].mode
	if role=="heal":
		if palace<palace_max: return true
		var prod=producers()
		for pos in board:
			var ally=board[pos]
			if not prod.has(pos) and ally.hp>0 and ally.hp<stats(ally).hp*0.86: return true
	elif role=="ward":
		for i in range(3):
			if not breached[i] and walls[i].hp<walls[i].max*0.90: return true
		for e in enemies:
			if e.hp>0 and e.progress>=0.7 and not breached[e.side] and wards[e.side]==0: return true
	return false

func cast_wave_skills(ready):
	# Ultimate cooldown is per hero, not a global modulo. Failed casts do not start cooldown.
	if mythic_priority:
		ready.sort_custom(func(a,b): return spell_rank(a)>spell_rank(b) if spell_rank(a)!=spell_rank(b) else board[a].hero_id<board[b].hero_id)
	var casted={}
	for pos in ready:
		var p=board[pos]
		if not skill_allowed(pos,p,true): continue
		var cost=skill_cost(p,true)
		if p.myth=="" and battle_mana-cost<mythic_mana_floor(): continue
		var ts=nearby_targets(p).filter(func(e): return distance_to_enemy(p,e)<=combat_stats(p).range)
		if skill(pos,p,ts,true): casted[pos]=true
	if clock%4!=0: return
	for pos in ready:
		if casted.has(pos): continue
		var p=board[pos]
		if not skill_allowed(pos,p,false): continue
		if battle_mana-skill_cost(p,false)<mythic_mana_floor(): continue
		var ts=nearby_targets(p).filter(func(e): return distance_to_enemy(p,e)<=combat_stats(p).range)
		skill(pos,p,ts,false)

func mythic_ultimate_role(p):
	if p.get("myth","")=="": return "일반"
	return {"nova":"광역 섬멸","pierce":"보스 저격","dragon":"지속 소환","heal":"회복 지원","ward":"성벽 수호","freeze":"군중 제어","chain":"연쇄 공격","gold":"정예 타격"}.get(Mythic.RECIPES[p.myth].mode,"일반")

func skill(pos,p,targets,ultimate):
	var cost=skill_cost(p,ultimate)
	if not skill_allowed(pos,p,ultimate) or battle_mana<cost: return false
	var support=ultimate and p.myth!="" and Mythic.RECIPES[p.myth].mode in ["heal","ward"]
	if support:
		if not support_ultimate_needed(p): return false
	elif targets.is_empty(): return false
	battle_mana-=cost
	if ultimate: p.next_ultimate=clock+ultimate_ticks(p)
	mana_spent+=cost
	casts+=1
	var before=health_total()
	record_stat(pos,"casts",1)
	record_stat(pos,"mana",cost)
	run_casts[p.t]=run_casts.get(p.t,0)+1
	var s=stats(p)
	var kind=p.t
	var amount=float(s.atk)*(2.3 if ultimate else 1.45)
	var count=1
	if kind=="R": count=5 if ultimate else 3
	elif kind=="B": count=7 if ultimate else 3
	elif kind=="N": count=6 if ultimate else 2
	elif kind=="Q": count=10 if ultimate else 4
	if kind=="K" and not (ultimate and p.myth!=""):
		wards[p.side]=3 if ultimate else 2
		if not breached[p.side]: walls[p.side].hp=minf(walls[p.side].max,walls[p.side].hp+s.atk*0.6)
	if kind=="P" and not (ultimate and p.myth!=""):
		p.hp=minf(s.hp,p.hp+s.hp*0.12)
	var mythic_mode=""
	if p.myth!="" and ultimate:
		var recipe=weapon_recipe(p)
		mythic_mode=recipe.mode
		amount=s.atk*float(recipe.mult)*formation_bonus(p).ult
		match recipe.mode:
			"nova":
				targets=enemies.filter(func(e): return e.hp>0)
				targets.sort_custom(func(a,b): return (not a.boss) if a.boss!=b.boss else a.progress>b.progress)
				count=65 if armed(p) else 45
				amount*=0.88
			"pierce":
				targets.sort_custom(func(a,b): return a.boss if a.boss!=b.boss else a.progress>b.progress)
				count=10 if armed(p) else 7
			"chain":
				targets=enemies.filter(func(e): return e.hp>0)
				targets.sort_custom(func(a,b): return a.progress>b.progress)
				count=recipe.count+4
			"freeze":
				count=8 if recipe.count==0 else recipe.count
				for e in targets.slice(0,count): e.freeze=recipe.duration
			"ward":
				count=2
				amount*=0.6
				for i in range(3):
					wards[i]=recipe.duration
					if not breached[i]: walls[i].hp=minf(walls[i].max,walls[i].hp+maxf(recipe.count*8,walls[i].max*0.12))
			"heal":
				count=2
				amount*=0.6
				var prod=producers()
				for a in board:
					var ally=board[a]
					if not prod.has(a) and ally.hp>0: ally.hp=minf(stats(ally).hp,ally.hp+maxf(recipe.count*5,stats(ally).hp*0.14))
				palace=minf(palace_max,palace+maxf(recipe.count*3,palace_max*0.035))
			"gold": # combat role cannot produce resources; convert old gold skill to attack.
				count=3
			"dragon":
				count=1
				for i in range(recipe.count):
					if summon.size()<12: summon.append({"pos":pos,"side":p.side,"ttl":recipe.duration*2+2,"atk":amount*0.8,"key":p.myth})
	var specialization=job_data(p.get("job","")).get("effect","")
	match specialization:
		"heal":
			for a in living_defenders(p.side,producers()):
				var ally=board[a]
				ally.hp=minf(stats(ally).hp,ally.hp+s.atk*0.55)
		"guard": wards[p.side]=maxi(wards[p.side],3)
		"freeze":
			for e in targets.slice(0,3): e.freeze=maxi(e.freeze,2)
		"cleave": count+=2
		"pierce": amount*=1.15
	if p.get("job","")=="dragonknight" and ultimate and summon.size()<12:
		summon.append({"pos":pos,"side":p.side,"ttl":8,"atk":s.atk*0.9,"key":"BNR"})
	if ultimate and armed(p) and p.myth!="" and Mythic.RECIPES[p.myth].mode=="gold": count+=3
	record_stat(pos,"heal",maxf(0.0,health_total()-before))
	amount*=(1.0+active_buffs.get("spell",0.0)+tile_data(p.get("tile","")).get("spell",0.0)+doctrine(p.side).get("spell",0.0))*(1.2 if p.get("talent","")=="power" else 1.0)
	# Read-only presentation data, separate from capped damage events and RNG.
	var visual_record={}
	if ultimate and p.myth!="" and cast_visuals.size()<3:
		var visual_recipe=weapon_recipe(p)
		visual_record={"pos":pos,"target":targets[0].duplicate() if not targets.is_empty() else {},"targets":[],"mode":mythic_mode,"key":p.myth,"color":visual_recipe.color,"skill":visual_recipe.skill,"ascended":armed(p)}
		cast_visuals.append(visual_record)
	for e in targets.slice(0,count):
		if not visual_record.is_empty() and e.hp>0 and visual_record.targets.size()<5:
			visual_record.targets.append(e.duplicate())
		var role_mult=1.0
		if mythic_mode=="nova" and e.boss: role_mult=0.65
		elif mythic_mode=="pierce" and e.boss: role_mult=2.2
		elif mythic_mode=="gold" and e.boss: role_mult=1.55
		strike(pos,e,amount*role_mult,(18.0 if kind=="R" else 0.0)+(22.0 if specialization=="pierce" else 0.0)+(25.0 if mythic_mode=="pierce" else 0.0),"ultimate" if ultimate else "skill")
	if ultimate and p.myth!="": joint_cast(pos,p)
	return true

func tick():
	if phase!="battle": return
	clock+=1
	release_wave_mana()
	if clock>900:
		phase="lost"
		snapshot_report()
		notice="시간 초과 · 방어 실패"
		return
	events.clear()
	cast_visuals.clear()
	production_raids.clear()
	combo=0
	for i in range(3): wards[i]=maxi(0,wards[i]-1)
	var batch=mini(15,maxi(5,ceili(wave/8.0)))
	for i in range(batch):
		if pending.is_empty() or enemies.size()>=120: break
		enemies.append(pending.pop_front())
	var prod=producers()
	update_rally(prod)
	var spell_ready=[]
	for pos in board:
		var p=board[pos]
		if prod.has(pos): continue
		p.prev_depth=p.depth
		p.prev_offset=p.offset
		if p.hp<=0:
			if p.lv>=3:
				p.dead-=1
				if p.dead<=0:
					p.hp=stats(p).hp*0.65
					p.depth=1.12 if is_ranged(p) else 0.94
			continue
		if p.get("rally",false): continue
		p.silence=maxi(0,p.get("silence",0)-1)
		if p.stun>0:
			p.stun-=1
			continue
		var cs=combat_stats(p)
		p.cooldown=maxf(-STEP_TIME,p.cooldown-STEP_TIME)
		var ts=nearby_targets(p)
		if support_ultimate_needed(p): spell_ready.append(pos)
		if ts.is_empty(): continue
		var e=ts[0]
		if not is_ranged(p) and distance_to_enemy(p,e)>cs.range:
			var vec=Vector2(e.progress-p.depth,(e.offset-p.offset)*0.65).limit_length(cs.move)
			p.depth=clampf(p.depth+vec.x,0.03,1.48 if breached[p.side] else 0.98)
			p.offset=clampf(p.offset+vec.y/0.65,0.05,0.95)
			# Soft allied collision: avoid piling into the same point.
			for other in board:
				if other==pos or prod.has(other): continue
				var u=board[other]
				if u.side==p.side and u.hp>0 and not is_ranged(u) and absf(u.depth-p.depth)<0.045 and absf(u.offset-p.offset)<0.065:
					p.offset=clampf(p.offset+(0.035 if p.offset>=u.offset else -0.035),0.05,0.95)
		if distance_to_enemy(p,e)>cs.range:
			p.cooldown=maxf(0,p.cooldown)
			continue
		if p.cooldown<=0:
			strike(pos,e,stats(p).atk)
			p.cooldown=maxf(0.001,p.cooldown+1.0/cs.rate)
		if not spell_ready.has(pos): spell_ready.append(pos)
	# Spells are a separate deterministic pass, after normal attacks.
	cast_wave_skills(spell_ready)
	for d in summon.duplicate():
		var targets=lane_enemies(d.side)
		if not targets.is_empty(): strike(d.pos,targets[0],d.atk,5.0,"dragon")
		d.ttl-=1
		if d.ttl<=0: summon.erase(d)
	for i in range(3):
		if breached[i]: walls[i].hp=0
	for e in enemies:
		if e.hp<=0: continue
		if breached[e.side] and e.progress>=1.0: empower_breach(e)
		if e.freeze>0:
			e.freeze-=1
			continue
		e.prev_progress=e.progress
		e.prev_offset=e.offset
		e.cooldown=maxf(-STEP_TIME,e.cooldown-STEP_TIME)
		var special=enemy_tactic(e)
		var infiltrating=special=="infiltrator" and breached[e.side]
		var blockers=[] if infiltrating else living_defenders(e.side,prod).filter(func(a): return not is_ranged(board[a]))
		var contact=INVALID
		var closest=100.0
		for a in blockers:
			var dist=distance_to_enemy(board[a],e)
			if dist<closest:
				closest=dist
				contact=a
		if contact!=INVALID and closest<minf(0.12,combat_stats(board[contact]).range):
			# A nearby melee body stops the advance. Ranged enemies may fire anyway.
			pass
		else:
			var advance=e.speed
			if contact!=INVALID and absf(board[contact].offset-e.offset)<0.10 and board[contact].depth>=e.progress:
				advance=minf(advance,maxf(0,board[contact].depth-e.progress-0.075))
			e.progress=minf(1.5 if breached[e.side] else 1.0,e.progress+advance)
		if breached[e.side] and e.progress>=1.0: empower_breach(e)
		if e.role=="healer" and clock%4==0:
			for ally in enemies:
				if ally.hp>0 and ally.side==e.side: ally.hp=minf(ally.max,ally.hp+e.atk*0.6)
		if e.boss:
			e.age+=1
			if e.get("rank","")!="mid" and not e.enraged and e.hp<=e.max*0.5:
				e.enraged=true
				e.atk*=1.2
				e.period=maxi(5,e.period-1)
				notice="보스 격노 · 공격력 +20%"
			e.boss_cd-=1
			var remain=e.boss_cd
			e.warning=remain<=2
			if remain==2: notice="보스 예고: "+e.skill+" · 2틱 후"
		if e.boss and e.boss_cd<=0:
			e.boss_cd=e.period
			e.warning=false
			match e.role:
				"siege": hit_wall(e.side,e.atk*2.0)
				"summon":
					for i in range(3): pending.push_front(make_enemy(catalog.monsters[0],e.side,false))
					wave_enemy_total+=3
				"rush": e.progress=1.0
				"silence":
					for a in living_defenders(e.side,prod): board[a].silence=5
				"frost":
					for a in living_defenders(e.side,prod): board[a].stun=2
				"shield": e.shield=3
				"heal": e.hp=minf(e.max,e.hp+e.max*0.08)
				"breach":
					wards[e.side]=0
					hit_wall(e.side,e.atk*1.6)
				_: 
					for i in range(3): hit_wall(i,e.atk*0.6)
		if e.cooldown>0: continue
		var defenders=living_defenders(e.side,prod)
		var target=INVALID
		var near=100.0
		for a in defenders:
			if is_ranged(board[a]) and walls[e.side].hp>0 and e.role!="ranged": continue
			var dist=distance_to_enemy(board[a],e)
			var attack_range=0.48 if e.role=="ranged" else 0.13
			if dist<=attack_range and dist<near:
				near=dist
				target=a
		var raw=e.atk*(1.2 if e.role=="pack" else 1.0)
		if target!=INVALID and not infiltrating and not (e.role=="ghost" and clock%4==0):
			var p=board[target]
			e.cooldown=maxf(0.001,e.cooldown+0.96/(1.8 if e.get("breach_empowered",false) else 1.0))
			if rng.randf()>=combat_stats(p).dodge:
				var old_hp=p.hp
				p.hp=maxf(0.0,p.hp-damage(raw,stats(p).def))
				record_stat(target,"tank",old_hp-p.hp)
				if e.role=="frost": p.stun=1
				if p.hp<=0: p.dead=8
		elif (e.progress>=1.5 if breached[e.side] else (e.progress>=1.0 or (e.role=="ranged" and e.progress>=0.6))):
			e.cooldown=maxf(0.001,e.cooldown+0.96/(1.8 if e.get("breach_empowered",false) else 1.0))
			if breached[e.side] and e.progress>=1.5:
				# Infiltrators and ranged disruptors specialize in damaging the chain economy.
				raid_production(e.side,e.offset,raw*(1.6 if special=="infiltrator" else (1.35 if special=="disruptor" else 1.0)))
			var wall_multiplier=2.1 if special=="siege" and not breached[e.side] else (1.7 if e.role=="siege" else 1.0)
			hit_wall(e.side,raw*wall_multiplier)
	var survivors=[]
	for e in enemies:
		if e.hp>0: survivors.append(e)
		else:
			# Only a late-game explosive that actually reaches a breached interior can detonate.
			if enemy_tactic(e)=="explosive" and breached[e.side] and e.progress>=1.25:
				raid_production(e.side,clampf(e.offset-0.12,0.0,1.0),e.atk*0.40)
				raid_production(e.side,clampf(e.offset+0.12,0.0,1.0),e.atk*0.40)
			kills+=1
			wave_kills+=1
			if e.get("killer","")!="": run_kills[e.killer]=run_kills.get(e.killer,0)+1
			if e.boss:
				gold+=3 if e.get("rank","")=="mid" else 5
			else:
				normal_kills+=1
				if normal_kills%2==0: gold+=1
	enemies=survivors
	if palace<=0:
		palace=0
		phase="lost"
		snapshot_report()
		notice="왕궁이 함락되었습니다."
		return
	if enemies.is_empty() and pending.is_empty(): finish()

func finish():
	for p in board.values():
		p.side=p.get("home_side",p.side)
		p.rally=false
	var boss_clear=preview().boss>=0
	for d in wave_mythic_synergies:
		if not legacy.mythic_synergies.has(d.id): legacy.mythic_synergies.append(d.id)
	snapshot_report()
	reward_weapon()
	check_unlocks()
	award_oath()
	check_legacy()
	gold+=24+wave*5+(20 if mode=="demo" and wave<=5 else 0)
	palace=minf(palace_max,palace+12)
	# Unspent wave mana becomes preparation reserve, never future combat mana.
	mana+=maxi(0,battle_mana_max-mana_spent)
	battle_mana=0
	mana_released=battle_mana_max
	for a in board:
		var p=board[a]
		p.xp+=1+int(tile_data(p.get("tile","")).get("xp",0)) if not producers().has(a) else 1
		if p.xp>=p.lv*2 and p.lv<10:
			p.lv+=1
			p.xp=0
		p.hp=stats(p).hp
		# New damage survives the next wave's income; later safe clears repair 25 percentage points.
		if training: p.production_damage=0.0
		elif not p.get("raided_this_wave",false): p.production_damage=maxf(0.0,float(p.get("production_damage",0.0))-0.25)
	for w in walls: w.hp=w.max if training else minf(w.max,w.hp+w.max*0.25)
	if training: palace=palace_max
	if limit>0 and wave>=limit:
		phase="won"
		notice="왕국 방어 성공!"
		return
	if boss_clear:
		offer_evolution()
		if wave in [5,10,15]: offer_run_reward("relic",wave)
	elif wave in [2,7,12]: offer_run_reward("blessing",wave)
	move_tile_credit=move_tile_potential()
	wave+=1
	expand(desired_size(wave))
	moves_used=0
	rolls=0
	phase="prep"
	notice="웨이브 클리어 · 맹세 %s · 인장 %d개" % ["성공" if oath_last_success else "미달성",oath_seals]


func load_codex():
	if not FileAccess.file_exists(SAVE_PATH): return
	var data=JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if data is Array:
		for j in progression.jobs:
			if data.has(j.id): unlocked.append(j.id)

func save_codex():
	if simulation_mode or training: return
	var file=FileAccess.open(SAVE_PATH,FileAccess.WRITE)
	if file!=null: file.store_string(JSON.stringify(unlocked))

func job_data(id):
	for j in progression.get("jobs",[]):
		if j.id==id: return j
	return {}

func job_condition(j):
	if DEFAULT_JOBS.has(j.id): return "기본 직업 · Lv.3부터 진화 가능"
	match j.metric:
		"kills": return "%s 병사 누적 %d킬 후 웨이브 클리어" % [NAMES[j.t],j.goal]
		"casts": return "%s 병사 스킬 %d회 후 웨이브 클리어" % [NAMES[j.t],j.goal]
		"chain": return "%s 동종 %d체인 유지한 채 웨이브 클리어" % [NAMES[j.t],j.goal]
		_: return "%d웨이브 클리어 + %s Lv.3 이상 전투 배치" % [j.goal,NAMES[j.t]]

func job_block_reason(pos,id):
	if phase!="prep": return "준비 단계에서만 진화 가능"
	if not board.has(pos): return "기물을 선택하세요"
	var p=board[pos]
	var j=job_data(id)
	if j.is_empty() or j.t!=p.t: return "해당 기물의 직업이 아닙니다"
	if p.myth!="": return "신화 영웅은 직업 진화 불가"
	if p.job!="": return "이미 직업 진화 완료"
	if p.lv<3: return "Lv.3 이상 필요 (현재 Lv.%d)" % p.lv
	if producers().has(pos): return "생산 체인 연결 해제 필요"
	if not run_unlocked.has(id):
		return "다음 원정부터 사용 가능" if unlocked.has(id) else "도감 해금 조건 미달성"
	return ""

func choose_job(pos,id):
	var reason=job_block_reason(pos,id)
	if reason!="":
		notice=reason
		return false
	var p=board[pos]
	var j=job_data(id)
	p.job=id
	p.hp=stats(p).hp
	notice="직업 진화: "+j.name
	return true

func same_chain_sizes():
	var result={}
	var seen={}
	for root in producers():
		if seen.has(root): continue
		var t=board[root].t
		var todo=[root]
		seen[root]=true
		var count=0
		while not todo.is_empty():
			var a=todo.pop_back()
			count+=1
			for e in edges:
				var b=INVALID
				if e[0]==a: b=e[1]
				elif e[1]==a: b=e[0]
				if b!=INVALID and board[b].t==t and not seen.has(b):
					seen[b]=true
					todo.append(b)
		result[t]=maxi(result.get(t,0),count)
	return result

func chain_synergies():
	var out={"gold":0.0,"mana":0.0,"tier":0.0,"pierce":0.0,"discount":0,"crit":0.0,"spell":0.0,"guard":0.0,"rate":0.0,"names":[],"keys":[],"sizes":same_chain_sizes()}
	for t in TYPES:
		var size=out.sizes.get(t,0)
		if size<3: continue
		var d=progression.same[t]
		var tier=0
		for i in range(progression.thresholds.size()):
			if size>=progression.thresholds[i]: tier=i
		out[d.effect]+=d.value
		out.tier=maxf(out.tier,progression.tier_bonus[tier])
		out.names.append("%s %d" % [d.name,size])
		out["keys"].append(t+t+t)
	# Mixed recipes require a directed A -> B -> C path, three distinct pieces.
	var found={}
	var next={}
	for e in edges:
		if not next.has(e[0]): next[e[0]]=[]
		next[e[0]].append(e[1])
	for e in edges:
		for c in next.get(e[1],[]):
			if e[0]==c: continue
			var types=[board[e[0]].t,board[e[1]].t,board[c].t]
			types.sort()
			var key="".join(types)
			found[key]=true
	for d in progression.mixed:
		if found.has(d.key):
			out[d.effect]+=d.value
			out.names.append(d.name)
			out["keys"].append(d.key)
	var starter=starter_data(run_starter)
	var effect=starter.get("effect","none")
	if out.has(effect): out[effect]+=starter.value
	out.discount=mini(2,int(out.discount))
	out.gold=minf(1.0,out.gold)
	out.mana=minf(1.0,out.mana)
	out.spell=minf(1.5,out.spell)
	out.pierce=minf(60,out.pierce)
	out.rate=minf(0.75,out.rate)
	return out

func job_progress(j):
	match j.metric:
		"kills": return run_kills.get(j.t,0)
		"casts": return run_casts.get(j.t,0)
		"chain": return maxi(run_chains.get(j.t,0),same_chain_sizes().get(j.t,0))
		_: return maxi(0,wave-1) if phase!="won" else wave

func check_unlocks():
	var sizes=active_buffs.get("sizes",{})
	for t in TYPES: run_chains[t]=maxi(run_chains.get(t,0),sizes.get(t,0))
	var prod=producers()
	for j in progression.jobs:
		if unlocked.has(j.id): continue
		var value=0
		match j.metric:
			"kills": value=run_kills.get(j.t,0)
			"casts": value=run_casts.get(j.t,0)
			"chain": value=run_chains.get(j.t,0)
			"wave":
				for a in board:
					if board[a].t==j.t and board[a].lv>=3 and not prod.has(a): value=wave
		if value>=j.goal:
			unlocked.append(j.id)
			new_unlocks.append(j.id)
	if not new_unlocks.is_empty(): save_codex()

func combat_stats(p):
	var base=progression.base[p.t]
	var j=job_data(p.get("job",""))
	var buff=active_buffs if phase=="battle" else chain_synergies()
	var t=tile_data(p.get("tile",""))
	var dc=doctrine(p.side)
	return {"rate":minf(1.0/STEP_TIME,base.rate*j.get("rate",1.0)*(1.0+buff.get("rate",0.0)+t.get("rate",0.0)+dc.get("rate",0.0))),"move":base.move*j.get("move",1.0)*(1+t.get("move",0.0)+dc.get("move",0.0) if not is_ranged(p) else 1.0),"range":base.range*(1+t.get("range",0.0)+dc.get("range",0.0) if is_ranged(p) else 1.0),"crit":minf(0.75,base.crit+j.get("crit",0.0)+buff.get("crit",0.0)+t.get("crit",0.0)+dc.get("crit",0.0)+reward_bonus("crit")),"dodge":minf(0.5,base.dodge+j.get("dodge",0.0)+t.get("dodge",0.0)+dc.get("dodge",0.0))}

func distance_to_enemy(p,e):
	return Vector2(p.depth-e.progress,(p.offset-e.offset)*0.65).length()

func nearby_targets(p):
	var out=enemies.filter(func(e): return e.hp>0 and e.side==p.side)
	out.sort_custom(func(a,b): return distance_to_enemy(p,a)<distance_to_enemy(p,b))
	return out

func choose_talent(pos,id):
	if phase!="prep" or not board.has(pos) or not ["power","focus"].has(id): return false
	var p=board[pos]
	if p.lv<7 or p.job=="" or p.talent!="" or p.myth!="" or producers().has(pos): return false
	p.talent=id
	notice="Lv.7 특성 선택: "+("위력 +20%" if id=="power" else "마나 비용 -1")
	return true


func population():
	var prod=producers()
	var pawn_count=0
	var tile_pop=0
	var used=0
	for pos in board:
		var u=board[pos]
		if prod.has(pos):
			if u.t=="P":
				pawn_count+=1
				tile_pop+=int(tile_at(pos).get("pop",0))
		else:
			used+=4 if u.myth!="" else int(progression.population.costs[u.t])
	return {"used":used,"cap":int(progression.population.base)+int((n-3)/2.0)+int(progression.population.pawn)*pawn_count+tile_pop+(8 if training and wave>=5 else 0),"pawns":pawn_count,"tile_pop":tile_pop}

# R23: no free emergency storage. Placement and chain changes enforce population.
func emergency_store(_pos):
	return false

func can_store(pos):
	return phase=="prep" and board.has(pos) and moves_left()>0 and not (training and board[pos].myth==TRAINING_RECIPE)

func can_redeploy(index):
	return index>=0 and index<reserve.size()

func store_unit(pos):
	if not can_store(pos):
		notice="보관에 이동 1회가 필요합니다."
		return false
	var before_pop=population()
	var old_board=board.duplicate(true)
	var old_edges=edges.duplicate(true)
	var old_moves=moves_used
	if not spend_move(1): return false
	var u=board[pos]
	clear_links(pos)
	board.erase(pos)
	prune()
	if not population_allows(before_pop,true):
		board=old_board
		edges=old_edges
		moves_used=old_moves
		notice="인구수 부족 · 생산 기물을 보관할 수 없습니다"
		return false
	reserve.append({"t":u.t,"lv":u.lv,"full":u.duplicate(true)})
	ensure_ascension()
	notice="기물 보관 · 레벨과 직업 보존"
	return true

# Live effects, not permanent discovery history. Combat uses the frozen wave snapshot.
func current_synergy_rows(income_snapshot=null):
	var syn=active_buffs if phase=="battle" else chain_synergies()
	var rows=[]
	for t in TYPES:
		if syn.get("keys",[]).has(t+t+t):
			var d=progression.same[t]
			rows.append({"name":d.name,"desc":d.desc+" · %d연결" % syn.sizes.get(t,0)})
	for d in progression.mixed:
		if syn.get("keys",[]).has(d.key): rows.append({"name":d.name,"desc":d.desc})
	if syn.get("tier",0)>0: rows.append({"name":"대규모 생산 체인","desc":"전체 골드·마나 생산 +%d%%" % roundi(syn.tier*100)})
	var wall_inc=last_income if phase=="battle" else (income() if income_snapshot==null else income_snapshot)
	if wall_inc.get("wall_gold",0)>0 or wall_inc.get("wall_mana",0)>0:
		rows.append({"name":"왕국 기반 시설","desc":"성벽 생산 보너스 +%d G / +%d M" % [wall_inc.get("wall_gold",0),wall_inc.get("wall_mana",0)]})
	var fmt=wave_formation if phase=="battle" else formation()
	if fmt=="trinity": rows.append({"name":"신화 삼위일체","desc":"신화 공격 +20% · HP +15%"})
	elif fmt=="crown": rows.append({"name":"왕관의 계승","desc":"초월 궁극기 +40% · 신화 공격 +15% / HP +10%"})
	for d in (wave_mythic_synergies if phase=="battle" else mythic_synergies()):
		rows.append({"name":d.name,"desc":synergy_text(d)})
	return rows

func starter_data(id):
	for c in progression.get("starters",[]):
		if c.id==id: return c
	return {}

func load_legacy():
	if not FileAccess.file_exists(LEGACY_PATH): return
	var data=JSON.parse_string(FileAccess.get_file_as_string(LEGACY_PATH))
	if data is Dictionary:
		for k in legacy:
			if data.has(k) and typeof(data[k])==typeof(legacy[k]): legacy[k]=data[k]
	if not legacy.starters.has("royal"): legacy.starters.append("royal")

func save_legacy():
	if simulation_mode or training: return
	var file=FileAccess.open(LEGACY_PATH,FileAccess.WRITE)
	if file!=null: file.store_string(JSON.stringify(legacy))

func check_legacy():
	var m=run_metrics
	m.wave=wave
	m.kills=kills
	m.casts=0
	for v in run_casts.values(): m.casts+=v
	m.gold+=last_income.gold
	m.mana+=last_income.mana
	m.pop=maxi(m.pop,wave_population.get("cap",0))
	m.chain=maxi(m.chain,last_income.longest)
	for key in active_buffs.get("keys",[]):
		if not run_recipes.has(key): run_recipes.append(key)
		if not legacy.recipes.has(key):
			legacy.recipes.append(key)
			legacy_new.append("체인 "+key)
	m.recipes=run_recipes.size()
	m.nomana_streak=m.nomana_streak+1 if mana_spent==0 else 0
	m.nowall_streak=m.nowall_streak+1 if not wall_hit else 0
	m.nomana=maxi(m.nomana,m.nomana_streak)
	m.nowall=maxi(m.nowall,m.nowall_streak)
	for c in progression.challenges:
		var value=m.get(c.metric,0)
		legacy.records[c.metric]=maxi(legacy.records.get(c.metric,0),value)
		if value>=c.goal and not legacy.challenges.has(c.id):
			legacy.challenges.append(c.id)
			legacy_new.append(c.name)
			legacy.title=c.name
			if c.starter!="" and not legacy.starters.has(c.starter): legacy.starters.append(c.starter)
	save_legacy()

func tile_data(id):
	for t in progression.get("tiles",[]):
		if t.id==id: return t
	return {}

func tile_at(pos):
	return tile_data(tiles.get(pos,""))

func sync_tiles():
	for pos in board:
		board[pos].tile=tiles.get(pos,"")
		if phase=="prep": board[pos].hp=stats(board[pos]).hp

func attack_profile(t,kind):
	if kind=="dragon": return {"type":"magic","element":"fire"}
	if t=="B": return {"type":"magic","element":"frost"}
	if t=="Q": return {"type":"magic","element":"fire"}
	if kind=="skill" or kind=="ultimate":
		if t=="K": return {"type":"magic","element":"light"}
		if t=="N": return {"type":"magic","element":"storm"}
	return {"type":"physical","element":"neutral"}

func resist_multiplier(e,profile):
	var resist=e.get("physical",0) if profile.type=="physical" else e.get("magic",0)
	var weak={"fire":"frost","frost":"fire","light":"shadow","storm":"stone"}
	var element=e.get("element","neutral")
	var affinity=1.25 if weak.get(profile.element,"")==element else (0.85 if profile.element!="neutral" and profile.element==element else 1.0)
	return (1.0-clampf(float(resist)/100.0,0.0,0.65))*affinity

func plan_rand(salt, modulo):
	return int((run_seed*7919+wave*104729+salt*15485863+wave*salt*3571)%2147483647)%modulo

func armed(p):
	return p.get("myth","")!="" and weapons.has(p.myth) and p.get("hero_id",-2)==ascended_id

func weapon_recipe(p):
	var r=Mythic.RECIPES[p.myth].duplicate()
	if armed(p):
		r.mult*=1.35
		r.count+=1 if r.mode=="dragon" else 3
		r.duration+=2
		r.skill=progression.weapons[p.myth].skill
	return r

func reward_weapon():
	if training: return # W10 grants the matching weapon explicitly.
	var v=preview()
	if not v.secret and (v.boss<0 or (not (mode=="demo" and wave<limit) and plan_rand(93,100)>=progression.difficulties[difficulty].drop*100)): return
	if v.secret: secret_cleared+=1
	var available=[]
	for k in Mythic.RECIPES:
		if not weapons.has(k) and (difficulty==4 or not Mythic.RECIPES[k].get("mythic_only",false)): available.append(k)
	if available.is_empty(): return
	var owned=[]
	for p in board.values():
		if available.has(p.myth) and not owned.has(p.myth): owned.append(p.myth)
	# 70% smart loot, otherwise discover a different mythic.
	var pool=owned if not owned.is_empty() and plan_rand(94,100)<70 else available
	var k=pool[plan_rand(95,pool.size())]
	weapons.append(k)
	ensure_ascension()
	last_drop=progression.weapons[k].name
	if not legacy.weapons.has(k): legacy.weapons.append(k)
	save_legacy()

func health_total():
	var total=palace
	for p in board.values(): total+=p.hp
	for w in walls: total+=w.hp
	return total

func record_stat(pos,field,value):
	if not board.has(pos): return
	if not battle_report.has(pos): battle_report[pos]={"name":name_of(board[pos]),"side":board[pos].side,"damage":0.0,"heal":0.0,"tank":0.0,"casts":0,"mana":0}
	battle_report[pos][field]+=value

func snapshot_report():
	last_report={"wave":wave,"rows":battle_report.values().duplicate(true),"mana_budget":battle_mana_max,"mana_spent":mana_spent}
	last_build=build_share()

func display_report_rows():
	var result=battle_report.values().duplicate(true)
	for row in result:
		for field in ["damage","heal","tank"]: row[field]=display_stat(row[field])
	return result

func build_share():
	var units=[]
	for a in board:
		var p=board[a]
		units.append({"x":a.x,"y":a.y,"type":p.t,"lv":p.lv,"side":p.side,"job":p.job,"myth":p.myth,"ascended":armed(p),"skill_mode":p.get("skill_mode","auto")})
	var links=[]
	for e in edges: links.append([[e[0].x,e[0].y],[e[1].x,e[1].y]])
	return "CHESS INFINITY FULL R33 | %s | %s | W%d | SEED %d\n" % [progression.difficulties[difficulty].name,mode,wave,run_seed]+JSON.stringify({"size":n,"units":units,"links":links,"weapons":weapons,"ascended_id":ascended_id,"formation":formation(),"mythic_synergies":mythic_synergies().map(func(d): return d.id),"tactic":tactic,"doctrines":doctrines,"joint":joint_log,"kingdom":evolution_levels,"wall_levels":walls.map(func(w): return w.lv),"starter":run_starter,"kills":kills,"stats":display_report_rows(),"mana_priority":mythic_priority,"mana_budget":battle_mana_max,"mana_spent":mana_spent})

# Deployed cap counts production and combat; reserve never counts.
func mythic_count():
	var count=0
	for p in board.values():
		if p.myth!="": count+=1
	return count

func disable_ascension():
	if phase!="prep" or (training and training_ascension_claimed): return false
	ascended_id=-1
	ascension_disabled=true
	notice="초월 해제 · 신화 삼위일체 선택 가능"
	return true

func select_ascension(pos):
	if phase!="prep" or not board.has(pos): return false
	var p=board[pos]
	if p.myth=="" or not weapons.has(p.myth) or producers().has(pos): return false
	ascension_disabled=false
	ascended_id=p.hero_id
	notice="초월 공명 지정: "+name_of(p)
	return true

func ensure_ascension():
	if ascension_disabled: return
	var prod=producers()
	for pos in board:
		if not prod.has(pos) and armed(board[pos]): return
	ascended_id=-1
	for pos in board:
		var p=board[pos]
		if not prod.has(pos) and p.myth!="" and weapons.has(p.myth):
			ascended_id=p.hero_id
			return

func formation():
	var prod=producers()
	var count=0
	var asc=0
	for pos in board:
		if not prod.has(pos) and board[pos].myth!="":
			count+=1
			if armed(board[pos]): asc+=1
	if count!=3: return ""
	return "crown" if asc==1 else "trinity"

func formation_bonus(p):
	var out={"hp":1.0,"atk":1.0,"ult":1.0,"armor":0}
	if p.get("myth","")=="": return out
	var f=wave_formation if phase=="battle" else formation()
	if f=="trinity":
		out.hp=1.15
		out.atk=1.20
	elif f=="crown":
		if armed(p): out.ult=1.40
		else:
			out.hp=1.10
			out.atk=1.15
	var bonus=wave_mythic_synergies if phase=="battle" else mythic_synergies()
	for d in bonus:
		for k in d.bonus: out[k]+=d.bonus[k]
	return out

func midboss_plan(boss_index,main_side):
	var out=[]
	if boss_index<0: return out
	for side in range(3):
		if side==main_side: continue
		var d=catalog.bosses[(boss_index+1+side)%8].duplicate(true)
		d.name="중간보스 · "+d.name
		d.hp*=0.38
		d.atk*=0.65
		d.armor*=0.75
		d.period+=2
		out.append({"side":side,"data":d})
	return out

func secret_data(v):
	var guardian=(catalog.hidden_bosses if difficulty==4 else catalog.bosses)[v.secret_boss].duplicate(true)
	guardian.name="히든 수호자 · "+guardian.name
	guardian.hp*=0.75
	return guardian


func mythic_traits(p):
	return progression.mythic_traits.get(p.get("myth",""),{})

func battle_role(p):
	if p.get("myth","")!="": return mythic_traits(p).get("role","dps")
	var j=job_data(p.get("job",""))
	match j.get("effect",""):
		"heal": return "support"
		"freeze": return "control"
		"guard": return "tank"
	return "tank" if p.t=="K" or p.t=="P" else "dps"

func mythic_synergies():
	var prod=producers()
	var roles=[]
	var races={}
	for pos in board:
		var p=board[pos]
		if prod.has(pos) or p.myth=="": continue
		var tr=mythic_traits(p)
		if tr.is_empty(): continue
		roles.append(tr.role)
		races[tr.race]=races.get(tr.race,0)+1
	if roles.size()!=3: return []
	roles.sort()
	var out=[]
	for d in progression.mythic_synergies:
		if d.kind=="race" and races.get(d.race,0)==d.count: out.append(d)
		elif d.kind=="role" and roles==d.roles: out.append(d)
	return out

func synergy_text(d):
	var out=[]
	for k in d.bonus:
		out.append({"hp":"HP","atk":"공격","ult":"궁극기","armor":"방어"}[k]+" +"+str(roundi(d.bonus[k]*(STAT_DISPLAY_SCALE if k=="armor" else 100)))+("" if k=="armor" else "%"))
	return " · ".join(out)

func lane_threat():
	var v=preview()
	var result=[0.0,0.0,0.0]
	for side in range(3):
		for kind in range(2):
			var number=maxi(0,ceili((v.count-side-kind*3)/6.0))
			var st=enemy_stats(v.lanes[side][kind])
			result[side]+=number*(st.hp*(1+st.def/100.0)*(1+(st.physical+st.magic)/200.0)+st.atk*2)
	if v.boss>=0:
		var st=enemy_stats(catalog.bosses[v.boss])
		result[v.boss_side]+=st.hp*2+st.atk*10
		for m in v.midbosses:
			st=enemy_stats(m.data)
			result[m.side]+=st.hp*2+st.atk*10
	if v.secret:
		var st=enemy_stats(secret_data(v))
		result[v.boss_side]+=st.hp*2+st.atk*10
	return result

func auto_formation(style):
	if phase!="prep" or not ["balanced","boss","guard"].has(style): return false
	if population().used>population().cap:
		notice="인구수 초과 · 편성 전 해결 필요"
		return false
	var prod=producers()
	var candidates=[]
	for pos in board:
		if not prod.has(pos): candidates.append(pos)
	if candidates.is_empty(): return false
	tactic_undo={"style":tactic,"sides":{},"locks":{}}
	for pos in candidates:
		tactic_undo.sides[board[pos].hero_id]=board[pos].side
		tactic_undo.locks[board[pos].hero_id]=board[pos].get("manual_side",false)
	var threat=lane_threat()
	var v=preview()
	var weights=[]
	var max_threat=maxf(1,threat.max())
	for i in range(3):
		var w=0.65+threat[i]/max_threat
		if style=="boss" and (v.boss>=0 or v.secret) and i==v.boss_side: w*=1.65
		if style=="guard": w*=1+1.2*(1-walls[i].hp/maxf(1,walls[i].max))
		weights.append(w)
	var load=[0.0,0.0,0.0]
	var counts=[0,0,0]
	var role_counts=[{}, {}, {}]
	var hero_counts=[0,0,0]
	var melee_counts=[0,0,0]
	candidates.sort_custom(func(a,b):
		var pa=board[a]
		var pb=board[b]
		var sa=priority_score(pa)
		var sb=priority_score(pb)
		return pa.hero_id<pb.hero_id if is_equal_approx(sa,sb) else sa>sb)
	for pos in candidates:
		var u=board[pos]
		var role=battle_role(u)
		var best=0
		var best_score=-1e20
		for side in range(3):
			var score=weights[side]/(1+load[side])
			if counts[side]==0: score+=10
			if u.myth!="" and hero_counts[side]==0: score+=20
			if not is_ranged(u) and melee_counts[side]==0: score+=5
			if role_counts[side].get(role,0)==0: score+=1.5
			if armed(u) and (v.boss>=0 or v.secret) and side==v.boss_side and style=="boss": score+=50
			if score>best_score:
				best_score=score
				best=side
		u.side=best
		u.manual_side=false
		var st=stats(u)
		load[best]+=(st.atk+st.hp*0.15+st.def)/80.0
		counts[best]+=1
		role_counts[best][role]=role_counts[best].get(role,0)+1
		if u.myth!="": hero_counts[best]+=1
		if not is_ranged(u): melee_counts[best]+=1
	tactic=style
	notice="자동 재편성 완료 · 생산 체인 유지"
	return true

func priority_score(p):
	var st=stats(p)
	return (100000 if armed(p) else (10000 if p.myth!="" else 0))+(1000 if not is_ranged(p) else 0)+(100 if battle_role(p)=="tank" else 0)+st.atk+st.hp*0.1

func undo_formation():
	if phase!="prep" or tactic_undo.is_empty(): return false
	for p in board.values():
		if tactic_undo.sides.has(p.hero_id):
			p.side=tactic_undo.sides[p.hero_id]
			p.manual_side=tactic_undo.get("locks",{}).get(p.hero_id,false)
	tactic=tactic_undo.style
	tactic_undo.clear()
	notice="자동 재편성 취소"
	return true

func deployment_depth(p):
	if is_ranged(p): return 1.20 if battle_role(p)=="support" else 1.12
	return 0.86 if battle_role(p)=="tank" else 0.94

func arrange_deployment():
	var prod=producers()
	for side in range(3):
		for ranged in [false,true]:
			var group=[]
			for pos in board:
				var p=board[pos]
				if not prod.has(pos) and p.side==side and is_ranged(p)==ranged: group.append(p)
			group.sort_custom(func(a,b): return a.hero_id<b.hero_id)
			for i in range(group.size()):
				var p=group[i]
				p.offset=(i+1.0)/(group.size()+1.0)
				p.depth=deployment_depth(p)
				p.prev_depth=p.depth
				p.prev_offset=p.offset

func lane_summary():
	var result=[]
	var prod=producers()
	for i in range(3): result.append({"total":0,"myth":0,"tank":0,"dps":0,"support":0,"control":0,"melee":0,"ranged":0})
	for pos in board:
		if prod.has(pos): continue
		var p=board[pos]
		var row=result[p.side]
		row.total+=1
		row[battle_role(p)]+=1
		row["ranged" if is_ranged(p) else "melee"]+=1
		if p.myth!="": row.myth+=1
	return result

func doctrine(side):
	var chosen=wave_doctrines if phase=="battle" else doctrines
	if side<0 or side>=chosen.size(): return {}
	for d in progression.get("doctrines",[]):
		if d.id==chosen[side]: return d.bonus
	return {}

func set_doctrine(side,id):
	if phase!="prep" or side<0 or side>2: return false
	for d in progression.doctrines:
		if d.id==id:
			doctrines[side]=id
			return true
	return false

func joint_options():
	var prod=producers()
	var out=[]
	for d in progression.joint_skills:
		if d.mythic_only and difficulty!=4: continue
		for a in board:
			if prod.has(a) or board[a].myth!=d.pair[0]: continue
			for b in board:
				if a!=b and not prod.has(b) and board[b].myth==d.pair[1] and board[b].side==board[a].side and not out.has(d): out.append(d)
	return out

func joint_cast(pos,p):
	if phase!="battle" or p.hp<=0 or producers().has(pos): return
	joint_casts[p.hero_id]=clock
	if joint_used.has(p.side): return
	var prod=producers()
	for d in joint_options():
		if not d.pair.has(p.myth): continue
		var partner=d.pair[1] if d.pair[0]==p.myth else d.pair[0]
		for a in board:
			var u=board[a]
			if a==pos or prod.has(a) or u.side!=p.side or u.myth!=partner or u.hp<=0 or u.stun>0 or u.silence>0 or clock-joint_casts.get(u.hero_id,-999)>6: continue
			var ts=lane_enemies(p.side,0.0)
			if ts.is_empty(): continue
			joint_used.append(p.side)
			var power=(stats(p).atk+stats(u).atk)*1.5
			var before=health_total()
			if d.mode=="ward":
				wards[p.side]=maxi(wards[p.side],5)
				var w=walls[p.side]
				if not breached[p.side]: w.hp=minf(w.max,w.hp+power*0.5)
			elif d.mode=="heal":
				for b in living_defenders(p.side,prod):
					board[b].hp=minf(stats(board[b]).hp,board[b].hp+power*0.5)
			else:
				var count=12 if d.mode=="nova" else (8 if d.mode=="chain" else 6)
				for e in ts.slice(0,count):
					if d.mode=="freeze": e.freeze=maxi(e.freeze,3)
					strike(pos,e,power,30.0 if d.mode=="pierce" else 0.0,"ultimate")
			record_stat(pos,"heal",maxf(0.0,health_total()-before))
			joint_log.append({"name":d.name,"side":p.side,"tick":clock,"fx":d.fx_index,"color":d.fx_color})
			notice="합동 궁극기 · "+d.name
			return


func empower_breach(e):
	if e.get("breach_empowered",false): return false
	e.breach_empowered=true
	e.max*=1.8
	e.hp=e.max
	e.atk*=1.8
	e.def*=1.8
	e.speed*=1.8
	e.physical=minf(65.0,e.physical*1.8)
	e.magic=minf(65.0,e.magic*1.8)
	e.cooldown/=1.8
	return true

func update_rally(prod):
	var busy=[false,false,false]
	for e in enemies:
		if e.hp>0: busy[e.side]=true
	for e in pending:
		if e.hp>0: busy[e.side]=true
	var danger=-1
	var weight=-1.0
	for i in range(3):
		if not breached[i] or not busy[i]: continue
		var score=0.0
		for e in enemies:
			if e.side==i and e.hp>0: score+=e.hp*(1.0+e.progress)
		if score>weight:
			weight=score
			danger=i
	for pos in board:
		var p=board[pos]
		if prod.has(pos) or p.hp<=0 or p.get("manual_side",false): continue
		if not busy[p.side] and not p.get("rally",false):
			p.rally=true
			p.depth=1.5
			p.offset=0.5
		if p.get("rally",false) and danger>=0:
			p.side=danger
			p.rally=false
			p.depth=1.43 if is_ranged(p) else 1.35
			p.offset=clampf((pos.x+0.5)/n,0.07,0.93)
			p.prev_depth=1.5
			p.prev_offset=0.5

func offer_evolution():
	evolution_choices=[]
	var pool=progression.kingdom_evolutions.filter(func(d): return d.id!="planning" or evolution_levels.get("planning",0)<2)
	for i in range(3):
		var idx=plan_rand(500+i,pool.size())
		evolution_choices.append(pool.pop_at(idx))

func choose_evolution(id):
	if phase!="prep" or not evolution_choices.any(func(d): return d.id==id): return false
	if id=="planning" and evolution_levels.get(id,0)>=2: return false
	evolution_choices.clear()
	evolution_levels[id]=evolution_levels.get(id,0)+1
	kingdom_style=id
	if id=="citadel":
		for w in walls:
			var extra=roundi(w.max*0.15)
			w.max+=extra
			w.hp=minf(w.max,w.hp+extra)
			w.def+=5
	elif id=="palace":
		palace_max+=100
		palace=minf(palace_max,palace+100)
	notice="왕국 진화 · "+id
	return true

# Read-only candidate discovery, including exact additions from a hypothetical edge.
func link_hints(source):
	var out={}
	if phase!="prep" or not board.has(source): return out
	var before=chain_synergies().names
	var original=edges
	for target in board:
		if target==source: continue
		if original.any(func(e): return e[0]==source and e[1]==target):
			out[target]={"state":"existing","added":[]}
			continue
		if not legal_link(source,target) or original.any(func(e): return e[0]==target and e[1]==source): continue
		edges=original.duplicate()
		edges.append([source,target])
		var added=chain_synergies().names.filter(func(v): return not before.has(v))
		out[target]={"state":"synergy" if not added.is_empty() else "legal","added":added}
		edges=original
	return out

# R34 native Variant storage preserves Vector2i dictionary keys and RNG state. No object decoding.
const RUN_SAVE_KEYS = ["production_raid_hits", "production_raid_loss", "tiles", "tile_cursor", "difficulty", "run_seed", "weapons", "hero_serial", "ascended_id", "ascension_disabled", "wave_formation", "wave_mythic_synergies", "breached", "evolution_levels", "evolution_choices", "kingdom_style", "doctrines", "wave_doctrines", "joint_casts", "joint_used", "joint_log", "tactic", "tactic_undo", "battle_report", "last_report", "last_build", "secret_cleared", "last_drop", "n", "moves_used", "move_tile_credit", "wave", "mode", "limit", "phase", "gold", "mana", "battle_mana", "battle_mana_max", "mana_released", "mythic_priority", "mana_spent", "casts", "palace", "palace_max", "board", "edges", "walls", "enemies", "pending", "training", "training_mythic_claimed", "training_ascension_claimed", "training_previous_difficulty", "clock", "kills", "normal_kills", "wave_kills", "wave_enemy_total", "combo", "peak_combo", "notice", "last_income", "rolls", "reels", "reserve", "wards", "summon", "uid", "run_unlocked", "new_unlocks", "run_kills", "run_casts", "run_chains", "active_buffs", "run_starter", "run_recipes", "run_metrics", "wall_hit", "run_oath", "oath_seals", "oath_last", "oath_last_success", "oath_palace_hit", "wave_population", "legacy_new", "run_rewards_enabled", "run_rewards", "run_reward_choices", "run_reward_kind", "run_reward_offer_wave"]
const RUN_SAVE_VERSION=1
func export_run():
	var state={}
	for key in RUN_SAVE_KEYS: state[key]=get(key)
	return {"version":RUN_SAVE_VERSION,"rng_state":rng.state,"rng_seed":rng.seed,"state":state}

func valid_run(data):
	if not data is Dictionary or data.get("version",0)!=RUN_SAVE_VERSION or not data.get("state",{}) is Dictionary: return false
	if not data.get("rng_state") is int or not data.get("rng_seed") is int: return false
	var state=data.state
	for key in RUN_SAVE_KEYS:
		if not state.has(key): return false
		var expected=typeof(get(key))
		var actual=typeof(state[key])
		if expected!=actual and not (expected in [TYPE_INT,TYPE_FLOAT] and actual in [TYPE_INT,TYPE_FLOAT]): return false
	if not state.phase in ["prep","battle"] or not state.mode in ["campaign","demo","endless"]: return false
	if not state.n in [3,5,8,10,12,16] or state.wave<1 or state.walls.size()!=3: return false
	if state.limit!= (15 if state.mode=="demo" else (100 if state.mode=="campaign" else 0)): return false
	if state.limit>0 and state.wave>state.limit: return false
	if state.training and state.mode!="demo": return false
	if state.gold<0 or state.mana<0 or state.difficulty<0 or state.difficulty>4: return false
	for pos in state.board:
		if not pos is Vector2i or pos.x<0 or pos.y<0 or pos.x>=state.n or pos.y>=state.n: return false
		var piece=state.board[pos]
		if not piece is Dictionary or not TYPES.has(piece.get("t","")) or not piece.get("side",-1) in [0,1,2]: return false
		if not piece.get("myth","")=="" and not Mythic.RECIPES.has(piece.myth): return false
		for required in ["hero_id","lv","hp","xp","job","myth","dead","depth","offset","cooldown"]:
			if not piece.has(required): return false
	for wall in state.walls:
		if not wall is Dictionary or not wall.has("hp") or not wall.has("max") or not wall.has("lv") or not wall.has("def"): return false
	for edge in state.edges:
		if not edge is Array or edge.size()!=2 or not state.board.has(edge[0]) or not state.board.has(edge[1]): return false
	return true

func import_run(data):
	if not valid_run(data): return false
	end_training()
	var state=data.state
	if state.training:
		training_legacy_snapshot=legacy.duplicate(true)
		training_unlocked_snapshot=unlocked.duplicate()
	for key in RUN_SAVE_KEYS: set(key,state[key])
	rng.seed=data.rng_seed
	rng.state=data.rng_state
	events.clear()
	cast_visuals.clear()
	production_raids.clear()
	return true
