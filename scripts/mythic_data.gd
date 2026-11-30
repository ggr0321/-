extends RefCounted

# Canonical sorted recipe keys. All effects are data-driven.
const RECIPES = {
	"BNR":{"name":"폭풍의 용제","base":"N","mode":"dragon","mult":1.15,"count":2,"duration":4,"skill":"폭풍룡 강림","color":"65d9ff","hidden":false,"desc":"용 소환: 독립적으로 적을 공격"},
	"BKQ":{"name":"천상의 여제","base":"Q","mode":"nova","mult":2.3,"count":0,"duration":0,"skill":"천상의 심판","color":"ffb3ed","hidden":false,"desc":"전장 전체 피해"},
	"KPR":{"name":"불멸의 성기사","base":"K","mode":"ward","mult":1.5,"count":7,"duration":3,"skill":"불멸의 성역","color":"ffdf94","hidden":false,"desc":"성벽 회복 및 일시 보호"},
	"NNN":{"name":"천둥의 군주","base":"N","mode":"chain","mult":2.0,"count":7,"duration":0,"skill":"천둥 왕좌","color":"8eeaff","hidden":false,"desc":"위협도가 높은 적에게 연쇄 타격"},
	"QQQ":{"name":"별의 창조자","base":"Q","mode":"nova","mult":2.8,"count":0,"duration":0,"skill":"은하 창조","color":"eaa2ff","hidden":false,"desc":"전장 전체 피해"},
	"PPP":{"name":"황금의 황제","base":"P","mode":"gold","mult":1.5,"count":8,"duration":0,"skill":"황금 대폭발","color":"ffd76b","hidden":true,"desc":"골드 생산 및 단일 대상 추가 타격"},
	"RRR":{"name":"태양의 포격왕","base":"R","mode":"pierce","mult":3.0,"count":0,"duration":0,"skill":"태양 관통포","color":"ffbe6d","hidden":true,"desc":"같은 전선의 적 전체 관통"},
	"BBB":{"name":"무한의 대현자","base":"B","mode":"nova","mult":2.1,"count":0,"duration":0,"skill":"무한 유성우","color":"ad92ff","hidden":true,"desc":"전장 전체 피해"},
	"KKK":{"name":"영원의 황제","base":"K","mode":"ward","mult":1.0,"count":10,"duration":4,"skill":"영원한 왕국","color":"fff0bd","hidden":true,"desc":"성벽 회복 및 일시 보호"},
	"PPR":{"name":"황금의 공성왕","base":"R","mode":"gold","mult":2.0,"count":5,"duration":0,"skill":"황금 공성포","color":"e7b76a","hidden":true,"desc":"골드 생산 및 단일 대상 추가 타격"},
	"PQQ":{"name":"황금별의 여신","base":"Q","mode":"gold","mult":1.6,"count":7,"duration":0,"skill":"별빛의 금고","color":"ffb8d4","hidden":true,"desc":"골드 생산 및 단일 대상 추가 타격"},
	"BPP":{"name":"숲의 연금술사","base":"B","mode":"heal","mult":1.2,"count":6,"duration":0,"skill":"생명의 연금술","color":"8ee2a4","hidden":true,"desc":"아군 영웅 및 왕궁 회복"},
	"NPP":{"name":"질풍의 상인","base":"N","mode":"chain","mult":1.6,"count":5,"duration":0,"skill":"번개의 교역로","color":"93f5d2","hidden":true,"desc":"위협도가 높은 적에게 연쇄 타격"},
	"KPP":{"name":"풍요의 수호왕","base":"K","mode":"heal","mult":1.0,"count":9,"duration":0,"skill":"풍요의 기도","color":"bbf3ae","hidden":true,"desc":"아군 영웅 및 왕궁 회복"},
	"PRR":{"name":"황금 철벽","base":"R","mode":"ward","mult":2.0,"count":6,"duration":2,"skill":"황금 철옹성","color":"eac58c","hidden":true,"desc":"성벽 회복 및 일시 보호"},
	"BRR":{"name":"화염의 포대","base":"R","mode":"pierce","mult":2.6,"count":0,"duration":0,"skill":"불꽃 공성포","color":"ff8c59","hidden":true,"desc":"같은 전선의 적 전체 관통"},
	"NRR":{"name":"강철 용기사","base":"N","mode":"dragon","mult":1.3,"count":1,"duration":5,"skill":"강철룡 돌진","color":"92aaff","hidden":true,"desc":"용 소환: 독립적으로 적을 공격"},
	"QRR":{"name":"태양의 여제","base":"Q","mode":"pierce","mult":3.3,"count":0,"duration":0,"skill":"태양계의 종말","color":"ffd28d","hidden":true,"desc":"같은 전선의 적 전체 관통"},
	"KRR":{"name":"요새의 황제","base":"K","mode":"ward","mult":1.8,"count":8,"duration":3,"skill":"제국 방벽","color":"b2dfff","hidden":true,"desc":"성벽 회복 및 일시 보호"},
	"BBN":{"name":"서리의 마도기사","base":"B","mode":"freeze","mult":1.4,"count":5,"duration":3,"skill":"영원의 빙결","color":"9ceaff","hidden":true,"desc":"적 이동 및 공격 일시 정지"},
	"BBQ":{"name":"달의 대마녀","base":"Q","mode":"freeze","mult":1.7,"count":6,"duration":2,"skill":"달빛 정지","color":"bba9ff","hidden":true,"desc":"적 이동 및 공격 일시 정지"},
	"BBK":{"name":"시간의 사제","base":"B","mode":"freeze","mult":1.1,"count":0,"duration":3,"skill":"시간의 감옥","color":"9dd9e7","hidden":true,"desc":"적 이동 및 공격 일시 정지"},
	"NNQ":{"name":"폭풍의 여왕","base":"Q","mode":"chain","mult":1.9,"count":8,"duration":0,"skill":"왕실 뇌우","color":"d5b1ff","hidden":true,"desc":"위협도가 높은 적에게 연쇄 타격"},
	"KNN":{"name":"불사의 기사왕","base":"N","mode":"heal","mult":2.0,"count":8,"duration":0,"skill":"기사단의 재기","color":"aeeec6","hidden":true,"desc":"아군 영웅 및 왕궁 회복"},
	"KQQ":{"name":"성운의 수호신","base":"Q","mode":"nova","mult":2.5,"count":0,"duration":0,"skill":"성운 붕괴","color":"f6a2c9","hidden":true,"desc":"전장 전체 피해"},
	"BKN":{"name":"빙하의 용왕","base":"N","mode":"dragon","mult":1.0,"count":2,"duration":5,"skill":"빙하룡의 포효","color":"a0e8ff","hidden":true,"desc":"용 소환: 독립적으로 적을 공격"},
	"NQR":{"name":"태양룡의 군주","base":"R","mode":"dragon","mult":1.45,"count":2,"duration":4,"skill":"쌍룡의 태양포","color":"ffb15f","hidden":true,"desc":"용 소환: 독립적으로 적을 공격"},
	"BNQ":{"name":"별무리 용제","base":"Q","mode":"dragon","mult":1.2,"count":3,"duration":3,"skill":"별무리 용소환","color":"dcabff","hidden":true,"desc":"용 소환: 독립적으로 적을 공격"},
	"KNP":{"name":"생명의 군주","base":"P","mode":"heal","mult":1.6,"count":10,"duration":0,"skill":"생명의 새벽","color":"98e5b0","hidden":true,"desc":"아군 영웅 및 왕궁 회복"},
	"BKR":{"name":"심판의 요새","base":"R","mode":"pierce","mult":3.6,"count":0,"duration":0,"skill":"최후의 심판선","color":"ffebbd","hidden":true,"desc":"같은 전선의 적 전체 관통"},
	"BBP":{"name":"서리의 성검","base":"B","mode":"freeze","mult":1.55,"count":10,"duration":4,"skill":"빙성의 형벌","color":"95daff","hidden":true,"mythic_only":true,"desc":"신화 난이도 전용 비밀 합성"},
	"BBR":{"name":"천공의 심판관","base":"R","mode":"pierce","mult":3.65,"count":0,"duration":0,"skill":"천공의 단죄","color":"ffe6aa","hidden":true,"mythic_only":true,"desc":"신화 난이도 전용 비밀 합성"},
	"BKK":{"name":"생명의 성좌","base":"K","mode":"heal","mult":1.4,"count":13,"duration":0,"skill":"생명의 성좌","color":"9cf7c8","hidden":true,"mythic_only":true,"desc":"신화 난이도 전용 비밀 합성"},
	"BKP":{"name":"영겁의 성자","base":"K","mode":"ward","mult":1.7,"count":12,"duration":4,"skill":"영겁의 방벽","color":"f5db94","hidden":true,"mythic_only":true,"desc":"신화 난이도 전용 비밀 합성"},
	"BNN":{"name":"황금의 예언자","base":"B","mode":"gold","mult":2.3,"count":8,"duration":0,"skill":"황금의 계시","color":"ffd56a","hidden":true,"mythic_only":true,"desc":"신화 난이도 전용 비밀 합성"},
	"BNP":{"name":"성운의 지휘관","base":"B","mode":"nova","mult":3.0,"count":0,"duration":0,"skill":"성운 대붕괴","color":"dca1ff","hidden":true,"mythic_only":true,"desc":"신화 난이도 전용 비밀 합성"},
	"BPQ":{"name":"질풍의 대마도사","base":"B","mode":"chain","mult":2.25,"count":10,"duration":0,"skill":"천공의 뇌광","color":"8adfff","hidden":true,"mythic_only":true,"desc":"신화 난이도 전용 비밀 합성"},
	"BPR":{"name":"성역의 용왕","base":"B","mode":"dragon","mult":1.45,"count":3,"duration":5,"skill":"성역룡 소환","color":"95f3d8","hidden":true,"mythic_only":true,"desc":"신화 난이도 전용 비밀 합성"},
	"BQQ":{"name":"태초의 수호신","base":"B","mode":"ward","mult":1.7,"count":12,"duration":4,"skill":"태초의 결계","color":"ffc77c","hidden":true,"mythic_only":true,"desc":"신화 난이도 전용 비밀 합성"},
	"BQR":{"name":"빙하의 황제","base":"B","mode":"freeze","mult":1.55,"count":10,"duration":4,"skill":"절대 영도","color":"abddff","hidden":true,"mythic_only":true,"desc":"신화 난이도 전용 비밀 합성"},
	"KKN":{"name":"여명의 용제","base":"N","mode":"dragon","mult":1.45,"count":3,"duration":5,"skill":"여명룡 강림","color":"ffad83","hidden":true,"mythic_only":true,"desc":"신화 난이도 전용 비밀 합성"},
	"KKP":{"name":"은하의 기사왕","base":"K","mode":"chain","mult":2.25,"count":10,"duration":0,"skill":"은하 번개","color":"c7b4ff","hidden":true,"mythic_only":true,"desc":"신화 난이도 전용 비밀 합성"},
	"KKQ":{"name":"태양의 재판관","base":"K","mode":"pierce","mult":3.65,"count":0,"duration":0,"skill":"태양의 단죄","color":"ffbc77","hidden":true,"mythic_only":true,"desc":"신화 난이도 전용 비밀 합성"},
	"KKR":{"name":"영혼의 치유왕","base":"K","mode":"heal","mult":1.4,"count":13,"duration":0,"skill":"영혼의 새벽","color":"a8e9bc","hidden":true,"mythic_only":true,"desc":"신화 난이도 전용 비밀 합성"},
	"KNQ":{"name":"황금의 성주","base":"K","mode":"gold","mult":2.3,"count":8,"duration":0,"skill":"황금 심판","color":"ffe18a","hidden":true,"mythic_only":true,"desc":"신화 난이도 전용 비밀 합성"},
	"KNR":{"name":"별빛의 지휘왕","base":"K","mode":"nova","mult":3.0,"count":0,"duration":0,"skill":"별빛 종말","color":"efa0e1","hidden":true,"mythic_only":true,"desc":"신화 난이도 전용 비밀 합성"},
	"KPQ":{"name":"폭풍의 성왕","base":"K","mode":"chain","mult":2.25,"count":10,"duration":0,"skill":"폭풍의 왕좌","color":"9adfff","hidden":true,"mythic_only":true,"desc":"신화 난이도 전용 비밀 합성"},
	"KQR":{"name":"용들의 대군주","base":"K","mode":"dragon","mult":1.45,"count":3,"duration":5,"skill":"삼룡의 맹세","color":"96c3ff","hidden":true,"mythic_only":true,"desc":"신화 난이도 전용 비밀 합성"},
	"NNP":{"name":"천상의 방패","base":"N","mode":"ward","mult":1.7,"count":12,"duration":4,"skill":"천상의 요새","color":"ffdca1","hidden":true,"mythic_only":true,"desc":"신화 난이도 전용 비밀 합성"},
	"NNR":{"name":"태양의 대여왕","base":"N","mode":"nova","mult":3.0,"count":0,"duration":0,"skill":"태양계 창조","color":"ffb4bd","hidden":true,"mythic_only":true,"desc":"신화 난이도 전용 비밀 합성"},
}

static func key_for(types):
	var ordered = types.duplicate()
	ordered.sort()
	return "".join(PackedStringArray(ordered))

static func recipe(key):
	return RECIPES.get(key,{})

static func by_name(name):
	for key in RECIPES:
		if RECIPES[key].name == name: return RECIPES[key]
	return {}

# R21: per-recipe ultimate costs and cooldowns; one tick = 0.48 s.
const ULTIMATE_PROFILES = {
  "BNR": {
    "mana": 6,
    "ticks": 12
  },
  "BKQ": {
    "mana": 7,
    "ticks": 14
  },
  "KPR": {
    "mana": 4,
    "ticks": 10
  },
  "NNN": {
    "mana": 4,
    "ticks": 8
  },
  "QQQ": {
    "mana": 7,
    "ticks": 14
  },
  "PPP": {
    "mana": 4,
    "ticks": 8
  },
  "RRR": {
    "mana": 6,
    "ticks": 10
  },
  "BBB": {
    "mana": 7,
    "ticks": 14
  },
  "KKK": {
    "mana": 4,
    "ticks": 12
  },
  "PPR": {
    "mana": 4,
    "ticks": 8
  },
  "PQQ": {
    "mana": 4,
    "ticks": 8
  },
  "BPP": {
    "mana": 4,
    "ticks": 10
  },
  "NPP": {
    "mana": 4,
    "ticks": 8
  },
  "KPP": {
    "mana": 4,
    "ticks": 10
  },
  "PRR": {
    "mana": 4,
    "ticks": 10
  },
  "BRR": {
    "mana": 5,
    "ticks": 10
  },
  "NRR": {
    "mana": 6,
    "ticks": 12
  },
  "QRR": {
    "mana": 6,
    "ticks": 10
  },
  "KRR": {
    "mana": 4,
    "ticks": 10
  },
  "BBN": {
    "mana": 5,
    "ticks": 12
  },
  "BBQ": {
    "mana": 5,
    "ticks": 12
  },
  "BBK": {
    "mana": 5,
    "ticks": 12
  },
  "NNQ": {
    "mana": 4,
    "ticks": 8
  },
  "KNN": {
    "mana": 4,
    "ticks": 10
  },
  "KQQ": {
    "mana": 7,
    "ticks": 14
  },
  "BKN": {
    "mana": 6,
    "ticks": 12
  },
  "NQR": {
    "mana": 6,
    "ticks": 12
  },
  "BNQ": {
    "mana": 7,
    "ticks": 12
  },
  "KNP": {
    "mana": 5,
    "ticks": 10
  },
  "BKR": {
    "mana": 6,
    "ticks": 10
  },
  "BBP": {
    "mana": 5,
    "ticks": 16
  },
  "BBR": {
    "mana": 6,
    "ticks": 12
  },
  "BKK": {
    "mana": 5,
    "ticks": 12
  },
  "BKP": {
    "mana": 5,
    "ticks": 14
  },
  "BNN": {
    "mana": 4,
    "ticks": 10
  },
  "BNP": {
    "mana": 8,
    "ticks": 16
  },
  "BPQ": {
    "mana": 4,
    "ticks": 10
  },
  "BPR": {
    "mana": 7,
    "ticks": 14
  },
  "BQQ": {
    "mana": 5,
    "ticks": 14
  },
  "BQR": {
    "mana": 5,
    "ticks": 16
  },
  "KKN": {
    "mana": 7,
    "ticks": 14
  },
  "KKP": {
    "mana": 4,
    "ticks": 10
  },
  "KKQ": {
    "mana": 6,
    "ticks": 12
  },
  "KKR": {
    "mana": 5,
    "ticks": 12
  },
  "KNQ": {
    "mana": 4,
    "ticks": 10
  },
  "KNR": {
    "mana": 8,
    "ticks": 16
  },
  "KPQ": {
    "mana": 4,
    "ticks": 10
  },
  "KQR": {
    "mana": 7,
    "ticks": 14
  },
  "NNP": {
    "mana": 5,
    "ticks": 14
  },
  "NNR": {
    "mana": 8,
    "ticks": 16
  }
}
